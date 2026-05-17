import Foundation
import SQLite3

enum DatabaseError: Error {
  case openFailed(String)
  case queryFailed(String)
  case notFound(String)
}

private func findFileRecursive(dir: String, fileName: String, pathMustInclude: String) -> String? {
  let fm = FileManager.default
  guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { return nil }
  for entry in entries {
    let full = (dir as NSString).appendingPathComponent(entry)
    var isDir: ObjCBool = false
    fm.fileExists(atPath: full, isDirectory: &isDir)
    if isDir.boolValue {
      if let found = findFileRecursive(dir: full, fileName: fileName, pathMustInclude: pathMustInclude) {
        return found
      }
    } else if entry == fileName && full.contains(pathMustInclude) {
      return full
    }
  }
  return nil
}

func getDbPath() throws -> String {
  let home = FileManager.default.homeDirectoryForCurrentUser.path
  let fm = FileManager.default

  let candidates = [
    "\(home)/Library/Group Containers/JLMPQHK86H.com.culturedcode.ThingsMac/Things Database.thingsdatabase/main.sqlite",
    "\(home)/Library/Group Containers/JLMPQHK86H.com.culturedcode.ThingsMac/ThingsData-UW4UY/Things Database.thingsdatabase/main.sqlite",
    "\(home)/Library/Containers/com.culturedcode.ThingsMac/Data/Library/Application Support/Cultured Code/Things/Things.sqlite3",
  ]

  for path in candidates {
    if fm.fileExists(atPath: path) { return path }
  }

  let searchBase = "\(home)/Library/Group Containers/JLMPQHK86H.com.culturedcode.ThingsMac"
  if let found = findFileRecursive(dir: searchBase, fileName: "main.sqlite", pathMustInclude: "Things Database.thingsdatabase") {
    return found
  }

  throw DatabaseError.notFound("Things 3 database not found. Make sure Things is installed and has been launched at least once.")
}

private let YEAR_SHIFT: Int64 = 16
private let MONTH_SHIFT: Int64 = 12
private let DAY_SHIFT: Int64 = 7
private let MONTH_MASK: Int64 = 0xf
private let DAY_MASK: Int64 = 0x1f

let RECURRING_DEADLINE_PLACEHOLDER: Int64 = 262213760
let NEXT_INSTANCE_PLACEHOLDER: Int64 = 69760

func convertThingsDate(_ value: Int64?) -> String? {
  guard let value = value,
        value != 0,
        value != RECURRING_DEADLINE_PLACEHOLDER,
        value != NEXT_INSTANCE_PLACEHOLDER else { return nil }

  let year = value >> YEAR_SHIFT
  let month = (value >> MONTH_SHIFT) & MONTH_MASK
  let day = (value >> DAY_SHIFT) & DAY_MASK

  guard year >= 2000, year <= 2100, month >= 1, month <= 12, day >= 1, day <= 31 else { return nil }

  return String(format: "%04d-%02d-%02d", year, month, day)
}

func encodeThingsDate(year: Int64, month: Int64, day: Int64) -> Int64 {
  return (year << YEAR_SHIFT) | (month << MONTH_SHIFT) | (day << DAY_SHIFT)
}

func addDaysToThingsDate(_ thingsDate: Int64, days: Int64) -> Int64 {
  let year = thingsDate >> YEAR_SHIFT
  let month = (thingsDate >> MONTH_SHIFT) & MONTH_MASK
  let day = (thingsDate >> DAY_SHIFT) & DAY_MASK

  var comps = DateComponents()
  comps.year = Int(year)
  comps.month = Int(month)
  comps.day = Int(day) + Int(days)
  comps.timeZone = TimeZone(identifier: "UTC")

  let cal = Calendar(identifier: .gregorian)
  guard let date = cal.date(from: comps) else { return thingsDate }

  let outComps = cal.dateComponents([.year, .month, .day], from: date)
  guard let y = outComps.year, let m = outComps.month, let d = outComps.day else { return thingsDate }
  return encodeThingsDate(year: Int64(y), month: Int64(m), day: Int64(d))
}

func parseDeadlineOffset(from plistXml: String?) -> Int64? {
  guard let xml = plistXml else { return nil }
  let pattern = #"<key>ts</key>\s*<integer>(-?\d+)</integer>"#
  guard let regex = try? NSRegularExpression(pattern: pattern),
        let match = regex.firstMatch(in: xml, range: NSRange(xml.startIndex..., in: xml)),
        let range = Range(match.range(at: 1), in: xml) else { return nil }
  let ts = Int64(xml[range]) ?? 0
  return ts == 0 ? nil : abs(ts)
}

