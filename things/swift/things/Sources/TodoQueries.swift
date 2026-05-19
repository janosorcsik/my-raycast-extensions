import Foundation
import SQLite3

// ─── Types ────────────────────────────────────────────────────────────────────

struct TodoSummary: Codable {
    let id: String
    let name: String
    let dueDate: String?
    let dueDateIsRecurring: Bool?
    let activationDate: String?
    let projectName: String?
    let areaName: String?
}

struct TodoDetails: Codable {
    let id: String
    let name: String
    let dueDate: String?
    let dueDateIsRecurring: Bool?
    let activationDate: String?
    let projectName: String?
    let areaName: String?
    // Detail-only fields
    let status: String
    let tags: [String]
    let isRecurring: Bool
    let projectId: String?
    let areaId: String?
    let notes: String
    let checklistItems: [ChecklistItem]
}

// ─── SQL fragments ────────────────────────────────────────────────────────────

private let SELECT_SUMMARY = """
    t.uuid,
    t.title,
    t.deadline,
    t.startDate,
    NULLIF(t.rt1_nextInstanceStartDate, \(NEXT_INSTANCE_PLACEHOLDER)) as nextInstanceStartDate,
    t.rt1_recurrenceRule,
    p.title as projectName,
    COALESCE(a.title, pa.title) as areaName
    """

private let SELECT_DETAIL = """
    t.uuid,
    t.title,
    t.status,
    COALESCE(t.notes, '') as notes,
    t.deadline,
    t.startDate,
    NULLIF(t.rt1_nextInstanceStartDate, \(NEXT_INSTANCE_PLACEHOLDER)) as nextInstanceStartDate,
    t.rt1_recurrenceRule,
    (t.rt1_recurrenceRule IS NOT NULL) as isRecurring,
    p.uuid as projectId,
    p.title as projectName,
    COALESCE(a.uuid, pa.uuid) as areaId,
    COALESCE(a.title, pa.title) as areaName,
    (
        SELECT GROUP_CONCAT(tg.title, ',')
        FROM TMTaskTag tt
        JOIN TMTag tg ON tg.uuid = tt.tags
        WHERE tt.tasks = t.uuid
    ) as tagList
    """

private let JOIN_SUMMARY = """
    FROM TMTask t
    LEFT JOIN TMTask p ON t.project = p.uuid
    LEFT JOIN TMArea pa ON p.area = pa.uuid
    LEFT JOIN TMArea a ON t.area = a.uuid
    """

private let JOIN_DETAIL = JOIN_SUMMARY

// ─── Helpers ──────────────────────────────────────────────────────────────────

private func todoSummaryFromRow(_ row: Row) -> TodoSummary? {
    guard let id = row.string("uuid"), let name = row.string("title") else { return nil }

    let deadlineRaw = row.int64("deadline")
    let startDateRaw = row.int64("startDate")
    let nextInstanceRaw = row.int64("nextInstanceStartDate")
    let recurrenceRule = row.string("rt1_recurrenceRule")

    let (effectiveDeadline, effectiveStartDate, dueDateIsRecurring) = resolveEffectiveDates(
        startDate: startDateRaw,
        deadline: deadlineRaw,
        nextInstanceStartDate: nextInstanceRaw,
        recurrenceRule: recurrenceRule
    )

    return TodoSummary(
        id: id,
        name: name,
        dueDate: effectiveDeadline,
        dueDateIsRecurring: dueDateIsRecurring ? true : nil,
        activationDate: effectiveStartDate,
        projectName: row.string("projectName"),
        areaName: row.string("areaName")
    )
}

private func todoDetailsFromRow(_ row: Row, checklistItems: [ChecklistItem]) -> TodoDetails? {
    guard let id = row.string("uuid"), let name = row.string("title") else { return nil }

    let deadlineRaw = row.int64("deadline")
    let startDateRaw = row.int64("startDate")
    let nextInstanceRaw = row.int64("nextInstanceStartDate")
    let recurrenceRule = row.string("rt1_recurrenceRule")

    let (effectiveDeadline, effectiveStartDate, dueDateIsRecurring) = resolveEffectiveDates(
        startDate: startDateRaw,
        deadline: deadlineRaw,
        nextInstanceStartDate: nextInstanceRaw,
        recurrenceRule: recurrenceRule
    )

    let tagList = row.string("tagList") ?? ""
    let tags = tagList.isEmpty ? [] : tagList.split(separator: ",").map(String.init)

    return TodoDetails(
        id: id,
        name: name,
        dueDate: effectiveDeadline,
        dueDateIsRecurring: dueDateIsRecurring ? true : nil,
        activationDate: effectiveStartDate,
        projectName: row.string("projectName"),
        areaName: row.string("areaName"),
        status: statusString(row.int64("status") ?? 0),
        tags: tags,
        isRecurring: row.bool("isRecurring"),
        projectId: row.string("projectId"),
        areaId: row.string("areaId"),
        notes: row.string("notes") ?? "",
        checklistItems: checklistItems
    )
}

