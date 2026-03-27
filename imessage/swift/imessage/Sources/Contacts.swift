import Contacts

enum ContactsError: Error {
  case accessDenied
}

private nonisolated(unsafe) var contactCache: [String: ContactItem]? = nil

func resolveContacts(phoneNumbers: [String]) async throws -> [String: ContactItem] {
  if let cache = contactCache {
    return cache
  }

  let store = CNContactStore()

  do {
    let authorized = try await store.requestAccess(for: .contacts)
    guard authorized else {
      throw ContactsError.accessDenied
    }
  } catch {
    throw ContactsError.accessDenied
  }

  let keys: [CNKeyDescriptor] = [
    CNContactIdentifierKey as CNKeyDescriptor,
    CNContactGivenNameKey as CNKeyDescriptor,
    CNContactFamilyNameKey as CNKeyDescriptor,
    CNContactPhoneNumbersKey as CNKeyDescriptor,
  ]

  let allContacts = try store.unifiedContacts(matching: NSPredicate(value: true), keysToFetch: keys)

  var map: [String: ContactItem] = [:]
  var seenContactIds = Set<String>()

  for contact in allContacts {
    guard !seenContactIds.contains(contact.identifier) else { continue }
    seenContactIds.insert(contact.identifier)

    let phoneItems = contact.phoneNumbers.map { PhoneNumberItem(number: $0.value.stringValue) }
    let item = ContactItem(
      id: contact.identifier,
      givenName: contact.givenName,
      familyName: contact.familyName,
      phoneNumbers: phoneItems
    )

    for cnPhoneNumber in contact.phoneNumbers {
      let normalized = normalizePhoneNumber(cnPhoneNumber.value.stringValue)
      if !normalized.isEmpty {
        map[normalized] = item
      }
    }
  }

  contactCache = map
  return map
}

func buildContactMap(from contacts: [ContactItem]) -> [String: ContactItem] {
  var map: [String: ContactItem] = [:]
  for contact in contacts {
    for phone in contact.phoneNumbers {
      let normalized = normalizePhoneNumber(phone.number)
      if !normalized.isEmpty {
        map[normalized] = contact
      }
    }
  }
  return map
}

func resolveDisplayName(identifier: String, contactMap: [String: ContactItem]) -> String {
  let normalized = normalizePhoneNumber(identifier)
  if let contact = contactMap[normalized] {
    let name = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
    return name.isEmpty ? identifier : name
  }
  return identifier
}

func resolveGroupDisplayName(
  displayName: String?,
  participants: String?,
  contactMap: [String: ContactItem]
) -> String {
  if let name = displayName, !name.isEmpty {
    return name
  }
  if let participants = participants, !participants.isEmpty {
    let names = participants
      .split(separator: ",")
      .map { resolveDisplayName(identifier: $0.trimmingCharacters(in: .whitespaces), contactMap: contactMap) }
      .joined(separator: ", ")
    return names.isEmpty ? "Group Chat" : names
  }
  return "Group Chat"
}

func normalizePhoneNumber(_ number: String) -> String {
  return number.unicodeScalars
    .filter { CharacterSet.decimalDigits.contains($0) }
    .map { String($0) }
    .joined()
}