func resolveEffectiveDates(
  startDate: Int64?,
  deadline: Int64?,
  nextInstanceStartDate: Int64?,
  recurrenceRule: String?
) -> (effectiveDeadline: Int64?, effectiveStartDate: Int64?, dueDateIsRecurring: Bool) {
  let effectiveStartDate = startDate ?? nextInstanceStartDate

  if deadline == RECURRING_DEADLINE_PLACEHOLDER {
    let offsetDays = parseDeadlineOffset(from: recurrenceRule)
    if let offset = offsetDays, let nisd = nextInstanceStartDate {
      return (addDaysToThingsDate(nisd, days: offset), effectiveStartDate, true)
    } else {
      return (nil, effectiveStartDate, true)
    }
  } else {
    return (deadline, effectiveStartDate, false)
  }
}

func statusString(_ status: Int64) -> String {
  switch status {
  case 2: return "canceled"
  case 3: return "completed"
  default: return "open"
  }
}

func q(_ value: String) -> String {
  return value.replacingOccurrences(of: "'", with: "''")
}

func queryProjects(db: OpaquePointer) throws -> [ProjectSummary] {
  let sql = """
    SELECT uuid, title, status
    FROM TMTask
    WHERE type = 1 AND trashed = 0 AND status = 0
    ORDER BY "index" ASC;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare projects query")
  }
  defer { sqlite3_finalize(stmt) }

  var results: [ProjectSummary] = []
  while sqlite3_step(stmt) == SQLITE_ROW {
    let id = String(cString: sqlite3_column_text(stmt, 0))
    let name = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
    let status = sqlite3_column_int64(stmt, 2)
    results.append(ProjectSummary(id: id, name: name, status: statusString(status)))
  }
  return results
}

func queryProjectDetails(db: OpaquePointer, projectId: String) throws -> ProjectDetails? {
  let sql = """
    SELECT
      p.uuid, p.title, p.status, p.notes,
      p.startDate, p.deadline,
      GROUP_CONCAT(DISTINCT tag.title) as tags,
      a.uuid as areaId, a.title as areaName,
      (SELECT COUNT(*) FROM TMTask pt WHERE pt.project = p.uuid AND pt.type = 0 AND pt.trashed = 0 AND pt.status = 0) as todoCount
    FROM TMTask p
    LEFT JOIN TMArea a ON p.area = a.uuid
    LEFT JOIN TMTaskTag tt ON tt.tasks = p.uuid
    LEFT JOIN TMTag tag ON tt.tags = tag.uuid
    WHERE p.uuid = '\(q(projectId))' AND p.type = 1 AND p.trashed = 0
    GROUP BY p.uuid;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare project-details query")
  }
  defer { sqlite3_finalize(stmt) }

  guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }

  let id = String(cString: sqlite3_column_text(stmt, 0))
  let name = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
  let status = sqlite3_column_int64(stmt, 2)
  let notes = sqlite3_column_type(stmt, 3) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 3)) : ""
  let startDate: Int64? = sqlite3_column_type(stmt, 4) != SQLITE_NULL ? sqlite3_column_int64(stmt, 4) : nil
  let deadline: Int64? = sqlite3_column_type(stmt, 5) != SQLITE_NULL ? sqlite3_column_int64(stmt, 5) : nil
  let tags = sqlite3_column_type(stmt, 6) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 6)) : ""
  let areaId: String? = sqlite3_column_type(stmt, 7) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 7)) : nil
  let areaName: String? = sqlite3_column_type(stmt, 8) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 8)) : nil
  let todoCount = sqlite3_column_int64(stmt, 9)

  return ProjectDetails(
    id: id,
    name: name,
    status: statusString(status),
    notes: notes,
    tags: tags,
    dueDate: convertThingsDate(deadline),
    activationDate: convertThingsDate(startDate),
    areaId: areaId,
    areaName: areaName,
    todoCount: Int(todoCount)
  )
}

