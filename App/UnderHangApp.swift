import SwiftUI

@main
struct UnderHangApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let appState = AppState.shared

    var body: some Scene {
        Settings {
            EmptyView()
                .environmentObject(appState)
        }
    }
}
