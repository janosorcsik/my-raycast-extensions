import Foundation
import RaycastSwiftMacros

private func getEndOfToday() -> Int64 {
  let today = Date()
  let cal = Calendar(identifier: .gregorian)
  let comps = cal.dateComponents([.year, .month, .day], from: today)
  guard let y = comps.year, let m = comps.month, let d = comps.day else { return 0 }
  let base = encodeThingsDate(year: Int64(y), month: Int64(m), day: Int64(d))
  return base + 127
}

private func listWhere(_ listName: String) -> String {
  let todayEnd = getEndOfToday()
  switch listName {
  case "inbox":
    return "t.start = 0 AND t.status = 0 AND t.trashed = 0 AND t.type = 0"
  case "today":
    return "t.start = 1 AND t.startDate IS NOT NULL AND t.startDate <= \(todayEnd) AND t.status = 0 AND t.trashed = 0 AND t.type = 0"
  case "anytime":
    return "t.start = 1 AND (t.startDate IS NULL OR t.startDate > \(todayEnd)) AND t.status = 0 AND t.trashed = 0 AND t.type = 0"
  case "upcoming":
    return "t.start = 2 AND t.startDate IS NOT NULL AND t.status = 0 AND t.trashed = 0 AND t.type = 0"
  case "someday":
    return "t.start = 2 AND t.startDate IS NULL AND t.status = 0 AND t.trashed = 0 AND t.type = 0"
  default:
    return "t.status = 0 AND t.trashed = 0 AND t.type = 0"
  }
}

@raycast func getProjects() throws -> [ProjectSummary] {
  try withDatabase { db in
    try queryProjects(db: db)
  }
}

@raycast func getProjectDetails(projectId: String) throws -> ProjectDetails? {
  try withDatabase { db in
    try queryProjectDetails(db: db, projectId: projectId)
  }
}

@raycast func getAreas() throws -> [AreaSummary] {
  try withDatabase { db in
    try queryAreas(db: db)
  }
}

@raycast func getAreaDetails(areaId: String) throws -> AreaDetails? {
  try withDatabase { db in
    try queryAreaDetails(db: db, areaId: areaId)
  }
}

@raycast func getTags() throws -> [String] {
  try withDatabase { db in
    try queryTags(db: db)
  }
}

@raycast func getTodos(listName: String?, projectId: String?, areaId: String?) throws -> [TodoSummary] {
  try withDatabase { db in
    var conditions: [String] = []

    if let listName = listName {
      conditions.append(listWhere(listName))
    } else {
      conditions.append("t.type = 0")
      conditions.append("t.trashed = 0")
      conditions.append("t.status = 0")
    }

    if let projectId = projectId {
      conditions.append("t.project = '\(q(projectId))'")
    }

    if let areaId = areaId {
      conditions.append("t.area = '\(q(areaId))' AND t.project IS NULL")
    }

    return try queryTodosSummary(db: db, where: conditions.joined(separator: " AND "))
  }
}

@raycast func getTodoDetails(todoId: String) throws -> TodoDetails? {
  try withDatabase { db in
    try queryTodoDetails(db: db, todoId: todoId)
  }
}

@raycast func getTodosDetails(todoIds: [String]) throws -> [TodoDetails] {
  try withDatabase { db in
    try queryTodosDetails(db: db, todoIds: todoIds)
  }
}

@raycast func searchTodos(query: String) throws -> [TodoSummary] {
  try withDatabase { db in
    let safe = q(query)
      .replacingOccurrences(of: "%", with: "\\%")
      .replacingOccurrences(of: "_", with: "\\_")
    let whereClause = """
      t.type = 0 AND t.trashed = 0 AND t.status = 0
      AND (t.title LIKE '%\(safe)%' ESCAPE '\\' OR t.notes LIKE '%\(safe)%' ESCAPE '\\')
      """
    return try queryTodosSummary(db: db, where: whereClause)
  }
}