func queryAreas(db: OpaquePointer) throws -> [AreaSummary] {
  let sql = """
    SELECT uuid, title
    FROM TMArea
    ORDER BY "index" ASC;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare areas query")
  }
  defer { sqlite3_finalize(stmt) }

  var results: [AreaSummary] = []
  while sqlite3_step(stmt) == SQLITE_ROW {
    let id = String(cString: sqlite3_column_text(stmt, 0))
    let name = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
    results.append(AreaSummary(id: id, name: name))
  }
  return results
}

func queryAreaDetails(db: OpaquePointer, areaId: String) throws -> AreaDetails? {
  let sql = """
    SELECT
      a.uuid, a.title,
      (SELECT GROUP_CONCAT(DISTINCT t.title) FROM TMAreaTag at2 JOIN TMTag t ON at2.tags = t.uuid WHERE at2.areas = a.uuid) as tags,
      (SELECT COUNT(*) FROM TMTask p WHERE p.area = a.uuid AND p.type = 1 AND p.trashed = 0 AND p.status = 0) as projectCount,
      (SELECT COUNT(*) FROM TMTask t WHERE t.area = a.uuid AND t.type = 0 AND t.trashed = 0 AND t.status = 0 AND t.project IS NULL) as todoCount
    FROM TMArea a
    WHERE a.uuid = '\(q(areaId))';
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare area-details query")
  }
  defer { sqlite3_finalize(stmt) }

  guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }

  let id = String(cString: sqlite3_column_text(stmt, 0))
  let name = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
  let tags = sqlite3_column_type(stmt, 2) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 2)) : ""
  let projectCount = sqlite3_column_int64(stmt, 3)
  let todoCount = sqlite3_column_int64(stmt, 4)

  return AreaDetails(id: id, name: name, tags: tags, projectCount: Int(projectCount), todoCount: Int(todoCount))
}

func queryTags(db: OpaquePointer) throws -> [String] {
  let sql = "SELECT title FROM TMTag ORDER BY title ASC;"
  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare tags query")
  }
  defer { sqlite3_finalize(stmt) }

  var results: [String] = []
  while sqlite3_step(stmt) == SQLITE_ROW {
    let title = String(cString: sqlite3_column_text(stmt, 0))
    results.append(title)
  }
  return results
}

private let SELECT_SUMMARY = """
  t.uuid as id,
  t.title,
  t.startDate,
  t.deadline,
  NULLIF(t.rt1_nextInstanceStartDate, \(NEXT_INSTANCE_PLACEHOLDER)) as nextInstanceStartDate,
  t.rt1_recurrenceRule as recurrenceRule,
  p.title as projectName,
  COALESCE(a.title, pa.title) as areaName
  """

private let JOIN_SUMMARY = """
  LEFT JOIN TMTask p ON t.project = p.uuid
  LEFT JOIN TMArea pa ON p.area = pa.uuid
  LEFT JOIN TMArea a ON t.area = a.uuid
  """

func rowToTodoSummary(stmt: OpaquePointer) -> TodoSummary {
  let id = String(cString: sqlite3_column_text(stmt, 0))
  let title = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
  let startDate: Int64? = sqlite3_column_type(stmt, 2) != SQLITE_NULL ? sqlite3_column_int64(stmt, 2) : nil
  let deadline: Int64? = sqlite3_column_type(stmt, 3) != SQLITE_NULL ? sqlite3_column_int64(stmt, 3) : nil
  let nextInstanceStartDate: Int64? = sqlite3_column_type(stmt, 4) != SQLITE_NULL ? sqlite3_column_int64(stmt, 4) : nil
  let recurrenceRule: String? = sqlite3_column_type(stmt, 5) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 5)) : nil
  let projectName: String? = sqlite3_column_type(stmt, 6) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 6)) : nil
  let areaName: String? = sqlite3_column_type(stmt, 7) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 7)) : nil

  let (effectiveDeadline, effectiveStartDate, dueDateIsRecurring) = resolveEffectiveDates(
    startDate: startDate,
    deadline: deadline,
    nextInstanceStartDate: nextInstanceStartDate,
    recurrenceRule: recurrenceRule
  )

  return TodoSummary(
    id: id,
    name: title,
    dueDate: convertThingsDate(effectiveDeadline),
    dueDateIsRecurring: dueDateIsRecurring ? true : nil,
    activationDate: convertThingsDate(effectiveStartDate),
    projectName: projectName,
    areaName: areaName
  )
}

