import SwiftUI
import SFSafeSymbols

struct AvatarView: View {
  let title: String
  let subtitle: String?
  let imageURL: URL?
  let diameter: CGFloat

  init(
    title: String,
    subtitle: String? = nil,
    imageURL: URL? = nil,
    diameter: CGFloat = 36
  ) {
    self.title = title
    self.subtitle = subtitle
    self.imageURL = imageURL
    self.diameter = diameter
  }

  var body: some View {
    if let imageURL {
      AsyncImage(url: imageURL) { phase in
        switch phase {
        case .success(let image):
          image
            .resizable()
            .scaledToFill()
        default:
          fallbackAvatar
        }
      }
      .frame(width: diameter, height: diameter)
      .clipShape(.circle)
    } else {
      fallbackAvatar
    }
  }

  private var fallbackAvatar: some View {
    Circle()
      .fill(LinearGradient(
        colors: [
          Color(uiColor: .secondarySystemFill),
          Color(uiColor: .tertiarySystemFill),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      ))
      .overlay {
        if let initial = displayInitial {
          Text(String(initial))
            .font(.headline.weight(.semibold))
            .foregroundStyle(.primary)
        } else {
          Image(systemSymbol: .personCropCircle)
            .foregroundStyle(.secondary)
        }
      }
      .frame(width: diameter, height: diameter)
  }

  private var displayInitial: Character? {
    let source = [title, subtitle]
      .compactMap { $0 }
      .joined(separator: " ")
      .trimmingCharacters(in: .whitespacesAndNewlines)

    return source.first
  }
}
