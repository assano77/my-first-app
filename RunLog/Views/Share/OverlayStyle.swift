import SwiftUI

/// シェア画像・動画に重ねるステッカーの見た目
struct OverlayStyle: Hashable {
    var template: OverlayTemplate = .bold
    var color: OverlayColor = .brand
    var font: OverlayFont = .standard
    /// 数字・文字の大きさ（1.0 = 最大の標準サイズ。写真が主役になるよう少し小さめが初期値）
    var textScale: Double = 0.75

    static let textScaleRange: ClosedRange<Double> = 0.45...1.2
}

enum OverlayTemplate: String, CaseIterable, Identifiable {
    case bold, minimal, route, card, badge, stack, splits, weather, corner
    var id: String { rawValue }

    var title: String {
        switch self {
        case .bold: return "BOLD"
        case .minimal: return "MINIMAL"
        case .route: return "ROUTE"
        case .card: return "CARD"
        case .badge: return "BADGE"
        case .stack: return "STACK"
        case .splits: return "SPLITS"
        case .weather: return "WEATHER"
        case .corner: return "CORNER"
        }
    }
}

enum OverlayColor: String, CaseIterable, Identifiable {
    case brand, white, orange, pink, mint
    var id: String { rawValue }

    var color: Color {
        switch self {
        case .brand: return Theme.accent
        case .white: return .white
        case .orange: return Color(red: 1.0, green: 0.48, blue: 0.12)
        case .pink: return Color(red: 1.0, green: 0.33, blue: 0.6)
        case .mint: return Color(red: 0.35, green: 0.92, blue: 0.72)
        }
    }
}

enum OverlayFont: String, CaseIterable, Identifiable {
    case standard, rounded, serif, mono, din, futura, avenir, didot, typewriter
    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "スタンダード"
        case .rounded: return "ラウンド"
        case .serif: return "セリフ"
        case .mono: return "モノ"
        case .din: return "DIN"
        case .futura: return "フーツラ"
        case .avenir: return "アベニール"
        case .didot: return "ディドー"
        case .typewriter: return "タイプライター"
        }
    }

    /// 大きな数字・見出し用
    func display(_ size: CGFloat) -> Font {
        switch self {
        case .standard: return .system(size: size, weight: .black).width(.compressed)
        case .rounded: return .system(size: size, weight: .heavy, design: .rounded)
        case .serif: return .system(size: size, weight: .bold, design: .serif)
        case .mono: return .system(size: size, weight: .bold, design: .monospaced)
        case .din: return .custom("DINCondensed-Bold", fixedSize: size)
        case .futura: return .custom("Futura-CondensedExtraBold", fixedSize: size)
        case .avenir: return .custom("AvenirNextCondensed-Heavy", fixedSize: size)
        case .didot: return .custom("Didot-Bold", fixedSize: size)
        case .typewriter: return .custom("AmericanTypewriter-Bold", fixedSize: size)
        }
    }

    /// 小さな英字ラベル用
    func label(_ size: CGFloat) -> Font {
        switch self {
        case .standard: return .system(size: size, weight: .bold).width(.expanded)
        case .rounded: return .system(size: size, weight: .bold, design: .rounded)
        case .serif: return .system(size: size, weight: .semibold, design: .serif)
        case .mono: return .system(size: size, weight: .semibold, design: .monospaced)
        case .din: return .custom("DINAlternate-Bold", fixedSize: size)
        case .futura: return .custom("Futura-Medium", fixedSize: size)
        case .avenir: return .custom("AvenirNext-DemiBold", fixedSize: size)
        case .didot: return .custom("Didot", fixedSize: size)
        case .typewriter: return .custom("AmericanTypewriter", fixedSize: size)
        }
    }

    /// 日本語を含む文章用
    func text(_ size: CGFloat) -> Font {
        switch self {
        case .standard: return .system(size: size, weight: .semibold)
        case .rounded: return .system(size: size, weight: .semibold, design: .rounded)
        case .serif: return .system(size: size, weight: .semibold, design: .serif)
        case .mono: return .system(size: size, weight: .medium, design: .monospaced)
        default: return label(size)
        }
    }
}
