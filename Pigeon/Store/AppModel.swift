import SwiftUI
import Observation

/// Navigation is a single stack. Mailbox is home; every other view is pushed.
enum Route: Hashable {
    case arrival(letterID: UUID)
    case sender(name: String)
    case letter(letterID: UUID)
    case transit(letterID: UUID)
    case delayed(letterID: UUID)
    case compose(recipientLetterID: UUID?)   // reply carries the correspondent
    case released(letterID: UUID)
    case penPals
    case lockScreen
    case settings
}

@Observable
final class AppModel {
    var path: [Route] = []
    /// A freshly composed recipient handed to Compose when not replying.
    var pendingRecipient: RecipientDraft?
    /// A letter invite token from a `pigeon://receive` link, processed once the
    /// user is onboarded.
    var pendingClaimToken: String?

    let user = UserStore.shared

    func go(_ route: Route) { path.append(route) }
    func pop() { if !path.isEmpty { path.removeLast() } }
    func popToRoot() { path.removeAll() }
}

/// A recipient chosen from Contacts before a letter exists.
struct RecipientDraft: Equatable {
    var name: String
    var city: String
    var country: String
    var latitude: Double
    var longitude: Double
    var contactIdentifier: String?
    var phone: String?
}
