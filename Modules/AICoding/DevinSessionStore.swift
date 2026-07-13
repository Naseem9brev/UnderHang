import Combine
import Foundation
import SwiftUI

@MainActor
final class DevinSessionStore: ObservableObject {
    static let shared = DevinSessionStore()

    @Published private(set) var sessions: [DevinSessionRecord] = []
    @Published private(set) var repositories: [DevinRepositoryRecord] = []
    @Published private(set) var loadState: LoadState = .idle
    @Published var selectedFilter: SessionFilter = .all
    @Published var composer = ComposerDraft()
    @Published private(set) var isCreating = false
    @Published private(set) var statusMessage: String?

    private let client: DevinAPIClient
    private var appStateCancellables = Set<AnyCancellable>()
    private var pollingTask: Task<Void, Never>?
    private var pollDelay: TimeInterval = 5
    private var didLoadRepositories = false
    private var isRefreshing = false
    private var approvalOverrides: [String: DevinDisplayStatus] = [:]

    init(client: DevinAPIClient = .shared) {
        self.client = client
        // Defer AppState observation: this store is constructed while
        // AppState.shared is still initializing, so touching AppState.shared
        // synchronously here would re-enter its initializer and trap.
        DispatchQueue.main.async { [weak self] in
            self?.observeAppState()
            self?.updateActivity()
        }
    }

    var canCompose: Bool {
        KeychainStore.hasDevinAPIKey && loadState != .credentialsRejected
    }

    var filteredSessions: [DevinSessionRecord] {
        let base = sessions.sorted { lhs, rhs in
            let lhsDate = lhs.updatedAt ?? lhs.createdAt ?? 0
            let rhsDate = rhs.updatedAt ?? rhs.createdAt ?? 0
            return lhsDate > rhsDate
        }
        return base.filter(matchesActiveFilter)
    }

    var totalSessionCount: Int {
        sessions.count
    }

    var statusCounts: [DevinDisplayStatusBucket: Int] {
        Dictionary(grouping: sessions, by: { $0.displayStatus.bucket }).mapValues(\.count)
    }

    var repositoryCounts: [String: Int] {
        Dictionary(grouping: sessions, by: { $0.repos.first ?? "Unspecified" }).mapValues(\.count)
    }

    func displayStatus(for session: DevinSessionRecord) -> DevinDisplayStatus {
        approvalOverrides[session.sessionID] ?? session.displayStatus
    }

    func startPollingIfNeeded() {
        guard shouldPoll else {
            stopPolling()
            return
        }
        guard pollingTask == nil else { return }
        pollingTask = Task { [weak self] in
            guard let self else { return }
            await self.pollLoop()
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func refreshIfNeeded() async {
        guard shouldPoll else {
            if !KeychainStore.hasDevinAPIKey {
                sessions = []
                repositories = []
                loadState = .credentialsMissing
                statusMessage = "Add your Devin API key in Settings."
            }
            return
        }
        await refresh()
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        guard KeychainStore.hasDevinAPIKey else {
            sessions = []
            repositories = []
            loadState = .credentialsMissing
            statusMessage = "Add your Devin API key in Settings."
            return
        }

        do {
            let resolvedOrgID = try await client.resolveOrgID()
            if !didLoadRepositories {
                do {
                    repositories = try await client.listRepositories(orgID: resolvedOrgID)
                    didLoadRepositories = true
                } catch {
                    repositories = []
                }
            }

            let response = try await client.listSessions(orgID: resolvedOrgID, after: nil)
            sessions = response.items
            if sessions.isEmpty {
                loadState = .empty
                statusMessage = "No sessions yet. Create one above."
            } else {
                loadState = .ready
                statusMessage = nil
            }
            pollDelay = 5
            approvalOverrides = approvalOverrides.filter { entry in
                sessions.contains(where: { $0.sessionID == entry.key })
            }
        } catch let error as DevinAPIClient.APIError {
            handle(error)
        } catch {
            loadState = .failed(error.localizedDescription)
            statusMessage = error.localizedDescription
        }
    }

    func create() async {
        guard canCompose, !isCreating else { return }
        let prompt = composer.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }

        isCreating = true
        defer { isCreating = false }

        do {
            let resolvedOrgID = try await client.resolveOrgID()
            let createAsUserID: String?
            do {
                createAsUserID = try await client.resolveCreateAsUserID(orgID: resolvedOrgID)
            } catch {
                createAsUserID = nil
            }
            let request = DevinSessionCreateRequest(
                prompt: prompt,
                title: composer.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : composer.title.trimmingCharacters(in: .whitespacesAndNewlines),
                tags: composer.tags,
                repos: composer.repos,
                createAsUserID: createAsUserID
            )
            do {
                _ = try await client.createSession(orgID: resolvedOrgID, request: request)
            } catch let error as DevinAPIClient.APIError where isCreateAsPermissionError(error) {
                let message = "This Devin API key cannot create sessions on your behalf. Grant impersonation permission or choose a key with that access."
                loadState = .failed(message)
                statusMessage = message
                return
            }
            composer.prompt = ""
            composer.title = ""
            composer.tagsText = ""
            if composer.repoInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let firstRepo = repositories.first?.repositoryPath {
                composer.repoInput = firstRepo
            }
            await refresh()
        } catch let error as DevinAPIClient.APIError {
            handle(error)
        } catch {
            loadState = .failed(error.localizedDescription)
            statusMessage = error.localizedDescription
        }
    }

    func allow(session: DevinSessionRecord) async {
        await sendApproval(session: session, message: "Allow", optimisticStatus: .working)
    }

    func deny(session: DevinSessionRecord) async {
        await sendApproval(session: session, message: "Deny", optimisticStatus: .suspended(reason: nil))
    }

    func archive(session: DevinSessionRecord) async {
        let originalSessions = sessions
        sessions.removeAll { $0.sessionID == session.sessionID }

        do {
            let resolvedOrgID = try await client.resolveOrgID()
            try await client.archiveSession(orgID: resolvedOrgID, sessionID: session.sessionID)
            await refresh()
        } catch {
            sessions = originalSessions
            statusMessage = error.localizedDescription
        }
    }

    func filterButtonTitle() -> String {
        "Filter by status/repo ▾"
    }

    func sessionCount(for status: DevinDisplayStatusBucket) -> Int {
        statusCounts[status] ?? 0
    }

    func sessionCount(for repo: String) -> Int {
        repositoryCounts[repo] ?? 0
    }

    private var shouldPoll: Bool {
        AppState.shared.selectedModule == .aiCoding && AppState.shared.panelMode == .expanded
    }

    private func observeAppState() {
        AppState.shared.$selectedModule
            .combineLatest(AppState.shared.$panelMode)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _ in
                self?.updateActivity()
            }
            .store(in: &appStateCancellables)
    }

