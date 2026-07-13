import SwiftUI

struct SettingsSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Typography.moduleTitle)
                .foregroundStyle(.textPrimary)

            Text(subtitle)
                .font(Typography.snippet)
                .foregroundStyle(.textSecondary)
        }
    }
}

struct SettingsGeneralSection: View {
    @Binding var launchAtLogin: Bool
    @Binding var mediaEnabled: Bool
    @Binding var aiCodingEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Launch at login", isOn: $launchAtLogin)
                    Text("Open UnderHang automatically when you sign in.")
                        .font(Typography.snippet)
                        .foregroundStyle(.textSecondary)
                }
            } label: {
                Text("Startup")
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 14) {
                    SettingsToggleCopy(
                        title: "Media module",
                        subtitle: "Show real Now Playing controls and track information in the notch.",
                        isOn: $mediaEnabled
                    )

                    Divider()
                        .background(Color.hairline)

                    SettingsToggleCopy(
                        title: "AI Coding module",
                        subtitle: "Show Devin sessions, status updates, and approvals in the notch.",
                        isOn: $aiCodingEnabled
                    )
                }
            } label: {
                Text("Modules")
            }
        }
    }
}

struct SettingsMediaSection: View {
    @Binding var hoverRevealTransportEnabled: Bool
    @Binding var visualizerStyle: String
    let helperInstalled: Bool

    private var selectedStyle: VisualizerStyle {
        visualizerStyle == VisualizerStyle.spectrum.rawValue ? .spectrum : .bars
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Hover-reveal transport controls", isOn: $hoverRevealTransportEnabled)
                    Text("When the collapsed strip is hovered, show previous, play/pause, and next controls.")
                        .font(Typography.snippet)
                        .foregroundStyle(.textSecondary)
                }
            } label: {
                Text("Collapsed strip")
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Visualizer style", selection: $visualizerStyle) {
                        Text("Bars").tag(VisualizerStyle.bars.rawValue)
                        Text("Spectrum").tag(VisualizerStyle.spectrum.rawValue)
                    }
                    .pickerStyle(.segmented)

                    MediaVisualizerPreview(style: selectedStyle)

                    Text("Preview animates live so you can compare the two styles without opening the notch.")
                        .font(Typography.snippet)
                        .foregroundStyle(.textSecondary)
                }
            } label: {
                Text("Visualizer")
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    MediaRemoteHelperStatusRow(isInstalled: helperInstalled)
                }
            } label: {
                Text("MediaRemote helper")
            }
        }
    }
}

struct SettingsDevinSection: View {
    @Binding var apiKey: String
    @Binding var orgID: String
    @Binding var createAsUserID: String
    let orgUsers: [DevinOrgUserRecord]
    let serviceUserName: String?
    @Binding var connectionState: DevinConnectionState
    let testConnectionAction: () -> Void
    let keychainStatusText: String
    let apiKeyHelpURL: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    SecureField("API key", text: $apiKey)
                        .textFieldStyle(.roundedBorder)

                    TextField("Org ID (optional)", text: $orgID)
                        .textFieldStyle(.roundedBorder)

                    if let apiKeyHelpURL {
                        Link("Where do I get a key?", destination: apiKeyHelpURL)
                            .font(Typography.snippet)
                    }

                    Text("Leave Org ID blank to discover it automatically from the API key. You can also enter one manually to override discovery.")
                        .font(Typography.snippet)
                        .foregroundStyle(.textSecondary)

                    Text("Keys are stored in the macOS Keychain and never leave your machine except when UnderHang talks to Devin.")
                        .font(Typography.snippet)
                        .foregroundStyle(.textSecondary)
                }
            } label: {
                Text("Credentials")
            }

            if !orgUsers.isEmpty {
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("Create sessions as", selection: $createAsUserID) {
                            Text("No attribution").tag("")
                            ForEach(orgUsers) { user in
                                Text(user.pickerLabel)
                                    .tag(user.userID)
                            }
                        }

                        Text("Sessions you start will appear in this user's Devin dashboard.")
                            .font(Typography.snippet)
                            .foregroundStyle(.textSecondary)
                    }
                } label: {
                    Text("Session attribution")
                }
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Button(action: testConnectionAction) {
                            if connectionState.isTesting {
                                HStack(spacing: 8) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("Testing connection…")
                                }
                            } else {
                                Text("Test connection")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(connectionState.isTesting)

                        ConnectionStatusView(state: connectionState)

                        Spacer(minLength: 0)
                    }

                    Text(keychainStatusText)
                        .font(Typography.snippet)
                        .foregroundStyle(.textSecondary)

                    if let serviceUserName, !serviceUserName.isEmpty {
                        Text("Connected as service user \(serviceUserName).")
                            .font(Typography.snippet)
                            .foregroundStyle(.textSecondary)
                    }
                }
            } label: {
                Text("Connection")
            }
        }
    }
}

struct SettingsAboutSection: View {
    private var versionText: String {
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(shortVersion) (\(build))"
    }

    private var repoURL: URL? {
        URL(string: "https://github.com/Naseem9brev/UnderHang")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    LabeledContent("Version") {
                        Text(versionText)
                    }

                    if let repoURL {
                        Link(destination: repoURL) {
                            Text("GitHub repository")
                        }
                    }

                    Text("MediaRemote adapter helper by ungive/mediaremote-adapter.")
                        .font(Typography.snippet)
                        .foregroundStyle(.textSecondary)
                }
            } label: {
                Text("About UnderHang")
            }
        }
    }
}

private struct SettingsToggleCopy: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(title, isOn: $isOn)
            Text(subtitle)
                .font(Typography.snippet)
                .foregroundStyle(.textSecondary)
        }
    }
}

private struct ConnectionStatusView: View {
    let state: DevinConnectionState

    var body: some View {
        switch state {
        case .idle:
            Label("Ready", systemImage: "circle.dashed")
                .font(Typography.snippet)
                .foregroundStyle(.textSecondary)
        case .testing:
            Label("Testing…", systemImage: "arrow.triangle.2.circlepath")
                .font(Typography.snippet)
                .foregroundStyle(.textSecondary)
        case .connected:
            Label("Connected", systemImage: "checkmark.circle.fill")
                .font(Typography.snippet)
                .foregroundStyle(.statusFinished)
        case let .failed(message):
            Label(message, systemImage: "exclamationmark.octagon.fill")
                .font(Typography.snippet)
                .foregroundStyle(.statusWaitingApproval)
                .lineLimit(2)
        }
    }
}

private struct MediaRemoteHelperStatusRow: View {
    let isInstalled: Bool

    private var statusColor: Color {
        isInstalled ? .statusFinished : .statusWaitingApproval
    }

    private var statusText: String {
        isInstalled ? "Active" : "Not installed"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("MediaRemote helper")
                    .font(Typography.sessionTitle)
                    .foregroundStyle(.textPrimary)

                Text("The helper framework must be built with ./scripts/install-adapter.sh and embedded for macOS 15.4+ playback.")
                    .font(Typography.snippet)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(Typography.status)
                    .foregroundStyle(statusColor)
            }
        }
    }
}

private struct MediaVisualizerPreview: View {
    let style: VisualizerStyle

    var body: some View {
        VisualizerView(style: style, tint: .statusWorking, isPlaying: true)
            .frame(height: 38)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous)
                    .fill(Color.surfaceElevated.opacity(0.45))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous)
                    .strokeBorder(Color.hairline, lineWidth: 1)
            )
    }
}
