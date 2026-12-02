import SwiftUI
import UIKit

struct MediaThumbnailView: View {
    let media: ImportedMedia
    var size: CGFloat = 48

    @State private var thumbnail: UIImage?

    var body: some View {
        ZStack {
            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(VANTATheme.surfaceRaised)

                Image(systemName: "film")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(VANTATheme.cyan)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .accessibilityHidden(true)
        .task(id: media.id) {
            thumbnail = nil

            do {
                let thumbnailURL = try await MediaInspector.shared.thumbnail(for: media)
                guard !Task.isCancelled else { return }
                thumbnail = UIImage(contentsOfFile: thumbnailURL.path)
            } catch is CancellationError {
                return
            } catch {
                thumbnail = nil
            }
        }
    }
}
