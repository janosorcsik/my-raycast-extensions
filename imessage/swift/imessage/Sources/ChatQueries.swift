import Foundation
import SQLite3

// MARK: - SQLChatRow

struct SQLChatRow {
    let chatIdentifier: String
    let displayName: String?
    let serviceName: String
    let isGroup: Bool
    let lastMessageDateRaw: Int64?
    let participants: String?
}

// MARK: - WHERE clause builders

/// Builds a filter for direct (1:1) chats using digit-normalized phone comparison.
private func chatIdentifierFilter(normalizedPhones: Set<String>) -> String {
    let placeholders = normalizedPhones
        .map { "'\(escapeSQLString($0))'" }
        .joined(separator: ", ")
    return "REPLACE(REPLACE(REPLACE(c.chat_identifier, '+', ''), ' ', ''), '-', '') IN (\(placeholders))"
}

/// Builds a filter for group chats matching a display name term.
private func groupNameFilter(term: String) -> String {
    let escaped = escapeSQLString(term)
    return "c.chat_identifier LIKE '%chat%' AND c.display_name LIKE '%\(escaped)%'"
}

/// Combines filters based on what inputs are available.
/// Four cases per the architecture spec.
private func chatWhereClause(allowedIdentifiers: Set<String>?, groupSearchTerm: String?) -> String {
    switch (allowedIdentifiers, groupSearchTerm) {
    case (.some(let phones), .some(let term)):
        // Both: phone match OR group name match
        return "(\(chatIdentifierFilter(normalizedPhones: phones)) OR \(groupNameFilter(term: term)))"
    case (.some(let phones), nil):
        // Phone only
        return chatIdentifierFilter(normalizedPhones: phones)
    case (nil, .some(let term)):
        // Group only
        return groupNameFilter(term: term)
    case (nil, nil):
        // No filter: return group chats and +‑prefixed phone chats only
        return "(c.chat_identifier LIKE '%chat%' OR c.chat_identifier LIKE '+%')"
    }
}

// MARK: - queryChats

func queryChats(db: OpaquePointer, allowedIdentifiers: Set<String>?, groupSearchTerm: String?) throws -> [SQLChatRow] {
    let whereClause = chatWhereClause(allowedIdentifiers: allowedIdentifiers, groupSearchTerm: groupSearchTerm)

    let sql = """
        SELECT
            c.chat_identifier,
            c.display_name,
            c.service_name,
            CASE WHEN c.chat_identifier LIKE '%chat%' THEN 1 ELSE 0 END AS is_group,
            MAX(cmj.message_date) AS last_message_date_raw,
            GROUP_CONCAT(h.id, ', ') AS participants
        FROM chat c
        LEFT JOIN chat_message_join cmj ON c.ROWID = cmj.chat_id
        LEFT JOIN chat_handle_join chj ON c.ROWID = chj.chat_id
        LEFT JOIN handle h ON chj.handle_id = h.ROWID
        WHERE \(whereClause)
        GROUP BY c.ROWID
        ORDER BY last_message_date_raw DESC
        LIMIT 50
    """

    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
        throw DatabaseError.queryFailed(String(cString: sqlite3_errmsg(db)))
    }
    defer { sqlite3_finalize(stmt) }

    var rows: [SQLChatRow] = []
    while sqlite3_step(stmt!) == SQLITE_ROW {
        let row = Row(stmt!)
        guard let chatIdentifier = row.string("chat_identifier") else { continue }
        rows.append(SQLChatRow(
            chatIdentifier: chatIdentifier,
            displayName: row.string("display_name"),
            serviceName: row.string("service_name") ?? "iMessage",
            isGroup: row.bool("is_group"),
            lastMessageDateRaw: row.int64("last_message_date_raw"),
            participants: row.string("participants")
        ))
    }
    return rows
}
