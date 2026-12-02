import SwiftUI

private struct AITool: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
}

struct AIStudioView: View {
    private let tools = [
        AITool(id: "upscale", title: "AI Upscaling", detail: "Increase resolution with on-device inference.", symbol: "arrow.up.left.and.arrow.down.right", tint: VANTATheme.cyan),
        AITool(id: "interpolation", title: "Frame Interpolation", detail: "Generate intermediate frames for smoother motion.", symbol: "square.stack.3d.forward.dottedline", tint: VANTATheme.violet),
        AITool(id: "restoration", title: "Video Restoration", detail: "Future tools for denoising and image cleanup.", symbol: "wand.and.stars", tint: VANTATheme.blue)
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

                ForEach(tools) { tool in
                    VANTACard {
                        HStack(spacing: 14) {
                            Image(systemName: tool.symbol)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(tool.tint)
                                .frame(width: 48, height: 48)
                                .background(tool.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 14))

                            VStack(alignment: .leading, spacing: 5) {
                                Text(tool.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(VANTATheme.textPrimary)
                                Text(tool.detail)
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
