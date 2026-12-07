import EmealKit
import SwiftUI

struct MealImage: View {
  var meal: Meal
  var width: CGFloat?
  var height: CGFloat?
  var contentMode: ContentMode

  @State private var attempt = 0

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
      AsyncImage(url: meal.image) { phase in
        switch phase {
        case .success(let image):
          image
            .resizable()
            .aspectRatio(contentMode: self.contentMode)
            .frame(width: self.width)
            .accessibilityIgnoresInvertColors()
        case .failure(let error):
          placeholderImage
            .onAppear {
              // A push that rebuilds the view cancels the load, and the image doesn't retry itself.
              if (error as? URLError)?.code == .cancelled {
                attempt += 1
              }
            }
        case .empty:
          placeholderImage
        @unknown default:
          placeholderImage
        }
      }
      .id(attempt)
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
