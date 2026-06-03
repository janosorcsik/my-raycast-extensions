import Foundation
import SQLite3

// ─── Queries ──────────────────────────────────────────────────────────────────

/// Returns all tag titles, alphabetically sorted.
func queryTags(db: OpaquePointer) throws -> [String] {
    let sql = """
        SELECT title
        FROM TMTag
        ORDER BY title COLLATE NOCASE
        """

    let stmt = try prepare(db, sql, label: "tags")
    defer { sqlite3_finalize(stmt) }

    var tags: [String] = []
    while sqlite3_step(stmt) == SQLITE_ROW {
        let row = Row(stmt)
        guard let title = row.string("title") else { continue }
        tags.append(title)
    }
    return tags
}
