import Foundation

/// Reads usage from Anthropic's OAuth usage endpoint, the same data Claude Code's
/// /usage screen shows. NOTE: this endpoint is not publicly documented by Anthropic.
/// Its address, header and fields come from open-source tools that use it, so it can
/// change without notice.
enum UsageClient {
    /// The only address the token is ever sent to.
    static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!

    static func fetch(token: String) async throws -> UsageSnapshot {
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("claude-usage-meter/1.0", forHTTPHeaderField: "User-Agent")

        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }

        let result: (Data, URLResponse)
        do {
            // The delegate refuses redirects, so the token can't be forwarded to another host.
            result = try await session.data(for: request, delegate: RedirectBlocker())
        } catch {
            throw MeterError.network(error.localizedDescription)
        }
        let (data, response) = result

        guard let http = response as? HTTPURLResponse else { throw MeterError.badResponse }
        switch http.statusCode {
        case 200: break
        case 401: throw MeterError.unauthorized
        case 403: throw MeterError.forbidden
        case 429: throw MeterError.rateLimited
        default: throw MeterError.http(http.statusCode)
        }

        return try parse(data)
    }

    static func parse(_ data: Data) throws -> UsageSnapshot {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw MeterError.badResponse
        }

        func window(_ key: String, _ label: String) -> UsageWindow? {
            guard let w = root[key] as? [String: Any],
                  let used = parseNumber(w["utilization"]) else { return nil }
            return UsageWindow(id: key, label: label, usedPercent: used, resetsAt: parseDate(w["resets_at"]))
        }

        let session = window("five_hour", "Current session (5-hour)")
        let weekly = window("seven_day", "Weekly (all models)")
        let extras = [
            window("seven_day_sonnet", "Weekly · Sonnet"),
            window("seven_day_opus", "Weekly · Opus"),
        ].compactMap { $0 }

        if session == nil && weekly == nil { throw MeterError.noData }
        return UsageSnapshot(session: session, weekly: weekly, extras: extras,
                             capturedAt: Date(), source: .live)
    }
}

/// Numbers only; ignores booleans and strings.
func parseNumber(_ value: Any?) -> Double? {
    guard let n = value as? NSNumber else { return nil }
    if CFGetTypeID(n) == CFBooleanGetTypeID() { return nil }
    return n.doubleValue
}

/// Accepts an ISO 8601 string (with or without fractional seconds) or Unix seconds.
func parseDate(_ value: Any?) -> Date? {
    if let seconds = parseNumber(value) {
        return Date(timeIntervalSince1970: seconds)
    }
    guard let text = value as? String else { return nil }
    let withFraction = ISO8601DateFormatter()
    withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = withFraction.date(from: text) { return d }
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    return plain.date(from: text)
}

private final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