    private func pollLoop() async {
        while !Task.isCancelled {
            await refreshIfNeeded()
            let delay = max(pollDelay, 1)
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
    }

    private func updateActivity() {
        if shouldPoll {
            startPollingIfNeeded()
            Task { await refreshIfNeeded() }
        } else {
            stopPolling()
        }
    }

    private func handle(_ error: DevinAPIClient.APIError) {
        switch error {
        case .missingCredentials:
            sessions = []
            repositories = []
            didLoadRepositories = false
            loadState = .credentialsMissing
            statusMessage = "Add your Devin API key in Settings."
        case let .http(statusCode, _):
            switch statusCode {
            case 401, 403:
                sessions = []
                repositories = []
                didLoadRepositories = false
                loadState = .credentialsRejected
                statusMessage = "Devin credentials rejected — check your key & org ID."
                pollDelay = 30
            case 429:
                loadState = .rateLimited
                statusMessage = "Rate limited by Devin — retrying…"
                pollDelay = min(max(pollDelay * 2, 5), 60)
            default:
                loadState = .failed("Devin request failed (\(statusCode)).")
                statusMessage = "Devin request failed (\(statusCode))."
            }
        case .invalidResponse, .decoding:
            loadState = .failed(error.errorDescription ?? "Devin request failed.")
            statusMessage = error.errorDescription
        }
    }

    private func sendApproval(session: DevinSessionRecord, message: String, optimisticStatus: DevinDisplayStatus) async {
        // QA item: verify Allow/Deny message semantics against a real Devin account.
        let original = approvalOverrides[session.sessionID]
        approvalOverrides[session.sessionID] = optimisticStatus

        do {
            let resolvedOrgID = try await client.resolveOrgID()
            try await client.sendMessage(orgID: resolvedOrgID, sessionID: session.sessionID, message: message)
            await refresh()
        } catch {
            if let original {
                approvalOverrides[session.sessionID] = original
            } else {
                approvalOverrides.removeValue(forKey: session.sessionID)
            }
            statusMessage = error.localizedDescription
        }
    }

    private func isCreateAsPermissionError(_ error: DevinAPIClient.APIError) -> Bool {
        guard case let .http(statusCode, message) = error, statusCode == 403,
              let message else {
            return false
        }
        let normalizedMessage = message.lowercased()
        return normalizedMessage.contains("permission") || normalizedMessage.contains("impersonat")
    }

    private func matchesActiveFilter(_ session: DevinSessionRecord) -> Bool {
        switch selectedFilter {
        case .all:
            return true
        case let .status(status):
            return session.displayStatus.bucket == status
        case let .repo(repo):
            return session.repos.contains(repo)
        }
    }
}

extension DevinSessionStore {
    enum LoadState: Equatable {
        case idle
        case credentialsMissing
        case credentialsRejected
        case rateLimited
        case empty
        case ready
        case failed(String)
    }

