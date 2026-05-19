import Foundation
import SQLite3

// MARK: - SQLMessageRow

struct SQLMessageRow {
    let text: String?
    let attributedBody: Data?
    let isFromMe: Bool
    let date: Int64
    let chatIdentifier: String
    let chatDisplayName: String?
    let isGroup: Bool
    let senderPhone: String?
    let replyText: String?
    let replyAttributedBody: Data?
}

// MARK: - queryMessages

func queryMessages(db: OpaquePointer, chatIdentifier: String?, before: String?) throws -> [SQLMessageRow] {
    // Build optional WHERE clauses
    var conditions: [String] = [
        "m.associated_message_type = 0"  // exclude tapbacks/reactions at SQL level
    ]

    if let chatId = chatIdentifier {
        conditions.append("c.chat_identifier = '\(escapeSQLString(chatId))'")
    }

    if let beforeISO = before, let beforeDate = dateFromISO8601(beforeISO) {
        let beforeNanos = dateToAppleNanos(beforeDate)
        conditions.append("m.date < \(beforeNanos)")
    }

    let whereClause = conditions.joined(separator: " AND ")

    // ORDER BY: use cmj.message_date when scoped to a chat (indexed), m.date for global
    let orderBy = chatIdentifier != nil ? "cmj.message_date DESC" : "m.date DESC"

    let sql = """
        SELECT
            m.guid,
            m.text,
            m.attributedBody,
            m.is_from_me,
            m.date,
            c.chat_identifier,
            c.display_name AS chat_display_name,
            CASE WHEN c.chat_identifier LIKE '%chat%' THEN 1 ELSE 0 END AS is_group,
            h.id AS sender_phone,
            replied.text AS reply_text,
            replied.attributedBody AS reply_attributed_body
        FROM message m
        LEFT JOIN chat_message_join cmj ON m.ROWID = cmj.message_id
        LEFT JOIN chat c ON cmj.chat_id = c.ROWID
        LEFT JOIN handle h ON m.handle_id = h.ROWID
        LEFT JOIN message replied ON m.reply_to_guid = replied.guid
        WHERE \(whereClause)
        ORDER BY \(orderBy)
        LIMIT 50
    """

    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
        throw DatabaseError.queryFailed(String(cString: sqlite3_errmsg(db)))
    }
    defer { sqlite3_finalize(stmt) }

    var rows: [SQLMessageRow] = []
    var seenGuids = Set<String>()

    while sqlite3_step(stmt!) == SQLITE_ROW {
        let row = Row(stmt!)
        guard let guid = row.string("guid") else { continue }
        // Deduplicate by GUID (a message can appear in multiple chat joins)
        guard seenGuids.insert(guid).inserted else { continue }
        guard let chatId = row.string("chat_identifier") else { continue }
        guard let date = row.int64("date") else { continue }

        rows.append(SQLMessageRow(
            text: row.string("text"),
            attributedBody: row.blob("attributedBody"),
            isFromMe: row.bool("is_from_me"),
            date: date,
            chatIdentifier: chatId,
            chatDisplayName: row.string("chat_display_name"),
            isGroup: row.bool("is_group"),
            senderPhone: row.string("sender_phone"),
            replyText: row.string("reply_text"),
            replyAttributedBody: row.blob("reply_attributed_body")
        ))
    }
    return rows
}
