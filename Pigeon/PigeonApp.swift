import SwiftUI
import SwiftData

@main
struct PigeonApp: App {
    let container: ModelContainer

    init() {
        let schema = Schema([StoredLetter.self])
        // Turn on iCloud sync only when the build actually carries the iCloud
        // container entitlement (a signed CloudKit build). On the simulator and
        // unsigned/dev builds there's no entitlement, so we use an on-device-only
        // store — which also avoids the noisy "no iCloud account" CloudKit log.
        let entitled = ExceptionCatcher.entitlementsContain("iCloud.com.avnishjadhav.pigeon")
        let config = ModelConfiguration(schema: schema, cloudKitDatabase: entitled ? .automatic : .none)
        do {
            container = try ModelContainer(for: schema, configurations: config)
        } catch {
            let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            container = try! ModelContainer(for: schema, configurations: local)
        }
        // Register the app's serif faces if bundled (no-op if absent).
        FontRegistrar.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
                .tint(DS.Palette.accent)
                .preferredColorScheme(.light)
        }
    }
}

/// Chooses onboarding vs the mailbox, and hosts the single navigation stack.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @State private var app = AppModel()
    private let user = UserStore.shared

    var body: some View {
        Group {
            if user.isOnboarded {
                NavigationStack(path: Binding(get: { app.path }, set: { app.path = $0 })) {
                    MailboxScreen()
                        .navigationDestination(for: Route.self) { route in
                            destination(for: route)
                        }
                }
            } else {
                OnboardingFlow()
            }
        }
        .environment(app)
        .onAppear { SeedData.seedIfNeeded(context) }
        .onOpenURL { url in
            if let token = InviteLink.token(from: url) {
                app.pendingClaimToken = token
                if user.isOnboarded { processClaim() }
            }
        }
        .onChange(of: user.isOnboarded) { _, onboarded in
            if onboarded { processClaim() }   // claim after a first-time sign-in
        }
    }

    /// Turn an invite token into an incoming letter on this device, and show it
    /// arriving. Works from the local outbox (same-device demo) or CloudKit.
    private func processClaim() {
        guard let token = app.pendingClaimToken, !DeliveryService.isClaimed(token) else { return }
        Task {
            guard let d = await DeliveryService.claim(token: token) else { app.pendingClaimToken = nil; return }
            let landed = d.dueAt <= Date()
            let letter = StoredLetter(
                direction: .incoming, state: landed ? .landed : .inFlight,
                correspondentName: d.senderName, correspondentCity: d.senderCity,
                correspondentCountry: d.senderCountry, coordinate: DeliveryService.coordinate(d),
                distanceKm: d.distanceKm, totalHours: d.totalHours,
                releasedAt: d.releasedAt, dueAt: d.dueAt,
                title: d.title.isEmpty ? "A letter" : d.title,
                pages: d.body.isEmpty ? [] : [d.body], pageCount: 1,
                postmarkCity: d.senderCity, postmarkDate: monthDay(d.releasedAt), postmarkTime: hhmm(d.releasedAt))
            context.insert(letter)
            try? context.save()
            DeliveryService.markClaimed(token)
            if !landed { NotificationService.scheduleArrival(for: letter) }
            app.pendingClaimToken = nil
            app.popToRoot()
            app.go(landed ? .arrival(letterID: letter.id) : .transit(letterID: letter.id))
        }
    }

    private func monthDay(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "dd·MM"; return f.string(from: d) }
    private func hhmm(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d) }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .arrival(let id):   ArrivalScreen(letterID: id)
        case .sender(let name):  SenderScreen(senderName: name)
        case .letter(let id):    LetterScreen(letterID: id)
        case .transit(let id):   TransitScreen(letterID: id)
        case .delayed(let id):   DelayedScreen(letterID: id)
        case .compose(let id):   ComposeScreen(replyToLetterID: id)
        case .released(let id):  ReleasedScreen(letterID: id)
        case .penPals:           PenPalsScreen()
        case .lockScreen:        LockScreenPreview()
        case .settings:          SettingsScreen()
        }
    }
}
