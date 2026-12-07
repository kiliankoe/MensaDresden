import EmealKit
import SwiftUI
import os.log

struct MealListView: View {
  let canteen: Canteen
  @Binding var selectedMeal: Meal?

  @Environment(API.self) var api
  @Environment(Settings.self) var settings

  @State var showingDatePickerView = false
  @State var showingTranslationPrompt = false

  // Day offsets instead of dates, so the selection stays valid past midnight.
  @State private var selectedDay = 0

  private var isFavorite: Bool {
    settings.favoriteCanteens.contains(canteen.name)
  }

  private var hasChangedOpeningHours: Bool {
    !(canteen.openingHours?.changedHours.isEmpty ?? true)
  }

  var body: some View {
    VStack {
      Picker(
        "",
        selection: $selectedDay.animation()
      ) {
        Text(Date.relativeDayName(daysFromToday: 0))
          .tag(0)
        Text(Date.relativeDayName(daysFromToday: 1))
          .tag(1)
      }
      .pickerStyle(SegmentedPickerStyle())
      .padding(.leading, 20)
      .padding(.trailing, 20)
      .accessibilityIdentifier("meal-list.day-picker")

      // A single list instead of a pager, since the tab bar only minimizes for the outermost scroll view.
      MealList(
        canteen: canteen, date: selectedDay == 0 ? .today : .tomorrow, selection: $selectedMeal
      )
      // Each day starts at the top of its list.
      .id(selectedDay)
    }
    .navigationTitle(canteen.name)
    .toolbar {
      ToolbarItem {
        Button {
          showingDatePickerView.toggle()
        } label: {
          Label {
            Text("meal-list.other-days")
          } icon: {
            Image(systemName: hasChangedOpeningHours ? "calendar.badge" : "calendar")
              .symbolRenderingMode(hasChangedOpeningHours ? .multicolor : .monochrome)
          }
        }
        .accessibilityIdentifier("meal-list.calendar")
      }
      ToolbarItem {
        Button {
          settings.toggleFavorite(canteen: canteen.name)
        } label: {
          Label {
            Text("meal-list.favorite")
          } icon: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
          }
        }
        // Toolbars ignore foreground styles on their icons.
        .tint(isFavorite ? .red : nil)
        .accessibilityIdentifier("meal-list.favorite")
      }
    }
    .sheet(isPresented: $showingDatePickerView) {
      NavigationStack {
        DatePickerView(canteen: self.canteen)
      }
      // Is this a bug that this is necessary? Shouldn't the environment be global?
      .environment(self.api)
      .environment(self.settings)
      .tint(.green)
    }
    .onAppear {
      Logger.breadcrumb.info("Appear MealListView for \(canteen.name)")
      // Prompt user about translations on first meal list view
      if #available(iOS 18.0, *),
        TranslationService.shared.shouldTranslate,
        !TranslationService.shared.hasPromptedUser,
        settings.translateMeals
      {
        showingTranslationPrompt = true
      }
    }
    .alert("settings.translate-meals-prompt-title", isPresented: $showingTranslationPrompt) {
      Button("settings.translate-meals-prompt-enable") {
        TranslationService.shared.hasPromptedUser = true
        // The system will take care of the rest from here.
      }
      Button("settings.translate-meals-prompt-no-thanks") {
        TranslationService.shared.hasPromptedUser = true
        settings.translateMeals = false
      }
    } message: {
      Text("settings.translate-meals-prompt-message")
    }
  }
}

struct MealListView_Previews: PreviewProvider {
  static let settings = Settings()

  static var previews: some View {
    let settings = Settings()

    //        service.meals[1] = [
    //            Meal(id: 1, name: "Mahlzeit 1", notes: [], prices: Meal.Prices(students: 1.5, employees: 1.5), category: "Kategorie", image: Meal.placeholderImageURL, url: Meal.placeholderImageURL),
    //            Meal(id: 2, name: "Mahlzeit 2", notes: [], prices: Meal.Prices(students: 1.5, employees: 1.5), category: "Kategorie", image: Meal.placeholderImageURL, url: Meal.placeholderImageURL),
    //        ]

    return NavigationStack {
      MealListView(canteen: Canteen.example, selectedMeal: .constant(nil))
    }
    .environment(settings)
    .environment(API(settings: Settings()))
    .tint(.green)
  }
}
