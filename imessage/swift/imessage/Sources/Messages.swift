import Foundation
import RaycastSwiftMacros

private let tapbackPrefixes = [
  "Loved ", "Liked ", "Disliked ", "Laughed at ", "Emphasized ", "Questioned "
]

private func isAppleTapback(_ text: String) -> Bool {
  tapbackPrefixes.contains { text.hasPrefix($0) }
}

@raycast func searchChats(searchText: String?) async throws -> [Chat] {
  let rows = try queryChats(searchText: searchText)

  var identifiers: Set<String> = []
  for row in rows {
    identifiers.insert(row.chatIdentifier)
    if let parts = row.participants {
      parts.split(separator: ",").forEach {
        identifiers.insert($0.trimmingCharacters(in: .whitespaces))
      }
    }
  }

  let contactMap = try await resolveContacts(phoneNumbers: Array(identifiers))

  var chats: [Chat] = rows.map { row in
    let displayName = row.isGroup
      ? resolveGroupDisplayName(
          displayName: row.displayName,
          participants: row.participants,
          contactMap: contactMap
        )
      : resolveDisplayName(identifier: row.chatIdentifier, contactMap: contactMap)

    let lastDate: String? = row.lastMessageDateRaw.map { appleNanosToISO($0) }

    return Chat(
      chatIdentifier: row.chatIdentifier,
      displayName: displayName,
      isGroup: row.isGroup,
      serviceName: row.serviceName,
      lastMessageDate: lastDate
    )
  }

  if let searchText = searchText, !searchText.isEmpty {
    let terms = searchText.lowercased().split(separator: " ").map(String.init).filter { !$0.isEmpty }
    chats = chats.filter { chat in
      fuzzySearch(text: "\(chat.chatIdentifier) \(chat.displayName)", terms: terms)
    }
  }

  return Array(chats.prefix(50))
}

@raycast func searchMessages(
  searchText: String?,
  chatIdentifier: String?,
  before: String?
) async throws -> [Message] {
  let rows = try queryMessages(chatIdentifier: chatIdentifier, before: before)

  var identifiers: Set<String> = []
  for row in rows {
    identifiers.insert(row.chatIdentifier)
    if let phone = row.senderPhone { identifiers.insert(phone) }
  }

  let contactMap = try await resolveContacts(phoneNumbers: Array(identifiers))

  var seenGuids = Set<String>()
  var orderedMessages: [Message] = []

  for row in rows {
    guard !seenGuids.contains(row.guid) else { continue }
    guard let bodyText = extractText(attributedBody: row.attributedBody, text: row.text),
          !bodyText.isEmpty else { continue }

    seenGuids.insert(row.guid)

    let sender: String
    if row.isFromMe {
      sender = "You"
    } else if row.isGroup, let phone = row.senderPhone {
      sender = resolveDisplayName(identifier: phone, contactMap: contactMap)
    } else {
      sender = resolveDisplayName(identifier: row.chatIdentifier, contactMap: contactMap)
    }

    let replyText: String?
    if let replyData = row.replyAttributedBody,
       let decoded = decodeAttributedBody(replyData), !decoded.isEmpty {
      replyText = decoded
    } else {
      replyText = row.replyText
    }

    orderedMessages.append(Message(
      sender: sender,
      date: appleNanosToISO(row.date),
      text: bodyText,
      group: row.isGroup ? (row.chatDisplayName ?? "Group Chat") : nil,
      replyingTo: replyText
    ))
  }

  var messages = Array(orderedMessages.reversed())

  messages = messages.enumerated().map { (i, msg) in
    guard let replyingTo = msg.replyingTo else { return msg }

    if isAppleTapback(replyingTo) {
      return Message(sender: msg.sender, date: msg.date, text: msg.text, group: msg.group, replyingTo: nil)
    }

    if i > 0 && messages[i - 1].text == replyingTo {
      return Message(sender: msg.sender, date: msg.date, text: msg.text, group: msg.group, replyingTo: nil)
    }

    return msg
  }

  if let searchText = searchText, !searchText.isEmpty {
    let terms = searchText.lowercased().split(separator: " ").map(String.init).filter { !$0.isEmpty }
    messages = messages.filter { msg in
      fuzzySearch(text: "\(msg.sender) \(msg.text)", terms: terms)
    }
  }

  return messages
}
