import AppKit
import ServiceManagement
import SwiftUI

// MARK: - Dropdown

struct MenuContentView: View {
    @ObservedObject var store: UsageStore
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?
    @AppStorage(MenuBarLabelStyle.storageKey) private var labelStyle: MenuBarLabelStyle = .hoursWeek

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 14) {
                header

                HStack(spacing: 10) {
                    GaugeCard(title: "Session", caption: "5-hour window",
                              window: store.snapshot?.session, now: context.date, showsWeekday: false)
                    GaugeCard(title: "This week", caption: "All models",
                              window: store.snapshot?.weekly, now: context.date, showsWeekday: true)
                }

                if let extras = store.snapshot?.extras, !extras.isEmpty {
                    VStack(spacing: 10) {
                        ForEach(extras) { BarRow(window: $0) }
                    }
                    .padding(12)
                    .background(CardBackground())
                }

                if let error = store.lastError {
                    Callout(text: error)
                }

                if let loginItemError {
                    Callout(text: loginItemError)
                }

                footer
            }
            .padding(16)
            .frame(width: 320)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("Claude Usage")
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            StatusPill(kind: pillKind)
        }
    }

    private var pillKind: StatusPill.Kind {
        guard let snapshot = store.snapshot else {
            return store.lastError == nil ? .loading : .offline
        }
        if snapshot.source == .statusLine { return .backup }
        return store.lastError == nil ? .live : .stale
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            Text(updatedText)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()

            Button {
                Task { await store.refresh(manual: true) }
            } label: {
                if store.isRefreshing {
                    ProgressView().controlSize(.small).frame(width: 16, height: 16)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 16, height: 16)
                }
            }
            .buttonStyle(.borderless)
            .keyboardShortcut("r")
            .disabled(store.isRefreshing)
            .help("Refresh now (⌘R)")

            Menu {
                Picker("Menu Bar Labels", selection: $labelStyle) {
                    ForEach(MenuBarLabelStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                Toggle("Open at Login", isOn: $openAtLogin)
                Divider()
                Button("Quit Claude Usage Meter") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 13, weight: .semibold))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .onChange(of: openAtLogin) { newValue in setOpenAtLogin(newValue) }
        }
    }

    private var updatedText: String {
        guard let snapshot = store.snapshot else {
            return store.isRefreshing ? "Checking…" : "No reading yet"
        }
        let time = Calendar.current.isDateInToday(snapshot.capturedAt)
            ? snapshot.capturedAt.formatted(date: .omitted, time: .shortened)
            : snapshot.capturedAt.formatted(date: .abbreviated, time: .shortened)
        switch snapshot.source {
        case .live: return "Updated \(time)"
        case .statusLine: return "From Claude Code · \(time)"
        }
    }

    private func setOpenAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginItemError = nil
        } catch {
            loginItemError = "Couldn't change Open at Login: \(error.localizedDescription)"
            openAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

// MARK: - Pieces

/// Green when plenty is left, then amber, orange and red as it runs out.
func usageColor(left: Double) -> Color {
    switch left {
    case 50...: return Color(red: 0.20, green: 0.78, blue: 0.47)
    case 25..<50: return Color(red: 0.98, green: 0.74, blue: 0.18)
    case 10..<25: return Color(red: 0.98, green: 0.52, blue: 0.20)
    default: return Color(red: 0.95, green: 0.32, blue: 0.32)
    }
}

struct CardBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.primary.opacity(0.045))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5)
            )
    }
}

struct RingGauge: View {
    /// 0...1 left.
    let fraction: Double
    let color: Color
    var lineWidth: CGFloat = 8

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.16), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, fraction)))
                .stroke(
                    AngularGradient(colors: [color.opacity(0.7), color],
                                    center: .center,
                                    startAngle: .degrees(0),
                                    endAngle: .degrees(max(1, 360 * fraction))),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .animation(.easeOut(duration: 0.6), value: fraction)
    }
}

struct GaugeCard: View {
    let title: String
    let caption: String
    let window: UsageWindow?
    let now: Date
    let showsWeekday: Bool

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                RingGauge(fraction: (window?.leftPercent ?? 0) / 100,
                          color: window.map { usageColor(left: $0.leftPercent) } ?? .secondary)
                VStack(spacing: -1) {
                    Text(window.map { "\($0.leftWhole)" } ?? "–")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("% left")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 84, height: 84)

            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Text(caption)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }

            Text(resetText)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(CardBackground())
    }

    private var resetText: String {
        guard let window else { return "Not reported" }
        guard let resetsAt = window.resetsAt else { return "Reset time not given" }
        let clock = showsWeekday
            ? resetsAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
            : resetsAt.formatted(date: .omitted, time: .shortened)
        let seconds = resetsAt.timeIntervalSince(now)
        if seconds <= 0 { return "Reset at \(clock)\nsince this reading" }
        return "Resets \(clock)\nin \(formatDuration(seconds))"
    }
}

struct BarRow: View {
    let window: UsageWindow

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(window.label).font(.system(size: 11.5, weight: .medium))
                Spacer()
                Text("\(window.leftWhole)% left")
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                let color = usageColor(left: window.leftPercent)
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.16))
                    Capsule().fill(color)
                        .frame(width: max(5, geo.size.width * window.leftPercent / 100))
                }
            }
            .frame(height: 5)
        }
    }
}

struct StatusPill: View {
    enum Kind { case live, stale, backup, offline, loading }
    let kind: Kind

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(dotColor).frame(width: 6, height: 6)
            Text(label).font(.system(size: 10.5, weight: .medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.primary.opacity(0.06)))
        .foregroundStyle(.secondary)
    }

    private var label: String {
        switch kind {
        case .live: return "Live"
        case .stale: return "Last reading"
        case .backup: return "From status line"
        case .offline: return "Offline"
        case .loading: return "Loading"
        }
    }

    private var dotColor: Color {
        switch kind {
        case .live: return Color(red: 0.20, green: 0.78, blue: 0.47)
        case .stale, .backup: return Color(red: 0.98, green: 0.74, blue: 0.18)
        case .offline: return Color(red: 0.95, green: 0.32, blue: 0.32)
        case .loading: return .secondary
        }
    }
}

struct Callout: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(Color(red: 0.98, green: 0.52, blue: 0.20))
            Text(text)
                .font(.system(size: 11))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(red: 0.98, green: 0.52, blue: 0.20).opacity(0.10))
        )
    }
}

func formatDuration(_ seconds: TimeInterval) -> String {
    let minutes = Int(seconds / 60)
    let days = minutes / (60 * 24)
    let hours = (minutes % (60 * 24)) / 60
    let mins = minutes % 60
    if days > 0 { return "\(days)d \(hours)h" }
    if hours > 0 { return "\(hours)h \(mins)m" }
    return "\(max(mins, 1))m"
}
