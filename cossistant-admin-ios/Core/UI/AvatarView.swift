import SwiftUI
import CossistantAdmin

struct AvatarView: View {
  let imageURL: URL?
  let seed: String
  let diameter: CGFloat

  init(
    title: String,
    subtitle: String? = nil,
    imageURL: URL? = nil,
    seed: String? = nil,
    diameter: CGFloat = 36
  ) {
    self.imageURL = imageURL
    self.seed = seed ?? Self.defaultSeed(title: title, subtitle: subtitle)
    self.diameter = diameter
  }

  var body: some View {
    if let imageURL {
      AsyncImage(url: imageURL, transaction: Transaction(animation: nil)) { phase in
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
      .contentShape(.circle)
    } else {
      fallbackAvatar
    }
  }

  private var fallbackAvatar: some View {
    let descriptor = DashboardIdentity.avatarFallback(seed: seed)
    let fillColor = Color(
      hue: descriptor.hue,
      saturation: descriptor.saturation,
      brightness: descriptor.brightness
    )

    return Circle()
      .fill(fillColor.gradient)
      .overlay {
        Text(descriptor.emoji)
          .font(.system(size: max(diameter * 0.52, 15)))
      }
      .frame(width: diameter, height: diameter)
  }

  private static func defaultSeed(title: String, subtitle: String?) -> String {
    return [title, subtitle]
      .compactMap { $0 }
      .joined(separator: " ")
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
