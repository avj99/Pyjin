import SwiftUI
import UIKit

/// A UITextView that draws Notes-style ruled lines behind the text, scrolling
/// with the content. Backs the compose sheet.
final class RuledTextView: UITextView {
    var ruleColor = UIColor.black.withAlphaComponent(0.10)
    var linePitch: CGFloat = 32
    var topOffset: CGFloat = 22

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { super.draw(rect); return }
        ctx.setStrokeColor(ruleColor.cgColor)
        ctx.setLineWidth(1)
        let maxY = max(bounds.height, contentSize.height)
        var y = topOffset + linePitch
        while y < maxY {
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: bounds.width, y: y))
            y += linePitch
        }
        ctx.strokePath()
        super.draw(rect)
    }
}

enum BlockStyle { case title, heading, body }

/// Bridges SwiftUI toolbar buttons to the underlying UITextView. Everything the
/// Notes editor can do on a letter lives here.
final class RichTextController: ObservableObject {
    weak var tv: RuledTextView?
    @Published var isEmpty = true
    @Published var characterCount = 0

    /// A single letter is one page. Notes has no fixed page, so we approximate a
    /// full written page of prose (~a page of 16pt text) and stop there.
    let maxCharacters = 2800
    var remaining: Int { max(0, maxCharacters - characterCount) }

    private var bodyFont: UIFont { UIFont(name: "Lora-Regular", size: 16) ?? UIFont(descriptor: .preferredFontDescriptor(withTextStyle: .body).withDesign(.serif) ?? .preferredFontDescriptor(withTextStyle: .body), size: 16) }

    func defaultTypingAttributes() -> [NSAttributedString.Key: Any] {
        let para = NSMutableParagraphStyle()
        para.minimumLineHeight = 32; para.maximumLineHeight = 32
        return [.font: bodyFont, .foregroundColor: UIColor(DS.Palette.ink), .paragraphStyle: para]
    }

    // MARK: Inline traits
    func toggleTrait(_ trait: UIFontDescriptor.SymbolicTraits) {
        guard let tv else { return }
        applyToSelection(tv) { attrs in
            let f = (attrs[.font] as? UIFont) ?? bodyFont
            var t = f.fontDescriptor.symbolicTraits
            if t.contains(trait) { t.remove(trait) } else { t.insert(trait) }
            if let d = f.fontDescriptor.withSymbolicTraits(t) {
                attrs[.font] = UIFont(descriptor: d, size: f.pointSize)
            }
        }
    }

    func toggleUnderline() {
        guard let tv else { return }
        applyToSelection(tv) { attrs in
            let on = (attrs[.underlineStyle] as? Int ?? 0) != 0
            attrs[.underlineStyle] = on ? 0 : NSUnderlineStyle.single.rawValue
        }
    }

    func toggleStrikethrough() {
        guard let tv else { return }
        applyToSelection(tv) { attrs in
            let on = (attrs[.strikethroughStyle] as? Int ?? 0) != 0
            attrs[.strikethroughStyle] = on ? 0 : NSUnderlineStyle.single.rawValue
        }
    }

    // MARK: Block style
    func setBlock(_ style: BlockStyle) {
        guard let tv else { return }
        let size: CGFloat = style == .title ? 26 : style == .heading ? 20 : 16
        let name = style == .body ? "Lora-Regular" : "CormorantGaramond-Medium"
        let font = UIFont(name: name, size: size) ?? UIFont(descriptor: (UIFontDescriptor.preferredFontDescriptor(withTextStyle: .body).withDesign(.serif) ?? .init()), size: size)
        applyToParagraph(tv) { attrs in attrs[.font] = font }
    }

    // MARK: Lists / checklist
    func insertBullet() { insertLinePrefix("•  ") }
    func insertChecklist() { insertLinePrefix("☐  ") }

