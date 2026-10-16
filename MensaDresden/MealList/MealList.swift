import SwiftUI
import EmealKit
import SwiftyHolidays

struct MealList: View {
    @EnvironmentObject var api: API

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
            return String(format: NSLocalizedString("meals.holiday", comment: ""), holiday.name)
        }
        guard date.isWeekend else { return nil }
        guard date == .today || date == .tomorrow else { return nil }
        return NSLocalizedString("meals.weekend", comment: "")
    }

    var body: some View {
        LoadingListView(result: api.meals(for: canteen.id, on: date),
                        noDataMessage: noDataMessage,
                        noDataSubtitle: noDataSubtitle,
                        retryAction: {
                            Task { await self.api.loadMeals(for: self.canteen.id, on: self.date) }
                        },
                        listView: { meals in
                             List(meals) { meal in
                                 let row = NavigationLink(destination: MealDetailContainerView(meal: meal)) {
                                     MealCell(meal: meal)
                                 }
                                 // The day pager doesn't pass layout margins on, which leaves rows
                                 // flush against the sidebar in a split view. 20 matches the day picker.
                                 if #available(iOS 26.0, *) {
                                     row.listRowInsets(.horizontal, 20)
                                 } else {
                                     row
                                 }
                             }
                             .listStyle(PlainListStyle())
                             .accessibilityIdentifier("meal-list")
                             .refreshable {
                                 await api.loadMeals(for: canteen.id, on: date)
                             }
                        }
        )
    }
}

struct MealList_Previews: PreviewProvider {
    static var previews: some View {
        MealList(canteen: Canteen.example, date: Date())
    }
}
