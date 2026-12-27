import SwiftUI

enum BeamTheme {
    static let background = Color(red: 0.067, green: 0.075, blue: 0.094)       // #111318
    static let surface = Color(red: 0.106, green: 0.122, blue: 0.149)          // #1B1F26
    static let surfaceElevated = Color(red: 0.145, green: 0.165, blue: 0.204)  // #252A34
    static let border = Color.white.opacity(0.08)
    static let accent = Color(red: 1.0, green: 0.40, blue: 0.0)                // #FF6600 BeamNG Orange
    static let accentSoft = Color(red: 1.0, green: 0.40, blue: 0.0).opacity(0.16)
    static let textPrimary = Color.white
    static let textSecondary = Color(white: 0.65)
    static let success = Color(red: 0.18, green: 0.80, blue: 0.44)
    static let warning = Color(red: 0.96, green: 0.72, blue: 0.15)
    static let danger = Color(red: 0.94, green: 0.27, blue: 0.27)

    static func color(for level: ValidationLevel) -> Color {
        switch level {
        case .fullPC: return success
        case .modOrAssetPack: return accent
        case .partial: return warning
        case .unknown: return danger
        }
    }

    static func color(for logLevel: LogLevel) -> Color {
        switch logLevel {
        case .info: return Color(red: 0.45, green: 0.72, blue: 1.0)
        case .success: return success
        case .warning: return warning
        case .error: return danger
        }
    }
}

struct BeamCardModifier: ViewModifier {
    var highlighted: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(BeamTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(highlighted ? BeamTheme.accent.opacity(0.7) : BeamTheme.border, lineWidth: highlighted ? 1.5 : 1)
            )
    }
}

extension View {
    func beamCard(highlighted: Bool = false) -> some View {
        modifier(BeamCardModifier(highlighted: highlighted))
    }
}
