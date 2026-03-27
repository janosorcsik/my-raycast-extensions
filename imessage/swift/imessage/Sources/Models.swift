import Foundation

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

struct ContactItem: Codable {
  let id: String
  let givenName: String
  let familyName: String
  let phoneNumbers: [PhoneNumberItem]
}

struct PhoneNumberItem: Codable {
  let number: String
}

struct SQLChatRow {
  let chatIdentifier: String
  let displayName: String?
  let serviceName: String
  let isGroup: Bool
  let lastMessageDateRaw: Int64?
  let participants: String?
}

struct SQLMessageRow {
  let guid: String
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