    func insertNumbered() {
        guard let tv else { return }
        let ns = tv.textStorage.string as NSString
        let sel = tv.selectedRange
        let line = ns.lineRange(for: NSRange(location: sel.location, length: 0))
        var next = 1
        if line.location > 0 {
            let prev = ns.lineRange(for: NSRange(location: line.location - 1, length: 0))
            let prevText = ns.substring(with: prev).trimmingCharacters(in: .whitespacesAndNewlines)
            if let dot = prevText.firstIndex(of: "."), let n = Int(prevText[prevText.startIndex..<dot]) { next = n + 1 }
        }
        insertLinePrefix("\(next).  ")
    }

    private func insertLinePrefix(_ prefix: String) {
        guard let tv, let text = tv.textStorage.mutableCopy() as? NSMutableAttributedString else { return }
        let sel = tv.selectedRange
        let ns = text.string as NSString
        let lineStart = ns.lineRange(for: NSRange(location: sel.location, length: 0)).location
        let attrs = tv.typingAttributes
        text.insert(NSAttributedString(string: prefix, attributes: attrs), at: lineStart)
        tv.textStorage.setAttributedString(text)
        tv.selectedRange = NSRange(location: sel.location + (prefix as NSString).length, length: 0)
        refreshEmpty()
    }

    /// Toggle a ☐/☑ box if the user tapped one.
    func toggleCheckbox(at point: CGPoint) {
        guard let tv else { return }
        guard let pos = tv.closestPosition(to: point) else { return }
        let idx = tv.offset(from: tv.beginningOfDocument, to: pos)
        let ns = tv.textStorage.string as NSString
        guard idx < ns.length else { return }
        // scan the line for a box glyph
        let line = ns.lineRange(for: NSRange(location: idx, length: 0))
        for i in line.location..<min(line.location + 3, ns.length) {
            let ch = ns.substring(with: NSRange(location: i, length: 1))
            if ch == "☐" || ch == "☑" {
                let replacement = ch == "☐" ? "☑" : "☐"
                tv.textStorage.replaceCharacters(in: NSRange(location: i, length: 1),
                    with: NSAttributedString(string: replacement, attributes: tv.typingAttributes))
                return
            }
        }
    }

    // MARK: helpers
    private func applyToSelection(_ tv: RuledTextView, _ change: (inout [NSAttributedString.Key: Any]) -> Void) {
        let sel = tv.selectedRange
        if sel.length == 0 {
            var typing = tv.typingAttributes
            change(&typing)
            tv.typingAttributes = typing
            return
        }
        tv.textStorage.beginEditing()
        tv.textStorage.enumerateAttributes(in: sel, options: []) { attrs, range, _ in
            var m = attrs; change(&m)
            tv.textStorage.setAttributes(m, range: range)
        }
        tv.textStorage.endEditing()
    }

    private func applyToParagraph(_ tv: RuledTextView, _ change: (inout [NSAttributedString.Key: Any]) -> Void) {
        let ns = tv.textStorage.string as NSString
        let para = ns.lineRange(for: tv.selectedRange)
        if para.length == 0 { var t = tv.typingAttributes; change(&t); tv.typingAttributes = t; return }
        tv.textStorage.beginEditing()
        tv.textStorage.enumerateAttributes(in: para, options: []) { attrs, range, _ in
            var m = attrs; change(&m)
            tv.textStorage.setAttributes(m, range: range)
        }
        tv.textStorage.endEditing()
    }

    func refreshEmpty() {
        let len = tv?.textStorage.length ?? 0
        isEmpty = len == 0
        characterCount = len
    }
}

/// The Notes-style formatting bar that docks above the keyboard. Scrolls
/// horizontally so every control fits on a narrow screen; a Done button on the
/// right dismisses the keyboard to reveal the release footer.
final class FormattingAccessory: UIView {
    private let controller: RichTextController
    private weak var textView: UITextView?
    private let remainingLabel = UILabel()
    private let tint = UIColor(red: 0x60/255, green: 0x5D/255, blue: 0x5D/255, alpha: 1)

