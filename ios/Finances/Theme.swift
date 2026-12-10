import SwiftUI
import UIKit

/// "Green glass": the same tokens as the web dashboard (web/src/index.css).
/// A misty page, white cards with soft shadows and no borders, one deep
/// emerald accent, dark rounded icon tiles, big light soft-serif figures.
enum Theme {
    static let page = dyn(0xE4E8EA, 0x070908)
    static let frame = dyn(0xF6F7F7, 0x0E1210)
    static let card = dyn(0xFFFFFF, 0x161B19)
    static let inset = dyn(0xF0F2F1, 0x1F2522)
    static let hairline = dyn(0xE5E9E7, 0x29302C)
    static let baseline = dyn(0xC5CDC8, 0x3A433E)

    static let ink = dyn(0x111C17, 0xF1F5F3)
    static let ink2 = dyn(0x3B4641, 0xC6CFCA)
    static let ink3 = dyn(0x5B6560, 0x9AA59F)

    static let accent = dyn(0x0A7A55, 0x13845C)
    static let accentDeep = dyn(0x0A6E4D, 0x0E6447)
    static let accentSoft = dyn(0xE2F2EA, 0x15362A)
    static let accentText = dyn(0x0A7A55, 0x5AD19C)
    static let tile = dyn(0x1C2420, 0x2A322E)

    // Series, fixed order. Status colours are never used as a series.
    static let series1 = dyn(0x0A7A55, 0x1AA57A)
    static let series2 = dyn(0xEC6B2D, 0xFF8A52)
    static let series3 = dyn(0x2A78D6, 0x338CED)

    static let good = dyn(0x19A463, 0x3FBF86)
    static let goodText = dyn(0x0A7D46, 0x5AD19C)
    static let warning = dyn(0xFAB219, 0xFAB219)
    static let serious = dyn(0xEC6B2D, 0xFF8A52)
    static let critical = dyn(0xD92D3A, 0xFF6B73)

    static let cardRadius: CGFloat = 24

    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// The one font: Fraunces Soft (SIL OFL, see Fonts/OFL.txt), shipped in the app.
enum Cut: String {
    case light = "FrauncesSoft-Light"
    case regular = "FrauncesSoft-Regular"
    case medium = "FrauncesSoft-Medium"
    case semibold = "FrauncesSoft-SemiBold"
}

extension Font {
    /// Sizes follow Dynamic Type through `relativeTo`.
    static func fr(_ size: CGFloat, _ weight: Cut = .regular, relativeTo style: TextStyle = .body) -> Font {
        .custom(weight.rawValue, size: size, relativeTo: style)
    }
    static let display = fr(40, .light, relativeTo: .largeTitle)
    static let title = fr(17, .semibold, relativeTo: .headline)
    static let label = fr(14, .medium, relativeTo: .subheadline)
    static let meta = fr(13, .regular, relativeTo: .footnote)
}

// MARK: - Surfaces

struct CardStyle: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var padding: CGFloat = 20
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .shadow(color: .black.opacity(scheme == .dark ? 0.35 : 0.04), radius: 1, y: 1)
            .shadow(color: .black.opacity(scheme == .dark ? 0.4 : 0.08), radius: 14, y: 8)
    }
}

/// The one solid accent field on a screen.
struct AccentCardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(.white)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    Theme.accentDeep
                    RadialGradient(colors: [.white.opacity(0.18), .clear], center: .topTrailing,
                                   startRadius: 0, endRadius: 280)
                    RadialGradient(colors: [.black.opacity(0.2), .clear], center: .bottomLeading,
                                   startRadius: 0, endRadius: 260)
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            }
            .shadow(color: .black.opacity(0.12), radius: 14, y: 8)
    }
}

extension View {
    func card(padding: CGFloat = 20) -> some View { modifier(CardStyle(padding: padding)) }
    func accentCard() -> some View { modifier(AccentCardStyle()) }

    /// The frosted strip on the accent field.
    func glassStrip() -> some View {
        self.padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.18)))
    }
}

/// Soft green light behind everything, drawn in code: no image to ship.
struct Mist: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            Theme.page
            if scheme == .light {
                RadialGradient(colors: [Theme.accent.opacity(0.22), .clear], center: .topLeading,
                               startRadius: 0, endRadius: 520)
                RadialGradient(colors: [Theme.accent.opacity(0.16), .clear], center: .bottomTrailing,
                               startRadius: 0, endRadius: 460)
            }
        }
        .ignoresSafeArea()
    }
}

/// A dark rounded-square icon tile.
struct Tile: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(Theme.tile, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct Pill: View {
    enum Tone { case neutral, good, warning, critical }
    let text: String
    var symbol: String? = nil
    var tone: Tone = .neutral

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)) }
            Text(text).font(.fr(13, .medium, relativeTo: .footnote))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .foregroundStyle(fg)
        .background(bg, in: Capsule())
    }

    private var fg: Color {
        switch tone {
        case .neutral: Theme.ink2
        case .good: Theme.goodText
        case .warning: Theme.ink
        case .critical: Theme.critical
        }
    }
    private var bg: Color {
        switch tone {
        case .neutral: Theme.inset
        case .good: Theme.good.opacity(0.14)
        case .warning: Theme.warning.opacity(0.22)
        case .critical: Theme.critical.opacity(0.12)
        }
    }
}

/// The large light title at the top of each screen.
struct ScreenHeader: View {
    let title: String
    var meta: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.display)
                .tracking(-1)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            if let meta {
                Text(meta).font(.label).foregroundStyle(Theme.ink3).monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Formatting

enum Money {
    /// Every total is in the store's one base currency; set from the summary.
    static var currency = "USD"

    static func whole(_ v: Double?) -> String { format(v, digits: 0) }
    static func cents(_ v: Double?) -> String { format(v, digits: 2) }
    static func signed(_ v: Double?) -> String {
        guard let v else { return "—" }
        return (v > 0 ? "+" : "") + whole(v)
    }

    private static func format(_ v: Double?, digits: Int) -> String {
        guard let v, v.isFinite else { return "—" }
        return v.formatted(.currency(code: currency).precision(.fractionLength(digits))
            .locale(Locale(identifier: "en_US")))
    }
}

enum Dates {
    private static let iso: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }()
    private static func out(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.dateFormat = format
        f.locale = Locale(identifier: "en_US")
        f.timeZone = TimeZone(identifier: "UTC")
        return f
    }
    private static let day = out("MMM d, yyyy")
    private static let monthLong = out("MMM yyyy")
    private static let monthShort = out("MMM")

    static func parse(_ s: String?) -> Date? { s.flatMap { iso.date(from: String($0.prefix(10))) } }
    static func day(_ s: String?) -> String { parse(s).map(day.string) ?? "—" }
    /// "2026-11" -> "Nov 2026"
    static func month(_ ym: String) -> String { parse(ym + "-01").map(monthLong.string) ?? ym }
    static func monthShort(_ ym: String) -> String { parse(ym + "-01").map(monthShort.string) ?? ym }
    static func monthDate(_ ym: String) -> Date { parse(ym + "-01") ?? .distantPast }
}
