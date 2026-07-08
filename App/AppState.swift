import AppKit
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    let nowPlayingService = NowPlayingService.shared
    let devinSessionStore = DevinSessionStore.shared

    @Published var selectedModule: Module = .media
    @Published var panelMode: PanelMode = .collapsed
    @Published var expandedPanelTopInset: CGFloat = Metrics.expandedPanelTopInsetFallback

    private var collapseWorkItem: DispatchWorkItem?

    func expand() {
        cancelPendingCollapse()
        guard panelMode != .expanded else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
            panelMode = .expanded
        }
    }

    func collapse() {
        cancelPendingCollapse()
        guard panelMode != .collapsed else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
            panelMode = .collapsed
        }
    }

    func scheduleCollapse(after delay: TimeInterval = 0.35) {
        cancelPendingCollapse()
        let workItem = DispatchWorkItem { [weak self] in
            self?.collapse()
        }
        collapseWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    func cancelPendingCollapse() {
        collapseWorkItem?.cancel()
        collapseWorkItem = nil
    }

    func showSettings() {
        SettingsWindowController.shared.show()
    }

    func setSelectedModule(_ module: Module) {
        guard selectedModule != module else { return }
        withAnimation(.easeInOut(duration: 0.22)) {
            selectedModule = module
        }
    }

    func normalizeSelectedModule(mediaEnabled: Bool, aiCodingEnabled: Bool) {
        let availableModules: [Module] = [
            mediaEnabled ? .media : nil,
            aiCodingEnabled ? .aiCoding : nil
        ].compactMap { $0 }

        guard !availableModules.contains(selectedModule), let fallback = availableModules.first else { return }
        selectedModule = fallback
    }

    var expandedPanelBodyHeight: CGFloat {
        switch selectedModule {
        case .media:
            return Metrics.expandedPanelMinHeight
        case .aiCoding:
            return 460
        }
    }

    var expandedPanelTotalHeight: CGFloat {
        expandedPanelBodyHeight + expandedPanelTopInset
    }

    func setExpandedPanelTopInset(_ inset: CGFloat) {
        let clampedInset = max(Metrics.expandedPanelTopInsetFallback, inset)
        guard expandedPanelTopInset != clampedInset else { return }
        expandedPanelTopInset = clampedInset
    }
}

enum PanelMode {
    case collapsed
    case expanded
}
