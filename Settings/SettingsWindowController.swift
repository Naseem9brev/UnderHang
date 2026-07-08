import AppKit
import ServiceManagement
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    static let shared = SettingsWindowController()

    private init() {
        let contentView = SettingsRootView()
            .environmentObject(AppState.shared)
        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: Metrics.settingsWindowWidth, height: Metrics.settingsWindowHeight),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        window.contentMinSize = CGSize(width: 700, height: 500)
        window.setContentSize(CGSize(width: Metrics.settingsWindowWidth, height: Metrics.settingsWindowHeight))
        window.contentViewController = hostingController
        super.init(window: window)
        window.delegate = self
        window.center()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        guard let window else { return }
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        window?.orderOut(nil)
    }
}
