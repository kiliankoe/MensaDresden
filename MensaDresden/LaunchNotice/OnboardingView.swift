import EmealKit
import SwiftUI

/// Introduces the app and asks for the settings that change what the menus show.
struct OnboardingView: View {
  enum Page: Hashable {
    case canteens
    case meals
    case goodToKnow
  }

  @Environment(API.self) private var api
  @Environment(Settings.self) private var settings
  @Environment(\.dismiss) private var dismiss

  @State private var path: [Page] = []
  @State private var showingAutoloadDetails = false

  var body: some View {
    NavigationStack(path: $path) {
      welcome
        .navigationDestination(for: Page.self) { page in
          switch page {
          case .canteens:
            canteens
          case .meals:
            meals
          case .goodToKnow:
            goodToKnow
          }
        }
    }
    .sheet(isPresented: $showingAutoloadDetails) {
      SafariView(url: .autoloadInformation)
    }
  }

  private var skipButton: some ToolbarContent {
    ToolbarItem(placement: .topBarTrailing) {
      Button("skip") {
        dismiss()
      }
      .accessibilityIdentifier("onboarding.skip")
    }
  }

  private func continueButton(
    to page: Page, @ViewBuilder content: () -> some View
  ) -> some View {
    NoticePage(
      buttonTitle: "continue", buttonIdentifier: "onboarding.continue",
      action: { path.append(page) }, content: content
    )
    .toolbar { skipButton }
  }

  private var welcome: some View {
    continueButton(to: .canteens) {
      ScrollView {
        VStack(spacing: 16) {
          Image("Icon")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 120)
            .clipShape(.rect(cornerRadius: 26))
            .accessibilityHidden(true)
          Text("onboarding.welcome.title")
            .font(.largeTitle.bold())
            .accessibilityAddTraits(.isHeader)
          Text("onboarding.welcome.text")
            .font(.title3)
            .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding()
        .padding(.top, 32)
      }
    }
  }

  private var canteens: some View {
    continueButton(to: .meals) {
      LoadingListView(
        result: api.canteens,
        noDataMessage: "canteens.no-data",
        retryAction: { Task { await api.loadCanteens() } },
        showRetryOnNoData: true
      ) { canteens in
        List {
          Section {
            ForEach(canteens) { canteen in
              favoriteRow(canteen)
            }
          } header: {
            Text("onboarding.canteens.text")
              .font(.body)
              .textCase(nil)
              .padding(.bottom, 8)
          }
        }
      }
    }
    .navigationTitle("onboarding.canteens.title")
  }

  private func favoriteRow(_ canteen: Canteen) -> some View {
    let isFavorite = settings.favoriteCanteens.contains(canteen.name)
    return Button {
      settings.toggleFavorite(canteen: canteen.name)
    } label: {
      HStack {
        Text(canteen.name)
        Spacer()
        Image(systemName: isFavorite ? "heart.fill" : "heart")
          .foregroundStyle(isFavorite ? .red : .secondary)
          .accessibilityHidden(true)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isFavorite ? .isSelected : [])
  }

  private var meals: some View {
    continueButton(to: .goodToKnow) {
      Form {
        Section {
          PriceTypePicker()
        } header: {
          Text("onboarding.meals.text")
            .font(.body)
            .textCase(nil)
            .padding(.bottom, 8)
        }

        Section(header: Text("settings.user-diet")) {
          DietPicker()
        }

        Section {
          NavigationLink(destination: IngredientsAllergensSetting()) {
            Label {
              Text("settings.ingredients-allergens.title")
            } icon: {
              Image(systemName: "leaf")
            }
          }
        }
      }
    }
    .navigationTitle("onboarding.meals.title")
  }

  private var goodToKnow: some View {
    NoticePage(
      buttonTitle: "onboarding.get-started", buttonIdentifier: "onboarding.get-started",
      action: { dismiss() }
    ) {
      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          FeatureRow(
            systemImage: "creditcard", title: "tab.emeal", text: "onboarding.emeal.text")
          FeatureRow(
            systemImage: "arrow.triangle.2.circlepath", title: "onboarding.autoload.title",
            text: "onboarding.autoload.text"
          ) {
            Button("emeal.autoload-information") {
              showingAutoloadDetails = true
            }
            .padding(.top, 4)
          }
          FeatureRow(
            systemImage: "square.grid.2x2", title: "onboarding.widgets.title",
            text: "onboarding.widgets.text")
          FeatureRow(
            systemImage: "square.2.layers.3d", title: "onboarding.shortcuts.title",
            text: "onboarding.shortcuts.text")
        }
        .padding()
      }
    }
    .navigationTitle("onboarding.good-to-know.title")
  }
}

struct OnboardingView_Previews: PreviewProvider {
  static var previews: some View {
    let settings = Settings()
    OnboardingView()
      .environment(settings)
      .environment(API(settings: settings))
      .tint(.green)
  }
}
