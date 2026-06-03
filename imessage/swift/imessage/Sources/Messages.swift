import Foundation
import RaycastSwiftMacros
import SQLite3

// MARK: - Output types

struct Chat: Codable {
    let chatIdentifier: String
    let displayName: String
    let isGroup: Bool
    let serviceName: String
    let lastMessageDate: String?
}

struct Message: Codable {
    let sender: String
    let date: String
    let text: String
    let group: String?
    let replyingTo: String?
}

// MARK: - Contact phone matching

/// Returns the set of normalized phone numbers for contacts whose full name fuzzy-matches the search terms.
private func matchedPhones(for searchText: String, in contactMap: [String: ContactItem]) -> Set<String>? {
    let terms = searchText.split(separator: " ").map { String($0) }
    guard !terms.isEmpty else { return nil }

    var matched = Set<String>()
    for (normalizedPhone, contact) in contactMap {
        let fullName = "\(contact.givenName) \(contact.familyName)"
        if fuzzySearch(text: fullName, terms: terms) {
            matched.insert(normalizedPhone)
        }
    }
    return matched.isEmpty ? nil : matched
}

// MARK: - Entry points

@raycast func searchChats(searchText: String) throws -> [Chat] {
    // 1. Resolve contacts
    let contactMap = try resolveContacts()

    // 2. Match search text against contact names → set of normalized phones
    let allowedPhones = matchedPhones(for: searchText, in: contactMap)

    // 3. Use search text as group name filter too
    let groupTerm = searchText.isEmpty ? nil : searchText

    // 4. Open database and query
    var db: OpaquePointer?
    guard sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK,
          let db
    else {
        throw DatabaseError.openFailed("Could not open \(dbPath)")
    }
    defer { sqlite3_close(db) }

    let chatRows = try queryChats(db: db, allowedIdentifiers: allowedPhones, groupSearchTerm: groupTerm)

    // 5. Map to output Chat type, resolve display names
    let chats: [Chat] = chatRows.map { row in
        let displayName: String
        if row.isGroup {
            displayName = resolveGroupDisplayName(
                displayName: row.displayName,
                participants: row.participants,
                contactMap: contactMap
            )
        } else {
            displayName = resolveDisplayName(identifier: row.chatIdentifier, contactMap: contactMap)
        }
        let lastDate = row.lastMessageDateRaw.map { appleNanosToISO($0) }
        return Chat(
            chatIdentifier: row.chatIdentifier,
            displayName: displayName,
            isGroup: row.isGroup,
            serviceName: row.serviceName,
            lastMessageDate: lastDate
        )
    }

    return chats
}

@raycast func searchMessages(searchText: String?, chatIdentifier: String?, before: String?) throws -> [Message] {
    // 1. Resolve contacts (cached)
    let contactMap = try resolveContacts()

    // 2. Open database
    var db: OpaquePointer?
    guard sqlite3_open_v2(dbPath, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK,
          let db
    else {
        throw DatabaseError.openFailed("Could not open \(dbPath)")
    }
    defer { sqlite3_close(db) }

    // 3. Fetch raw message rows
    let rows = try queryMessages(db: db, chatIdentifier: chatIdentifier, before: before)

    // 4. Deduplicate by GUID (already done in queryMessages, but guard empty)
    guard !rows.isEmpty else { return [] }

    // 5. Build output messages, apply noise filtering
    var messages: [Message] = []
    var prevReplyText: String? = nil

    // queryMessages returns newest-first; we process in order and reverse at end
    for row in rows {
        // Extract message text
        guard let text = extractText(attributedBody: row.attributedBody, text: row.text),
              !text.isEmpty
        else { continue }

        // Resolve reply-to text
        var replyingTo = extractText(attributedBody: row.replyAttributedBody, text: row.replyText)

        // Noise: strip consecutive duplicate reply-to
        if replyingTo == prevReplyText {
            replyingTo = nil
        }
        prevReplyText = replyingTo

        // Resolve sender name
        let sender: String
        if row.isFromMe {
            sender = "You"
        } else if let phone = row.senderPhone {
            sender = resolveDisplayName(identifier: phone, contactMap: contactMap)
        } else {
            sender = "Unknown"
        }

        // Group name (nil for 1:1)
        let group: String?
        if row.isGroup {
            group = resolveGroupDisplayName(
                displayName: row.chatDisplayName,
                participants: nil,
                contactMap: contactMap
            )
        } else {
            group = nil
        }

        messages.append(Message(
            sender: sender,
            date: appleNanosToISO(row.date),
            text: text,
            group: group,
            replyingTo: replyingTo
        ))
    }

    // 6. Optional in-memory fuzzy filter by searchText
    if let search = searchText, !search.isEmpty {
        let terms = search.split(separator: " ").map { String($0) }
        messages = messages.filter { msg in
            fuzzySearch(text: msg.text, terms: terms)
                || fuzzySearch(text: msg.sender, terms: terms)
                || (msg.group.map { fuzzySearch(text: $0, terms: terms) } ?? false)
        }
    }

    // 7. Return in chronological order (oldest first)
    return messages.reversed()
}
