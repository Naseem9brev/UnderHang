import Foundation

struct DevinAPIClient {
    enum APIError: LocalizedError, Equatable {
        case missingCredentials
        case invalidResponse
        case http(statusCode: Int, message: String?)
        case decoding

        var errorDescription: String? {
            switch self {
            case .missingCredentials:
                return "Devin credentials are missing."
            case .invalidResponse:
                return "Devin returned an invalid response."
            case let .http(statusCode, message):
                if let message, !message.isEmpty {
                    return "Devin request failed (\(statusCode)): \(message)"
                }
                return "Devin request failed (\(statusCode))."
            case .decoding:
                return "Unable to decode Devin response."
            }
        }
    }

    static let shared = DevinAPIClient()

    private let session: URLSession
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        encoder = JSONEncoder()
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
    }

    func fetchSelf() async throws -> DevinSelfResponse {
        try await request(
            method: "GET",
            path: "/v3/self",
            as: DevinSelfResponse.self
        )
    }

    func resolveOrgID() async throws -> String {
        let storedOrgID = KeychainStore.loadValue(for: KeychainAccount.orgID)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !storedOrgID.isEmpty {
            return storedOrgID
        }

        let discoveredOrgID = (try await fetchSelf()).orgID
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !discoveredOrgID.isEmpty else {
            throw APIError.invalidResponse
        }
        KeychainStore.saveValue(discoveredOrgID, for: KeychainAccount.orgID)
        return discoveredOrgID
    }

    func listOrgUsers(orgID: String) async throws -> [DevinOrgUserRecord] {
        let queryItems = [
            URLQueryItem(name: "first", value: "100")
        ]
        let response: DevinOrgUserListResponse = try await request(
            method: "GET",
            path: "/v3beta1/organizations/\(orgID)/members/users",
            queryItems: queryItems,
            as: DevinOrgUserListResponse.self
        )
        return response.items
    }

    func resolveCreateAsUserID(
        orgID: String,
        users: [DevinOrgUserRecord]? = nil
    ) async throws -> String? {
        let storedUserID = UserDefaults.standard.string(forKey: AppPreferenceKeys.devinCreateAsUserID)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !storedUserID.isEmpty {
            return storedUserID
        }

        let orgUsers: [DevinOrgUserRecord]
        if let users {
            orgUsers = users
        } else {
            orgUsers = try await listOrgUsers(orgID: orgID)
        }

        guard orgUsers.count == 1,
              let userID = orgUsers.first?.userID,
              !userID.isEmpty else {
            return nil
        }
        UserDefaults.standard.set(userID, forKey: AppPreferenceKeys.devinCreateAsUserID)
        return userID
    }

    func createSession(orgID: String, request payload: DevinSessionCreateRequest) async throws -> DevinSessionRecord {
        try await request(
            method: "POST",
            path: "/v3/organizations/\(orgID)/sessions",
            body: payload,
            as: DevinSessionRecord.self
        )
    }

    func listSessions(orgID: String, after: String? = nil, first: Int = 100) async throws -> SessionListResult {
        // QA item: verify v3 qs serialization against a real Devin account; fall back to v1 if needed.
        var collected: [DevinSessionRecord] = []
        var cursor = after
        var hasNextPage = true
        var total: Int?

        while hasNextPage {
            let queryItems: [URLQueryItem] = [
                URLQueryItem(name: "qs[first]", value: String(first)),
                URLQueryItem(name: "qs[is_archived]", value: "false")
            ] + (cursor.map { [URLQueryItem(name: "qs[after]", value: $0)] } ?? [])

            do {
                let page: SessionListResult = try await request(
                    method: "GET",
                    path: "/v3/organizations/\(orgID)/sessions",
                    queryItems: queryItems,
                    as: SessionListResult.self
                )
                collected.append(contentsOf: page.items)
                cursor = page.endCursor
                hasNextPage = page.hasNextPage && cursor != nil
                total = page.total ?? total
                if !hasNextPage {
                    break
                }
            } catch let error as APIError {
                if case let .http(statusCode, _) = error, statusCode == 400 || statusCode == 404 || statusCode == 422 {
                    return try await listLegacySessions()
                }
                throw error
            }
        }

        return SessionListResult(items: collected, endCursor: cursor, hasNextPage: hasNextPage, total: total ?? collected.count)
    }

    func fetchSession(orgID: String, sessionID: String) async throws -> DevinSessionRecord {
        try await request(
            method: "GET",
            path: "/v3/organizations/\(orgID)/sessions/\(sessionID)",
            as: DevinSessionRecord.self
        )
    }

    func sendMessage(orgID: String, sessionID: String, message: String) async throws {
        _ = try await request(
            method: "POST",
            path: "/v3/organizations/\(orgID)/sessions/\(sessionID)/messages",
            body: DevinMessageRequest(message: message),
            as: DevinSessionRecord.self
        )
    }

    func archiveSession(orgID: String, sessionID: String) async throws {
        try await requestWithoutResponse(
            method: "POST",
            path: "/v3/organizations/\(orgID)/sessions/\(sessionID)/archive"
        )
    }

    func listRepositories(orgID: String) async throws -> [DevinRepositoryRecord] {
        let queryItems = [
            URLQueryItem(name: "first", value: "100"),
            URLQueryItem(name: "load_indexing_status", value: "false")
        ]
        let response: RepositoryListResult = try await request(
            method: "GET",
            path: "/v3beta1/organizations/\(orgID)/repositories",
            queryItems: queryItems,
            as: RepositoryListResult.self
        )
        return response.items
    }

    private func listLegacySessions() async throws -> SessionListResult {
        let response: LegacySessionListResponse = try await request(
            method: "GET",
            path: "/v1/sessions",
            as: LegacySessionListResponse.self
        )
        let items = response.sessions.map { $0.asRecord }
        return SessionListResult(items: items, endCursor: nil, hasNextPage: false, total: items.count)
    }

    private func request<Response: Decodable>(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        as _: Response.Type = Response.self
    ) async throws -> Response {
        let apiKey = KeychainStore.loadValue(for: KeychainAccount.apiKey)
        guard !apiKey.isEmpty else {
            throw APIError.missingCredentials
        }

        let url = try makeURL(path: path, queryItems: queryItems)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIError.http(statusCode: httpResponse.statusCode, message: Self.bodyString(from: data))
        }

        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    private func request<Response: Decodable, Body: Encodable>(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        body: Body,
        as _: Response.Type = Response.self
    ) async throws -> Response {
        let apiKey = KeychainStore.loadValue(for: KeychainAccount.apiKey)
        guard !apiKey.isEmpty else {
            throw APIError.missingCredentials
        }

        let url = try makeURL(path: path, queryItems: queryItems)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try encoder.encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIError.http(statusCode: httpResponse.statusCode, message: Self.bodyString(from: data))
        }

        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }

    private func requestWithoutResponse(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = []
    ) async throws {
        let apiKey = KeychainStore.loadValue(for: KeychainAccount.apiKey)
        guard !apiKey.isEmpty else {
            throw APIError.missingCredentials
        }

        let url = try makeURL(path: path, queryItems: queryItems)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIError.http(statusCode: httpResponse.statusCode, message: Self.bodyString(from: data))
        }
    }

    private func makeURL(path: String, queryItems: [URLQueryItem]) throws -> URL {
        guard var components = URLComponents(string: "https://api.devin.ai") else {
            throw APIError.invalidResponse
        }
        components.path = path
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw APIError.invalidResponse
        }
        return url
    }

    private static func bodyString(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct DevinSelfResponse: Decodable {
    let principalType: String?
    let serviceUserID: String?
    let serviceUserName: String?
    let orgID: String

    enum CodingKeys: String, CodingKey {
        case principalType = "principal_type"
        case serviceUserID = "service_user_id"
        case serviceUserName = "service_user_name"
        case orgID = "org_id"
    }
}

struct DevinOrgUserListResponse: Decodable {
    let items: [DevinOrgUserRecord]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        items = Self.decodeArray(container)
    }

    private static func decodeArray(
        _ container: KeyedDecodingContainer<DynamicCodingKey>
    ) -> [DevinOrgUserRecord] {
        for key in ["items", "data", "results", "users"] {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else {
                continue
            }
            if let values = try? container.decode([DevinOrgUserRecord].self, forKey: codingKey) {
                return values
            }
        }
        return []
    }
}

