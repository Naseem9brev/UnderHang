import AppKit
import Combine
import SwiftUI

final class NotchWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isReleasedWhenClosed = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
    }
}

@MainActor
final class NotchWindowController {
    static let shared = NotchWindowController()

    private let window = NotchWindow()
    private let hostingView: NSHostingView<AnyView>
    private var screenParametersObserver: NSObjectProtocol?
    private var screenObserver: NSObjectProtocol?
    private var globalMouseMonitor: Any?
    private var globalMouseMoveMonitor: Any?
    private var panelModeCancellable: AnyCancellable?
    private var lastScreenNumber: Int?

    private init() {
        let rootView = AnyView(
            NotchRootView()
                .environmentObject(AppState.shared)
        )
        hostingView = NSHostingView(rootView: rootView)
        // Host the SwiftUI view inside a plain autoresizing container rather
        // than binding it to the window (via contentViewController or a
        // constraint-based contentView). Attaching NSHostingView directly makes
        // every window resize re-enter the window's Auto Layout constraint
        // update from inside the display-cycle layout commit, which crashes
        // with "window has been marked as needing another Update Constraints".
        // A plain NSView container using autoresizing masks decouples the
        // window's layout from SwiftUI's, breaking that reentrancy.
        hostingView.translatesAutoresizingMaskIntoConstraints = true
        hostingView.autoresizingMask = [.width, .height]
        let container = NSView()
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.frame = container.bounds
        container.addSubview(hostingView)
        window.contentView = container
        installObservers()
        installGlobalClickMonitor()
        installGlobalMouseMoveMonitor()
        panelModeCancellable = AppState.shared.$panelMode
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.reposition()
            }
    }

    deinit {
        if let screenParametersObserver {
            NotificationCenter.default.removeObserver(screenParametersObserver)
        }
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
        }
        if let globalMouseMoveMonitor {
            NSEvent.removeMonitor(globalMouseMoveMonitor)
        }
    }

    func show() {
        reposition(animated: false)
        window.orderFrontRegardless()
    }

    func reposition(animated: Bool = true) {
        guard let screen = activeScreen() else { return }

        AppState.shared.setExpandedPanelTopInset(expandedTopInset(for: screen))

        let mode = AppState.shared.panelMode
        let size = frameSize(for: screen, mode: mode)
        let origin = frameOrigin(for: screen, size: size)
        let frame = CGRect(origin: origin, size: size)

        if animated {
            window.animator().setFrame(frame, display: true)
        } else {
            window.setFrame(frame, display: true)
        }
    }

    private func installObservers() {
        screenParametersObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reposition()
        }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeScreenNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reposition()
        }
    }

    private func installGlobalClickMonitor() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let mouseLocation = NSEvent.mouseLocation
                let isInsidePanel = self.window.frame.contains(mouseLocation)
                AppState.shared.setPointerInsidePanel(isInsidePanel)
                if isInsidePanel || AppState.shared.isInteractionHeld {
                    return
                }
                AppState.shared.collapse()
            }
        }
    }

    private func installGlobalMouseMoveMonitor() {
        globalMouseMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                guard let screen = self.activeScreen() else { return }
                let screenNumber = self.screenNumber(for: screen)
                if self.lastScreenNumber != screenNumber {
                    self.lastScreenNumber = screenNumber
                    self.reposition()
                }
                let isInside = self.window.frame.contains(NSEvent.mouseLocation)
                AppState.shared.setPointerInsidePanel(isInside)
                // Global monitors only fire for events *outside* our own
                // windows, so any event here means the pointer is not over the
                // panel. onHover's mouseExited is unreliable for a passive
                // non-activating overlay, so drive collapse from here instead.
                if AppState.shared.panelMode == .expanded,
                   !isInside,
                   !AppState.shared.isInteractionHeld {
                    AppState.shared.scheduleCollapse()
                }
            }
        }
    }

    private func activeScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) }) {
            return screen
        }
        return window.screen ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func frameSize(for screen: NSScreen, mode: PanelMode) -> CGSize {
        switch mode {
        case .collapsed:
            return CGSize(width: collapsedWidth(for: screen), height: Metrics.collapsedStripHeight)
        case .expanded:
            return CGSize(
                width: Metrics.expandedPanelWidth,
                height: AppState.shared.expandedPanelTotalHeight + Metrics.switcherButtonSize + Metrics.switcherGapBelowPanel
            )
        }
    }

    private func collapsedWidth(for screen: NSScreen) -> CGFloat {
        guard hasPhysicalNotch(on: screen) else {
            return Metrics.collapsedSyntheticWidth
        }

        let left = (screen.auxiliaryTopLeftArea ?? .zero).width
        let right = (screen.auxiliaryTopRightArea ?? .zero).width
        let occupied = left + right
        let inferred = screen.frame.width - occupied
        return max(Metrics.collapsedSyntheticWidth, inferred)
    }

    private func hasPhysicalNotch(on screen: NSScreen) -> Bool {
        screen.safeAreaInsets.top > 0 || (screen.auxiliaryTopLeftArea ?? .zero).width > 0 || (screen.auxiliaryTopRightArea ?? .zero).width > 0
    }

    private func expandedTopInset(for screen: NSScreen) -> CGFloat {
        let notchInset = screen.safeAreaInsets.top
        return hasPhysicalNotch(on: screen) ? notchInset + Metrics.expandedPanelNotchBuffer : Metrics.expandedPanelTopInsetFallback
    }

    private func frameOrigin(for screen: NSScreen, size: CGSize) -> CGPoint {
        CGPoint(
            x: screen.frame.midX - (size.width / 2),
            y: screen.frame.maxY - size.height
        )
    }

    private func screenNumber(for screen: NSScreen) -> Int {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.intValue ?? 0
    }
}
