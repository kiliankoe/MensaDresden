import EmealKit
import SwiftUI
import SwiftyHolidays

struct MealList: View {
  @Environment(API.self) var api
  @Environment(\.scenePhase) private var scenePhase

  var canteen: Canteen
  var date: Date

  var noDataMessage: LocalizedStringKey {
    switch date {
    case .today:
      return "meals.no-meals-today"
    case .tomorrow:
      return "meals.no-meals-tomorrow"
    default:
      return "meals.no-meals-other"
    }
  }

  var noDataSubtitle: String? {
    if let holiday = date.getHoliday(in: .germany(state: .saxony)) {
      return String(format: String(localized: "meals.holiday"), holiday.name)
    }
    guard date.isWeekend else { return nil }
    guard date == .today || date == .tomorrow else { return nil }
    return String(localized: "meals.weekend")
  }

  var body: some View {
    LoadingListView(
      result: api.meals(for: canteen.id, on: date),
      noDataMessage: noDataMessage,
      noDataSubtitle: noDataSubtitle,
      retryAction: {
        Task { await self.api.loadMeals(for: self.canteen.id, on: self.date, force: true) }
      },
      listView: { meals in
        List(meals) { meal in
          NavigationLink(destination: MealDetailContainerView(meal: meal)) {
            MealCell(meal: meal)
          }
        }
        .listStyle(PlainListStyle())
        .accessibilityIdentifier("meal-list")
        .refreshable {
          await api.loadMeals(for: canteen.id, on: date, force: true)
        }
      }
    )
    .task(id: API.MealCacheKey(canteenId: canteen.id, date: date)) {
      await api.loadMeals(for: canteen.id, on: date)
    }
    // A list left open in the background is otherwise only reloaded when it appears again.
    .onChange(of: scenePhase) { _, phase in
      guard phase == .active else { return }
      Task { await api.loadMeals(for: canteen.id, on: date) }
    }
  }
}

struct MealList_Previews: PreviewProvider {
  static var previews: some View {
    MealList(canteen: Canteen.example, date: Date())
  }
}
