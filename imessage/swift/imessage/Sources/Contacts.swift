import Contacts
import Foundation

// MARK: - Errors

enum ContactsError: Error, LocalizedError {
    case accessDenied

    var errorDescription: String? {
        "Contacts access denied. Please grant Contacts permission in System Settings."
    }
}

// MARK: - Types

struct PhoneNumberItem {
    let number: String
}

struct ContactItem {
    let givenName: String
    let familyName: String
    let phoneNumbers: [PhoneNumberItem]
}

// MARK: - Cache

private nonisolated(unsafe) var contactCache: [String: ContactItem]? = nil

// MARK: - Phone normalization

func normalizePhoneNumber(_ number: String) -> String {
    number.unicodeScalars
        .filter { CharacterSet.decimalDigits.contains($0) }
        .map { String($0) }
        .joined()
}

// MARK: - Contact resolution

/// Fetches all contacts from CNContactStore and returns a map keyed by normalized phone number.
/// Result is cached process-locally — subsequent calls return the cached value.
func resolveContacts() throws -> [String: ContactItem] {
    if let cached = contactCache { return cached }

    let store = CNContactStore()

    // Request permission synchronously via a semaphore
    nonisolated(unsafe) var accessGranted = false
    nonisolated(unsafe) var accessError: Error? = nil
    let semaphore = DispatchSemaphore(value: 0)

    store.requestAccess(for: .contacts) { granted, error in
        accessGranted = granted
        accessError = error
        semaphore.signal()
    }
    semaphore.wait()

    if !accessGranted {
        throw ContactsError.accessDenied
    }
    if let err = accessError { throw err }

    let keysToFetch: [CNKeyDescriptor] = [
        CNContactIdentifierKey as CNKeyDescriptor,
        CNContactGivenNameKey as CNKeyDescriptor,
        CNContactFamilyNameKey as CNKeyDescriptor,
        CNContactPhoneNumbersKey as CNKeyDescriptor,
    ]

    var map: [String: ContactItem] = [:]

    let fetchRequest = CNContactFetchRequest(keysToFetch: keysToFetch)
    try store.enumerateContacts(with: fetchRequest) { contact, _ in
        let phones = contact.phoneNumbers.map { PhoneNumberItem(number: $0.value.stringValue) }
        let item = ContactItem(
            givenName: contact.givenName,
            familyName: contact.familyName,
            phoneNumbers: phones
        )
        for phone in phones {
            let normalized = normalizePhoneNumber(phone.number)
            if !normalized.isEmpty {
                map[normalized] = item
            }
        }
    }

    contactCache = map
    return map
}

// MARK: - Display name resolution

/// Resolves a 1:1 chat identifier (phone or email) to a contact name.
/// Returns the identifier as-is if no match is found.
func resolveDisplayName(identifier: String, contactMap: [String: ContactItem]) -> String {
    let normalized = normalizePhoneNumber(identifier)
    if let contact = contactMap[normalized] {
        let name = "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces)
        if !name.isEmpty { return name }
    }
    return identifier
}

/// Resolves a group chat display name.
/// Priority: DB-stored display_name → comma-joined participant names → "Group Chat".
func resolveGroupDisplayName(displayName: String?, participants: String?, contactMap: [String: ContactItem]) -> String {
    if let name = displayName, !name.isEmpty {
        return name
    }
    if let parts = participants, !parts.isEmpty {
        let resolved = parts.components(separatedBy: ", ")
            .map { resolveDisplayName(identifier: $0, contactMap: contactMap) }
            .joined(separator: ", ")
        if !resolved.isEmpty { return resolved }
    }
    return "Group Chat"
}
