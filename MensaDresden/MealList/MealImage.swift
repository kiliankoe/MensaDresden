import EmealKit
import SwiftUI

struct MealImage: View {
  var meal: Meal
  var width: CGFloat?
  var height: CGFloat?
  var contentMode: ContentMode

  @State private var loaded: (url: URL, image: UIImage)?

  private var image: UIImage? {
    if let loaded, loaded.url == meal.image {
      return loaded.image
    }
    // Bundled fixture images show right away, so screenshots never catch the placeholder.
    if meal.image.isFileURL {
      return UIImage(contentsOfFile: meal.image.path)
    }
    return nil
  }

  var placeholderImage: some View {
    Image("meal_placeholder")
      .resizable()
      .aspectRatio(contentMode: contentMode)
  }

  var loadingImage: some View {
    ZStack {
      Image("meal_sample")
        .resizable()
        .aspectRatio(contentMode: contentMode)
        .blur(radius: 5, opaque: true)
        .opacity(0.5)
        .frame(width: width, height: height)
      ProgressView()
    }
  }

  var body: some View {
    if meal.imageIsPlaceholder {
      ZStack {
        Color.gray.opacity(0.1)
        if let emoji = meal.emoji {
          Text(emoji)
            .font(.system(size: 80))
            .accessibilityIgnoresInvertColors()
        } else {
          placeholderImage
            .frame(width: 100)
        }
      }
      .frame(maxHeight: 150)
      .accessibilityHidden(true)
    } else {
      Group {
        if let image {
          Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: self.contentMode)
            .frame(width: self.width)
            .accessibilityIgnoresInvertColors()
        } else {
          placeholderImage
        }
      }
      .task(id: meal.image) {
        let url = meal.image
        guard loaded?.url != url else { return }
        loaded = nil
        // Pushing a meal on compact widths cancels this task without the view appearing again,
        // which leaves `AsyncImage` on its placeholder. An unstructured task isn't cancelled.
        let data = await Task { try? await URLSession.shared.data(from: url).0 }.value
        if let data, let image = UIImage(data: data) {
          loaded = (url, image)
        }
      }
    }
  }
}

struct MealImage_Previews: PreviewProvider {
  static var previews: some View {
    MealImage(
      meal: Meal.examples[0],
      width: 400,
      height: 300,
      contentMode: .fill
    )
    .padding()
    .previewLayout(.sizeThatFits)
  }
}
