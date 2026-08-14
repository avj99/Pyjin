import SwiftUI
import SwiftData
import CoreLocation

struct MailboxScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var letters: [StoredLetter]

    @State private var showContactPicker = false
    @State private var pendingContact: PickedContact?
    @State private var askCity = false
    @State private var cityEntry = ""

    // Which mailbox sections are expanded (tap a header to compress/expand).
    // Persisted, so a collapsed section stays collapsed across visits.
    @AppStorage("pyjin.showLanded") private var showLanded = true
    @AppStorage("pyjin.showInFlight") private var showInFlight = true
    @AppStorage("pyjin.showKept") private var showKept = true

    private let user = UserStore.shared

    private var landed: [StoredLetter] { letters.filter { $0.state == .landed } }
    private var inFlight: [StoredLetter] { letters.filter { $0.isInFlight }.sorted { ($0.dueAt ?? .distantFuture) < ($1.dueAt ?? .distantFuture) } }
    private var kept: [StoredLetter] { letters.filter { $0.state == .kept } }
    private var isEmpty: Bool { landed.isEmpty && inFlight.isEmpty && kept.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if isEmpty {
                    EmptyMailbox { showContactPicker = true }
                } else {
                    if !landed.isEmpty {
                        CollapsibleSection(title: "Landed", count: landed.count, expanded: $showLanded) {
                            landedRows
                        }
                    }
                    if !inFlight.isEmpty {
                        CollapsibleSection(title: "In flight", count: inFlight.count, expanded: $showInFlight) {
                            inFlightRows
                        }
                    }
                    if !kept.isEmpty {
                        CollapsibleSection(title: "Kept", count: keptGroups.count, expanded: $showKept) {
                            keptRows
                        }
                    }
                    footer
                }
            }
            .padding(.horizontal, DS.Space.s6)
            .padding(.bottom, DS.Space.s8)
        }
        .background(DS.Palette.bg.ignoresSafeArea())
        .bareNavigation()
        .sheet(isPresented: $showContactPicker) {
            ContactPicker { c in
                showContactPicker = false
                if c.city.isEmpty {
                    // No address on the contact — ask where they write from.
                    pendingContact = c
                    cityEntry = ""
                    askCity = true
                } else {
                    Task { await beginCompose(name: c.name, city: c.city, country: c.country,
                                              id: c.identifier, phone: c.phone, coord: c.coordinate) }
                }
            }.ignoresSafeArea()
        }
        .alert("Where does \(pendingContact?.name.firstName ?? "your friend") write from?", isPresented: $askCity) {
            TextField("City", text: $cityEntry)
            Button("Continue") {
                if let c = pendingContact {
                    Task { await beginCompose(name: c.name, city: cityEntry, country: "",
                                              id: c.identifier, phone: c.phone, coord: nil) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Pigeon measures the flight from the real distance, so it needs their city.")
        }
    }

    // MARK: Header
    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: DS.Space.s2) {
                    Kicker(text: "\(user.loftCity) · \(carriedCount) carried", size: 9.5, tracking: 1.5)
                    Text("The Mailbox").font(Typeface.heading(32, weight: .medium))
                }
                Spacer()
                Button { app.go(.settings) } label: {
                    Image(systemName: "gearshape").font(.system(size: 15)).foregroundStyle(DS.Palette.neutral600)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                Button { showContactPicker = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "pencil").font(.system(size: 11))
                        Text("WRITE").font(Typeface.body(10)).tracking(1.3)
                    }
                    .foregroundStyle(DS.Palette.accent)
                    .padding(.vertical, 9).padding(.horizontal, 13)
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.accent, lineWidth: 1))
                }
                .buttonStyle(PressTintStyle())
            }
            .padding(.top, 62 - 47) // status bar handled by safe area; nudge down
            .padding(.bottom, DS.Space.s3)
            Hairline()
        }
    }

    private var carriedCount: Int { max(kept.count, letters.count) }

    // MARK: Landed rows (plain rows, matching the In Flight style)
    private var landedRows: some View {
        ForEach(Array(landed.enumerated()), id: \.element.id) { idx, l in
            if idx > 0 { Hairline() }
            Button { app.go(.arrival(letterID: l.id)) } label: { landedRow(l) }
                .buttonStyle(.plain)
        }
    }

    private func landedRow(_ l: StoredLetter) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("From \(l.correspondentName.firstName)")
                    .font(Typeface.heading(20, weight: .medium)).foregroundStyle(DS.Palette.text)
                Spacer()
                HStack(spacing: 5) {
                    Image(systemName: "envelope").font(.system(size: 11)).foregroundStyle(DS.Palette.accent700)
                    Text("landed").font(Typeface.body(12)).foregroundStyle(DS.Palette.accent700)
                }
            }
            Kicker(text: "\(l.correspondentCity) → \(UserStore.loftCityShort) · \(FlightMath.kmText(l.distanceKm))",
                   color: DS.Palette.neutral600, size: 9, tracking: 1.0)
        }
        .padding(.top, DS.Space.s4).padding(.bottom, 22)
        .contentShape(Rectangle())
    }

    // MARK: In flight (rows only — the header is the collapsible section)
    private var inFlightRows: some View {
        ForEach(Array(inFlight.enumerated()), id: \.element.id) { idx, l in
            if idx > 0 { Hairline() }
            InFlightRow(letter: l)
                .contentShape(Rectangle())
                .onTapGesture { app.go(l.isHeld ? .delayed(letterID: l.id) : .transit(letterID: l.id)) }
        }
    }

    // MARK: Kept, grouped by sender
    private var keptGroups: [(name: String, letters: [StoredLetter])] {
        Dictionary(grouping: kept) { $0.correspondentName }
            .map { (name: $0.key, letters: $0.value.sorted { $0.postmarkDate > $1.postmarkDate }) }
            .sorted { $0.name < $1.name }
    }

    private var keptRows: some View {
        ForEach(Array(keptGroups.enumerated()), id: \.element.name) { idx, g in
            if idx > 0 { Hairline(color: DS.Palette.dividerLight) }
            Button {
                if g.letters.count > 1 { app.go(.sender(name: g.name)) }
                else if let one = g.letters.first { app.go(.letter(letterID: one.id)) }
            } label: { keptRow(g.name, g.letters) }
            .buttonStyle(.plain)
        }
    }

    private func keptRow(_ name: String, _ ls: [StoredLetter]) -> some View {
        let latest = ls.first
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(name.firstName).font(Typeface.heading(21, weight: .medium)).foregroundStyle(DS.Palette.text)
                Spacer()
                if ls.count > 1 {
                    HStack(spacing: 5) {
                        Kicker(text: "\(latest?.correspondentCity ?? "") · \(ls.count) kept", color: DS.Palette.neutral600, size: 9, tracking: 1.2)
                        Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(DS.Palette.accent)
                    }
                }
            }
            if let latest {
                Text("\(latest.title) · \(latest.postmarkDate)")
                    .font(Typeface.body(13)).italic().foregroundStyle(DS.Palette.neutral700)
            }
        }
        .padding(.vertical, DS.Space.s3)
    }

    private var footer: some View {
        Button { app.go(.penPals) } label: {
            HStack {
                Text("ALL PEN PALS").font(Typeface.body(10)).tracking(1.4)
                Image(systemName: "arrow.right").font(.system(size: 10))
            }.foregroundStyle(DS.Palette.accent700)
        }
        .buttonStyle(.plain)
        .padding(.top, DS.Space.s6)
    }

    // MARK: Compose start
    private func beginCompose(name: String, city: String, country: String,
                              id: String?, phone: String?, coord: CLLocationCoordinate2D?) async {
        var final = coord
        if final == nil { final = await ContactGeo.geocode(city: city, country: country) }
        let c = final ?? user.loftCoordinate
        app.pendingRecipient = RecipientDraft(
            name: name, city: city.isEmpty ? "their city" : city, country: country,
            latitude: c.latitude, longitude: c.longitude, contactIdentifier: id, phone: phone)
        app.go(.compose(recipientLetterID: nil))
    }
}

