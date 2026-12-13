import SwiftUI
import UIKit

enum Theme {
    /// メインカラー（Paceprint ブルー）
    static let accent = Color(red: 0.12, green: 0.63, blue: 1.0)
    static let background = Color.black
    static let card = Color.white.opacity(0.06)
    static let stroke = Color.white.opacity(0.09)
    static let secondary = Color.white.opacity(0.55)
    static let tertiary = Color.white.opacity(0.35)
    static let danger = Color(red: 1.0, green: 0.27, blue: 0.23)
}

extension Font {
    /// 数字用：細長く太いフォント
    static func metric(_ size: CGFloat, weight: Font.Weight = .black) -> Font {
        .system(size: size, weight: weight).width(.compressed).monospacedDigit()
    }

    /// 見出しラベル用：横に広いフォント
    static func caps(_ size: CGFloat = 11, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight).width(.expanded)
    }
}

enum Fmt {
    static func km(_ meters: Double) -> String {
        String(format: "%.2f", meters / 1000)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let t = max(0, Int(seconds))
        let h = t / 3600, m = (t % 3600) / 60, s = t % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }

    /// 5'12" の形式
    static func pace(_ secondsPerKm: Double?) -> String {
        guard let p = secondsPerKm, p.isFinite, p > 0, p < 60 * 60 else { return "-'--\"" }
        let t = Int(p.rounded())
        return String(format: "%d'%02d\"", t / 60, t % 60)
    }

    static func speed(_ kmh: Double) -> String {
        String(format: "%.1f", kmh)
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "yyyy/M/d(E) H:mm"
        return f
    }()

    private static let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy.MM.dd"
        return f
    }()

    static func date(_ d: Date) -> String { dateFormatter.string(from: d) }
    static func shortDate(_ d: Date) -> String { shortDateFormatter.string(from: d) }

    /// 朝ラン・夜ランなどのタイトル
    static func runTitle(_ d: Date) -> String {
        switch Calendar.current.component(.hour, from: d) {
        case 4..<10: return "モーニングラン"
        case 10..<15: return "デイラン"
        case 15..<18: return "イブニングラン"
        default: return "ナイトラン"
        }
    }
}

extension UIImage {
    /// 大きすぎる写真を縮小する（向きも正しく直る）
    func downscaled(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        let ratio = min(1, maxDimension / longest)
        let newSize = CGSize(width: (size.width * ratio).rounded(), height: (size.height * ratio).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
