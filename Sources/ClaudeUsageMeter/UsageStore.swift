import AppKit
import Foundation

/// Published values change only on the main actor (inside `refresh`).
final class UsageStore: ObservableObject {
    @Published private(set) var snapshot: UsageSnapshot?
    @Published private(set) var lastError: String?
    @Published private(set) var lastAttempt: Date?
    @Published private(set) var isRefreshing = false

    /// How often to check automatically.
    let refreshInterval: TimeInterval = 5 * 60

    private var timer: Timer?
    private var wakeObserver: NSObjectProtocol?
    /// Set after a 429 so we don't keep hitting the endpoint.
    private var pausedUntil: Date?

    deinit {
        timer?.invalidate()
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        Task { @MainActor [weak self] in await self?.refresh() }
    }

    /// Text shown in the menu bar itself: percent LEFT for session (S) and week (W).
    var menuBarTitle: String {
        guard let snapshot else { return lastError == nil ? "Claude …" : "Claude ?" }
        var parts: [String] = []
        if let s = snapshot.session { parts.append("S \(s.leftWhole)%") }
        if let w = snapshot.weekly { parts.append("W \(w.leftWhole)%") }
        if parts.isEmpty { return "Claude ?" }
        return parts.joined(separator: " · ")
    }

    /// True when what's shown is not a fresh live reading.
    var isStale: Bool {
        guard let snapshot else { return true }
        return snapshot.source != .live || lastError != nil
    }

    /// True when the session or week has less than 20% left.
    var isLow: Bool {
        guard let snapshot else { return false }
        let windows = [snapshot.session, snapshot.weekly].compactMap { $0 }
        return windows.contains { $0.leftPercent < 20 && !$0.hasResetSinceReading }
    }

    @MainActor
    func refresh(manual: Bool = false) async {
        if isRefreshing { return }
        if !manual, let pausedUntil, pausedUntil > Date() { return }

        isRefreshing = true
        lastAttempt = Date()
        defer { isRefreshing = false }

        do {
            let creds = try await CredentialReader.read()
            if creds.isExpired { throw MeterError.tokenExpired }
            let fresh = try await UsageClient.fetch(token: creds.accessToken)
            snapshot = fresh
            lastError = nil
            pausedUntil = nil
        } catch {
            if let meterError = error as? MeterError, case .rateLimited = meterError {
                pausedUntil = Date().addingTimeInterval(10 * 60)
            }
            lastError = error.localizedDescription
            // Fall back to the status line file if it is newer than what we have.
            if let cached = StatusLineCache.read() {
                if snapshot == nil || cached.capturedAt > (snapshot?.capturedAt ?? .distantPast) {
                    snapshot = cached
                }
            }
        }
    }
}
