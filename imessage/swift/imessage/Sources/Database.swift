import Foundation
import SQLite3

enum DatabaseError: Error {
  case openFailed(String)
  case queryFailed(String)
}

private let dbPath: String = {
  let home = FileManager.default.homeDirectoryForCurrentUser.path
  return "\(home)/Library/Messages/chat.db"
}()

private func appleNanosToDate(_ nanos: Int64) -> Date {
  let seconds = Double(nanos) / 1_000_000_000.0
  return Date(timeIntervalSinceReferenceDate: seconds)
}

func dateToAppleNanos(_ date: Date) -> Int64 {
  return Int64(date.timeIntervalSinceReferenceDate * 1_000_000_000)
}

func dateFromISO8601(_ string: String) -> Date? {
  try? Date(string, strategy: .iso8601.year().month().day().time(includingFractionalSeconds: true).timeZone(separator: .colon))
}

func appleNanosToISO(_ nanos: Int64) -> String {
  appleNanosToDate(nanos).formatted(.iso8601.year().month().day().time(includingFractionalSeconds: true).timeZone(separator: .colon))
}

func decodeAttributedBody(_ data: Data) -> String? {
  let bytes = [UInt8](data)
  guard bytes.count > 4 else { return nil }

  var startIndex = -1
  for i in 0..<(bytes.count - 1) {
    if bytes[i] == 0x01 && bytes[i + 1] == 0x2B {
      startIndex = i + 2
      break
    }
  }
  guard startIndex != -1 else { return nil }

  var endIndex = -1
  for i in startIndex..<(bytes.count - 1) {
    if bytes[i] == 0x86 && bytes[i + 1] == 0x84 {
      endIndex = i
      break
    }
  }
  guard endIndex != -1 else { return nil }

  let relevant = Data(bytes[startIndex..<endIndex])
  guard let str = String(data: relevant, encoding: .utf8), !str.isEmpty else { return nil }

  if let first = str.unicodeScalars.first, first.value < 128 {
    return String(str.dropFirst())
  } else {
    let dropped = String(str.unicodeScalars.dropFirst(3))
    return dropped.isEmpty ? nil : dropped
  }
}

func fuzzySearch(text: String, terms: [String]) -> Bool {
  let lower = text.lowercased()
  return terms.allSatisfy { lower.contains($0) }
}

func queryChats(searchText: String?) throws -> [SQLChatRow] {
  var db: OpaquePointer?
  guard sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = db else {
    throw DatabaseError.openFailed("Cannot open \(dbPath)")
  }
  defer { sqlite3_close(db) }

  let sql = """
    SELECT
      chat.chat_identifier,
      chat.display_name,
      chat.service_name,
      CASE WHEN chat.chat_identifier LIKE '%chat%' THEN 1 ELSE 0 END as is_group,
      MAX(message.date) as last_message_date_raw,
      CASE
        WHEN chat.chat_identifier LIKE '%chat%'
        THEN GROUP_CONCAT(DISTINCT handle.id)
        ELSE handle.id
      END as participants
    FROM
      chat
      JOIN chat_message_join ON chat.ROWID = chat_message_join.chat_id
      JOIN message ON chat_message_join.message_id = message.ROWID
      LEFT JOIN chat_handle_join ON chat.ROWID = chat_handle_join.chat_id
      LEFT JOIN handle ON chat_handle_join.handle_id = handle.ROWID
    WHERE
      chat.chat_identifier LIKE '%chat%' OR chat.chat_identifier LIKE '+%'
    GROUP BY
      chat.chat_identifier
    ORDER BY
      last_message_date_raw DESC
    LIMIT 1000;
    """

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare chat query")
  }
  defer { sqlite3_finalize(stmt) }

  var rows: [SQLChatRow] = []

  while sqlite3_step(stmt) == SQLITE_ROW {
    let chatIdentifier = String(cString: sqlite3_column_text(stmt, 0))
    let displayName: String? = sqlite3_column_type(stmt, 1) != SQLITE_NULL
      ? String(cString: sqlite3_column_text(stmt, 1)) : nil
    let serviceName = sqlite3_column_type(stmt, 2) != SQLITE_NULL
      ? String(cString: sqlite3_column_text(stmt, 2)) : "iMessage"
    let isGroup = sqlite3_column_int(stmt, 3) != 0
    let lastRaw: Int64? = sqlite3_column_type(stmt, 4) != SQLITE_NULL
      ? sqlite3_column_int64(stmt, 4) : nil
    let participants: String? = sqlite3_column_type(stmt, 5) != SQLITE_NULL
      ? String(cString: sqlite3_column_text(stmt, 5)) : nil

    rows.append(SQLChatRow(
      chatIdentifier: chatIdentifier,
      displayName: displayName,
      serviceName: serviceName,
      isGroup: isGroup,
      lastMessageDateRaw: lastRaw,
      participants: participants
    ))
  }

  return rows
}