func queryTodosSummary(db: OpaquePointer, where whereClause: String) throws -> [TodoSummary] {
  let sql = """
    SELECT \(SELECT_SUMMARY)
    FROM TMTask t \(JOIN_SUMMARY)
    WHERE \(whereClause)
    ORDER BY t."index" ASC;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare todos-summary query")
  }
  defer { sqlite3_finalize(stmt) }

  var results: [TodoSummary] = []
  while sqlite3_step(stmt) == SQLITE_ROW {
    results.append(rowToTodoSummary(stmt: stmt))
  }
  return results
}

private let SELECT_DETAIL = """
  t.uuid as id,
  t.title,
  t.status,
  t.startDate,
  t.deadline,
  NULLIF(t.rt1_nextInstanceStartDate, \(NEXT_INSTANCE_PLACEHOLDER)) as nextInstanceStartDate,
  (t.rt1_recurrenceRule IS NOT NULL) as isRecurring,
  t.rt1_recurrenceRule as recurrenceRule,
  GROUP_CONCAT(DISTINCT tag.title) as tags,
  p.uuid as projectId,
  p.title as projectName,
  COALESCE(a.uuid, pa.uuid) as areaId,
  COALESCE(a.title, pa.title) as areaName,
  t.notes
  """

private let JOIN_DETAIL = """
  LEFT JOIN TMTask p ON t.project = p.uuid
  LEFT JOIN TMArea pa ON p.area = pa.uuid
  LEFT JOIN TMArea a ON t.area = a.uuid
  LEFT JOIN TMTaskTag tt ON tt.tasks = t.uuid
  LEFT JOIN TMTag tag ON tt.tags = tag.uuid
  """

func rowToTodoDetailPartial(stmt: OpaquePointer) -> (
  id: String, name: String, status: Int64,
  startDate: Int64?, deadline: Int64?, nextInstanceStartDate: Int64?,
  isRecurring: Bool, recurrenceRule: String?,
  tags: String?, projectId: String?, projectName: String?,
  areaId: String?, areaName: String?, notes: String?
) {
  let id = String(cString: sqlite3_column_text(stmt, 0))
  let title = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
  let status = sqlite3_column_int64(stmt, 2)
  let startDate: Int64? = sqlite3_column_type(stmt, 3) != SQLITE_NULL ? sqlite3_column_int64(stmt, 3) : nil
  let deadline: Int64? = sqlite3_column_type(stmt, 4) != SQLITE_NULL ? sqlite3_column_int64(stmt, 4) : nil
  let nextInstanceStartDate: Int64? = sqlite3_column_type(stmt, 5) != SQLITE_NULL ? sqlite3_column_int64(stmt, 5) : nil
  let isRecurring = sqlite3_column_int64(stmt, 6) != 0
  let recurrenceRule: String? = sqlite3_column_type(stmt, 7) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 7)) : nil
  let tags: String? = sqlite3_column_type(stmt, 8) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 8)) : nil
  let projectId: String? = sqlite3_column_type(stmt, 9) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 9)) : nil
  let projectName: String? = sqlite3_column_type(stmt, 10) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 10)) : nil
  let areaId: String? = sqlite3_column_type(stmt, 11) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 11)) : nil
  let areaName: String? = sqlite3_column_type(stmt, 12) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 12)) : nil
  let notes: String? = sqlite3_column_type(stmt, 13) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 13)) : nil

  return (id, title, status, startDate, deadline, nextInstanceStartDate,
          isRecurring, recurrenceRule, tags, projectId, projectName, areaId, areaName, notes)
}

func buildTodoDetails(row: (
  id: String, name: String, status: Int64,
  startDate: Int64?, deadline: Int64?, nextInstanceStartDate: Int64?,
  isRecurring: Bool, recurrenceRule: String?,
  tags: String?, projectId: String?, projectName: String?,
  areaId: String?, areaName: String?, notes: String?
), checklistItems: [ChecklistItem]) -> TodoDetails {
  let (effectiveDeadline, effectiveStartDate, dueDateIsRecurring) = resolveEffectiveDates(
    startDate: row.startDate,
    deadline: row.deadline,
    nextInstanceStartDate: row.nextInstanceStartDate,
    recurrenceRule: row.recurrenceRule
  )

  return TodoDetails(
    id: row.id,
    name: row.name,
    status: statusString(row.status),
    tags: row.tags ?? "",
    dueDate: convertThingsDate(effectiveDeadline),
    dueDateIsRecurring: dueDateIsRecurring ? true : nil,
    activationDate: convertThingsDate(effectiveStartDate),
    isRecurring: row.isRecurring,
    projectId: row.projectId,
    projectName: row.projectName,
    areaId: row.areaId,
    areaName: row.areaName,
    notes: row.notes ?? "",
    checklistItems: checklistItems
  )
}

func queryChecklistItems(db: OpaquePointer, todoId: String) throws -> [ChecklistItem] {
  let sql = """
    SELECT uuid, title, status
    FROM TMChecklistItem
    WHERE task = '\(q(todoId))'
    ORDER BY "index" ASC;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare checklist query")
  }
  defer { sqlite3_finalize(stmt) }

  var items: [ChecklistItem] = []
  while sqlite3_step(stmt) == SQLITE_ROW {
    let id = String(cString: sqlite3_column_text(stmt, 0))
    let title = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
    let status = sqlite3_column_int64(stmt, 2)
    items.append(ChecklistItem(id: id, title: title, completed: status == 3))
  }
  return items
}

