import AuthenticationServices
import Foundation

@MainActor
final class GoogleDriveService: NSObject, ObservableObject {
    @Published var isAuthenticated = false
    @Published var userEmail: String?

    private let clientId: String
    private let redirectScheme = "com.wisperultra"
    private var accessToken: String?
    private var refreshToken: String?
    private var tokenExpiry: Date?

    private let rootFolderName = "WisperUltra"
    private var rootFolderId: String?

    init(clientId: String) {
        self.clientId = clientId
        super.init()
        loadStoredTokens()
    }

    // MARK: - OAuth

    func authenticate(presentingAnchor: ASPresentationAnchor) async throws {
        let authURL = buildAuthURL()
        let callbackScheme = redirectScheme

        return try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: authURL, callbackURLScheme: callbackScheme) { [weak self] callbackURL, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                guard let callbackURL,
                      let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
                          .queryItems?.first(where: { $0.name == "code" })?.value else {
                    continuation.resume(throwing: DriveError.authFailed)
                    return
                }
                Task { [weak self] in
                    do {
                        try await self?.exchangeCode(code)
                        continuation.resume()
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }
    }

    func signOut() {
        accessToken = nil
        refreshToken = nil
        tokenExpiry = nil
        userEmail = nil
        rootFolderId = nil
        isAuthenticated = false
        KeychainHelper.delete(key: "drive_access_token")
        KeychainHelper.delete(key: "drive_refresh_token")
        KeychainHelper.delete(key: "drive_token_expiry")
    }

    // MARK: - Note Upload

    func saveNote(_ note: Note) async throws -> String {
        try await ensureValidToken()
        let root = try await getOrCreateRootFolder()
        let categoryFolder = try await getOrCreateFolder(named: note.category.rawValue, parent: root)
        let projectFolder = try await getOrCreateFolder(named: note.project, parent: categoryFolder)
        let noteFolder = try await getOrCreateFolder(named: note.folderName, parent: projectFolder)

        async let _ = uploadText(note.original, named: "original.md", parent: noteFolder)
        async let _ = uploadText(note.enhanced, named: "enhanced.md", parent: noteFolder)
        async let _ = uploadText(note.claudePrompt, named: "claude_prompt.md", parent: noteFolder)
        async let _ = uploadText(buildMetadata(note), named: "metadata.json", parent: noteFolder)

        let (_, _, _, _) = try await (
            uploadText(note.original, named: "original.md", parent: noteFolder),
            uploadText(note.enhanced, named: "enhanced.md", parent: noteFolder),
            uploadText(note.claudePrompt, named: "claude_prompt.md", parent: noteFolder),
            uploadText(buildMetadata(note), named: "metadata.json", parent: noteFolder)
        )

        return noteFolder
    }

    // MARK: - Folder Operations

    func getOrCreateFolder(named name: String, parent: String) async throws -> String {
        if let existing = try await findFolder(named: name, parent: parent) {
            return existing
        }
        return try await createFolder(named: name, parent: parent)
    }

    private func getOrCreateRootFolder() async throws -> String {
        if let cached = rootFolderId { return cached }
        let id = try await getOrCreateFolder(named: rootFolderName, parent: "root")
        rootFolderId = id
        return id
    }

    private func findFolder(named name: String, parent: String) async throws -> String? {
        let escapedName = name.replacingOccurrences(of: "'", with: "\\'")
        let query = "mimeType='application/vnd.google-apps.folder' and name='\(escapedName)' and '\(parent)' in parents and trashed=false"
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query

        let url = URL(string: "https://www.googleapis.com/drive/v3/files?q=\(encoded)&fields=files(id,name)")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken!)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(DriveFileList.self, from: data)
        return response.files.first?.id
    }

