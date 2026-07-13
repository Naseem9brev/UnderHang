import AppKit
import Foundation
import SwiftUI

struct AICodingView: View {
    @ObservedObject var store: DevinSessionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if store.canCompose {
                if shouldShowBanner {
                    bannerCard
                }
                ComposerView(store: store)
            } else {
                statusCard
            }

            if store.canCompose {
                sessionsContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var shouldShowBanner: Bool {
        switch store.loadState {
        case .rateLimited, .failed(_):
            return store.statusMessage != nil
        default:
            return false
        }
    }

    private var bannerCard: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName(for: store.loadState))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color(for: store.loadState))
            Text(store.statusMessage ?? "")
                .font(Typography.snippet)
                .foregroundStyle(.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.surfaceElevated.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous))
    }

    private var header: some View {
        HStack {
            Text("AI Coding")
                .font(Typography.moduleTitle)
                .foregroundStyle(.textPrimary)
            Spacer(minLength: 0)
            Menu {
                filterMenuItems
            } label: {
                Text(store.filterButtonTitle())
                    .font(Typography.snippet)
                    .foregroundStyle(.textSecondary)
            }
            .menuStyle(.borderlessButton)
        }
    }

    @ViewBuilder
    private var statusCard: some View {
        let message = store.statusMessage ?? "Add your Devin API key in Settings."
        VStack(spacing: 8) {
            Image(systemName: iconName(for: store.loadState))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(color(for: store.loadState))
            Text(message)
                .font(Typography.sessionTitle)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 120)
        .padding(.vertical, 16)
        .background(Color.surfaceElevated.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.panelCornerRadius, style: .continuous))
    }

    private var sessionsContent: some View {
        Group {
            if store.filteredSessions.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(store.filteredSessions) { session in
                            SessionRowView(store: store, session: session)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.textTertiary)
            Text(store.statusMessage ?? "No sessions yet. Create one above.")
                .font(Typography.sessionTitle)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 160)
    }

    @ViewBuilder
    private var filterMenuItems: some View {
        Button {
            store.selectedFilter = .all
        } label: {
            HStack {
                Text("All · \(store.totalSessionCount)")
                Spacer()
                if case .all = store.selectedFilter {
                    Image(systemName: "checkmark")
                }
            }
        }

        Divider()

        ForEach(DevinDisplayStatusBucket.allCases.filter { $0 != .all }, id: \.self) { bucket in
            Button {
                store.selectedFilter = .status(bucket)
            } label: {
                HStack {
                    Text(bucketTitle(bucket))
                    Spacer()
                    Text("\(store.sessionCount(for: bucket))")
                    if case let .status(active) = store.selectedFilter, active == bucket {
                        Image(systemName: "checkmark")
                    }
                }
            }
        }

        if !store.repositoryCounts.isEmpty {
            Divider()
            ForEach(store.repositoryCounts.keys.sorted(), id: \.self) { repo in
                Button {
                    store.selectedFilter = .repo(repo)
                } label: {
                    HStack {
                        Text(repo)
                        Spacer()
                        Text("\(store.sessionCount(for: repo))")
                        if case let .repo(activeRepo) = store.selectedFilter, activeRepo == repo {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        }
    }

    private func bucketTitle(_ bucket: DevinDisplayStatusBucket) -> String {
        switch bucket {
        case .all:
            return "All"
        case .starting:
            return "Starting"
        case .working:
            return "Working"
        case .waitingForUser:
            return "Waiting for you"
        case .waitingForApproval:
            return "Waiting for approval"
        case .finished:
            return "Finished"
        case .suspended:
            return "Suspended"
        case .error:
            return "Error"
        }
    }

    private func iconName(for state: DevinSessionStore.LoadState) -> String {
        switch state {
        case .credentialsMissing:
            return "key"
        case .credentialsRejected:
            return "exclamationmark.shield.fill"
        case .rateLimited:
            return "clock.badge.exclamationmark"
        case .empty:
            return "tray"
        case .failed(_):
            return "xmark.octagon.fill"
        case .idle, .ready:
            return "person.2"
        }
    }

    private func color(for state: DevinSessionStore.LoadState) -> Color {
        switch state {
        case .credentialsMissing:
            return .statusWaitingUser
        case .credentialsRejected:
            return .statusWaitingApproval
        case .rateLimited:
            return .statusWaitingUser
        case .empty:
            return .statusExpired
        case .failed(_):
            return .statusWaitingApproval
        case .idle, .ready:
            return .statusWorking
        }
    }
}

private struct ComposerView: View {
    @ObservedObject var store: DevinSessionStore
    @EnvironmentObject private var appState: AppState
    @FocusState private var focusedField: ComposerField?
    @State private var isRepoDropdownOpen = false
    @State private var interactionHoldActive = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                repoField
                titleField
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $store.composer.prompt)
                    .font(Typography.settingsBody)
                    .padding(8)
                    .focused($focusedField, equals: .prompt)

                if store.composer.prompt.isEmpty {
                    Text("Describe a task for Devin…")
                        .font(Typography.settingsBody)
                        .foregroundStyle(.textTertiary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 14)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 72)
            .background(Color.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous))

            HStack(spacing: 8) {
                TextField("Tags (comma-separated)", text: $store.composer.tagsText)
                    .textFieldStyle(.roundedBorder)
                    .focused($focusedField, equals: .tags)
                Spacer(minLength: 0)
                Button {
                    Task { await store.create() }
                } label: {
                    if store.isCreating {
                        ProgressView()
                            .controlSize(.small)
                            .frame(width: 56, height: 28)
                    } else {
                        Text("Send")
                            .frame(width: 56, height: 28)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.isCreating || store.composer.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(12)
        .background(Color.surfaceElevated.opacity(0.84))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.panelCornerRadius, style: .continuous))
        .onChange(of: focusedField) { _, newField in
            if newField != .repo {
                isRepoDropdownOpen = false
            } else if !store.repositories.isEmpty {
                isRepoDropdownOpen = true
            }
            updateInteractionHold()
        }
        .onChange(of: isRepoDropdownOpen) { _, _ in
            updateInteractionHold()
        }
        .onDisappear {
            if interactionHoldActive {
                appState.endInteractionHold()
                interactionHoldActive = false
            }
        }
    }

    @ViewBuilder
    private var repoField: some View {
        if store.repositories.isEmpty {
            TextField("Repo path", text: $store.composer.repoInput)
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .repo)
        } else {
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .trailing) {
                    TextField("Repo path", text: $store.composer.repoInput)
                        .textFieldStyle(.roundedBorder)
                        .focused($focusedField, equals: .repo)
                        .onTapGesture {
                            isRepoDropdownOpen = true
                        }
                        .overlay(alignment: .trailing) {
                            if !store.composer.repoInput.isEmpty {
                                Button {
                                    store.composer.repoInput = ""
                                    focusedField = .repo
                                    isRepoDropdownOpen = true
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.textTertiary)
                                }
                                .buttonStyle(.plain)
                                .padding(.trailing, 7)
                                .help("Clear repository")
                            }
                        }
                }

                if isRepoDropdownOpen {
                    repoDropdown
                        .offset(y: 34)
                        .zIndex(2)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var repoDropdown: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Repositories")
                    .font(Typography.status)
                    .foregroundStyle(.textSecondary)
                Spacer(minLength: 0)
                if !store.composer.repoInput.isEmpty {
                    Button("Clear") {
                        store.composer.repoInput = ""
                        focusedField = .repo
                    }
                    .font(Typography.snippet)
                    .buttonStyle(.plain)
                    .foregroundStyle(.textSecondary)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)

            Divider()

            if filteredRepositories.isEmpty {
                Text("No matching repositories")
                    .font(Typography.snippet)
                    .foregroundStyle(.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(filteredRepositories) { repo in
                            Button {
                                store.composer.repoInput = repo.repositoryPath
                                isRepoDropdownOpen = false
                                focusedField = nil
                            } label: {
                                Text(repo.repositoryPath)
                                    .font(Typography.snippet)
                                    .foregroundStyle(.textPrimary)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 5)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 108)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous)
                .stroke(Color.hairline.opacity(0.7), lineWidth: 1)
        )
    }

    private var filteredRepositories: [DevinRepositoryRecord] {
        let query = store.composer.repoInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return store.repositories
        }
        return store.repositories.filter {
            $0.repositoryPath.localizedCaseInsensitiveContains(query)
        }
    }

    private func updateInteractionHold() {
        let shouldHold = focusedField != nil || isRepoDropdownOpen
        guard shouldHold != interactionHoldActive else { return }

        interactionHoldActive = shouldHold
        if shouldHold {
            appState.beginInteractionHold()
        } else {
            appState.endInteractionHold()
        }
    }

    private var titleField: some View {
        TextField("Title", text: $store.composer.title)
            .textFieldStyle(.roundedBorder)
            .focused($focusedField, equals: .title)
    }
}

