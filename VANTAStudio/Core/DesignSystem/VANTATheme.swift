import SwiftUI

enum VANTATheme {
    static let background = Color(red: 9.0 / 255.0, green: 13.0 / 255.0, blue: 20.0 / 255.0)
    static let backgroundSecondary = Color(red: 17.0 / 255.0, green: 25.0 / 255.0, blue: 35.0 / 255.0)
    static let surface = Color(red: 21.0 / 255.0, green: 30.0 / 255.0, blue: 41.0 / 255.0)
    static let surfaceRaised = Color(red: 27.0 / 255.0, green: 42.0 / 255.0, blue: 56.0 / 255.0)
    static let textPrimary = Color(red: 244.0 / 255.0, green: 247.0 / 255.0, blue: 250.0 / 255.0)
    static let textSecondary = Color(red: 165.0 / 255.0, green: 180.0 / 255.0, blue: 195.0 / 255.0)
    static let textTertiary = Color(red: 120.0 / 255.0, green: 138.0 / 255.0, blue: 155.0 / 255.0)
    static let cyan = Color(red: 101.0 / 255.0, green: 217.0 / 255.0, blue: 1.0)
    static let blue = Color(red: 86.0 / 255.0, green: 139.0 / 255.0, blue: 1.0)
    static let teal = Color(red: 98.0 / 255.0, green: 221.0 / 255.0, blue: 178.0 / 255.0)
    static let amber = Color(red: 1.0, green: 184.0 / 255.0, blue: 120.0 / 255.0)
    static let coral = Color(red: 1.0, green: 119.0 / 255.0, blue: 127.0 / 255.0)
    static let violet = Color(red: 185.0 / 255.0, green: 154.0 / 255.0, blue: 1.0)
    static let border = Color.white.opacity(0.08)

    static let pageInset: CGFloat = 20
    static let cardRadius: CGFloat = 20

    static let motionNavigation = Animation.spring(response: 0.36, dampingFraction: 0.92)
    static let motionDock = Animation.spring(response: 0.38, dampingFraction: 0.9)
    static let motionOnboarding = Animation.spring(response: 0.46, dampingFraction: 0.9)
    static let motionQuick = Animation.easeOut(duration: 0.2)
    static let motionBrandPulse = Animation.easeInOut(duration: 3.2).repeatForever(autoreverses: true)
    static let motionLogoOrbit = Animation.linear(duration: 14).repeatForever(autoreverses: false)
    static let motionAmbient = Animation.linear(duration: 18).repeatForever(autoreverses: false)
}

struct VANTACard<Content: View>: View {
    private let content: Content
    private let padding: CGFloat

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: VANTATheme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: VANTATheme.cardRadius, style: .continuous)
                    .stroke(VANTATheme.border, lineWidth: 1)
            }
    }
}

struct VANTASectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)

            Spacer()

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(VANTATheme.cyan)
            }
        }
    }
}