    init(controller: RichTextController, textView: UITextView) {
        self.controller = controller
        self.textView = textView
        super.init(frame: CGRect(x: 0, y: 0, width: 402, height: 48))
        autoresizingMask = .flexibleWidth
        backgroundColor = UIColor(red: 0xEA/255, green: 0xE9/255, blue: 0xE9/255, alpha: 1)
        build()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func build() {
        // top hairline
        let hair = UIView(); hair.backgroundColor = UIColor.black.withAlphaComponent(0.10)
        hair.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hair)

        // scrollable formatting controls
        let scroll = UIScrollView(); scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let stack = UIStackView(); stack.axis = .horizontal; stack.spacing = 2; stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack); addSubview(scroll)

        func icon(_ symbol: String, _ handler: @escaping () -> Void) -> UIButton {
            var cfg = UIButton.Configuration.plain()
            cfg.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .regular))
            cfg.baseForegroundColor = tint
            let b = UIButton(configuration: cfg, primaryAction: UIAction { _ in handler() })
            b.widthAnchor.constraint(equalToConstant: 42).isActive = true
            b.heightAnchor.constraint(equalToConstant: 44).isActive = true
            return b
        }
        func sep() -> UIView {
            let v = UIView(); v.backgroundColor = UIColor.black.withAlphaComponent(0.12)
            v.translatesAutoresizingMaskIntoConstraints = false
            v.widthAnchor.constraint(equalToConstant: 1).isActive = true
            v.heightAnchor.constraint(equalToConstant: 22).isActive = true
            return v
        }

        [
            icon("bold") { [weak self] in self?.controller.toggleTrait(.traitBold) },
            icon("italic") { [weak self] in self?.controller.toggleTrait(.traitItalic) },
            icon("underline") { [weak self] in self?.controller.toggleUnderline() },
            icon("strikethrough") { [weak self] in self?.controller.toggleStrikethrough() },
            sep(),
            icon("textformat.size.larger") { [weak self] in self?.controller.setBlock(.title) },
            icon("textformat.size") { [weak self] in self?.controller.setBlock(.heading) },
            icon("textformat") { [weak self] in self?.controller.setBlock(.body) },
            sep(),
            icon("list.bullet") { [weak self] in self?.controller.insertBullet() },
            icon("list.number") { [weak self] in self?.controller.insertNumbered() },
            icon("checklist") { [weak self] in self?.controller.insertChecklist() },
        ].forEach { stack.addArrangedSubview($0) }

        // right cluster: remaining count + Done
        remainingLabel.font = .systemFont(ofSize: 11)
        remainingLabel.textColor = UIColor(red: 0x9B/255, green: 0x97/255, blue: 0x97/255, alpha: 1)
        remainingLabel.translatesAutoresizingMaskIntoConstraints = false
        updateRemaining()

        var doneCfg = UIButton.Configuration.plain()
        doneCfg.title = "Done"
        doneCfg.baseForegroundColor = UIColor(red: 0x7D/255, green: 0x54/255, blue: 0x11/255, alpha: 1)
        doneCfg.attributedTitle = AttributedString("Done", attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 15)]))
        let done = UIButton(configuration: doneCfg, primaryAction: UIAction { [weak self] _ in self?.textView?.resignFirstResponder() })
        done.translatesAutoresizingMaskIntoConstraints = false

        addSubview(remainingLabel); addSubview(done)

        NSLayoutConstraint.activate([
            hair.topAnchor.constraint(equalTo: topAnchor),
            hair.leadingAnchor.constraint(equalTo: leadingAnchor),
            hair.trailingAnchor.constraint(equalTo: trailingAnchor),
            hair.heightAnchor.constraint(equalToConstant: 1),

            done.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            done.centerYAnchor.constraint(equalTo: centerYAnchor),
            remainingLabel.trailingAnchor.constraint(equalTo: done.leadingAnchor, constant: -10),
            remainingLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            scroll.trailingAnchor.constraint(equalTo: remainingLabel.leadingAnchor, constant: -8),
            scroll.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor),

            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
        ])
    }

    func updateRemaining() { remainingLabel.text = "\(controller.remaining)" }

    override var intrinsicContentSize: CGSize { CGSize(width: UIView.noIntrinsicMetric, height: 48) }
}