/// Returns the encoded "end of today" boundary for SQL date comparisons.
/// Always recomputed at call time based on the current calendar date.
private func getEndOfToday() -> Int64 {
    let now = Date()
    let cal = Calendar.current
    let year = cal.component(.year, from: now)
    let month = cal.component(.month, from: now)
    let day = cal.component(.day, from: now)
    return encodeThingsDate(year: year, month: month, day: day) + 127
}

/// Returns the WHERE clause for the given list name.
/// All clauses include the base filter (type=0, trashed=0, status=0).
private func listWhere(_ listName: String) -> String {
    let todayEnd = getEndOfToday()
    switch listName.lowercased() {
    case "inbox":
        return "t.type = 0 AND t.trashed = 0 AND t.status = 0 AND t.start = 0"
    case "today":
        return "t.type = 0 AND t.trashed = 0 AND t.status = 0 AND t.start = 1 AND t.startDate IS NOT NULL AND t.startDate <= \(todayEnd)"
    case "anytime":
        return "t.type = 0 AND t.trashed = 0 AND t.status = 0 AND t.start = 1 AND (t.startDate IS NULL OR t.startDate > \(todayEnd))"
    case "upcoming":
        return "t.type = 0 AND t.trashed = 0 AND t.status = 0 AND t.start = 2 AND t.startDate IS NOT NULL"
    case "someday":
        return "t.type = 0 AND t.trashed = 0 AND t.status = 0 AND t.start = 2 AND t.startDate IS NULL"
    default:
        return "t.type = 0 AND t.trashed = 0 AND t.status = 0"
    }
}

// ─── Query functions ──────────────────────────────────────────────────────────

/// Queries todos with a custom WHERE clause.
func queryTodosSummary(db: OpaquePointer, where whereClause: String) throws -> [TodoSummary] {
    let sql = """
        SELECT \(SELECT_SUMMARY)
        \(JOIN_SUMMARY)
        WHERE \(whereClause)
        ORDER BY t."index"
        """

    let stmt = try prepare(db, sql, label: "todosSummary")
    defer { sqlite3_finalize(stmt) }

    var todos: [TodoSummary] = []
    while sqlite3_step(stmt) == SQLITE_ROW {
        let row = Row(stmt)
        if let todo = todoSummaryFromRow(row) {
            todos.append(todo)
        }
    }
    return todos
}

/// Queries full details for a single todo.
func queryTodoDetails(db: OpaquePointer, todoId: String) throws -> TodoDetails? {
    let sql = """
        SELECT \(SELECT_DETAIL)
        \(JOIN_DETAIL)
        WHERE t.uuid = '\(q(todoId))'
          AND t.type = 0
          AND t.trashed = 0
        LIMIT 1
        """

    let stmt = try prepare(db, sql, label: "todoDetails(\(todoId))")
    defer { sqlite3_finalize(stmt) }

    guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
    let row = Row(stmt)
    let checklistItems = try queryChecklistItems(db: db, todoId: todoId)
    return todoDetailsFromRow(row, checklistItems: checklistItems)
}

/// Queries full details for multiple todos in a batch.
func queryTodosDetails(db: OpaquePointer, todoIds: [String]) throws -> [TodoDetails] {
    guard !todoIds.isEmpty else { return [] }

    let inList = todoIds.map { "'\(q($0))'" }.joined(separator: ", ")
    let sql = """
        SELECT \(SELECT_DETAIL)
        \(JOIN_DETAIL)
        WHERE t.uuid IN (\(inList))
          AND t.type = 0
          AND t.trashed = 0
        """

    let stmt = try prepare(db, sql, label: "todosDetails")
    defer { sqlite3_finalize(stmt) }

    // Fetch all checklist items in one batch query
    let checklistMap = try queryChecklistItemsBatch(db: db, todoIds: todoIds)

    var todos: [TodoDetails] = []
    while sqlite3_step(stmt) == SQLITE_ROW {
        let row = Row(stmt)
        guard let id = row.string("uuid") else { continue }
        let checklist = checklistMap[id] ?? []
        if let todo = todoDetailsFromRow(row, checklistItems: checklist) {
            todos.append(todo)
        }
    }
    return todos
}

/// Builds a getTodos WHERE clause from the three optional filter parameters.
/// Parameters are mutually exclusive — pass at most one.
func buildTodosWhereClause(listName: String?, projectId: String?, areaId: String?) -> String {
    var conditions = ["t.type = 0", "t.trashed = 0", "t.status = 0"]

    if let list = listName, !list.isEmpty {
        return listWhere(list)
    }

    if let pid = projectId, !pid.isEmpty {
        conditions.append("t.project = '\(q(pid))'")
    }

    if let aid = areaId, !aid.isEmpty {
        conditions.append("t.area = '\(q(aid))'")
        conditions.append("t.project IS NULL")
    }

    return conditions.joined(separator: " AND ")
}
