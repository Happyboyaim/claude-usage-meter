import Foundation

/// Backup source. Claude Code's documented status line feature passes `rate_limits`
/// (five_hour / seven_day, used_percentage 0-100, resets_at in Unix seconds) to a script.
/// The optional script scripts/statusline-tee.sh saves that input to this file.
/// It is only as fresh as your last Claude Code message.
enum StatusLineCache {
    static var file: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/usage-meter/statusline.json")
    }

    static func read() -> UsageSnapshot? {
        guard let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let limits = root["rate_limits"] as? [String: Any] else { return nil }

        func window(_ key: String, _ label: String) -> UsageWindow? {
            guard let w = limits[key] as? [String: Any],
                  let used = parseNumber(w["used_percentage"]) else { return nil }
            return UsageWindow(id: key, label: label, usedPercent: used, resetsAt: parseDate(w["resets_at"]))
        }

        let session = window("five_hour", "Current session (5-hour)")
        let weekly = window("seven_day", "Weekly (all models)")
        if session == nil && weekly == nil { return nil }

        let modified = (try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate]) as? Date
        return UsageSnapshot(session: session, weekly: weekly, extras: [],
                             capturedAt: modified ?? .distantPast, source: .statusLine)
    }
}
