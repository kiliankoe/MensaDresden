import EmealKit
import SwiftUI
import os.log

struct CustomDateMealListView: View {
  let canteen: Canteen
  var selectedDate: Date
  /// See `MealList.selection`.
  var selectedMeal: Binding<Meal?>? = nil

  var navigationTitle: String {
    selectedDate.formatted(date: .complete, time: .omitted)
  }

  var body: some View {
    MealList(canteen: canteen, date: selectedDate, selection: selectedMeal)
      .navigationTitle(Text(navigationTitle))
      .navigationBarTitleDisplayMode(.inline)
      .onAppear {
        Logger.breadcrumb.info("Appear CustomDateMealListView")
      }
  }
}

struct CustomDateMealListView_Previews: PreviewProvider {
  static let settings = Settings()

  static var previews: some View {
    //        service.meals[1] = [
    //            Meal(id: 1, name: "Mahlzeit 1", notes: [], prices: Meal.Prices(students: 1.5, employees: 1.5), category: "Kategorie", image: Meal.placeholderImageURL, url: Meal.placeholderImageURL),
    //            Meal(id: 2, name: "Mahlzeit 2", notes: [], prices: Meal.Prices(students: 1.5, employees: 1.5), category: "Kategorie", image: Meal.placeholderImageURL, url: Meal.placeholderImageURL),
    //        ]

    return NavigationStack {
      CustomDateMealListView(canteen: Canteen.example, selectedDate: Date())
    }
    .tint(.green)
  }
}
