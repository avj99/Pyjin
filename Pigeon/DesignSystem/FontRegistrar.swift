import CoreText
import Foundation

/// Registers any `.ttf`/`.otf` faces bundled with the app (e.g. Cormorant
/// Garamond, Lora). A no-op until the OFL files are dropped into the target,
/// at which point `Typeface` picks them up automatically.
enum FontRegistrar {
    static func registerBundledFonts() {
        guard let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) else { return }
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        if let otf = Bundle.main.urls(forResourcesWithExtension: "otf", subdirectory: nil) {
            for url in otf { CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) }
        }
    }
}
