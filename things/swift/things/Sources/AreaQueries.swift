import Foundation
import SQLite3

// ─── Types ────────────────────────────────────────────────────────────────────

struct AreaSummary: Codable {
    let id: String
    let name: String
}

struct AreaDetails: Codable {
    let id: String
    let name: String
    let tags: [String]
    let projectCount: Int
    let todoCount: Int
}

// ─── Queries ──────────────────────────────────────────────────────────────────

/// Returns all areas (id + name).
func queryAreas(db: OpaquePointer) throws -> [AreaSummary] {
    let sql = """
        SELECT uuid, title
        FROM TMArea
        ORDER BY "index"
        """

    let stmt = try prepare(db, sql, label: "areas")
    defer { sqlite3_finalize(stmt) }

    var areas: [AreaSummary] = []
    while sqlite3_step(stmt) == SQLITE_ROW {
        let row = Row(stmt)
        guard let id = row.string("uuid"), let name = row.string("title") else { continue }
        areas.append(AreaSummary(id: id, name: name))
    }
    return areas
}

/// Returns full details for a single area, including tags, project count, and direct todo count.
func queryAreaDetails(db: OpaquePointer, areaId: String) throws -> AreaDetails? {
    let sql = """
        SELECT
            a.uuid,
            a.title,
            (
                SELECT GROUP_CONCAT(tg.title, ',')
                FROM TMAreaTag at2
                JOIN TMTag tg ON tg.uuid = at2.tags
                WHERE at2.areas = a.uuid
            ) as tagList,
            (
                SELECT COUNT(*)
                FROM TMTask p
                WHERE p.type = 1
                  AND p.trashed = 0
                  AND p.status = 0
                  AND p.area = a.uuid
            ) as projectCount,
            (
                SELECT COUNT(*)
                FROM TMTask t2
                WHERE t2.type = 0
                  AND t2.trashed = 0
                  AND t2.status = 0
                  AND t2.area = a.uuid
                  AND t2.project IS NULL
            ) as todoCount
        FROM TMArea a
        WHERE a.uuid = '\(q(areaId))'
        LIMIT 1
        """

    let stmt = try prepare(db, sql, label: "areaDetails(\(areaId))")
    defer { sqlite3_finalize(stmt) }

    guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
    let row = Row(stmt)

    guard let id = row.string("uuid"), let name = row.string("title") else { return nil }

    let tagList = row.string("tagList") ?? ""
    let tags = tagList.isEmpty ? [] : tagList.split(separator: ",").map(String.init)

    let projectCount = Int(row.int64("projectCount") ?? 0)
    let todoCount = Int(row.int64("todoCount") ?? 0)

    return AreaDetails(id: id, name: name, tags: tags, projectCount: projectCount, todoCount: todoCount)
}
