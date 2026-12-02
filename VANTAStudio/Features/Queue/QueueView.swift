import SwiftUI

struct QueueView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Queue")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(VANTATheme.textPrimary)

                VANTACard {
                    VStack(spacing: 12) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.system(size: 30, weight: .light))
                            .foregroundStyle(VANTATheme.textTertiary)
                        Text("Nothing in the queue")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text("Imported videos will be available here when local processing is connected.")
                            .font(.system(size: 13))
                            .foregroundStyle(VANTATheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                }
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Queue")
        .navigationBarTitleDisplayMode(.inline)
    }
}
