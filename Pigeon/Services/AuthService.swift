import SwiftUI
import AuthenticationServices

/// Sign in with Apple. In a fully provisioned build this returns a stable Apple
/// user id and (first run) the person's name. Without the entitlement — e.g. a
/// bare simulator not signed into an Apple account — the request errors and we
/// surface that; sign-in is required to proceed.
@Observable
final class AuthService {
    var isSignedIn: Bool = UserStore.shared.appleUserID != nil
    var lastError: String?

    func handle(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            if let cred = auth.credential as? ASAuthorizationAppleIDCredential {
                let store = UserStore.shared
                store.appleUserID = cred.user
                if let full = cred.fullName {
                    let name = [full.givenName, full.familyName].compactMap { $0 }.joined(separator: " ")
                    if !name.isEmpty { store.displayName = name }
                }
                isSignedIn = true
                lastError = nil
            }
        case .failure(let error):
            let e = error as NSError
            // 1000 / canceled etc. — most common in an unprovisioned simulator.
            lastError = "Apple sign-in isn't available in this build (\(e.code)). Continue as a guest to keep going."
        }
    }

    func configure(_ request: ASAuthorizationAppleIDRequest) {
        request.requestedScopes = [.fullName, .email]
    }
}