func queryMessages(
  chatIdentifier: String?,
  before: String?
) throws -> [SQLMessageRow] {
  var db: OpaquePointer?
  guard sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = db else {
    throw DatabaseError.openFailed("Cannot open \(dbPath)")
  }
  defer { sqlite3_close(db) }

  var beforeFilter = ""
  if let before = before,
     let beforeDate = dateFromISO8601(before) {
    let nanos = dateToAppleNanos(beforeDate)
    beforeFilter = "AND m.date < \(nanos)"
  }

  let sql: String
  if let chatIdentifier = chatIdentifier {
    sql = """
      SELECT
        m.guid,
        m.text,
        m.attributedBody,
        m.is_from_me,
        m.date,
        c.chat_identifier,
        c.display_name,
        CASE WHEN c.chat_identifier LIKE '%chat%' THEN 1 ELSE 0 END as is_group,
        h.id as sender_phone,
        replied.text as reply_text,
        replied.attributedBody as reply_attributed_body
      FROM
        chat_message_join cmj
        JOIN message m ON cmj.message_id = m.ROWID
        JOIN chat c ON cmj.chat_id = c.ROWID
        LEFT JOIN handle h ON m.handle_id = h.ROWID
        LEFT JOIN message replied ON m.reply_to_guid = replied.guid
      WHERE
        cmj.chat_id = (SELECT ROWID FROM chat WHERE chat_identifier = '\(chatIdentifier)' LIMIT 1)
        AND (m.attributedBody IS NOT NULL OR m.text IS NOT NULL)
        AND m.associated_message_type = 0
        \(beforeFilter)
      ORDER BY
        cmj.message_date DESC
      LIMIT 30;
      """
  } else {
    sql = """
      SELECT
        m.guid,
        m.text,
        m.attributedBody,
        m.is_from_me,
        m.date,
        c.chat_identifier,
        c.display_name,
        CASE WHEN c.chat_identifier LIKE '%chat%' THEN 1 ELSE 0 END as is_group,
        h.id as sender_phone,
        replied.text as reply_text,
        replied.attributedBody as reply_attributed_body
      FROM
        message m
        JOIN chat_message_join cmj ON m.ROWID = cmj.message_id
        JOIN chat c ON cmj.chat_id = c.ROWID
        LEFT JOIN handle h ON m.handle_id = h.ROWID
        LEFT JOIN message replied ON m.reply_to_guid = replied.guid
      WHERE
        (m.attributedBody IS NOT NULL OR m.text IS NOT NULL)
        AND m.associated_message_type = 0
        \(beforeFilter)
      ORDER BY
        m.date DESC
      LIMIT 30;
      """
  }

  var stmt: OpaquePointer?
  guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
    throw DatabaseError.queryFailed("Failed to prepare message query")
  }
  defer { sqlite3_finalize(stmt) }

  var rows: [SQLMessageRow] = []

  while sqlite3_step(stmt) == SQLITE_ROW {
    let guid = String(cString: sqlite3_column_text(stmt, 0))
    let text: String? = sqlite3_column_type(stmt, 1) != SQLITE_NULL
      ? String(cString: sqlite3_column_text(stmt, 1)) : nil

    let attributedBody: Data?
    if sqlite3_column_type(stmt, 2) != SQLITE_NULL,
       let blobPtr = sqlite3_column_blob(stmt, 2) {
      let blobSize = Int(sqlite3_column_bytes(stmt, 2))
      attributedBody = Data(bytes: blobPtr, count: blobSize)
    } else {
      attributedBody = nil
    }

    let isFromMe = sqlite3_column_int(stmt, 3) != 0
    let date = sqlite3_column_int64(stmt, 4)
    let chatId = String(cString: sqlite3_column_text(stmt, 5))
    let chatDisplayName: String? = sqlite3_column_type(stmt, 6) != SQLITE_NULL
      ? String(cString: sqlite3_column_text(stmt, 6)) : nil
    let isGroup = sqlite3_column_int(stmt, 7) != 0
    let senderPhone: String? = sqlite3_column_type(stmt, 8) != SQLITE_NULL
      ? String(cString: sqlite3_column_text(stmt, 8)) : nil
    let replyText: String? = sqlite3_column_type(stmt, 9) != SQLITE_NULL
      ? String(cString: sqlite3_column_text(stmt, 9)) : nil

    let replyAttributedBody: Data?
    if sqlite3_column_type(stmt, 10) != SQLITE_NULL,
       let blobPtr = sqlite3_column_blob(stmt, 10) {
      let blobSize = Int(sqlite3_column_bytes(stmt, 10))
      replyAttributedBody = Data(bytes: blobPtr, count: blobSize)
    } else {
      replyAttributedBody = nil
    }

    rows.append(SQLMessageRow(
      guid: guid,
      text: text,
      attributedBody: attributedBody,
      isFromMe: isFromMe,
      date: date,
      chatIdentifier: chatId,
      chatDisplayName: chatDisplayName,
      isGroup: isGroup,
      senderPhone: senderPhone,
      replyText: replyText,
      replyAttributedBody: replyAttributedBody
    ))
  }

  return rows
}

func extractText(attributedBody: Data?, text: String?) -> String? {
  if let data = attributedBody, let decoded = decodeAttributedBody(data), !decoded.isEmpty {
    return decoded
  }
  return text
}
