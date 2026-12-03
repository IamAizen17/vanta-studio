import SwiftUI

struct VANTABrandMotionMark: View {
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotation = 0.0
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(VANTATheme.cyan.opacity(0.2), lineWidth: 1)
                .scaleEffect(pulse ? 1.0 : 0.86)

            Circle()
                .trim(from: 0.08, to: 0.78)
                .stroke(
                    AngularGradient(
                        colors: [VANTATheme.cyan.opacity(0.05), VANTATheme.cyan, VANTATheme.blue.opacity(0.7)],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: max(1.2, size * 0.018), lineCap: .round)
                )
                .rotationEffect(.degrees(rotation))

            Image("VANTABrandMark")
                .resizable()
                .scaledToFit()
                .padding(size * 0.2)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous))
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) {
                rotation = 360
            }
            withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .accessibilityHidden(true)
    }
}

struct VANTABrandWordmark: View {
    var body: some View {
        HStack(spacing: 9) {
            VANTABrandMotionMark(size: 28)
            Text("Vanta Studio")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .tracking(0.15)
                .foregroundStyle(VANTATheme.textPrimary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vanta Studio")
    }
}
