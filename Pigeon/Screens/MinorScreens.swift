import SwiftUI
import SwiftData
import UserNotifications

// MARK: Pen pals — write to or invite people from your contacts.
struct PenPalsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var letters: [StoredLetter]

    @State private var showPicker = false
    @State private var inviteItems: [Any]?
    private let user = UserStore.shared

    private struct Pal: Identifiable { let id = UUID(); let name, city: String; let km: Double }

    private var pals: [Pal] {
        let groups = Dictionary(grouping: letters) { $0.correspondentName }
        return groups.map { Pal(name: $0.key, city: $0.value.first?.correspondentCity ?? "", km: $0.value.first?.distanceKm ?? 0) }
            .sorted { $0.name < $1.name }
    }

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BackBar(label: "Mailbox") { app.pop() }.padding(.bottom, DS.Space.s4)
                    Text("Pen pals").font(Typeface.heading(32, weight: .medium))
                    Kicker(text: "Written to and from \(pals.count)", size: 9, tracking: 1.4)
                        .padding(.top, DS.Space.s2).padding(.bottom, DS.Space.s4)
                    Hairline(color: DS.Palette.dividerLight)

                    ForEach(pals) { p in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.name).font(Typeface.heading(20, weight: .medium))
                                Kicker(text: "\(p.city) · \(FlightMath.kmText(p.km))", color: DS.Palette.neutral600, size: 9, tracking: 1.2)
                            }
                            Spacer()
                        }
                        .padding(.vertical, DS.Space.s3)
                        Hairline(color: DS.Palette.dividerLight)
                    }

                    OutlinedButton(title: "Invite a contact", icon: "person.crop.circle.badge.plus", kind: .accent, fullWidth: true) {
                        showPicker = true
                    }.padding(.top, DS.Space.s6)
                    Text("You can only write to and invite people already in your contacts.")
                        .font(Typeface.body(11)).foregroundStyle(DS.Palette.neutral500)
                        .padding(.top, DS.Space.s2)
                }
                .padding(.horizontal, DS.Space.s6).padding(.bottom, DS.Space.s8)
            }
        }
        .bareNavigation()
        .sheet(isPresented: $showPicker) {
            ContactPicker { c in
                showPicker = false
                inviteItems = [Invite.message(for: c.name)]
            }.ignoresSafeArea()
        }
        .sheet(isPresented: Binding(get: { inviteItems != nil }, set: { if !$0 { inviteItems = nil } })) {
            if let items = inviteItems { ShareSheet(items: items) }
        }
    }
}

// MARK: Lock-screen / notification preview.
struct LockScreenPreview: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        ZStack {
            DS.Palette.darkGround.ignoresSafeArea()
            StripeWallpaper().opacity(1)
            VStack(spacing: 0) {
                Spacer().frame(height: 80)
                Text("Thursday, 6 August").font(Typeface.body(11)).tracking(1.6).foregroundStyle(Color.white.opacity(0.7))
                Text("9:41").font(Typeface.heading(84, weight: .light)).monospacedDigit().foregroundStyle(DS.Palette.bg)
                Spacer()
                // Arrival banner
                Button { } label: { arrivalBanner }.buttonStyle(.plain)
                    .padding(.horizontal, DS.Space.s4)
                inFlightBanner.padding(.horizontal, DS.Space.s4).padding(.top, DS.Space.s2).padding(.bottom, DS.Space.s8)
            }
        }
        .bareNavigation()
        .overlay(alignment: .topLeading) {
            BackBar(label: "Mailbox") { app.pop() }
                .padding(.horizontal, DS.Space.s6).padding(.top, DS.Space.s2)
                .foregroundStyle(.white)
        }
    }

    private var arrivalBanner: some View {
        HStack(spacing: DS.Space.s3) {
            PigeonBird(scale: 1)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: "bell").font(.system(size: 9)).foregroundStyle(DS.Palette.accent400)
                    Kicker(text: "Pigeon · now", color: DS.Palette.accent400, size: 8.5, tracking: 1.4)
                }
                Text("Mara's letter has landed").font(Typeface.heading(19, weight: .medium)).foregroundStyle(DS.Palette.bg)
                Kicker(text: "1,452 km · 9 hrs aloft · tap to receive", color: Color.white.opacity(0.6), size: 8, tracking: 1.0)
            }
            Spacer()
        }
        .padding(DS.Space.s3)
        .background(Color.white.opacity(0.06))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).stroke(DS.Palette.accent.opacity(0.55), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
    }

    private var inFlightBanner: some View {
        HStack(spacing: DS.Space.s3) {
            VStack(alignment: .leading, spacing: 3) {
                Kicker(text: "In flight", color: Color.white.opacity(0.6), size: 8, tracking: 1.4)
                Text("Yours to Ivan · 4.9 hrs left").font(Typeface.body(13)).monospacedDigit().foregroundStyle(DS.Palette.bg)
            }
            Spacer()
            PigeonBird(scale: 0.45)
        }
        .padding(DS.Space.s3)
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }
}

