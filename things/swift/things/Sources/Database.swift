import Foundation
import SQLite3

// ─── Error types ──────────────────────────────────────────────────────────────

enum DatabaseError: Error {
    case openFailed(String)
    case queryFailed(String)
}

// ─── Date encoding constants ──────────────────────────────────────────────────

let YEAR_SHIFT: Int64 = 16
let MONTH_SHIFT: Int64 = 12
let DAY_SHIFT: Int64 = 7

let MONTH_MASK: Int64 = 0xf
let DAY_MASK: Int64 = 0x1f

/// Sentinel: task has a recurring deadline — must be computed from recurrence rule
let RECURRING_DEADLINE_PLACEHOLDER: Int64 = 262213760
/// Sentinel: placeholder in rt1_nextInstanceStartDate — suppress via NULLIF() in SQL
let NEXT_INSTANCE_PLACEHOLDER: Int64 = 69760

// ─── Row wrapper ──────────────────────────────────────────────────────────────

/// Name-based wrapper over an SQLite prepared statement row.
/// Eliminates positional index coupling between SQL projections and row mappers.
struct Row {
    private let stmt: OpaquePointer
    private let columns: [String: Int32]

    init(_ stmt: OpaquePointer) {
        var cols: [String: Int32] = [:]
        let count = sqlite3_column_count(stmt)
        for i in 0..<count {
            if let name = sqlite3_column_name(stmt, i) {
                cols[String(cString: name)] = i
            }
        }
        self.stmt = stmt
        self.columns = cols
    }

    func string(_ name: String) -> String? {
        guard let idx = columns[name] else { return nil }
        guard sqlite3_column_type(stmt, idx) != SQLITE_NULL else { return nil }
        guard let cStr = sqlite3_column_text(stmt, idx) else { return nil }
        return String(cString: cStr)
    }

    func int64(_ name: String) -> Int64? {
        guard let idx = columns[name] else { return nil }
        guard sqlite3_column_type(stmt, idx) != SQLITE_NULL else { return nil }
        return sqlite3_column_int64(stmt, idx)
    }

    func bool(_ name: String) -> Bool {
        guard let idx = columns[name] else { return false }
        return sqlite3_column_int64(stmt, idx) != 0
    }
}

// ─── Database helpers ─────────────────────────────────────────────────────────

/// Resolves the Things 3 SQLite database path.
/// Tries known candidate paths in priority order, then falls back to recursive search.
func getDbPath() throws -> String {
    let home = FileManager.default.homeDirectoryForCurrentUser.path

    let candidates = [
        "\(home)/Library/Group Containers/JLMPQHK86H.com.culturedcode.ThingsMac/Things Database.thingsdatabase/main.sqlite",
        "\(home)/Library/Group Containers/JLMPQHK86H.com.culturedcode.ThingsMac/ThingsData-UW4UY/Things Database.thingsdatabase/main.sqlite",
        "\(home)/Library/Containers/com.culturedcode.ThingsMac/Data/Library/Application Support/Cultured Code/Things/Things.sqlite3",
    ]

    for path in candidates {
        if FileManager.default.fileExists(atPath: path) {
            return path
        }
    }

    // Fallback: recursive search under the group container
    let groupContainer = "\(home)/Library/Group Containers/JLMPQHK86H.com.culturedcode.ThingsMac"
    if let enumerator = FileManager.default.enumerator(atPath: groupContainer) {
        for case let file as String in enumerator {
            if file.hasSuffix("main.sqlite") && file.contains("Things Database.thingsdatabase") {
                return "\(groupContainer)/\(file)"
            }
        }
    }

    throw DatabaseError.openFailed("Things database not found. Make sure Things 3 has been launched at least once.")
}

/// The single entry point for opening the Things database read-only.
/// Always opens with SQLITE_OPEN_READONLY — Things holds a write lock.
func withDatabase<T>(_ block: (OpaquePointer) throws -> T) throws -> T {
    let path = try getDbPath()
    var db: OpaquePointer?
    let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX

    guard sqlite3_open_v2(path, &db, flags, nil) == SQLITE_OK, let openDb = db else {
        let msg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
        sqlite3_close(db)
        throw DatabaseError.openFailed("Failed to open Things database: \(msg)")
    }

    defer { sqlite3_close(openDb) }
    return try block(openDb)
}

/// Prepares an SQL statement, throwing on failure.
func prepare(_ db: OpaquePointer, _ sql: String, label: String) throws -> OpaquePointer {
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let s = stmt else {
        let msg = String(cString: sqlite3_errmsg(db))
        throw DatabaseError.queryFailed("Failed to prepare '\(label)': \(msg)")
    }
    return s
}

