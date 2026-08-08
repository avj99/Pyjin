import SwiftUI
import SwiftData

struct LetterScreen: View {
    let letterID: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var letters: [StoredLetter]
    @State private var page = 1

    private var letter: StoredLetter? { letters.first { $0.id == letterID } }

    var body: some View {
        ZStack {
            DS.Palette.bg.ignoresSafeArea()
            if let l = letter {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        BackBar(label: "Mailbox", trailing: "\(pageWord(l)) · \(l.postmarkDate.replacingOccurrences(of: "·", with: " "))") { app.pop() }
                            .padding(.bottom, DS.Space.s4)

                        sheet(l)

                        HStack(spacing: DS.Space.s3) {
                            OutlinedButton(title: "Write back", kind: .accent, fullWidth: true) {
                                app.go(.compose(recipientLetterID: l.id))
                            }
                            Button { app.pop() } label: {
                                Image(systemName: "bookmark").font(.system(size: 16)).foregroundStyle(DS.Palette.accent)
                                    .frame(width: 56, height: 56)
                                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.accent, lineWidth: 1))
                            }.buttonStyle(PressTintStyle())
                        }
                        .padding(.top, DS.Space.s4)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, DS.Space.s8)
                }
            }
        }
        .bareNavigation()
        .onAppear { page = 1 }
    }

    private func pageWord(_ l: StoredLetter) -> String {
        l.pageCount >= 2 ? "TWO PAGES" : "ONE PAGE"
    }

    private func sheet(_ l: StoredLetter) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Postmark
            HStack {
                Spacer()
                Postmark(city: l.postmarkCity, date: l.postmarkDate, time: l.postmarkTime)
            }
            Kicker(text: l.correspondentName, color: DS.Palette.neutral600, size: 9, tracking: 2.0)
            Text(l.title).font(Typeface.heading(29, weight: .medium)).frame(maxWidth: 260, alignment: .leading)
                .padding(.top, DS.Space.s2)
            AccentRule(width: 34).padding(.vertical, DS.Space.s4)

            // Body
            let pages = l.pages.isEmpty ? [""] : l.pages
            let idx = min(page, pages.count) - 1
            if page == 2, l.enclosureCaption != nil {
                HStack(alignment: .top, spacing: 14) {
                    Plate(width: 104, height: 78, image: l.enclosure.flatMap { UIImage(data: $0) }.map { Image(uiImage: $0) })
                    Text(l.enclosureCaption ?? "").font(Typeface.body(13)).italic()
                        .foregroundStyle(DS.Palette.neutral600).padding(.top, 4)
                }
                .padding(.bottom, DS.Space.s4)
            }
            ProseText(pages[idx])

            if l.pageCount >= 2 {
                Hairline().padding(.top, DS.Space.s6)
                HStack {
                    Kicker(text: "Page \(page) of \(l.pageCount)", color: DS.Palette.neutral500, size: 9, tracking: 1.6)
                    Spacer()
                    Button { withAnimation { page = page == 1 ? 2 : 1 } } label: {
                        HStack(spacing: 5) {
                            Text(page == 1 ? "TURN THE PAGE" : "BACK A PAGE").font(Typeface.body(10)).tracking(1.3)
                            Image(systemName: page == 1 ? "chevron.right" : "chevron.left").font(.system(size: 10))
                        }
                        .foregroundStyle(DS.Palette.accent700).underline()
                    }.buttonStyle(.plain)
                }
                .padding(.top, DS.Space.s3)
            }
        }
        .padding(EdgeInsets(top: 28, leading: 25, bottom: 32, trailing: 25))
        .background(DS.Palette.paper)
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).stroke(DS.Palette.divider, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .shadow(color: Color(hex: 0x2D2B2B).opacity(0.14), radius: 1, x: 0, y: 1)
    }
}

/// Justified prose with hyphenation, paragraph spacing from the source text.
struct ProseText: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(text.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, para in
                Text(para)
                    .font(Typeface.body(15))
                    .foregroundStyle(DS.Palette.ink)
                    .lineSpacing(6)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// A round postmark, rotated slightly, stroked in accent.
struct Postmark: View {
    let city: String, date: String, time: String
    var body: some View {
        VStack(spacing: 1) {
            Text(city.uppercased()).font(Typeface.body(7)).tracking(1.0)
            Text(date.replacingOccurrences(of: "·", with: "·")).font(Typeface.heading(15, weight: .medium)).monospacedDigit()
            Text(time).font(Typeface.body(6.5)).monospacedDigit()
        }
        .foregroundStyle(DS.Palette.accent700)
        .frame(width: 62, height: 62)
        .overlay(Circle().stroke(DS.Palette.accent, lineWidth: 1))
        .rotationEffect(.degrees(-9))
    }
}