struct StripeWallpaper: View {
    var body: some View {
        Canvas { ctx, size in
            let pitch: CGFloat = 16
            var x = -size.height
            while x < size.width {
                var p = Path()
                p.move(to: CGPoint(x: x, y: 0))
                p.addLine(to: CGPoint(x: x + size.height, y: size.height))
                ctx.stroke(p, with: .color(Color.white.opacity(0.045)), lineWidth: 6)
                x += pitch
            }
        }.ignoresSafeArea()
    }
}

// MARK: Settings — delivery model tweak, loft, data, sign-out.
struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @State private var user = UserStore.shared
    @State private var confirmingDelete = false

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.s4) {
                    BackBar(label: "Mailbox") { app.pop() }
                    Text("Settings").font(Typeface.heading(32, weight: .medium))

                    group("Your loft") {
                        Text(user.loftLabel).font(Typeface.body(15))
                    }

                    group("Delivery model") {
                        VStack(alignment: .leading, spacing: DS.Space.s2) {
                            Picker("", selection: Binding(get: { user.deliveryCompressed }, set: { user.deliveryCompressed = $0 })) {
                                Text("Compressed (hours)").tag(true)
                                Text("True mail time (days)").tag(false)
                            }.pickerStyle(.segmented)
                            Text("Compressed shows hours, and minutes under an hour. True mail time lets a letter take days — as it really would.")
                                .font(Typeface.body(11)).foregroundStyle(DS.Palette.neutral600)
                        }
                    }

                    group("Distance") {
                        VStack(alignment: .leading, spacing: DS.Space.s2) {
                            Picker("", selection: Binding(get: { user.useMiles }, set: { user.useMiles = $0 })) {
                                Text("Kilometres").tag(false)
                                Text("Miles").tag(true)
                            }.pickerStyle(.segmented)
                            Text("Every distance in Pyjin shows in your preferred unit. Kilometres by default.")
                                .font(Typeface.body(11)).foregroundStyle(DS.Palette.neutral600)
                        }
                    }

                    group("Notifications") {
                        Text(user.notificationsAllowed ? "One knock is on." : "Notifications are off.")
                            .font(Typeface.body(13)).foregroundStyle(DS.Palette.neutral700)
                    }

                    group("Your data") {
                        VStack(alignment: .leading, spacing: DS.Space.s2) {
                            Text("Letters are kept in your phone's memory and synced privately to your iCloud, so they follow you to a new device. Nothing is sent to any other server.")
                                .font(Typeface.body(11)).foregroundStyle(DS.Palette.neutral600)
                        }
                    }

                    OutlinedButton(title: "Lock-screen preview", kind: .neutral, fullWidth: true) { app.go(.lockScreen) }

                    OutlinedButton(title: "Sign out", kind: .neutral, fullWidth: true) {
                        user.appleUserID = nil; user.isOnboarded = false
                    }.padding(.top, DS.Space.s2)

                    // Destructive — deletes everything, on device and in iCloud.
                    Button(role: .destructive) { confirmingDelete = true } label: {
                        Text("DELETE ACCOUNT").font(Typeface.body(11)).tracking(1.4)
                            .frame(maxWidth: .infinity).padding(.vertical, 11)
                            .foregroundStyle(Color(hex: 0xB4451F))
                            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(Color(hex: 0xB4451F), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, DS.Space.s4)
                    Text("Removes your loft, your sign-in, and every letter — kept, in flight, and sent — from this device and from iCloud. This cannot be undone.")
                        .font(Typeface.body(11)).foregroundStyle(DS.Palette.neutral500)
                }
                .padding(.horizontal, DS.Space.s6).padding(.bottom, DS.Space.s8)
            }
        }
        .bareNavigation()
        .alert("Delete your account?", isPresented: $confirmingDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete everything", role: .destructive) { deleteAccount() }
        } message: {
            Text("Every letter and all your settings will be erased from this device and your iCloud. This can't be undone.")
        }
    }

    private func deleteAccount() {
        // 1) All letters (SwiftData batch delete — propagates to iCloud when synced).
        try? context.delete(model: StoredLetter.self)
        try? context.save()
        // 2) Any scheduled arrival knocks.
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        // 3) Profile + onboarding — flips the app back to first launch.
        user.resetAll()
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.s2) {
            Kicker(text: title, size: 9, tracking: 1.6)
            content()
        }
        .padding(.top, DS.Space.s2)
    }
}
