import Foundation
import SQLite3

// MARK: - Errors

enum DatabaseError: Error, LocalizedError {
    case openFailed(String)
    case queryFailed(String)

    var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "Failed to open database: \(msg)"
        case .queryFailed(let msg): return "Query failed: \(msg)"
        }
    }
}

// MARK: - Row (name-based column access)

struct Row {
    private let stmt: OpaquePointer
    private let columns: [String: Int32]

    init(_ stmt: OpaquePointer) {
        var cols: [String: Int32] = [:]
        let count = sqlite3_column_count(stmt)
        for i in 0..<count {
            if let namePtr = sqlite3_column_name(stmt, i) {
                cols[String(cString: namePtr)] = i
            }
        }
        self.stmt = stmt
        self.columns = cols
    }

    func string(_ name: String) -> String? {
        guard let idx = columns[name],
              let ptr = sqlite3_column_text(stmt, idx)
        else { return nil }
        return String(cString: ptr)
    }

    func int64(_ name: String) -> Int64? {
        guard let idx = columns[name] else { return nil }
        guard sqlite3_column_type(stmt, idx) != SQLITE_NULL else { return nil }
        return sqlite3_column_int64(stmt, idx)
    }

    func blob(_ name: String) -> Data? {
        guard let idx = columns[name] else { return nil }
        guard sqlite3_column_type(stmt, idx) != SQLITE_NULL else { return nil }
        let len = sqlite3_column_bytes(stmt, idx)
        guard len > 0, let ptr = sqlite3_column_blob(stmt, idx) else { return nil }
        return Data(bytes: ptr, count: Int(len))
    }

    func bool(_ name: String) -> Bool {
        guard let idx = columns[name] else { return false }
        return sqlite3_column_int(stmt, idx) != 0
    }
}

// MARK: - Database path

let dbPath: String = {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    return "\(home)/Library/Messages/chat.db"
}()

// MARK: - Date utilities

/// Apple epoch nanoseconds → Date
func appleNanosToDate(_ nanos: Int64) -> Date {
    let seconds = Double(nanos) / 1_000_000_000.0
    return Date(timeIntervalSinceReferenceDate: seconds)
}

/// Date → Apple epoch nanoseconds
func dateToAppleNanos(_ date: Date) -> Int64 {
    Int64(date.timeIntervalSinceReferenceDate * 1_000_000_000.0)
}

/// Apple epoch nanoseconds → ISO 8601 string
func appleNanosToISO(_ nanos: Int64) -> String {
    let date = appleNanosToDate(nanos)
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.string(from: date)
}

/// ISO 8601 string → Date?
func dateFromISO8601(_ iso: String) -> Date? {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = formatter.date(from: iso) { return date }
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.date(from: iso)
}

// MARK: - attributedBody decoder

/// Extracts plain text from Apple's binary-serialized NSAttributedString.
/// Scans for magic byte sequence: 0x01 0x2B marks start (text begins 2 bytes after),
/// 0x86 0x84 marks end. The first byte after the start offset is a length prefix — drop it.
/// For non-ASCII first characters, 3 bytes of metadata precede the text.
func decodeAttributedBody(_ data: Data) -> String? {
    let bytes = [UInt8](data)
    let count = bytes.count
    guard count > 4 else { return nil }

    // Find start marker 0x01 0x2B
    var startIdx: Int? = nil
    for i in 0..<(count - 1) {
        if bytes[i] == 0x01 && bytes[i + 1] == 0x2B {
            startIdx = i + 2
            break
        }
    }
    guard let start = startIdx, start < count else { return nil }

    // Find end marker 0x86 0x84
    var endIdx: Int? = nil
    for i in start..<(count - 1) {
        if bytes[i] == 0x86 && bytes[i + 1] == 0x84 {
            endIdx = i
            break
        }
    }
    guard let end = endIdx, end > start else { return nil }

    // Skip the length prefix byte(s)
    var textStart = start + 1
    // If the next byte indicates a multi-byte length or non-ASCII prefix, skip extra bytes
    if textStart < end && bytes[textStart] > 0x7F {
        textStart += 2
    }

    guard textStart < end else { return nil }
    let textBytes = Array(bytes[textStart..<end])
    return String(bytes: textBytes, encoding: .utf8)
}

// MARK: - Text extraction

/// Prefer decoded attributedBody; fall back to plain text column.
func extractText(attributedBody: Data?, text: String?) -> String? {
    if let data = attributedBody, let decoded = decodeAttributedBody(data), !decoded.isEmpty {
        return decoded
    }
    return text
}

// MARK: - Fuzzy search

/// Returns true if all space-split terms appear (case-insensitively) somewhere in text.
func fuzzySearch(text: String, terms: [String]) -> Bool {
    let lower = text.lowercased()
    return terms.allSatisfy { lower.contains($0.lowercased()) }
}

// MARK: - SQL escaping

/// Escapes a string for safe interpolation inside SQL single-quoted literals.
func escapeSQLString(_ s: String) -> String {
    s.replacingOccurrences(of: "'", with: "''")
}
