import AuthenticationServices
import Foundation
import CryptoKit

@MainActor
final class GoogleAuthService: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleAuthService()

    // Replace with your actual iOS Client ID from Google Cloud Console
    // Format: XXXXXXXX.apps.googleusercontent.com
    private let clientID = "669196831751-fs4l2mon4ck14psorfisonjhpd2orcvl.apps.googleusercontent.com"
    private let redirectScheme = "com.googleusercontent.apps.669196831751-fs4l2mon4ck14psorfisonjhpd2orcvl"

    private let scopes = [
        "https://www.googleapis.com/auth/calendar",
        "https://www.googleapis.com/auth/gmail.readonly"
    ].joined(separator: " ")

    private var codeVerifier: String = ""

    func signIn() async throws {
        codeVerifier = generateCodeVerifier()
        let challenge = codeChallenge(for: codeVerifier)

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            .init(name: "client_id", value: clientID),
            .init(name: "redirect_uri", value: "\(redirectScheme):/oauth"),
            .init(name: "response_type", value: "code"),
            .init(name: "scope", value: scopes),
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "access_type", value: "offline"),
            .init(name: "prompt", value: "consent")
        ]

        let callbackURL = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
            let session = ASWebAuthenticationSession(
                url: components.url!,
                callbackURLScheme: redirectScheme
            ) { url, error in
                if let error { continuation.resume(throwing: error) }
                else if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: GoogleAuthError.cancelled) }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }

        guard let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw GoogleAuthError.missingCode
        }

        try await exchangeCodeForTokens(code: code)
    }

    func signOut() {
        try? KeychainService.delete(key: "google_access_token")
        try? KeychainService.delete(key: "google_refresh_token")
    }

    var isSignedIn: Bool {
        (try? KeychainService.retrieve(key: "google_access_token")) != nil
    }

    func validAccessToken() async throws -> String {
        if let token = try? KeychainService.retrieve(key: "google_access_token") {
            return token
        }
        try await refreshAccessToken()
        return try KeychainService.retrieve(key: "google_access_token")
    }

    private func exchangeCodeForTokens(code: String) async throws {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = [
            "code": code, "client_id": clientID,
            "redirect_uri": "\(redirectScheme):/oauth",
            "grant_type": "authorization_code", "code_verifier": codeVerifier
        ].map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")" }
            .joined(separator: "&")
        request.httpBody = body.data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        struct TokenResponse: Decodable { let access_token: String; let refresh_token: String? }
        let tokens = try JSONDecoder().decode(TokenResponse.self, from: data)
        try KeychainService.save(key: "google_access_token", value: tokens.access_token)
        if let refresh = tokens.refresh_token {
            try KeychainService.save(key: "google_refresh_token", value: refresh)
        }
    }

    func refreshAccessToken() async throws {
        let refreshToken = try KeychainService.retrieve(key: "google_refresh_token")
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = "refresh_token=\(refreshToken)&client_id=\(clientID)&grant_type=refresh_token"
            .data(using: .utf8)
        let (data, _) = try await URLSession.shared.data(for: request)
        struct RefreshResponse: Decodable { let access_token: String }
        let response = try JSONDecoder().decode(RefreshResponse.self, from: data)
        try KeychainService.save(key: "google_access_token", value: response.access_token)
    }

    private func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func codeChallenge(for verifier: String) -> String {
        let hash = SHA256.hash(data: Data(verifier.utf8))
        return Data(hash).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first ?? ASPresentationAnchor()
    }
}

enum GoogleAuthError: Error {
    case cancelled
    case missingCode
}