struct DevinOrgUserRecord: Decodable, Hashable, Identifiable {
    let userID: String
    let name: String?
    let email: String?

    var id: String { userID }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        userID = Self.decodeString(container, keys: ["user_id", "userID", "id"]) ?? ""
        name = Self.decodeString(container, keys: ["name", "display_name", "displayName"])
        email = Self.decodeString(container, keys: ["email", "email_address", "emailAddress"])
    }

    var displayName: String {
        if let name, !name.isEmpty {
            return name
        }
        if let email, !email.isEmpty {
            return email
        }
        return userID
    }

    var pickerLabel: String {
        if let email, !email.isEmpty, email != name {
            return "\(displayName) — \(email)"
        }
        return displayName
    }

    private static func decodeString(
        _ container: KeyedDecodingContainer<DynamicCodingKey>,
        keys: [String]
    ) -> String? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else {
                continue
            }
            if let value = try? container.decodeIfPresent(String.self, forKey: codingKey), !value.isEmpty {
                return value
            }
        }
        return nil
    }
}

struct DevinSessionCreateRequest: Encodable {
    let prompt: String
    let title: String?
    let tags: [String]
    let repos: [String]
    let createAsUserID: String?

    enum CodingKeys: String, CodingKey {
        case prompt
        case title
        case tags
        case repos
        case createAsUserID = "create_as_user_id"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(prompt, forKey: .prompt)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encode(tags, forKey: .tags)
        try container.encode(repos, forKey: .repos)
        try container.encodeIfPresent(createAsUserID, forKey: .createAsUserID)
    }
}

