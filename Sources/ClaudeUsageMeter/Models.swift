import Foundation

/// One rate-limit window, e.g. the 5-hour session or the 7-day weekly limit.
struct UsageWindow: Identifiable {
    let id: String
    let label: String
    /// Percent of the limit already used, 0...100.
    let usedPercent: Double
    let resetsAt: Date?

    /// Percent still available, clamped to 0...100.
    var leftPercent: Double { max(0, min(100, 100 - usedPercent)) }

    /// Whole-number percent left, rounded down so the meter never overstates what is left.
    var leftWhole: Int { Int(leftPercent.rounded(.down)) }

    /// True when the reading is older than the window's reset time.
    var hasResetSinceReading: Bool {
        guard let resetsAt else { return false }
        return resetsAt < Date()
    }
}

enum UsageSource {
    /// Read just now from Anthropic's usage endpoint.
    case live
    /// Read from the file Claude Code's status line last wrote.
    case statusLine
}

struct UsageSnapshot {
    let session: UsageWindow?
    let weekly: UsageWindow?
    let extras: [UsageWindow]
    let capturedAt: Date
    let source: UsageSource
}

enum MeterError: LocalizedError {
    case noCredentials
    case noClaudeLogin
    case tokenExpired
    case unauthorized
    case forbidden
    case rateLimited
    case http(Int)
    case badResponse
    case noData
    case network(String)

    var errorDescription: String? {
        switch self {
        case .noCredentials:
            return "No Claude Code sign-in found. Run `claude` in Terminal and sign in with your Claude account."
        case .noClaudeLogin:
            return "Claude Code's saved sign-in has no Claude account login. Run `claude` and use /login."
        case .tokenExpired:
            return "Claude Code's sign-in token has expired. Use Claude Code once (it renews the token), then Refresh."
        case .unauthorized:
            return "Anthropic rejected the sign-in token (401). Use Claude Code once, then Refresh."
        case .forbidden:
            return "Anthropic refused the request (403). The token may lack usage access; run /login in Claude Code."
        case .rateLimited:
            return "Anthropic asked us to slow down (429). Retrying in 10 minutes."
        case .http(let code):
            return "Usage request failed (HTTP \(code))."
        case .badResponse:
            return "Usage response was not in the expected format."
        case .noData:
            return "Usage response had no session or weekly numbers."
        case .network(let detail):
            return "Network problem: \(detail)"
        }
    }
}