    enum SessionFilter: Hashable {
        case all
        case status(DevinDisplayStatusBucket)
        case repo(String)
    }

    struct ComposerDraft {
        var repoInput: String = ""
        var title: String = ""
        var prompt: String = ""
        var tagsText: String = ""

        var tags: [String] {
            tagsText
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }

        var repos: [String] {
            let trimmed = repoInput.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? [] : [trimmed]
        }
    }
}

enum DevinDisplayStatusBucket: String, CaseIterable, Identifiable {
    case all
    case starting
    case working
    case waitingForUser
    case waitingForApproval
    case finished
    case suspended
    case error

    var id: String { rawValue }
}

struct DevinDisplayStatus: Equatable {
    let bucket: DevinDisplayStatusBucket
    let title: String
    let color: Color
    let symbol: String
    let reason: String?

    init(status: String?, statusDetail: String?) {
        let normalizedStatus = status?.lowercased()
        let normalizedDetail = statusDetail?.lowercased()

        switch (normalizedStatus, normalizedDetail) {
        case ("running", "working"):
            bucket = .working
            title = "Working"
            color = .statusWorking
            symbol = "sparkles"
            reason = nil
        case ("running", "waiting_for_user"), ("claimed", "waiting_for_user"), ("resuming", "waiting_for_user"), ("running", "blocked"), ("blocked", _):
            bucket = .waitingForUser
            title = "Waiting for you"
            color = .statusWaitingUser
            symbol = "person.crop.circle.badge.questionmark"
            reason = nil
        case ("running", "waiting_for_approval"):
            bucket = .waitingForApproval
            title = "Waiting for approval"
            color = .statusWaitingApproval
            symbol = "exclamationmark.shield.fill"
            reason = nil
        case (_, let detail?) where detail == "finished":
            bucket = .finished
            title = "Finished"
            color = .statusFinished
            symbol = "checkmark.circle.fill"
            reason = nil
        case ("exit", _):
            bucket = .finished
            title = "Finished"
            color = .statusFinished
            symbol = "checkmark.circle.fill"
            reason = nil
        case (_, "expired"):
            bucket = .suspended
            title = "Expired"
            color = .statusExpired
            symbol = "clock.badge.exclamationmark"
            reason = nil
        case ("suspended", let detail):
            bucket = .suspended
            title = "Suspended"
            color = .statusExpired
            symbol = "pause.circle.fill"
            reason = detail
        case ("error", let detail):
            bucket = .error
            title = "Error"
            color = .statusWaitingApproval
            symbol = "exclamationmark.triangle.fill"
            reason = detail
        case ("new", _), ("claimed", _), ("resuming", _):
            bucket = .starting
            title = "Starting"
            color = .statusWorking
            symbol = "arrow.triangle.2.circlepath"
            reason = nil
        case ("running", _):
            bucket = .working
            title = "Working"
            color = .statusWorking
            symbol = "sparkles"
            reason = nil
        default:
            bucket = .starting
            title = normalizedStatus?.capitalized ?? "Starting"
            color = .statusExpired
            symbol = "circle.dotted"
            reason = statusDetail
        }
    }

    static var working: DevinDisplayStatus {
        DevinDisplayStatus(bucket: .working, title: "Working", color: .statusWorking, symbol: "sparkles", reason: nil)
    }

    static var waitingForUser: DevinDisplayStatus {
        DevinDisplayStatus(bucket: .waitingForUser, title: "Waiting for you", color: .statusWaitingUser, symbol: "person.crop.circle.badge.questionmark", reason: nil)
    }

    static var waitingForApproval: DevinDisplayStatus {
        DevinDisplayStatus(bucket: .waitingForApproval, title: "Waiting for approval", color: .statusWaitingApproval, symbol: "exclamationmark.shield.fill", reason: nil)
    }

    static var finished: DevinDisplayStatus {
        DevinDisplayStatus(bucket: .finished, title: "Finished", color: .statusFinished, symbol: "checkmark.circle.fill", reason: nil)
    }

    static var starting: DevinDisplayStatus {
        DevinDisplayStatus(bucket: .starting, title: "Starting", color: .statusWorking, symbol: "arrow.triangle.2.circlepath", reason: nil)
    }

    static func suspended(reason: String?) -> DevinDisplayStatus {
        DevinDisplayStatus(bucket: .suspended, title: "Suspended", color: .statusExpired, symbol: "pause.circle.fill", reason: reason)
    }

    static func error(reason: String?) -> DevinDisplayStatus {
        DevinDisplayStatus(bucket: .error, title: "Error", color: .statusWaitingApproval, symbol: "exclamationmark.triangle.fill", reason: reason)
    }

    private init(bucket: DevinDisplayStatusBucket, title: String, color: Color, symbol: String, reason: String?) {
        self.bucket = bucket
        self.title = title
        self.color = color
        self.symbol = symbol
        self.reason = reason
    }
}
