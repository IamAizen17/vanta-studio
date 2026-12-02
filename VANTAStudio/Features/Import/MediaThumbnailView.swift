import SwiftUI
import UIKit

struct MediaThumbnailView: View {
    let media: ImportedMedia
    var size: CGFloat = 48

    @State private var thumbnail: UIImage?
    @State private var loadedMediaID: String?

    var body: some View {
        ZStack {
            if loadedMediaID == media.id, let thumbnail {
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
            loadedMediaID = nil
            let requestedID = media.id

            do {
                let thumbnailURL = try await MediaInspector.shared.thumbnail(for: media)
                try Task.checkCancellation()
                let image = UIImage(contentsOfFile: thumbnailURL.path)
                try Task.checkCancellation()
                guard requestedID == media.id else { return }
                thumbnail = image
                loadedMediaID = image == nil ? nil : requestedID
            } catch is CancellationError {
                return
            } catch {
                guard requestedID == media.id else { return }
                thumbnail = nil
                loadedMediaID = nil
            }
        }
    }
}