struct DevinMessageRequest: Encodable {
    let message: String
}

struct SessionListResult: Decodable {
    let items: [DevinSessionRecord]
    let endCursor: String?
    let hasNextPage: Bool
    let total: Int?

    init(items: [DevinSessionRecord], endCursor: String?, hasNextPage: Bool, total: Int?) {
        self.items = items
        self.endCursor = endCursor
        self.hasNextPage = hasNextPage
        self.total = total
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        items = Self.decodeArray(container, keys: ["items", "data", "results", "sessions"])
        endCursor = Self.decodeString(container, keys: ["end_cursor", "endCursor"])
        hasNextPage = Self.decodeBool(container, keys: ["has_next_page", "hasNextPage"])
        total = Self.decodeInt(container, keys: ["total", "count"])
    }

    private static func decodeArray(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> [DevinSessionRecord] {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let values = try? container.decode([DevinSessionRecord].self, forKey: codingKey) {
                return values
            }
        }
        return []
    }

    private static func decodeString(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> String? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(String.self, forKey: codingKey), !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func decodeBool(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> Bool {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(Bool.self, forKey: codingKey) {
                return value
            }
        }
        return false
    }

    private static func decodeInt(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> Int? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(Int.self, forKey: codingKey) {
                return value
            }
        }
        return nil
    }
}

struct RepositoryListResult: Decodable {
    let items: [DevinRepositoryRecord]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        items = Self.decodeArray(container)
    }

    private static func decodeArray(_ container: KeyedDecodingContainer<DynamicCodingKey>) -> [DevinRepositoryRecord] {
        for key in ["items", "data", "results", "repositories"] {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let values = try? container.decode([DevinRepositoryRecord].self, forKey: codingKey) {
                return values
            }
        }
        return []
    }
}

struct LegacySessionListResponse: Decodable {
    let sessions: [LegacySessionRecord]
}

struct LegacySessionRecord: Decodable {
    let id: String?
    let title: String?
    let statusEnum: String?
    let createdAt: Int?
    let updatedAt: Int?
    let url: String?
    let tags: [String]?
    let repo: String?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case statusEnum = "status_enum"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case url
        case tags
        case repo
    }

    var asRecord: DevinSessionRecord {
        DevinSessionRecord(
            sessionID: id ?? UUID().uuidString,
            status: "running",
            statusDetail: statusEnum,
            title: title,
            tags: tags ?? [],
            url: url,
            createdAt: createdAt,
            updatedAt: updatedAt,
            pullRequests: [],
            acusConsumed: nil,
            orgID: nil,
            repos: repo.map { [$0] } ?? []
        )
    }
}

struct DevinRepositoryRecord: Decodable, Identifiable, Hashable {
    let id: String
    let repositoryPath: String
    let name: String?
    let indexingEnabled: Bool?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        let path = Self.decodeString(container, keys: ["repository_path", "repo_path", "path", "full_name", "name"]) ?? UUID().uuidString
        id = path
        repositoryPath = path
        name = Self.decodeString(container, keys: ["name", "display_name", "repository_name"])
        indexingEnabled = Self.decodeBool(container, keys: ["indexing_enabled"])
    }

    private static func decodeString(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> String? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(String.self, forKey: codingKey), !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func decodeBool(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> Bool? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(Bool.self, forKey: codingKey) {
                return value
            }
        }
        return nil
    }
}

