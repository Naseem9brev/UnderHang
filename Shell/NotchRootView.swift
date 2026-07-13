import SwiftUI

struct NotchRootView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var nowPlayingService = AppState.shared.nowPlayingService
    @ObservedObject private var devinStore = AppState.shared.devinSessionStore

    var body: some View {
        VStack(spacing: Metrics.switcherGapBelowPanel) {
            panel

            if appState.panelMode == .expanded {
                ModuleSwitcher()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.clear)
        .onHover(perform: handleHover)
        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: appState.panelMode)
        .animation(.easeInOut(duration: 0.22), value: appState.selectedModule)
    }

    @ViewBuilder
    private var panel: some View {
        ZStack {
            VisualEffectView(material: .hudWindow)
                .clipShape(NotchShape(cornerRadius: appState.panelMode == .collapsed ? Metrics.notchCornerRadius : Metrics.panelCornerRadius))
                .overlay(
                    NotchShape(cornerRadius: appState.panelMode == .collapsed ? Metrics.notchCornerRadius : Metrics.panelCornerRadius)
                        .fill(Color.panelBase.opacity(appState.panelMode == .collapsed ? 0.96 : 0.92))
                )

            content
                .padding(Metrics.outerPanelPadding)
                .padding(.top, appState.panelMode == .expanded ? appState.expandedPanelTopInset : 0)

            if appState.panelMode == .expanded {
                collapseButton
            }
        }
        .frame(height: appState.panelMode == .collapsed ? Metrics.collapsedStripHeight : expandedHeight)
        .contentShape(Rectangle())
        .onTapGesture {
            if appState.panelMode == .collapsed {
                appState.expand()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch appState.selectedModule {
        case .media:
            if appState.panelMode == .collapsed {
                MediaCollapsedView(service: nowPlayingService)
            } else {
                MediaView(service: nowPlayingService)
            }
        case .aiCoding:
            if appState.panelMode == .collapsed {
                AICodingCollapsedView(store: devinStore)
            } else {
                AICodingView(store: devinStore)
            }
        }
    }

    private var collapseButton: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button {
                    appState.collapse()
                } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.textSecondary)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .padding(10)
            }
        }
    }

    private var expandedHeight: CGFloat {
        appState.expandedPanelTotalHeight
    }

    private func handleHover(_ hovering: Bool) {
        appState.setPointerInsidePanel(hovering)
        if hovering {
            appState.cancelPendingCollapse()
            appState.expand()
        } else if !appState.isInteractionHeld {
            appState.scheduleCollapse()
        }
    }
}
