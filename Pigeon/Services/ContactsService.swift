import SwiftUI
import ContactsUI
import CoreLocation

/// Recipients can only be people already in your contacts. This wraps the system
/// contact picker and derives a city + coordinate for the distance clock.
struct PickedContact: Equatable {
    var identifier: String
    var name: String
    var city: String
    var country: String
    var phone: String?
    var email: String?
    var coordinate: CLLocationCoordinate2D?

    static func == (l: PickedContact, r: PickedContact) -> Bool { l.identifier == r.identifier }
}

// MARK: Contact picker
struct ContactPicker: UIViewControllerRepresentable {
    var onPick: (PickedContact) -> Void

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let vc = CNContactPickerViewController()
        vc.delegate = context.coordinator
        return vc
    }
    func updateUIViewController(_ vc: CNContactPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onPick: (PickedContact) -> Void
        init(onPick: @escaping (PickedContact) -> Void) { self.onPick = onPick }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = CNContactFormatter.string(from: contact, style: .fullName)
                ?? [contact.givenName, contact.familyName].joined(separator: " ")
            let addr = contact.postalAddresses.first?.value
            let city = addr?.city ?? ""
            let country = addr?.country ?? ""
            let phone = contact.phoneNumbers.first?.value.stringValue
            let email = contact.emailAddresses.first?.value as String?
            onPick(PickedContact(identifier: contact.identifier,
                                 name: name.isEmpty ? "A friend" : name,
                                 city: city, country: country,
                                 phone: phone, email: email,
                                 coordinate: nil))
        }
    }
}

enum ContactGeo {
    /// Turn a contact's city (or a typed city) into a coordinate for the clock.
    static func geocode(city: String, country: String) async -> CLLocationCoordinate2D? {
        let query = [city, country].filter { !$0.isEmpty }.joined(separator: ", ")
        guard !query.isEmpty else { return nil }
        return try? await withCheckedThrowingContinuation { cont in
            CLGeocoder().geocodeAddressString(query) { placemarks, error in
                if let c = placemarks?.first?.location?.coordinate {
                    cont.resume(returning: c)
                } else {
                    cont.resume(throwing: error ?? CocoaError(.coderInvalidValue))
                }
            }
        }
    }
}

// MARK: Invite share sheet
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    var onComplete: (() -> Void)? = nil
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, _, _, _ in onComplete?() }
        return vc
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

/// Sends the invite: the system Messages composer when SMS is available,
/// otherwise a share sheet. Either way the user chooses to send.
struct InviteSender: View {
    let phone: String?
    let text: String
    let onFinish: () -> Void
    var body: some View {
        if MessageComposer.canSend, let phone, !phone.isEmpty {
            MessageComposer(recipients: [phone], body: text, onFinish: onFinish).ignoresSafeArea()
        } else {
            ShareSheet(items: [text], onComplete: onFinish)
        }
    }
}

enum Invite {
    static func message(for name: String) -> String {
        let first = name.split(separator: " ").first.map(String.init) ?? name
        return """
        \(first), I started writing letters on Pigeon — they take as long as letters ought to take, flying the real distance between us. Come be my pen pal.
        """
    }
}