/// SwiftUI wrapper.
struct RichTextView: UIViewRepresentable {
    @ObservedObject var controller: RichTextController
    var placeholder: String

    func makeUIView(context: Context) -> RuledTextView {
        let tv = RuledTextView()
        tv.backgroundColor = .clear
        tv.textContainerInset = UIEdgeInsets(top: 22, left: 4, bottom: 40, right: 4)
        tv.contentInsetAdjustmentBehavior = .never
        tv.typingAttributes = controller.defaultTypingAttributes()
        tv.delegate = context.coordinator
        tv.alwaysBounceVertical = true
        controller.tv = tv
        context.coordinator.textView = tv

        NotificationCenter.default.addObserver(context.coordinator,
            selector: #selector(Coordinator.keyboardChanged(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification, object: nil)

        // Tap to toggle checklist boxes — must not steal focus from the text view.
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = context.coordinator
        tv.addGestureRecognizer(tap)

        // The formatting bar rides above the keyboard (like Notes) and slides
        // up/down with it.
        let accessory = FormattingAccessory(controller: controller, textView: tv)
        tv.inputAccessoryView = accessory
        context.coordinator.accessory = accessory

        context.coordinator.applyPlaceholder(tv, placeholder)
        return tv
    }

    func updateUIView(_ tv: RuledTextView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(controller: controller, placeholder: placeholder) }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        let controller: RichTextController
        let placeholder: String
        weak var accessory: FormattingAccessory?
        weak var textView: RuledTextView?
        private var showingPlaceholder = false

        @objc func keyboardChanged(_ note: Notification) {
            guard let tv = textView,
                  let frameValue = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue,
                  let window = tv.window else { return }
            let kbFrame = window.convert(frameValue.cgRectValue, from: nil)
            let tvFrame = tv.convert(tv.bounds, to: window)
            let overlap = max(0, tvFrame.maxY - kbFrame.minY)
            tv.contentInset.bottom = overlap
            tv.verticalScrollIndicatorInsets.bottom = overlap
            if tv.isFirstResponder { tv.scrollRangeToVisible(tv.selectedRange) }
        }

        deinit { NotificationCenter.default.removeObserver(self) }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        init(controller: RichTextController, placeholder: String) {
            self.controller = controller; self.placeholder = placeholder
        }

        func applyPlaceholder(_ tv: RuledTextView, _ text: String) {
            if tv.textStorage.length == 0 {
                showingPlaceholder = true
                var attrs = controller.defaultTypingAttributes()
                attrs[.foregroundColor] = UIColor(DS.Palette.ink).withAlphaComponent(0.35)
                tv.attributedText = NSAttributedString(string: text, attributes: attrs)
            }
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            if showingPlaceholder {
                showingPlaceholder = false
                textView.attributedText = NSAttributedString(string: "", attributes: controller.defaultTypingAttributes())
                textView.typingAttributes = controller.defaultTypingAttributes()
            }
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            // Allow deletions/replacements; cap growth at one page. Applies to
            // typing, paste and dictation alike.
            let current = textView.textStorage.length
            let newLength = current - range.length + (text as NSString).length
            return newLength <= controller.maxCharacters
        }

        func textViewDidChange(_ textView: UITextView) {
            controller.refreshEmpty()
            accessory?.updateRemaining()
        }

        @objc func handleTap(_ g: UITapGestureRecognizer) {
            guard let tv = g.view as? RuledTextView, !showingPlaceholder else { return }
            controller.toggleCheckbox(at: g.location(in: tv))
        }
    }
}
