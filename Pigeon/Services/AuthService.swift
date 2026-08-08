import SwiftUI
import AuthenticationServices

/// Sign in with Apple. In a fully provisioned build this returns a stable Apple
/// user id and (first run) the person's name. Without the paid-team entitlement
/// — e.g. a bare simulator dev build — the request errors; we surface that and
/// let the user continue with a local identity so the app is still runnable.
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

    /// Local guest identity for dev builds without the Sign-in-with-Apple entitlement.
    func continueAsGuest() {
        let store = UserStore.shared
        if store.appleUserID == nil {
            store.appleUserID = "guest-" + UUID().uuidString
        }
        isSignedIn = true
        lastError = nil
    }
}
