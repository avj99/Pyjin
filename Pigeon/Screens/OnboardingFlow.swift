import SwiftUI
import AuthenticationServices

struct OnboardingFlow: View {
    @Environment(AppModel.self) private var app
    @State private var step = 1
    @State private var auth = AuthService()
    @State private var location = LocationManager()
    @State private var loftField = ""
    private let user = UserStore.shared

    var body: some View {
        ZStack {
            DarkGround()
            Group {
                switch step {
                case 1: stepPremise
                case 2: stepLoft
                default: stepNotifications
                }
            }
            .padding(.horizontal, 34)
            .padding(.top, 92)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .foregroundStyle(DS.Palette.bg)
        .onAppear { loftField = user.loftLabel }
    }

    private var white40: Color { Color.white.opacity(0.4) }

    // MARK: Step 1 — the premise + Apple sign-in
    private var stepPremise: some View {
        ZStack(alignment: .bottomTrailing) {
            GhostNumeral(numeral: "1").offset(x: 14, y: -120)

            VStack(alignment: .leading, spacing: 0) {
                PigeonBird(scale: 2.2)
                    .padding(.bottom, DS.Space.s4)
                Kicker(text: "Pigeon", color: DS.Palette.accent400, size: 10, tracking: 2.2)
                DisplayLines(lines: ["Letters that take", "as long as letters"],
                             italicAccentLast: "ought to take.")
                    .padding(.top, DS.Space.s3)
                AccentRule().padding(.vertical, DS.Space.s4)
                Text("A letter here is not instant. A carrier pigeon flies it the real distance between you, and the flight takes as long as the flight takes.")
                    .font(Typeface.body(15))
                    .lineSpacing(6)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(Color.white.opacity(0.82))
                    .frame(maxWidth: 288, alignment: .leading)

                Spacer(minLength: DS.Space.s6)

                SignInWithAppleButton(.signIn, onRequest: auth.configure) { result in
                    auth.handle(result)
                    if auth.isSignedIn { advance() }
                }
                .signInWithAppleButtonStyle(.white)
                .frame(height: 48)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))

                if let err = auth.lastError {
                    Text(err).font(Typeface.body(11)).foregroundStyle(Color.white.opacity(0.55))
                        .padding(.top, DS.Space.s2)
                }

                footerRow(step: 1, secondary: "CONTINUE AS GUEST") {
                    auth.continueAsGuest(); advance()
                }
            }
        }
    }

    // MARK: Step 2 — your loft (location)
    private var stepLoft: some View {
        VStack(alignment: .leading, spacing: 0) {
            backLink()
            Kicker(text: "Your loft", color: DS.Palette.accent400, size: 10, tracking: 2.2)
                .padding(.top, DS.Space.s4)
            DisplayLines(lines: ["Where do you", "write from?"])
                .padding(.top, DS.Space.s3)
            Text("Distance is the clock here. A letter to Paris takes longer than a letter across town, because the bird actually has to get there.")
                .font(Typeface.body(15)).lineSpacing(6)
                .foregroundStyle(Color.white.opacity(0.82))
                .frame(maxWidth: 300, alignment: .leading)
                .padding(.top, DS.Space.s4)

            // Loft field
            HStack {
                TextField("", text: $loftField, prompt: Text("Lisbon, Portugal").foregroundStyle(Color.white.opacity(0.5)))
                    .font(Typeface.body(16))
                    .foregroundStyle(DS.Palette.bg)
                Spacer()
                Button {
                    location.useCurrentLocation()
                } label: {
                    if location.isResolving {
                        ProgressView().tint(DS.Palette.accent400)
                    } else {
                        Text("USE LOCATION").font(Typeface.body(9)).tracking(1.2)
                            .foregroundStyle(DS.Palette.accent400)
                    }
                }
            }
            .padding(.vertical, 15).padding(.horizontal, 16)
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md)
                .stroke(DS.Palette.accent.opacity(0.5), lineWidth: 1))
            .padding(.top, DS.Space.s6)

            MiniMap(label: user.loftCity.uppercased())
                .frame(height: 112)
                .padding(.top, DS.Space.s4)

            if let err = location.errorText {
                Text(err).font(Typeface.body(11)).foregroundStyle(Color.white.opacity(0.55))
                    .padding(.top, DS.Space.s2)
            }

            Spacer()

            OutlinedButton(title: "Use this loft", kind: .accent, fullWidth: true) {
                commitLoft(); advance()
            }
            .tint(DS.Palette.accent400)
            .foregroundStyle(DS.Palette.accent400)
            footerRow(step: 2, secondary: "ENTER IT LATER") { commitLoft(); advance() }
        }
        .onChange(of: location.resolvedCity) { _, city in
            if let city { loftField = [city, location.resolvedCountry ?? ""].filter { !$0.isEmpty }.joined(separator: ", ") }
        }
    }

    // MARK: Step 3 — notifications
    private var stepNotifications: some View {
        VStack(alignment: .leading, spacing: 0) {
            backLink()
            Kicker(text: "One knock, only when it lands", color: DS.Palette.accent400, size: 10, tracking: 1.8)
                .padding(.top, DS.Space.s4)
            DisplayLines(lines: ["Let the pigeon", "reach you."])
                .padding(.top, DS.Space.s3)
            Text("No badges. No streaks. Nothing at all while a letter is in the air — only a single knock the moment one lands.")
                .font(Typeface.body(15)).lineSpacing(6)
                .foregroundStyle(Color.white.opacity(0.82))
                .frame(maxWidth: 300, alignment: .leading)
                .padding(.top, DS.Space.s4)

            // Preview banner
            HStack(spacing: DS.Space.s3) {
                PigeonBird(scale: 0.7)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Image(systemName: "bell").font(.system(size: 9)).foregroundStyle(DS.Palette.accent400)
                        Kicker(text: "Pigeon · now", color: DS.Palette.accent400, size: 8.5, tracking: 1.4)
                    }
                    Text("Mara's letter has landed").font(Typeface.heading(17, weight: .medium))
                        .foregroundStyle(DS.Palette.bg)
                }
                Spacer()
            }
            .padding(DS.Space.s3)
            .background(Color.white.opacity(0.05))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.lg).stroke(DS.Palette.accent.opacity(0.5), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.lg))
            .padding(.top, DS.Space.s6)

            Spacer()

            OutlinedButton(title: "Allow the knock", kind: .accent, fullWidth: true) {
                Task { _ = await NotificationService.requestPermission(); finish() }
            }
            .foregroundStyle(DS.Palette.accent400)
            footerRow(step: 3, secondary: "NOT NOW") { finish() }
        }
    }

    // MARK: Shared bits
    private func backLink() -> some View {
        Button { withAnimation { step -= 1 } } label: {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left").font(.system(size: 12))
                Text("Back").font(Typeface.body(13))
            }.foregroundStyle(Color.white.opacity(0.7))
        }.buttonStyle(.plain)
    }

    private func footerRow(step: Int, secondary: String, action: @escaping () -> Void) -> some View {
        HStack {
            Kicker(text: "Step \(step) of 3", color: white40, size: 10, tracking: 1.4)
            Spacer()
            Button(action: action) {
                Text(secondary.uppercased()).font(Typeface.body(10)).tracking(1.4).foregroundStyle(white40)
            }.buttonStyle(.plain)
        }
        .padding(.top, DS.Space.s4)
    }

    private func advance() { withAnimation { step += 1 } }

    private func commitLoft() {
        let parts = loftField.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let city = parts.first ?? user.loftCity
        let country = parts.count > 1 ? parts[1] : user.loftCountry
        if let c = location.resolvedCoordinate {
            user.setLoft(city: city, country: country, coordinate: c)
        } else {
            user.loftCity = city; user.loftCountry = country
        }
    }

    private func finish() {
        user.isOnboarded = true
    }
}

/// Display type with an optional italic-accent final line.
struct DisplayLines: View {
    let lines: [String]
    var italicAccentLast: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(lines, id: \.self) { line in
                Text(line).font(Typeface.heading(42, weight: .light))
            }
            if let italicAccentLast {
                Text(italicAccentLast)
                    .font(Typeface.heading(42, weight: .light)).italic()
                    .foregroundStyle(DS.Palette.accent400)
            }
        }
        .lineSpacing(2)
    }
}