// MARK: In-flight row
struct InFlightRow: View {
    let letter: StoredLetter
    private let user = UserStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(prefixLabel).font(Typeface.heading(20, weight: .medium)).foregroundStyle(DS.Palette.text)
                Spacer()
                if !isDelivered {
                    HStack(spacing: 5) {
                        Image(systemName: "clock").font(.system(size: 11)).foregroundStyle(etaColor)
                        Text(letter.etaText(compressed: user.deliveryCompressed))
                            .font(Typeface.body(12)).monospacedDigit().foregroundStyle(etaColor)
                    }
                }
            }
            Kicker(text: "\(UserStore.loftCityShort) → \(letter.correspondentCity) · \(FlightMath.kmText(letter.distanceKm))",
                   color: DS.Palette.neutral600, size: 9, tracking: 1.0)
            if letter.isHeld, let reason = letter.heldReason {
                Text(reason).font(Typeface.body(11)).italic().foregroundStyle(DS.Palette.accent700)
            }
            if isDelivered {
                // Flight is done — drop the progress bar, mark it delivered with the time it landed.
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 11)).foregroundStyle(DS.Palette.accent700)
                    Text("Delivered · \(deliveredStamp)")
                        .font(Typeface.body(12)).monospacedDigit().foregroundStyle(DS.Palette.accent700)
                }
                .frame(height: 22, alignment: .leading)
            } else {
                ProgressLine(progress: letter.progress())
                    .frame(height: 22)
            }
        }
        .padding(.top, DS.Space.s4).padding(.bottom, 22)
    }

    private var prefixLabel: String {
        letter.direction == .outgoing ? "To \(letter.correspondentName.firstName)" : "From \(letter.correspondentName.firstName)"
    }
    private var etaColor: Color { letter.isHeld ? DS.Palette.neutral600 : DS.Palette.accent700 }

    /// A held (grounded) flight is frozen and never counts as delivered.
    private var isDelivered: Bool { !letter.isHeld && letter.progress() >= 1 }

    /// The moment it arrived — the due time — formatted like "13 Aug, 14:32".
    private var deliveredStamp: String {
        guard let due = letter.dueAt else { return "" }
        let f = DateFormatter()
        f.dateFormat = "d MMM, HH:mm"
        return f.string(from: due)
    }
}

