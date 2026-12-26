import Foundation

/// Claude Code's own OAuth sign-in, read from where Claude Code already stores it.
/// This app only reads it. It never refreshes, rewrites, logs or stores the token.
struct ClaudeCredentials {
    let accessToken: String
    let expiresAt: Date?

    /// Treat the token as expired one minute early so we don't send a dead token.
    var isExpired: Bool {
        guard let expiresAt else { return false }
        return expiresAt.timeIntervalSinceNow < 60
    }
}

enum CredentialReader {
    /// Keychain item name Claude Code uses on macOS.
    static let keychainService = "Claude Code-credentials"

    /// File Claude Code uses when Keychain isn't available.
    static var credentialsFile: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/.credentials.json")
    }

    static func read() async throws -> ClaudeCredentials {
        let keychainBlob = await Task.detached(priority: .utility) { () -> String? in
            CredentialReader.readKeychainBlob()
        }.value

        var sawEntryWithoutLogin = false

        if let blob = keychainBlob {
            switch parse(blob) {
            case .ok(let creds): return creds
            case .noClaudeLogin: sawEntryWithoutLogin = true
            case .unreadable: break
            }
        }

        if let data = try? Data(contentsOf: credentialsFile),
           let blob = String(data: data, encoding: .utf8) {
            switch parse(blob) {
            case .ok(let creds): return creds
            case .noClaudeLogin: sawEntryWithoutLogin = true
            case .unreadable: break
            }
        }

        throw sawEntryWithoutLogin ? MeterError.noClaudeLogin : MeterError.noCredentials
    }

    /// Runs `/usr/bin/security find-generic-password -s "Claude Code-credentials" -w`.
    /// The first time, macOS may ask whether "security" may read this item; choose Always Allow.
    private static func readKeychainBlob() -> String? {
        // Prefer the item for this macOS user, then any item with that service name.
        let attempts: [[String]] = [
            ["find-generic-password", "-s", keychainService, "-a", NSUserName(), "-w"],
            ["find-generic-password", "-s", keychainService, "-w"],
        ]
        for args in attempts {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
            process.arguments = args
            let out = Pipe()
            process.standardOutput = out
            process.standardError = Pipe()
            do {
                try process.run()
            } catch {
                return nil
            }
            let data = out.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            if process.terminationStatus == 0,
               let text = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty {
                return text
            }
        }
        return nil
    }

    private enum ParseResult {
        case ok(ClaudeCredentials)
        case noClaudeLogin
        case unreadable
    }

    private static func parse(_ blob: String) -> ParseResult {
        guard let data = blob.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return .unreadable
        }
        guard let oauth = root["claudeAiOauth"] as? [String: Any] else {
            return .noClaudeLogin
        }
        guard let token = oauth["accessToken"] as? String,
              !token.trimmingCharacters(in: .whitespaces).isEmpty else {
            return .noClaudeLogin
        }
        var expires: Date?
        if let ms = (oauth["expiresAt"] as? NSNumber)?.doubleValue, ms > 0 {
            // Claude Code stores expiresAt in milliseconds since 1970.
            expires = Date(timeIntervalSince1970: ms / 1000)
        }
        return .ok(ClaudeCredentials(accessToken: token, expiresAt: expires))
    }
}
