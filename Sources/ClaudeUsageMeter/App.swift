import AppKit
import SwiftUI

@main
struct ClaudeUsageMeterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = UsageStore()

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(store: store)
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // No Dock icon, even when run with `swift run` outside the .app bundle.
        NSApp.setActivationPolicy(.accessory)
    }
}

/// The item in the menu bar: two stacked bars with percent left,
/// tagged "5h" (session, top) and "Wk" (week, bottom) by default, drawn as one template image so it matches
/// the system's light and dark menu bar like Apple's own icons.
struct MenuBarLabel: View {
    @ObservedObject var store: UsageStore
    @AppStorage(MenuBarLabelStyle.storageKey) private var labelStyle: MenuBarLabelStyle = .hoursWeek

    var body: some View {
        Image(nsImage: MenuBarIcon.image(
            sessionLeft: store.snapshot?.session.map { $0.leftPercent / 100 },
            weeklyLeft: store.snapshot?.weekly.map { $0.leftPercent / 100 },
            dimmed: store.isStale,
            tags: labelStyle.tags
        ))
        .accessibilityLabel(store.menuBarTitle)
    }
}
