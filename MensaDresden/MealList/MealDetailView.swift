import EmealKit
import SwiftUI
@preconcurrency import Translation
import Zoomable
import os.log

struct MealDetailContainerView: View {
  let meal: Meal

  @Environment(Settings.self) var settings

  var passesFilters: Bool {
    settings.mealPreferences.allows(meal)
  }

  var body: some View {
    MealDetailView(meal: meal, passesFilters: passesFilters)
  }
}

struct MealDetailView: View {
  let meal: Meal

  @State private var showingDetailView = false
  @State private var translatedText: String?

  @Environment(Settings.self) var settings

  let passesFilters: Bool

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 15) {
        ZStack(alignment: .bottomLeading) {
          if meal.imageIsPlaceholder {
            MealImage(meal: meal, contentMode: .fit)
          } else {
            Button {
              showingDetailView = true
            } label: {
              MealImage(meal: meal, contentMode: .fit)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(meal.allergenStrippedTitle)
          }

          if settings.priceType == .student {
            PriceLabel(price: meal.prices?.students, shadow: 2)
              .padding(.bottom, 10)
          } else {
            PriceLabel(price: meal.prices?.employees, shadow: 2)
              .padding(.bottom, 10)
          }
        }

        HStack {
          if meal.isDinner {
            Image(systemName: "moon.fill")
              .font(.headline)
              .foregroundStyle(.yellow)
              .accessibilityLabel(Text("meal.dinner"))
          }
          Text(meal.category)
            .font(Font.headline.smallCaps())
            .foregroundStyle(.gray)

          Spacer()

          ForEach(meal.diet, id: \.self) { diet in
            Text(LocalizedStringKey(String(describing: diet)))
              .font(Font.headline.smallCaps())
              .bold()
              .foregroundStyle(.green)
              .lineLimit(1)
          }
        }
        .padding(.horizontal)

        VStack(alignment: .leading, spacing: 8) {
          Group {
            if #available(iOS 18.0, *), settings.translateMeals,
              TranslationService.shared.shouldTranslate
            {
              Text(translatedText ?? meal.allergenStrippedTitle)
                .font(.title)
                .translationTask(
                  TranslationSession.Configuration(
                    source: Locale.Language(identifier: "de"),
                    target: Locale.current.language
                  )
                ) { session in
                  // Awaited here instead of in a new task, so the translation ends with the view.
                  do {
                    let response = try await session.translate(meal.allergenStrippedTitle)
                    translatedText = response.targetText
                  } catch {
                    // Translation failed, keep original text
                  }
                }
            } else {
              Text(meal.allergenStrippedTitle)
                .font(.title)
            }
          }

          if meal.name != meal.allergenStrippedTitle {
            (Text("meal.original") + Text(verbatim: " \(meal.name)"))
              .foregroundStyle(.secondary)
          }
        }
        .padding(.horizontal)

        if !passesFilters {
          Text("meal.ingredient-warning")
            .font(.headline)
            .foregroundStyle(.red)
            .padding(.horizontal)
        }

        if meal.isSoldOut ?? false {
          Text("meal.sold-out-long")
            .font(.headline)
            .foregroundStyle(.orange)
            .padding(.horizontal)
        }

        HStack {
          ForEach(meal.ingredients, id: \.rawValue) { ingredient in
            Text(ingredient.emoji)
              .font(.system(size: 30))
              .accessibilityLabel(Text(LocalizedStringKey(ingredient.rawValue)))
          }
        }
        .padding(.horizontal)

        VStack(alignment: .leading) {
          ForEach(meal.notes, id: \.self) { note in
            Text(note)
              .font(.caption)
          }
        }.padding(.horizontal)

        FeedbackButton(meal: meal)
          .padding([.bottom, .horizontal])
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ShareLink(item: meal.url, subject: Text(meal.allergenStrippedTitle))
    }
    .sheet(isPresented: $showingDetailView) {
      ZoomableMealImage(url: meal.image, title: meal.allergenStrippedTitle)
    }
    .onAppear {
      Logger.breadcrumb.info("Appear MealDetailView for \(meal.id) \(meal.allergenStrippedTitle)")
    }
  }
}

/// Swiped down to close. Zoomable only pans while zoomed in, so it doesn't block that swipe.
private struct ZoomableMealImage: View {
  let url: URL
  let title: String

  var body: some View {
    AsyncImage(url: url) { phase in
      switch phase {
      case .success(let image):
        // Applied to the loaded image, since Zoomable measures its content once on appear.
        image
          .resizable()
          .scaledToFit()
          .zoomable()
          .accessibilityLabel(title)
          .accessibilityIgnoresInvertColors()
      case .failure:
        Image(systemName: "photo")
          .font(.largeTitle)
          .foregroundStyle(.secondary)
      default:
        ProgressView()
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .presentationBackground(.black)
    .presentationDragIndicator(.visible)
    // Keeps the spinner and drag indicator visible on the black background.
    .environment(\.colorScheme, .dark)
  }
}

struct FeedbackButton: View {
  var meal: Meal

  var feedbackURL: URL {
    URL(
      string:
        "https://www.studentenwerk-dresden.de/kontakt.html?bereich=mensen&page=mensen_luk&thema=luk&eid=\(meal.id)"
    )!
  }

  @State private var showingSafariView = false

  var body: some View {
    Button {
      showingSafariView.toggle()
    } label: {
      HStack {
        Spacer()

        VStack(alignment: .center, spacing: 3) {
          Label("meal.rate-title", systemImage: "hand.thumbsup.fill")
            .font(.headline)
          Text("meal.rate-description")
            .font(.caption)
        }
        .foregroundStyle(.white)

        Spacer()
      }
      .padding(8)
      .background(
        RoundedRectangle(cornerRadius: 8)
          .foregroundStyle(Color.emealGreen)
      )
    }
    .sheet(isPresented: $showingSafariView) {
      SafariView(url: feedbackURL)
    }
  }
}

struct MealDetailView_Previews: PreviewProvider {
  static var previews: some View {
    NavigationStack {
      MealDetailContainerView(meal: Meal.examples[0])
        .environment(Settings())
    }
    .tint(.green)
  }
}
