import SwiftUI
import EmealKit
import os.log

struct MealListView: View {
    @State var canteen: Canteen

    @EnvironmentObject var api: API
    @EnvironmentObject var settings: Settings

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
                Text(Formatter.stringForRelativeDate(offsetFromTodayBy: 0, context: .beginningOfSentence)).tag(0)
                Text(Formatter.stringForRelativeDate(offsetFromTodayBy: 1, context: .beginningOfSentence)).tag(1)
            }
            .pickerStyle(SegmentedPickerStyle())
            .padding(.leading, 20)
            .padding(.trailing, 20)
            .accessibilityIdentifier("meal-list.day-picker")

            TabView(selection: $selectedDay) {
                MealList(canteen: canteen, date: .today).tag(0)
                MealList(canteen: canteen, date: .tomorrow).tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .navigationTitle(canteen.name)
        .toolbar {
            ToolbarItem {
                Button {
                    showingDatePickerView.toggle()
                } label: {
                    Label {
                        Text(L10n.MealList.otherDays)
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
                        Text(L10n.MealList.favorite)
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
            .environmentObject(self.api)
            .environmentObject(self.settings)
            .accentColor(.green)
        }
        .onAppear {
            Logger.breadcrumb.info("Appear MealListView for \(canteen.name)")
            // Prompt user about translations on first meal list view
            if #available(iOS 18.0, *),
               TranslationService.shared.shouldTranslate,
               !TranslationService.shared.hasPromptedUser,
               settings.translateMeals {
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
            MealListView(canteen: Canteen.example)
        }
        .environmentObject(settings)
        .environmentObject(API())
        .accentColor(.green)
    }
}
