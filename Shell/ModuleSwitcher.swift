import SwiftUI

struct ModuleSwitcher: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppPreferenceKeys.mediaEnabled) private var mediaEnabled = true
    @AppStorage(AppPreferenceKeys.aiCodingEnabled) private var aiCodingEnabled = true

    var body: some View {
        HStack(spacing: Metrics.switcherGapBetweenButtons) {
            ForEach(visibleModules) { module in
                button(for: module)
            }
            settingsButton
        }
        .padding(.horizontal, 2)
    }

    private var visibleModules: [Module] {
        Module.allCases.filter { module in
            switch module {
            case .media:
                return mediaEnabled
            case .aiCoding:
                return aiCodingEnabled
            }
        }
    }

    private func button(for module: Module) -> some View {
        Button {
            appState.setSelectedModule(module)
        } label: {
            ZStack {
                Circle()
                    .fill(appState.selectedModule == module ? Color.surfaceElevatedHover : Color.surfaceElevated)
                    .overlay(
                        Circle()
                            .stroke(appState.selectedModule == module ? Color.textPrimary.opacity(0.60) : Color.clear, lineWidth: 1)
                    )
                Image(systemName: module.symbolName)
                    .font(.system(size: Metrics.switcherIconSize, weight: .semibold))
                    .foregroundStyle(.textPrimary)
            }
            .frame(width: Metrics.switcherButtonSize, height: Metrics.switcherButtonSize)
        }
        .buttonStyle(.plain)
    }

    private var settingsButton: some View {
        Button {
            appState.showSettings()
        } label: {
            ZStack {
                Circle()
                    .fill(Color.surfaceElevated)
                Image(systemName: "gearshape.fill")
                    .font(.system(size: Metrics.switcherIconSize, weight: .semibold))
                    .foregroundStyle(.textPrimary)
            }
            .frame(width: Metrics.switcherButtonSize, height: Metrics.switcherButtonSize)
        }
        .buttonStyle(.plain)
    }
}