func queryChecklistItemsBatch(db: OpaquePointer, todoIds: [String]) throws -> [String: [ChecklistItem]] {
  let inClause = todoIds.map { "'\(q($0))'" }.joined(separator: ",")
  let sql = """
    SELECT uuid, title, status, task
    FROM TMChecklistItem
    WHERE task IN (\(inClause))
    ORDER BY "index" ASC;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare batch checklist query")
  }
  defer { sqlite3_finalize(stmt) }

  var result: [String: [ChecklistItem]] = [:]
  while sqlite3_step(stmt) == SQLITE_ROW {
    let id = String(cString: sqlite3_column_text(stmt, 0))
    let title = sqlite3_column_type(stmt, 1) != SQLITE_NULL ? String(cString: sqlite3_column_text(stmt, 1)) : ""
    let status = sqlite3_column_int64(stmt, 2)
    let task = String(cString: sqlite3_column_text(stmt, 3))
    var arr = result[task] ?? []
    arr.append(ChecklistItem(id: id, title: title, completed: status == 3))
    result[task] = arr
  }
  return result
}

func queryTodoDetails(db: OpaquePointer, todoId: String) throws -> TodoDetails? {
  let sql = """
    SELECT \(SELECT_DETAIL)
    FROM TMTask t \(JOIN_DETAIL)
    WHERE t.uuid = '\(q(todoId))' AND t.type = 0 AND t.trashed = 0
    GROUP BY t.uuid;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare todo-details query")
  }
  defer { sqlite3_finalize(stmt) }

  guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
  let row = rowToTodoDetailPartial(stmt: stmt)
  let checklistItems = try queryChecklistItems(db: db, todoId: todoId)
  return buildTodoDetails(row: row, checklistItems: checklistItems)
}

func queryTodosDetails(db: OpaquePointer, todoIds: [String]) throws -> [TodoDetails] {
  guard !todoIds.isEmpty else { return [] }
  let inClause = todoIds.map { "'\(q($0))'" }.joined(separator: ",")

  let sql = """
    SELECT \(SELECT_DETAIL)
    FROM TMTask t \(JOIN_DETAIL)
    WHERE t.uuid IN (\(inClause)) AND t.type = 0 AND t.trashed = 0
    GROUP BY t.uuid;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare todos-details query")
  }
  defer { sqlite3_finalize(stmt) }

  var rows: [(
    id: String, name: String, status: Int64,
    startDate: Int64?, deadline: Int64?, nextInstanceStartDate: Int64?,
    isRecurring: Bool, recurrenceRule: String?,
    tags: String?, projectId: String?, projectName: String?,
    areaId: String?, areaName: String?, notes: String?
  )] = []

  while sqlite3_step(stmt) == SQLITE_ROW {
    rows.append(rowToTodoDetailPartial(stmt: stmt))
  }

  let checklistMap = try queryChecklistItemsBatch(db: db, todoIds: todoIds)

  return rows.map { row in
    buildTodoDetails(row: row, checklistItems: checklistMap[row.id] ?? [])
  }
}

func withDatabase<T>(_ block: (OpaquePointer) throws -> T) throws -> T {
  let path = try getDbPath()
  var db: OpaquePointer?
  guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = db else {
    throw DatabaseError.openFailed("Cannot open Things database at \(path)")
  }
  defer { sqlite3_close(db) }
  return try block(db)
}