    private func createFolder(named name: String, parent: String) async throws -> String {
        let url = URL(string: "https://www.googleapis.com/drive/v3/files")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken!)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "name": name,
            "mimeType": "application/vnd.google-apps.folder",
            "parents": [parent]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        let file = try JSONDecoder().decode(DriveFile.self, from: data)
        return file.id
    }

    @discardableResult
    private func uploadText(_ text: String, named name: String, parent: String) async throws -> String {
        let boundary = "WisperBoundary-\(UUID().uuidString)"
        let url = URL(string: "https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken!)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/related; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let metadata: [String: Any] = ["name": name, "parents": [parent]]
        let metadataData = try JSONSerialization.data(withJSONObject: metadata)
        let fileData = Data(text.utf8)

        var body = Data()
        let crlf = "\r\n"
        func append(_ s: String) { body.append(Data(s.utf8)) }

        append("--\(boundary)\(crlf)")
        append("Content-Type: application/json\(crlf)\(crlf)")
        body.append(metadataData)
        append("\(crlf)--\(boundary)\(crlf)")
        append("Content-Type: text/plain; charset=utf-8\(crlf)\(crlf)")
        body.append(fileData)
        append("\(crlf)--\(boundary)--\(crlf)")

        request.httpBody = body
        let (data, _) = try await URLSession.shared.data(for: request)
        let file = try JSONDecoder().decode(DriveFile.self, from: data)
        return file.id
    }

    // MARK: - Token Management

    private func exchangeCode(_ code: String) async throws {
        let url = URL(string: "https://oauth2.googleapis.com/token")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let params = [
            "code": code,
            "client_id": clientId,
            "redirect_uri": "\(redirectScheme):/oauth2redirect",
            "grant_type": "authorization_code"
        ]
        request.httpBody = params.map { "\($0.key)=\($0.value)" }.joined(separator: "&").data(using: .utf8)

        try await processTokenResponse(request)
    }

    private func refreshAccessToken() async throws {
        guard let refresh = refreshToken else { throw DriveError.notAuthenticated }
        let url = URL(string: "https://oauth2.googleapis.com/token")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let params = [
            "refresh_token": refresh,
            "client_id": clientId,
            "grant_type": "refresh_token"
        ]
        request.httpBody = params.map { "\($0.key)=\($0.value)" }.joined(separator: "&").data(using: .utf8)

        try await processTokenResponse(request)
    }

    private func processTokenResponse(_ request: URLRequest) async throws {
        let (data, _) = try await URLSession.shared.data(for: request)
        let token = try JSONDecoder().decode(TokenResponse.self, from: data)

        accessToken = token.access_token
        tokenExpiry = Date().addingTimeInterval(TimeInterval(token.expires_in - 60))
        if let refresh = token.refresh_token {
            refreshToken = refresh
        }

        KeychainHelper.save(key: "drive_access_token", value: token.access_token)
        if let refresh = token.refresh_token {
            KeychainHelper.save(key: "drive_refresh_token", value: refresh)
        }
        KeychainHelper.save(key: "drive_token_expiry", value: String(tokenExpiry!.timeIntervalSince1970))

        isAuthenticated = true
        await fetchUserEmail()
    }

    private func ensureValidToken() async throws {
        guard isAuthenticated else { throw DriveError.notAuthenticated }
        if let expiry = tokenExpiry, Date() >= expiry {
            try await refreshAccessToken()
        }
    }

    private func fetchUserEmail() async {
        guard let token = accessToken else { return }
        guard let url = URL(string: "https://www.googleapis.com/oauth2/v2/userinfo") else { return }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let (data, _) = try? await URLSession.shared.data(for: request),
           let info = try? JSONDecoder().decode(UserInfo.self, from: data) {
            userEmail = info.email
        }
    }

    private func loadStoredTokens() {
        accessToken = KeychainHelper.load(key: "drive_access_token")
        refreshToken = KeychainHelper.load(key: "drive_refresh_token")
        if let expiryStr = KeychainHelper.load(key: "drive_token_expiry"),
           let expiryDouble = Double(expiryStr) {
            tokenExpiry = Date(timeIntervalSince1970: expiryDouble)
        }
        isAuthenticated = accessToken != nil
        if isAuthenticated {
            Task { await fetchUserEmail() }
        }
    }

    private func buildAuthURL() -> URL {
        let scopes = "https://www.googleapis.com/auth/drive.file https://www.googleapis.com/auth/userinfo.email"
        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: "\(redirectScheme):/oauth2redirect"),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scopes),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent")
        ]
        return components.url!
    }

    private func buildMetadata(_ note: Note) -> String {
        let dict: [String: String] = [
            "id": note.id.uuidString,
            "timestamp": ISO8601DateFormatter().string(from: note.timestamp),
            "project": note.project,
            "category": note.category.rawValue,
            "duration_seconds": String(format: "%.1f", note.audioDurationSeconds)
        ]
        let data = (try? JSONSerialization.data(withJSONObject: dict, options: .prettyPrinted)) ?? Data()
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

extension GoogleDriveService: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        ASPresentationAnchor()
    }
}

// MARK: - Response Types

private struct DriveFileList: Codable {
    let files: [DriveFile]
}

private struct DriveFile: Codable {
    let id: String
    let name: String?
}

private struct TokenResponse: Codable {
    let access_token: String
    let expires_in: Int
    let refresh_token: String?
}

private struct UserInfo: Codable {
    let email: String
}

enum DriveError: LocalizedError {
    case authFailed
    case notAuthenticated
    case uploadFailed(String)

    var errorDescription: String? {
        switch self {
        case .authFailed: return "Google Drive authentication failed"
        case .notAuthenticated: return "Not connected to Google Drive"
        case .uploadFailed(let msg): return "Upload failed: \(msg)"
        }
    }
}
