import SwiftUI
import SwiftData
import CoreLocation

struct ComposeScreen: View {
    let replyToLetterID: UUID?
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var letters: [StoredLetter]

    @StateObject private var rt = RichTextController()
    @State private var invite: InvitePayload?
    private let user = UserStore.shared

    private var replyTo: StoredLetter? { replyToLetterID.flatMap { id in letters.first { $0.id == id } } }
    private var recipientPhone: String? { app.pendingRecipient?.phone }

    /// Captures what we need to text the recipient after release.
    private struct InvitePayload: Identifiable {
        let id = UUID()
        let letterID: UUID
        let phone: String?
        let text: String
    }

    // Resolved recipient
    private var recipientName: String { replyTo?.correspondentName ?? app.pendingRecipient?.name ?? "A friend" }
    private var recipientCity: String { replyTo?.correspondentCity ?? app.pendingRecipient?.city ?? user.loftCity }
    private var recipientCoord: CLLocationCoordinate2D {
        if let r = replyTo { return r.coordinate }
        if let p = app.pendingRecipient { return .init(latitude: p.latitude, longitude: p.longitude) }
        return user.loftCoordinate
    }
    private var distanceKm: Double { FlightMath.distanceKm(from: user.loftCoordinate, to: recipientCoord) }
    private var totalHours: Double { FlightMath.flightHours(forKm: distanceKm) }

    var body: some View {
        VStack(spacing: 0) {
            header
            recipientRow
            Hairline(color: DS.Palette.dividerLight)
            RichTextView(controller: rt, placeholder: "Dear \(recipientName.firstName),")
                .background(DS.Palette.paper)
            Hairline(color: DS.Palette.dividerLight)
            footer
        }
        .background(DS.Palette.paper.ignoresSafeArea())
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .bareNavigation()
        .sheet(item: $invite) { inv in
            InviteSender(phone: inv.phone, text: inv.text) {
                app.path[app.path.count - 1] = .released(letterID: inv.letterID)
            }
        }
    }

    private var header: some View {
        HStack {
            Button { app.pop() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "xmark").font(.system(size: 12))
                    Text("CANCEL").font(Typeface.body(10)).tracking(1.3)
                }.foregroundStyle(DS.Palette.neutral700)
            }.buttonStyle(.plain)
            Spacer()
            Kicker(text: replyTo == nil ? "A new letter" : "Writing back", size: 9, tracking: 1.6)
            Spacer()
            Color.clear.frame(width: 60, height: 1)
        }
        .padding(.horizontal, 20).padding(.top, DS.Space.s2).padding(.bottom, DS.Space.s3)
    }

    private var recipientRow: some View {
        HStack(spacing: DS.Space.s2) {
            Text("To").font(Typeface.body(13)).foregroundStyle(DS.Palette.neutral600)
            Text("\(recipientName.firstName) · \(recipientCity)")
                .font(Typeface.body(12))
                .padding(.vertical, 6).padding(.horizontal, 12)
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.accent, lineWidth: 1))
                .foregroundStyle(DS.Palette.accent700)
            Spacer()
        }
        .padding(.horizontal, 20).padding(.bottom, DS.Space.s2)
    }

    private var footer: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Kicker(text: "Estimated flight", size: 8.5, tracking: 1.4)
                Text(FlightMath.durationText(totalHours: totalHours, compressed: user.deliveryCompressed))
                    .font(Typeface.heading(24, weight: .medium)).monospacedDigit()
                Text("\(user.loftCity) → \(recipientCity) · \(FlightMath.kmText(distanceKm))")
                    .font(Typeface.body(10)).foregroundStyle(DS.Palette.neutral600)
            }
            Spacer()
            OutlinedButton(title: "Release it", icon: "paperplane", kind: .accent) { release() }
        }
        .padding(.horizontal, 20).padding(.vertical, DS.Space.s3)
    }

    private func release() {
        let now = Date()
        let due = now.addingTimeInterval(totalHours * 3600)
        let rtfd = rt.tv?.attributedText.rtfData()
        let plain = rt.tv?.attributedText.string ?? ""
        let title = firstLine(plain)

        let letter = StoredLetter(
            direction: .outgoing, state: .inFlight,
            correspondentName: recipientName, correspondentCity: recipientCity,
            correspondentCountry: replyTo?.correspondentCountry ?? app.pendingRecipient?.country ?? "",
            coordinate: recipientCoord,
            contactIdentifier: app.pendingRecipient?.contactIdentifier,
            distanceKm: distanceKm, totalHours: totalHours,
            releasedAt: now, dueAt: due,
            title: title, pages: plain.isEmpty ? [] : [plain], richBody: rtfd, pageCount: 1,
            postmarkCity: user.loftCity, postmarkDate: shortDate(now), postmarkTime: timeStr(now))
        context.insert(letter)
        try? context.save()
        NotificationService.scheduleArrival(for: letter)

        // Hand the letter off to the recipient: write a delivery keyed by a
        // token, then text them the invite link so they can claim it.
        let token = UUID().uuidString
        let delivery = Delivery(
            token: token,
            senderName: user.displayName.isEmpty ? "A friend" : user.displayName,
            senderCity: user.loftCity, senderCountry: user.loftCountry,
            lat: user.loftLat, lon: user.loftLon,
            distanceKm: distanceKm, totalHours: totalHours,
            releasedAt: now, dueAt: due,
            title: title, body: plain)
        DeliveryService.send(delivery)

        let text = InviteLink.message(senderName: delivery.senderName, recipientName: recipientName,
                                      distanceKm: distanceKm, token: token)

        app.pendingRecipient = nil
        // Show the pre-filled invite; on finish, continue to the release screen.
        invite = InvitePayload(letterID: letter.id, phone: recipientPhone, text: text)
    }

    private func firstLine(_ s: String) -> String {
        let line = s.split(separator: "\n").first.map(String.init) ?? "A letter"
        return String(line.prefix(48))
    }
    private func shortDate(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "dd·MM"; return f.string(from: d) }
    private func timeStr(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d) }
}

extension NSAttributedString {
    /// Text-only rich formatting (no attachments) — strictly a written letter.
    func rtfData() -> Data? {
        try? data(from: NSRange(location: 0, length: length),
                  documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
    }
}