struct DevinSessionPullRequest: Decodable, Hashable {
    let prURL: String?
    let prState: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        prURL = Self.decodeString(container, keys: ["pr_url", "prUrl"])
        prState = Self.decodeString(container, keys: ["pr_state", "prState"])
    }

    private static func decodeString(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> String? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(String.self, forKey: codingKey), !value.isEmpty {
                return value
            }
        }
        return nil
    }
}

struct DevinSessionRecord: Decodable, Identifiable, Hashable {
    let sessionID: String
    let status: String?
    let statusDetail: String?
    let title: String?
    let tags: [String]
    let url: String?
    let createdAt: Int?
    let updatedAt: Int?
    let pullRequests: [DevinSessionPullRequest]
    let acusConsumed: Double?
    let orgID: String?
    let repos: [String]

    var id: String { sessionID }

    var displayStatus: DevinDisplayStatus {
        DevinDisplayStatus(status: status, statusDetail: statusDetail)
    }

    init(
        sessionID: String,
        status: String?,
        statusDetail: String?,
        title: String?,
        tags: [String],
        url: String?,
        createdAt: Int?,
        updatedAt: Int?,
        pullRequests: [DevinSessionPullRequest],
        acusConsumed: Double?,
        orgID: String?,
        repos: [String]
    ) {
        self.sessionID = sessionID
        self.status = status
        self.statusDetail = statusDetail
        self.title = title
        self.tags = tags
        self.url = url
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.pullRequests = pullRequests
        self.acusConsumed = acusConsumed
        self.orgID = orgID
        self.repos = repos
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        sessionID = Self.decodeString(container, keys: ["session_id", "id", "devin_id"]) ?? UUID().uuidString
        status = Self.decodeString(container, keys: ["status", "status_enum"])
        statusDetail = Self.decodeString(container, keys: ["status_detail", "statusDetail"])
        title = Self.decodeString(container, keys: ["title", "prompt"])
        tags = Self.decodeStringArray(container, keys: ["tags"])
        url = Self.decodeString(container, keys: ["url", "web_url", "session_url"])
        createdAt = Self.decodeInt(container, keys: ["created_at", "createdAt"])
        updatedAt = Self.decodeInt(container, keys: ["updated_at", "updatedAt"])
        pullRequests = Self.decodeArray(container, keys: ["pull_requests", "pullRequests"])
        acusConsumed = Self.decodeDouble(container, keys: ["acus_consumed", "acusConsumed"])
        orgID = Self.decodeString(container, keys: ["org_id", "orgID"])
        repos = Self.decodeStringArray(container, keys: ["repos", "repo_names", "repoNames", "repo_paths"])
    }

    private static func decodeString(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> String? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(String.self, forKey: codingKey), !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func decodeInt(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> Int? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(Int.self, forKey: codingKey) {
                return value
            }
            if let value = try? container.decodeIfPresent(Double.self, forKey: codingKey) {
                return Int(value)
            }
        }
        return nil
    }

    private static func decodeDouble(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> Double? {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let value = try? container.decodeIfPresent(Double.self, forKey: codingKey) {
                return value
            }
            if let value = try? container.decodeIfPresent(Int.self, forKey: codingKey) {
                return Double(value)
            }
        }
        return nil
    }

    private static func decodeStringArray(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> [String] {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let values = try? container.decode([String].self, forKey: codingKey) {
                return values
            }
            if let values = try? container.decode([DevinNamedValue].self, forKey: codingKey) {
                return values.compactMap { $0.name }
            }
        }
        return []
    }

    private static func decodeArray(_ container: KeyedDecodingContainer<DynamicCodingKey>, keys: [String]) -> [DevinSessionPullRequest] {
        for key in keys {
            guard let codingKey = DynamicCodingKey(stringValue: key), container.contains(codingKey) else { continue }
            if let values = try? container.decode([DevinSessionPullRequest].self, forKey: codingKey) {
                return values
            }
        }
        return []
    }
}

struct DevinNamedValue: Decodable {
    let name: String?
}

struct DevinMessageResponseBody: Decodable {
    let message: String?
}

struct DynamicCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        self.stringValue = String(intValue)
        self.intValue = intValue
    }
}
