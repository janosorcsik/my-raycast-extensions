import Foundation
import SQLite3

// ─── Types ────────────────────────────────────────────────────────────────────

struct ProjectSummary: Codable {
    let id: String
    let name: String
    let status: String
}

struct ProjectDetails: Codable {
    let id: String
    let name: String
    let status: String
    let notes: String
    let tags: [String]
    let dueDate: String?
    let activationDate: String?
    let areaId: String?
    let areaName: String?
    let todoCount: Int
}

// ─── Queries ──────────────────────────────────────────────────────────────────

/// Returns all open projects (status = 0, type = 1).
func queryProjects(db: OpaquePointer) throws -> [ProjectSummary] {
    let sql = """
        SELECT uuid, title, status
        FROM TMTask
        WHERE type = 1
          AND trashed = 0
          AND status = 0
        ORDER BY "index"
        """

    let stmt = try prepare(db, sql, label: "projects")
    defer { sqlite3_finalize(stmt) }

    var projects: [ProjectSummary] = []
    while sqlite3_step(stmt) == SQLITE_ROW {
        let row = Row(stmt)
        guard let id = row.string("uuid"), let name = row.string("title") else { continue }
        let status = statusString(row.int64("status") ?? 0)
        projects.append(ProjectSummary(id: id, name: name, status: status))
    }
    return projects
}

/// Returns full details for a single project.
func queryProjectDetails(db: OpaquePointer, projectId: String) throws -> ProjectDetails? {
    let sql = """
        SELECT
            p.uuid,
            p.title,
            p.status,
            COALESCE(p.notes, '') as notes,
            p.deadline,
            p.startDate,
            p.rt1_nextInstanceStartDate,
            p.rt1_recurrenceRule,
            a.uuid as areaId,
            a.title as areaName,
            (
                SELECT GROUP_CONCAT(tg.title, ',')
                FROM TMTaskTag tt
                JOIN TMTag tg ON tg.uuid = tt.tags
                WHERE tt.tasks = p.uuid
            ) as tagList,
            (
                SELECT COUNT(*)
                FROM TMTask t2
                WHERE t2.type = 0
                  AND t2.trashed = 0
                  AND t2.status = 0
                  AND t2.project = p.uuid
            ) as todoCount
        FROM TMTask p
        LEFT JOIN TMArea a ON p.area = a.uuid
        WHERE p.uuid = '\(q(projectId))'
          AND p.type = 1
          AND p.trashed = 0
        LIMIT 1
        """

    let stmt = try prepare(db, sql, label: "projectDetails(\(projectId))")
    defer { sqlite3_finalize(stmt) }

    guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
    let row = Row(stmt)

    guard let id = row.string("uuid"), let name = row.string("title") else { return nil }

    let deadlineRaw = row.int64("deadline")
    let startDateRaw = row.int64("startDate")
    let nextInstanceRaw = row.int64("rt1_nextInstanceStartDate")
    let recurrenceRule = row.string("rt1_recurrenceRule")

    let (effectiveDeadline, effectiveStartDate, _) = resolveEffectiveDates(
        startDate: startDateRaw,
        deadline: deadlineRaw,
        nextInstanceStartDate: nextInstanceRaw,
        recurrenceRule: recurrenceRule
    )

    let tagList = row.string("tagList") ?? ""
    let tags = tagList.isEmpty ? [] : tagList.split(separator: ",").map(String.init)

    return ProjectDetails(
        id: id,
        name: name,
        status: statusString(row.int64("status") ?? 0),
        notes: row.string("notes") ?? "",
        tags: tags,
        dueDate: effectiveDeadline,
        activationDate: effectiveStartDate,
        areaId: row.string("areaId"),
        areaName: row.string("areaName"),
        todoCount: Int(row.int64("todoCount") ?? 0)
    )
}
