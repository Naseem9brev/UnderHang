import SwiftUI

struct NotchRootView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppPreferenceKeys.mediaEnabled) private var mediaEnabled = true
    @AppStorage(AppPreferenceKeys.aiCodingEnabled) private var aiCodingEnabled = true
    @AppStorage(AppPreferenceKeys.hoverRevealTransportEnabled) private var hoverRevealTransportEnabled = true
    @AppStorage(AppPreferenceKeys.visualizerStyle) private var visualizerStyle = VisualizerStyle.bars.rawValue

    @State private var isHovering = false

    var body: some View {
        VStack(spacing: Metrics.switcherGapBelowPanel) {
            panel
            if appState.panelMode == .expanded {
                ModuleSwitcher()
                    .padding(.top, 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 0)
        .background(Color.clear)
        .onHover(perform: handleHover)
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
                .opacity(appState.panelMode == .expanded ? 1 : 0.98)
                .scaleEffect(appState.panelMode == .expanded ? 1 : 0.98)

            if appState.panelMode == .expanded {
                collapseButton
            }
        }
        .frame(height: appState.panelMode == .collapsed ? Metrics.collapsedStripHeight : Metrics.expandedPanelMinHeight)
        .contentShape(Rectangle())
        .onTapGesture {
            if appState.panelMode == .collapsed {
                appState.expand()
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: appState.panelMode)
        .animation(.easeInOut(duration: 0.22), value: appState.selectedModule)
    }

    @ViewBuilder
    private var content: some View {
        if appState.panelMode == .collapsed {
            collapsedContent
        } else {
            CombinedEmptyShellView()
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

    @ViewBuilder
    private var collapsedContent: some View {
        HStack(spacing: 10) {
            if mediaEnabled {
                Circle()
                    .fill(Color.surfaceElevated)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.textPrimary)
                    )
            }

            Spacer(minLength: 0)

            if hoverRevealTransportEnabled && isHovering {
                HStack(spacing: 8) {
                    transportButton(symbol: "backward.fill")
                    transportButton(symbol: "play.fill")
                    transportButton(symbol: "forward.fill")
                }
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
    }

    private func transportButton(symbol: String) -> some View {
        Circle()
            .fill(Color.surfaceElevated)
            .frame(width: 18, height: 18)
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.textPrimary)
            )
    }

    private func handleHover(_ hovering: Bool) {
        isHovering = hovering
        if hovering {
            appState.cancelPendingCollapse()
            appState.expand()
        } else {
            appState.scheduleCollapse()
        }
    }
}

enum VisualizerStyle: String, CaseIterable, Identifiable {
    case bars
    case spectrum

    var id: String { rawValue }
}

enum AppPreferenceKeys {
    static let mediaEnabled = "underhang.media.enabled"
    static let aiCodingEnabled = "underhang.aiCoding.enabled"
    static let hoverRevealTransportEnabled = "underhang.hoverRevealTransport.enabled"
    static let visualizerStyle = "underhang.visualizerStyle"
    static let launchAtLogin = "underhang.launchAtLogin"
}