private enum ComposerField: Hashable {
    case repo
    case title
    case prompt
    case tags
}

private struct SessionRowView: View {
    @ObservedObject var store: DevinSessionStore
    let session: DevinSessionRecord

    var body: some View {
        let displayStatus = store.displayStatus(for: session)
        HStack(alignment: .top, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                avatar(for: displayStatus)

                VStack(alignment: .leading, spacing: 4) {
                    Text(session.title ?? "Untitled session")
                        .font(Typography.sessionTitle)
                        .foregroundStyle(.textPrimary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        statusBadge(displayStatus)
                        if let repo = session.repos.first {
                            repoChip(repo)
                        }
                        if !session.tags.isEmpty {
                            Text(session.tags.prefix(3).joined(separator: " · "))
                                .font(Typography.snippet)
                                .foregroundStyle(.textTertiary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: openSession)
            .onHover { isHovering in
                guard sessionURL != nil else { return }
                if isHovering {
                    NSCursor.pointingHand.set()
                } else {
                    NSCursor.arrow.set()
                }
            }

            trailingActions(displayStatus: displayStatus)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(Color.surfaceElevated.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: Metrics.rowCornerRadius, style: .continuous))
    }

    private func avatar(for status: DevinDisplayStatus) -> some View {
        ZStack {
            Circle()
                .fill(status.color.opacity(0.18))
            Image(systemName: "cpu")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(status.color)
        }
        .frame(width: 28, height: 28)
    }

    private func statusBadge(_ status: DevinDisplayStatus) -> some View {
        HStack(spacing: 4) {
            Image(systemName: status.symbol)
            Text(status.title)
        }
        .font(Typography.status)
        .foregroundStyle(status.color)
    }

    private func repoChip(_ repo: String) -> some View {
        Text(repo)
            .font(Typography.snippet)
            .foregroundStyle(.textTertiary)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.notchBlack.opacity(0.35))
            .clipShape(Capsule(style: .continuous))
    }

    private var approvalButtons: some View {
        HStack(spacing: 6) {
            Button("Deny") {
                Task { await store.deny(session: session) }
            }
            .buttonStyle(.bordered)

            Button("Allow") {
                Task { await store.allow(session: session) }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private func trailingActions(displayStatus: DevinDisplayStatus) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 8) {
                if let updatedText {
                    Text(updatedText)
                        .font(Typography.snippet)
                        .foregroundStyle(.textTertiary)
                }
                pullRequestBadge
                optionsMenu
            }

            if displayStatus.bucket == .waitingForApproval {
                approvalButtons
            }
        }
    }

    private var optionsMenu: some View {
        Menu {
            if sessionURL != nil {
                Button("Open in Devin", action: openSession)
                Button("Copy link", action: copySessionLink)
                Divider()
            }

            Button("Archive", role: .destructive) {
                Task { await store.archive(session: session) }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 22, height: 22)
        }
        .menuStyle(.borderlessButton)
        .foregroundStyle(.textSecondary)
        .help("Session actions")
    }

    private func openSession() {
        guard let sessionURL else { return }
        NSWorkspace.shared.open(sessionURL)
    }

    private func copySessionLink() {
        guard let sessionURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(sessionURL.absoluteString, forType: .string)
    }

    private var sessionURL: URL? {
        guard let urlString = session.url else { return nil }
        return URL(string: urlString)
    }

    private var pullRequestBadge: some View {
        Group {
            if !session.pullRequests.isEmpty {
                Label("\(session.pullRequests.count)", systemImage: "arrow.triangle.pull")
                    .font(Typography.status)
                    .foregroundStyle(.textSecondary)
            }
        }
    }

    private var updatedText: String? {
        guard let updatedAt = session.updatedAt else { return nil }
        let date = Date(timeIntervalSince1970: TimeInterval(updatedAt))
        return Self.relativeDateFormatter.localizedString(for: date, relativeTo: Date())
    }

    private static let relativeDateFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .abbreviated
        return formatter
    }()
}

struct AICodingCollapsedView: View {
    @ObservedObject var store: DevinSessionStore

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color.surfaceElevated)
                .frame(width: 20, height: 20)
                .overlay(
                    Image(systemName: "cpu")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.textPrimary)
                )

            VStack(alignment: .leading, spacing: 1) {
                Text("Devin")
                    .font(Typography.sessionTitle)
                    .foregroundStyle(.textPrimary)
                    .lineLimit(1)
                Text(store.totalSessionCount == 0 ? "No sessions" : "\(store.totalSessionCount) sessions")
                    .font(Typography.snippet)
                    .foregroundStyle(.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
