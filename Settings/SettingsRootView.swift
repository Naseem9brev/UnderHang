import ServiceManagement
import SwiftUI

struct SettingsRootView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppPreferenceKeys.launchAtLogin) private var launchAtLogin = false
    @AppStorage(AppPreferenceKeys.mediaEnabled) private var mediaEnabled = true
    @AppStorage(AppPreferenceKeys.aiCodingEnabled) private var aiCodingEnabled = true
    @AppStorage(AppPreferenceKeys.hoverRevealTransportEnabled) private var hoverRevealTransportEnabled = true
    @AppStorage(AppPreferenceKeys.visualizerStyle) private var visualizerStyle = VisualizerStyle.bars.rawValue
    @AppStorage(AppPreferenceKeys.devinCreateAsUserID) private var createAsUserID = ""

    @State private var apiKey = ""
    @State private var orgID = ""
    @State private var orgUsers: [DevinOrgUserRecord] = []
    @State private var serviceUserName: String?
    @State private var selectedSection: SettingsSection = .general
    @State private var connectionState: DevinConnectionState = .idle

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $selectedSection) { section in
                Label(section.title, systemImage: section.symbol)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .navigationTitle("Settings")
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SettingsSectionHeader(
                        title: selectedSection.title,
                        subtitle: selectedSection.subtitle
                    )

                    detailView
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            .background(Color.panelBase)
        }
        .frame(minWidth: 720, idealWidth: 760, maxWidth: .infinity, minHeight: 520, idealHeight: 560, maxHeight: .infinity)
        .onAppear(perform: loadStoredValues)
        .onChange(of: mediaEnabled) { _, _ in
            appState.normalizeSelectedModule(mediaEnabled: mediaEnabled, aiCodingEnabled: aiCodingEnabled)
        }
        .onChange(of: aiCodingEnabled) { _, _ in
            appState.normalizeSelectedModule(mediaEnabled: mediaEnabled, aiCodingEnabled: aiCodingEnabled)
        }
        .onChange(of: apiKey) { _, newValue in
            persistDevinCredentials(apiKey: newValue, orgID: orgID)
        }
        .onChange(of: orgID) { _, newValue in
            persistDevinCredentials(apiKey: apiKey, orgID: newValue)
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch selectedSection {
        case .general:
            SettingsGeneralSection(
                launchAtLogin: Binding(
                    get: { launchAtLogin },
                    set: { newValue in
                        launchAtLogin = newValue
                        updateLaunchAtLogin(newValue)
                    }
                ),
                mediaEnabled: $mediaEnabled,
                aiCodingEnabled: $aiCodingEnabled
            )
        case .media:
            SettingsMediaSection(
                hoverRevealTransportEnabled: $hoverRevealTransportEnabled,
                visualizerStyle: $visualizerStyle,
                helperInstalled: mediaRemoteHelperInstalled
            )
        case .devin:
            SettingsDevinSection(
                apiKey: $apiKey,
                orgID: $orgID,
                createAsUserID: $createAsUserID,
                orgUsers: orgUsers,
                serviceUserName: serviceUserName,
                connectionState: $connectionState,
                testConnectionAction: testDevinConnection,
                keychainStatusText: connectionKeychainHelpText,
                apiKeyHelpURL: URL(string: "https://app.devin.ai/settings/api-keys")
            )
        case .about:
            SettingsAboutSection()
        }
    }

    private var mediaRemoteHelperInstalled: Bool {
        guard let frameworkURL = Bundle.main.privateFrameworksURL?.appendingPathComponent("MediaRemoteAdapter.framework", isDirectory: true) else {
            return false
        }
        return FileManager.default.fileExists(atPath: frameworkURL.path)
    }

    private var connectionKeychainHelpText: String {
        if apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter a Devin API key before testing the connection."
        }
        if orgID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Org ID is optional — Test connection will discover it from Devin."
        }
        return "This saves your credentials to the macOS Keychain and performs a real API request."
    }

    private func loadStoredValues() {
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
        apiKey = KeychainStore.loadValue(for: KeychainAccount.apiKey)
        orgID = KeychainStore.loadValue(for: KeychainAccount.orgID)
        appState.normalizeSelectedModule(mediaEnabled: mediaEnabled, aiCodingEnabled: aiCodingEnabled)
    }

    private func persistDevinCredentials(apiKey: String, orgID: String) {
        if apiKey.isEmpty {
            KeychainStore.deleteValue(for: KeychainAccount.apiKey)
        } else {
            KeychainStore.saveValue(apiKey, for: KeychainAccount.apiKey)
        }

        if orgID.isEmpty {
            KeychainStore.deleteValue(for: KeychainAccount.orgID)
        } else {
            KeychainStore.saveValue(orgID, for: KeychainAccount.orgID)
        }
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

    private func testDevinConnection() {
        persistDevinCredentials(apiKey: apiKey, orgID: orgID)
        connectionState = .testing

        Task {
            do {
                let resolvedOrgID = try await DevinAPIClient.shared.resolveOrgID()
                await MainActor.run {
                    orgID = resolvedOrgID
                    persistDevinCredentials(apiKey: apiKey, orgID: resolvedOrgID)
                }
                _ = try await DevinAPIClient.shared.listSessions(orgID: resolvedOrgID)
                let selfResponse = try? await DevinAPIClient.shared.fetchSelf()
                let users = (try? await DevinAPIClient.shared.listOrgUsers(orgID: resolvedOrgID)) ?? []
                let resolvedCreateAsUserID = (try? await DevinAPIClient.shared.resolveCreateAsUserID(
                    orgID: resolvedOrgID,
                    users: users
                )) ?? ""
                await MainActor.run {
                    orgUsers = users
                    serviceUserName = selfResponse?.serviceUserName
                    createAsUserID = resolvedCreateAsUserID
                    connectionState = .connected
                }
            } catch let error as DevinAPIClient.APIError {
                await MainActor.run {
                    connectionState = .failed(message: connectionErrorMessage(for: error))
                }
            } catch {
                await MainActor.run {
                    connectionState = .failed(message: "Connection test failed.")
                }
            }
        }
    }

    private func connectionErrorMessage(for error: DevinAPIClient.APIError) -> String {
        switch error {
        case .missingCredentials:
            return "Add your Devin API key first."
        case let .http(statusCode, _):
            if statusCode == 401 || statusCode == 403 {
                return "Key or org ID rejected"
            }
            return "Request failed (\(statusCode))"
        case .invalidResponse:
            return "Invalid response from Devin"
        case .decoding:
            return "Unable to decode Devin response"
        }
    }
}

private enum SettingsSection: String, CaseIterable, Identifiable, Hashable {
    case general
    case media
    case devin
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general:
            return "General"
        case .media:
            return "Media"
        case .devin:
            return "Devin"
        case .about:
            return "About"
        }
    }

    var subtitle: String {
        switch self {
        case .general:
            return "Startup, module visibility, and shell behavior."
        case .media:
            return "Now Playing controls, visualizer, and adapter status."
        case .devin:
            return "API credentials and connection testing."
        case .about:
            return "Version, links, and helper attribution."
        }
    }

    var symbol: String {
        switch self {
        case .general:
            return "gearshape"
        case .media:
            return "music.note"
        case .devin:
            return "sparkles"
        case .about:
            return "info.circle"
        }
    }
}

enum DevinConnectionState: Equatable {
    case idle
    case testing
    case connected
    case failed(message: String)

    var isTesting: Bool {
        if case .testing = self { return true }
        return false
    }
}
