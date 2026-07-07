import SwiftUI

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    static let notchBlack = Color(hex: 0x000000)
    static let panelBase = Color(hex: 0x0A0A0B)
    static let surfaceElevated = Color(hex: 0x1C1C1E)
    static let surfaceElevatedHover = Color(hex: 0x2C2C2E)
    static let textPrimary = Color(hex: 0xFFFFFF)
    static let textSecondary = Color(hex: 0xFFFFFF, alpha: 0.65)
    static let textTertiary = Color(hex: 0xFFFFFF, alpha: 0.40)
    static let hairline = Color(hex: 0xFFFFFF, alpha: 0.08)

    static let statusWorking = Color(hex: 0x3B82F6)
    static let statusWaitingUser = Color(hex: 0xF59E0B)
    static let statusWaitingApproval = Color(hex: 0xEF4444)
    static let statusFinished = Color(hex: 0x22C55E)
    static let statusExpired = Color(hex: 0xFFFFFF, alpha: 0.40)

    static let accentFallback = Color.surfaceElevated
}

extension ShapeStyle where Self == Color {
    static var notchBlack: Color { Color.notchBlack }
    static var panelBase: Color { Color.panelBase }
    static var surfaceElevated: Color { Color.surfaceElevated }
    static var surfaceElevatedHover: Color { Color.surfaceElevatedHover }
    static var textPrimary: Color { Color.textPrimary }
    static var textSecondary: Color { Color.textSecondary }
    static var textTertiary: Color { Color.textTertiary }
    static var hairline: Color { Color.hairline }
    static var statusWorking: Color { Color.statusWorking }
    static var statusWaitingUser: Color { Color.statusWaitingUser }
    static var statusWaitingApproval: Color { Color.statusWaitingApproval }
    static var statusFinished: Color { Color.statusFinished }
    static var statusExpired: Color { Color.statusExpired }
}
