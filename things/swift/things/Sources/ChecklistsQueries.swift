import Foundation
import SQLite3

// ─── Types ────────────────────────────────────────────────────────────────────

struct ChecklistItem: Codable {
    let id: String
    let title: String
    let completed: Bool
}

// ─── Queries ──────────────────────────────────────────────────────────────────

/// Fetches checklist items for a single todo, ordered by their sort index.
func queryChecklistItems(db: OpaquePointer, todoId: String) throws -> [ChecklistItem] {
    let sql = """
        SELECT uuid, title, status
        FROM TMChecklistItem
        WHERE task = '\(q(todoId))'
          AND trashed = 0
        ORDER BY "index"
        """

    let stmt = try prepare(db, sql, label: "checklistItems(\(todoId))")
    defer { sqlite3_finalize(stmt) }

    var items: [ChecklistItem] = []
    while sqlite3_step(stmt) == SQLITE_ROW {
        let row = Row(stmt)
        guard let id = row.string("uuid"), let title = row.string("title") else { continue }
        // status == 3 means completed; status == 2 is canceled (treated as not completed)
        let status = row.int64("status") ?? 0
        items.append(ChecklistItem(id: id, title: title, completed: status == 3))
    }
    return items
}

/// Fetches checklist items for multiple todos in a single query.
/// Returns a dictionary keyed by parent todo UUID.
func queryChecklistItemsBatch(db: OpaquePointer, todoIds: [String]) throws -> [String: [ChecklistItem]] {
    guard !todoIds.isEmpty else { return [:] }

    let inList = todoIds.map { "'\(q($0))'" }.joined(separator: ", ")
    let sql = """
        SELECT uuid, title, status, task
        FROM TMChecklistItem
        WHERE task IN (\(inList))
          AND trashed = 0
        ORDER BY task, "index"
        """

    let stmt = try prepare(db, sql, label: "checklistItemsBatch")
    defer { sqlite3_finalize(stmt) }

    var result: [String: [ChecklistItem]] = [:]
    while sqlite3_step(stmt) == SQLITE_ROW {
        let row = Row(stmt)
        guard let id = row.string("uuid"),
              let title = row.string("title"),
              let parentId = row.string("task")
        else { continue }
        let status = row.int64("status") ?? 0
        let item = ChecklistItem(id: id, title: title, completed: status == 3)
        result[parentId, default: []].append(item)
    }
    return result
}