/// SQL single-quote escaper — prevents SQL injection for interpolated string values.
func q(_ value: String) -> String {
    value.replacingOccurrences(of: "'", with: "''")
}

// ─── Date encoding / decoding ─────────────────────────────────────────────────

/// Decodes a Things packed Int64 date to a "YYYY-MM-DD" string.
/// Returns nil for 0, sentinel placeholders, or out-of-range values.
func convertThingsDate(_ value: Int64) -> String? {
    guard value != 0,
          value != RECURRING_DEADLINE_PLACEHOLDER,
          value != NEXT_INSTANCE_PLACEHOLDER
    else { return nil }

    let year = value >> YEAR_SHIFT
    let month = (value >> MONTH_SHIFT) & MONTH_MASK
    let day = (value >> DAY_SHIFT) & DAY_MASK

    guard year > 0, month >= 1, month <= 12, day >= 1, day <= 31 else { return nil }

    return String(format: "%04d-%02d-%02d", year, month, day)
}

/// Encodes year/month/day into a Things packed Int64 date.
func encodeThingsDate(year: Int, month: Int, day: Int) -> Int64 {
    (Int64(year) << YEAR_SHIFT) | (Int64(month) << MONTH_SHIFT) | (Int64(day) << DAY_SHIFT)
}

/// Adds `days` to a Things packed date using calendar-correct arithmetic.
/// Never add days directly to the encoded integer — use this function instead.
func addDaysToThingsDate(_ date: Int64, days: Int) -> Int64? {
    let year = Int(date >> YEAR_SHIFT)
    let month = Int((date >> MONTH_SHIFT) & MONTH_MASK)
    let day = Int((date >> DAY_SHIFT) & DAY_MASK)

    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = day

    guard let baseDate = Calendar.current.date(from: components),
          let newDate = Calendar.current.date(byAdding: .day, value: days, to: baseDate)
    else { return nil }

    let newComponents = Calendar.current.dateComponents([.year, .month, .day], from: newDate)
    guard let y = newComponents.year, let m = newComponents.month, let d = newComponents.day else { return nil }

    return encodeThingsDate(year: y, month: m, day: d)
}

/// Extracts the `<key>ts</key><integer>N</integer>` value from a recurrence rule plist XML.
/// Returns abs(N).
func parseDeadlineOffset(from plistXml: String) -> Int? {
    let pattern = #"<key>ts</key>\s*<integer>(-?\d+)</integer>"#
    guard let regex = try? NSRegularExpression(pattern: pattern),
          let match = regex.firstMatch(in: plistXml, range: NSRange(plistXml.startIndex..., in: plistXml)),
          let range = Range(match.range(at: 1), in: plistXml),
          let value = Int(plistXml[range])
    else { return nil }

    return abs(value)
}

/// Resolves the effective (display) deadline and start date for a todo,
/// handling recurring deadline placeholders.
func resolveEffectiveDates(
    startDate: Int64?,
    deadline: Int64?,
    nextInstanceStartDate: Int64?,
    recurrenceRule: String?
) -> (effectiveDeadline: String?, effectiveStartDate: String?, dueDateIsRecurring: Bool) {
    // Effective start date: prefer startDate, fall back to nextInstanceStartDate
    let effectiveStartDate: String?
    if let sd = startDate, sd != 0 {
        effectiveStartDate = convertThingsDate(sd)
    } else if let nisd = nextInstanceStartDate, nisd != 0, nisd != NEXT_INSTANCE_PLACEHOLDER {
        effectiveStartDate = convertThingsDate(nisd)
    } else {
        effectiveStartDate = nil
    }

    // Effective deadline
    if let dl = deadline, dl == RECURRING_DEADLINE_PLACEHOLDER {
        // Compute from recurrence rule + nextInstanceStartDate
        guard let rule = recurrenceRule,
              let offset = parseDeadlineOffset(from: rule),
              let nisd = nextInstanceStartDate,
              nisd != 0,
              nisd != NEXT_INSTANCE_PLACEHOLDER,
              let computedDate = addDaysToThingsDate(nisd, days: offset)
        else {
            return (nil, effectiveStartDate, true)
        }
        return (convertThingsDate(computedDate), effectiveStartDate, true)
    } else if let dl = deadline, dl != 0 {
        return (convertThingsDate(dl), effectiveStartDate, false)
    } else {
        return (nil, effectiveStartDate, false)
    }
}

/// Converts a Things status integer to a string.
func statusString(_ status: Int64) -> String {
    switch status {
    case 2: return "canceled"
    case 3: return "completed"
    default: return "open"
    }
}
