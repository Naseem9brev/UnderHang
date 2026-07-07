import SwiftUI
import ServiceManagement

struct SettingsRootView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppPreferenceKeys.launchAtLogin) private var launchAtLogin = false
    @AppStorage(AppPreferenceKeys.mediaEnabled) private var mediaEnabled = true
    @AppStorage(AppPreferenceKeys.aiCodingEnabled) private var aiCodingEnabled = true
    @AppStorage(AppPreferenceKeys.hoverRevealTransportEnabled) private var hoverRevealTransportEnabled = true
    @AppStorage(AppPreferenceKeys.visualizerStyle) private var visualizerStyle = VisualizerStyle.bars.rawValue

    @State private var apiKey = ""
    @State private var orgID = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                generalSection
                devinSection
            }
            .padding(20)
        }
        .onAppear(perform: loadStoredValues)
        .onChange(of: mediaEnabled) { _, _ in
            appState.normalizeSelectedModule(mediaEnabled: mediaEnabled, aiCodingEnabled: aiCodingEnabled)
        }
        .onChange(of: aiCodingEnabled) { _, _ in
            appState.normalizeSelectedModule(mediaEnabled: mediaEnabled, aiCodingEnabled: aiCodingEnabled)
        }
        .onChange(of: apiKey) { _, newValue in
            if newValue.isEmpty {
                KeychainStore.deleteValue(for: SettingsKeychainAccounts.apiKey)
            } else {
                KeychainStore.saveValue(newValue, for: SettingsKeychainAccounts.apiKey)
            }
        }
        .onChange(of: orgID) { _, newValue in
            if newValue.isEmpty {
                KeychainStore.deleteValue(for: SettingsKeychainAccounts.orgID)
            } else {
                KeychainStore.saveValue(newValue, for: SettingsKeychainAccounts.orgID)
            }
        }
    }

    private var generalSection: some View {
        GroupBox("General") {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Launch at login", isOn: Binding(
                    get: { launchAtLogin },
                    set: { newValue in
                        launchAtLogin = newValue
                        updateLaunchAtLogin(newValue)
                    }
                ))

                Toggle("Enable Media module", isOn: $mediaEnabled)
                Toggle("Enable AI Coding module", isOn: $aiCodingEnabled)
                Toggle("Hover-reveal transport controls", isOn: $hoverRevealTransportEnabled)

                Picker("Visualizer style", selection: $visualizerStyle) {
                    Text("Bars").tag(VisualizerStyle.bars.rawValue)
                    Text("Spectrum").tag(VisualizerStyle.spectrum.rawValue)
                }
                .pickerStyle(.segmented)
            }
            .font(Typography.settingsBody)
            .padding(.vertical, 4)
        }
    }

    private var devinSection: some View {
        GroupBox("Devin") {
            VStack(alignment: .leading, spacing: 12) {
                SecureField("API key", text: Binding(
                    get: { apiKey },
                    set: { newValue in
                        apiKey = newValue
                    }
                ))
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    KeychainStore.saveValue(apiKey, for: SettingsKeychainAccounts.apiKey)
                }

                TextField("Org ID", text: Binding(
                    get: { orgID },
                    set: { newValue in
                        orgID = newValue
                    }
                ))
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    KeychainStore.saveValue(orgID, for: SettingsKeychainAccounts.orgID)
                }
            }
            .font(Typography.settingsBody)
            .padding(.vertical, 4)
        }
    }

    private func loadStoredValues() {
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
        apiKey = KeychainStore.loadValue(for: SettingsKeychainAccounts.apiKey)
        orgID = KeychainStore.loadValue(for: SettingsKeychainAccounts.orgID)
        appState.normalizeSelectedModule(mediaEnabled: mediaEnabled, aiCodingEnabled: aiCodingEnabled)
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLogin = false
        }
    }
}

private enum SettingsKeychainAccounts {
    static let apiKey = "devin-api-key"
    static let orgID = "devin-org-id"
}