/// A mailbox group with a tappable header that expands or compresses its rows.
struct CollapsibleSection<Content: View>: View {
    let title: String
    var count: Int
    @Binding var expanded: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.22)) { expanded.toggle() }
            } label: {
                HStack {
                    Kicker(text: "\(title) · \(count)", size: 9, tracking: 1.8)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(DS.Palette.accent)
                        .rotationEffect(.degrees(expanded ? 0 : -90))
                }
                .padding(.top, DS.Space.s6).padding(.bottom, DS.Space.s2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                content().transition(.opacity)
            }
        }
    }
}

/// The dashed progress line with origin/dest dots and the bird at the fraction.
struct ProgressLine: View {
    let progress: Double
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let midY = geo.size.height / 2
            ZStack(alignment: .leading) {
                Path { p in p.move(to: .init(x: 3, y: midY)); p.addLine(to: .init(x: w - 3, y: midY)) }
                    .stroke(Color.black.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
                Circle().stroke(DS.Palette.text, lineWidth: 1.2).frame(width: 6, height: 6).position(x: 3, y: midY)
                Circle().stroke(DS.Palette.accent, lineWidth: 1.2).frame(width: 6, height: 6).position(x: w - 3, y: midY)
                PigeonBird(scale: 0.45).position(x: max(12, min(w - 12, w * progress)), y: midY)
            }
        }
    }
}

// MARK: Empty state
struct EmptyMailbox: View {
    var onFind: () -> Void
    var body: some View {
        VStack(spacing: DS.Space.s3) {
            PigeonBird(scale: 0.7, animated: false).opacity(0.4).padding(.top, DS.Space.s8)
            Text("An empty sky.").font(Typeface.heading(34, weight: .light))
            AccentRule(width: 34)
            Text("No letters in the air, none waiting. Someone has to write first — it may as well be you.")
                .font(Typeface.body(14)).multilineTextAlignment(.center).lineSpacing(5)
                .foregroundStyle(DS.Palette.neutral700).frame(maxWidth: 270)
            OutlinedButton(title: "Find a pen pal", kind: .accent) { onFind() }.padding(.top, DS.Space.s2)
            TextLink(title: "Write to someone by their city") { onFind() }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, DS.Space.s8)
    }
}

extension String {
    var firstName: String { split(separator: " ").first.map(String.init) ?? self }
}
