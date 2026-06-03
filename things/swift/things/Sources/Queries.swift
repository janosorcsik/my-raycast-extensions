import Foundation
import RaycastSwiftMacros

// ─── @raycast entry points ────────────────────────────────────────────────────
// Each function is a thin wrapper that opens the database and delegates to the
// appropriate query function. withDatabase is the only DB entry point.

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
        let whereClause = buildTodosWhereClause(listName: listName, projectId: projectId, areaId: areaId)
        return try queryTodosSummary(db: db, where: whereClause)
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
        // Escape LIKE special characters
        let escaped = query
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
        let safeQuery = q(escaped)
        let whereClause = """
            t.type = 0
            AND t.trashed = 0
            AND t.status = 0
            AND (
                t.title LIKE '%\(safeQuery)%' ESCAPE '\\\\'
                OR t.notes LIKE '%\(safeQuery)%' ESCAPE '\\\\'
            )
            \(EXCLUDE_MASTER_WITH_ACTIVE_INSTANCE)
            """
        return try queryTodosSummary(db: db, where: whereClause)
    }
}
