import SwiftUI

enum Accent: String, CaseIterable, Identifiable {
    case blue, indigo, teal, purple, pink, graphite

    var id: String { rawValue }

    var primaryHex: String {
        switch self {
        case .blue: return "#0A84FF"
        case .indigo: return "#5E5CE6"
        case .teal: return "#30B0C7"
        case .purple: return "#BF5AF2"
        case .pink: return "#FF375F"
        case .graphite: return "#1C1C1E"
        }
    }

    var secondaryHex: String {
        switch self {
        case .blue: return "#409CFF"
        case .indigo: return "#7D7BF0"
        case .teal: return "#64D2FF"
        case .purple: return "#DA8FFF"
        case .pink: return "#FF6482"
        case .graphite: return "#48484A"
        }
    }

    var displayName: String {
        switch self {
        case .blue: return "iOS Blue"
        case .indigo: return "Indigo"
        case .teal: return "Teal"
        case .purple: return "Purple"
        case .pink: return "Hot Pink"
        case .graphite: return "Graphite"
        }
    }
}

struct VPTheme {
    var dark: Bool
    var accent: Color
    var accent2: Color

    var bg: Color
    var bg2: Color
    var bg3: Color
    var card: Color
    var cardAlt: Color

    var text: Color
    var text2: Color
    var text3: Color
    var sep: Color

    var red: Color
    var green: Color
    var orange: Color
    var yellow: Color

    var glass: Color
    var glassBorder: Color

    static func make(dark: Bool, accent: Accent) -> VPTheme {
        let a = Color(hex: accent.primaryHex)
        let a2 = Color(hex: accent.secondaryHex)
        if dark {
            return VPTheme(
                dark: true,
                accent: a, accent2: a2,
                bg: .black,
                bg2: Color(hex: "#1C1C1E"),
                bg3: Color(hex: "#2C2C2E"),
                card: Color(hex: "#1C1C1E"),
                cardAlt: Color(hex: "#2C2C2E"),
                text: .white,
                text2: Color.white.opacity(0.6),
                text3: Color.white.opacity(0.3),
                sep: Color.white.opacity(0.12),
                red: Color(hex: "#FF453A"),
                green: Color(hex: "#30D158"),
                orange: Color(hex: "#FF9F0A"),
                yellow: Color(hex: "#FFD60A"),
                glass: Color.black.opacity(0.55),
                glassBorder: Color.white.opacity(0.08)
            )
        }
        return VPTheme(
            dark: false,
            accent: a, accent2: a2,
            bg: Color(hex: "#F2F2F7"),
            bg2: .white,
            bg3: .white,
            card: .white,
            cardAlt: Color(hex: "#F2F2F7"),
            text: .black,
            text2: Color.black.opacity(0.55),
            text3: Color.black.opacity(0.3),
            sep: Color.black.opacity(0.08),
            red: Color(hex: "#FF3B30"),
            green: Color(hex: "#34C759"),
            orange: Color(hex: "#FF9500"),
            yellow: Color(hex: "#FFCC00"),
            glass: Color.white.opacity(0.72),
            glassBorder: Color.black.opacity(0.06)
        )
    }

    func priorityColors(_ p: TaskPriority) -> (bg: Color, fg: Color) {
        switch p {
        case .high:   return (red.opacity(dark ? 0.18 : 0.12), red)
        case .medium: return (orange.opacity(dark ? 0.18 : 0.14), orange)
        case .low:    return (green.opacity(dark ? 0.18 : 0.14), green)
        }
    }
}

private struct VPThemeKey: EnvironmentKey {
    static let defaultValue: VPTheme = .make(dark: false, accent: .blue)
}

extension EnvironmentValues {
    var vpTheme: VPTheme {
        get { self[VPThemeKey.self] }
        set { self[VPThemeKey.self] = newValue }
    }
}

extension Color {
    init(hex: String) {
        var s = hex
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r, g, b, a: Double
        switch s.count {
        case 6:
            r = Double((v >> 16) & 0xff) / 255
            g = Double((v >> 8) & 0xff) / 255
            b = Double(v & 0xff) / 255
            a = 1
        case 8:
            r = Double((v >> 24) & 0xff) / 255
            g = Double((v >> 16) & 0xff) / 255
            b = Double((v >> 8) & 0xff) / 255
            a = Double(v & 0xff) / 255
        default:
            r = 0; g = 0; b = 0; a = 1
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

@MainActor
final class ThemeStore: ObservableObject {
    @Published var accent: Accent {
        didSet { UserDefaults.standard.set(accent.rawValue, forKey: "vp_accent") }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: "vp_accent") ?? Accent.blue.rawValue
        self.accent = Accent(rawValue: raw) ?? .blue
    }

    func theme(for scheme: ColorScheme) -> VPTheme {
        VPTheme.make(dark: scheme == .dark, accent: accent)
    }
}
