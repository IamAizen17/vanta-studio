import SwiftUI

struct AIStudioView: View {
    private let tools: [(String, String, String, Color)] = [
        ("AI Upscaling", "Increase resolution with on-device inference.", "arrow.up.left.and.arrow.down.right", VANTATheme.cyan),
        ("Frame Interpolation", "Generate intermediate frames for smoother motion.", "square.stack.3d.forward.dottedline", VANTATheme.violet),
        ("Video Restoration", "Future tools for denoising and image cleanup.", "wand.and.stars", VANTATheme.blue)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("AI Studio")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("On-device enhancement tools.")
                        .font(.system(size: 14))
                        .foregroundStyle(VANTATheme.textSecondary)
                }

                ForEach(tools, id: \.0) { tool in
                    VANTACard {
                        HStack(spacing: 14) {
                            Image(systemName: tool.2)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(tool.3)
                                .frame(width: 48, height: 48)
                                .background(tool.3.opacity(0.13), in: RoundedRectangle(cornerRadius: 14))

                            VStack(alignment: .leading, spacing: 5) {
                                Text(tool.0)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(VANTATheme.textPrimary)
                                Text(tool.1)
                                    .font(.system(size: 12))
                                    .foregroundStyle(VANTATheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("PLANNED")
                                    .font(.system(size: 9, weight: .bold))
                                    .tracking(1)
                                    .foregroundStyle(VANTATheme.amber)
                                    .padding(.top, 3)
                            }

                            Spacer(minLength: 0)
                        }
                    }
                }

                Text("AI models will be downloaded and verified before use. Availability will depend on model licensing, device compatibility, memory and thermal limits.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("AI Studio")
        .navigationBarTitleDisplayMode(.inline)
    }
}
