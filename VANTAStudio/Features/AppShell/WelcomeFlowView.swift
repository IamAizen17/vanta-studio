import SwiftUI

private struct WelcomeStep: Identifiable {
    let id: Int
    let eyebrow: String
    let title: String
    let detail: String
    let symbol: String
    let points: [String]
}

struct WelcomeFlowView: View {
    let onComplete: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var currentStep = 0
    @State private var isArtworkVisible = false

    private let steps = [
        WelcomeStep(
            id: 0,
            eyebrow: "YOUR CREATOR WORKSPACE",
            title: "Welcome to VANTA STUDIO",
            detail: "Made by Toxxic Tech. A focused workspace for better video workflows, from inspection to export.",
            symbol: "aperture",
            points: ["A cleaner way to prepare video", "Built around your creative workflow"]
        ),
        WelcomeStep(
            id: 1,
            eyebrow: "WHAT YOU CAN DO",
            title: "Everything starts with your media",
            detail: "Bring in a video, review its details, choose a compression profile, then compare and export the result.",
            symbol: "film.stack",
            points: ["Review and organise local media", "Compress with NOVA profiles", "Compare output size and export"]
        ),
        WelcomeStep(
            id: 2,
            eyebrow: "YOUR PRIVACY",
            title: "Your media stays yours",
            detail: "Video inspection, compression and export run locally on your device. Your account connects to Vanta's backend for profile and account features; your video files are not uploaded.",
            symbol: "lock.shield",
            points: ["Photos access is controlled by iOS permissions", "Account and profile data sync through Vanta's backend", "Cloud rendering and AI processing are not enabled in this beta"]
        )
    ]

    private var isLandscape: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 9) {
                        VANTABrandMotionMark(size: 30)
                        Text("Vanta Studio")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(VANTATheme.textPrimary)
                    }
                    Spacer()
                    Text("INTRODUCTION")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundStyle(VANTATheme.textTertiary)
                }
                .padding(.horizontal, 24)
                .padding(.top, max(geometry.safeAreaInsets.top, 10) + (isLandscape ? 4 : 12))

                progressIndicator
                    .padding(.horizontal, 24)
                    .padding(.top, isLandscape ? 10 : 22)

                Spacer(minLength: isLandscape ? 4 : 18)

                stepContent
                    .frame(maxWidth: 560)
                    .padding(.horizontal, 28)
                    .id(currentStep)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))

                Spacer(minLength: isLandscape ? 4 : 18)

                VStack(spacing: 9) {
                    Button(action: advance) {
                        HStack(spacing: 10) {
                            Text(currentStep == steps.count - 1 ? "Start Optimizing" : "Next")
                                .font(.system(size: 15, weight: .bold))
                            Image(systemName: currentStep == steps.count - 1 ? "arrow.right" : "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(VANTATheme.background)
                        .frame(maxWidth: .infinity)
                        .frame(height: isLandscape ? 46 : 54)
                        .background(
                            LinearGradient(
                                colors: [VANTATheme.cyan, VANTATheme.blue],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(currentStep == steps.count - 1 ? "Opens the VANTA STUDIO workspace." : "Moves to the next introduction page.")

                    if !isLandscape {
                        Text("You can review app information and privacy details later in About.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(VANTATheme.textTertiary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: 560)
                .padding(.horizontal, 24)
                .padding(.bottom, max(geometry.safeAreaInsets.bottom, 8) + (isLandscape ? 4 : 12))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(VANTATheme.background.ignoresSafeArea())
        }
        .onAppear {
            guard !reduceMotion else { return }
            isArtworkVisible = true
        }
    }

    private var progressIndicator: some View {
        HStack(spacing: 7) {
            ForEach(steps) { step in
                GeometryReader { proxy in
                    Capsule()
                        .fill(step.id <= currentStep ? VANTATheme.cyan : VANTATheme.surfaceRaised)
                        .frame(width: proxy.size.width, height: 4)
                }
                .frame(height: 4)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Introduction page \(currentStep + 1) of \(steps.count)")
        .animation(reduceMotion ? nil : VANTATheme.motionQuick, value: currentStep)
    }

    private var stepContent: some View {
        VStack(alignment: .leading, spacing: isLandscape ? 10 : 22) {
            ZStack {
                Circle()
                    .fill(VANTATheme.cyan.opacity(0.08))
                    .frame(width: isLandscape ? 112 : 194, height: isLandscape ? 112 : 194)
                    .blur(radius: 24)
                Circle()
                    .stroke(VANTATheme.cyan.opacity(0.18), lineWidth: 1)
                    .frame(width: isLandscape ? 102 : 172, height: isLandscape ? 102 : 172)
                    .scaleEffect(isArtworkVisible ? 1.08 : 0.88)
                Circle()
                    .stroke(VANTATheme.blue.opacity(0.22), lineWidth: 1)
                    .frame(width: isLandscape ? 78 : 132, height: isLandscape ? 78 : 132)
                    .rotationEffect(.degrees(isArtworkVisible ? 28 : -28))
                if currentStep == 0 {
                    VANTABrandMotionMark(size: isLandscape ? 68 : 104)
                        .scaleEffect(isArtworkVisible ? 1 : 0.88)
                } else {
                    Image(systemName: steps[currentStep].symbol)
                        .font(.system(size: isLandscape ? 28 : 42, weight: .light))
                        .foregroundStyle(VANTATheme.cyan)
                        .scaleEffect(isArtworkVisible ? 1 : 0.82)
                        .shadow(color: VANTATheme.cyan.opacity(0.25), radius: 18)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: isLandscape ? 116 : 210)
            .animation(reduceMotion ? nil : .easeInOut(duration: 2.8).repeatForever(autoreverses: true), value: isArtworkVisible)

            VStack(alignment: .leading, spacing: 8) {
                Text(steps[currentStep].eyebrow)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundStyle(VANTATheme.cyan)
                Text(steps[currentStep].title)
                    .font(.system(size: isLandscape ? 23 : 29, weight: .bold, design: .rounded))
                    .tracking(-0.7)
                    .foregroundStyle(VANTATheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(steps[currentStep].detail)
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(steps[currentStep].points, id: \.self) { point in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(VANTATheme.teal)
                        Text(point)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(VANTATheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func advance() {
        guard currentStep < steps.count - 1 else {
            onComplete()
            return
        }
        withAnimation(reduceMotion ? nil : VANTATheme.motionOnboarding) {
            currentStep += 1
        }
    }
}
