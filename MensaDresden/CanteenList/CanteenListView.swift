import EmealKit
import SwiftUI
import os.log

struct CanteenListView: View {
  @Environment(API.self) var api
  @Environment(Settings.self) var settings
  @Environment(LocationManager.self) var locationManager

  /// A screen pushed onto the canteen list.
  enum Selection: Hashable {
    case weekOverview
    case canteen(id: Int)
    /// A canteen's full menu for a day, opened from the week overview.
    case dayMenu(canteenID: Int, day: Date)
  }

  /// The screens on top of the canteen list, so widgets can open a canteen.
  @Binding var path: [Selection]

  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  @State private var searchQuery = ""
  @State private var meal: Meal?
  @State private var compactColumn = NavigationSplitViewColumn.sidebar

  /// Unknown until the first layout.
  @State private var width: Double?

  /// On narrow regular widths, e.g. an open iPhone Duo in portrait (669 points), the system
  /// lays the leading column over the meal instead of next to it. Those get the compact layout.
  private var sizeClass: UserInterfaceSizeClass? {
    if let width, width < 700 { .compact } else { horizontalSizeClass }
  }

  /// Opens a meal, or closes it with `nil`.
  private var shownMeal: Binding<Meal?> {
    Binding(
      get: { meal },
      set: { newValue in
        meal = newValue
        // Compact widths show one column at a time.
        compactColumn = newValue == nil ? .sidebar : .detail
      }
    )
  }

  var filteredCanteens: LoadingResult<[Canteen]> {
    switch api.canteens {
    case .success(let canteens):
      if searchQuery.isEmpty {
        return api.canteens
      }
      Logger.breadcrumb.info("Filtering canteens based on query: \(searchQuery)")
      let filtered =
        canteens
        .filter { canteen in
          if let possibleId = CanteenId.from(name: searchQuery) {
            return canteen.id == possibleId.rawValue
          }
          return canteen.name.localizedCaseInsensitiveContains(searchQuery)
            || canteen.address.localizedCaseInsensitiveContains(searchQuery)
        }
      return .success(filtered)
    default:
      return api.canteens
    }
  }

  /// Favorite canteens in the order they were favorited.
  func favorites(in canteens: [Canteen]) -> [Canteen] {
    canteens
      .filter { settings.favoriteCanteens.contains($0.name) }
      .sorted { (lhs, rhs) in
        // Force Unwrap should be safe here, since the list was just filtered based on favorites.
        settings.favoriteCanteens.firstIndex(of: lhs.name)!
          < settings.favoriteCanteens.firstIndex(of: rhs.name)!
      }
  }

  func sort(canteens: [Canteen]) -> [Canteen] {
    let sortedFavorites = favorites(in: canteens)
    var nonFavorites = canteens.filter { !settings.favoriteCanteens.contains($0.name) }

    // FIXME: The entire location handling here is utterly... ugh >.<
    switch settings.canteenSorting {
    case .alphabetical:
      nonFavorites.sort { $0.name < $1.name }
    case .distance:
      if let location = locationManager.lastLocation {
        nonFavorites.sort { lhs, rhs in
          guard let lhsLoc = lhs.location,
            let rhsLoc = rhs.location
          else {
            return lhs.name < rhs.name
          }
          let lhsDistance = location.distance(from: lhsLoc)
          let rhsDistance = location.distance(from: rhsLoc)
          return lhsDistance < rhsDistance
        }
      }
    default:
      break
    }

    return sortedFavorites + nonFavorites
  }

  var body: some View {
    NavigationSplitView(preferredCompactColumn: $compactColumn) {
      // Canteens and menus share the leading column, so the meal gets the larger one.
      NavigationStack(path: $path) {
        canteenList
          .navigationDestination(for: Selection.self) { selection in
            content(for: selection)
              // A deep link swaps the canteen in place, which would keep the picked day.
              .id(selection)
          }
      }
    } detail: {
      if let meal {
        MealDetailContainerView(meal: meal)
          .toolbar {
            // Compact widths push the meal, which brings a back button.
            if sizeClass == .regular {
              ToolbarItem(placement: .cancellationAction) {
                Button("close", systemImage: "xmark") {
                  shownMeal.wrappedValue = nil
                }
                .accessibilityIdentifier("meal-detail.close")
              }
            }
          }
      } else {
        ContentUnavailableView(
          "canteens.placeholder", systemImage: "takeoutbag.and.cup.and.straw"
        )
        .accessibilityIdentifier("canteens.placeholder")
      }
    }
    .navigationSplitViewStyle(.balanced)
    .environment(\.horizontalSizeClass, sizeClass)
    .onGeometryChange(for: Double.self) {
      $0.size.width
    } action: {
      width = $0
    }
    .onChange(of: compactColumn) {
      // Going back from a meal on compact widths closes it.
      if sizeClass == .compact, compactColumn != .detail {
        meal = nil
      }
    }
    .onChange(of: path) {
      shownMeal.wrappedValue = nil
    }
    .onAppear {
      Logger.breadcrumb.info("Appear CanteenListView")
    }
  }

  private var canteenList: some View {
    LoadingListView(
      result: filteredCanteens,
      noDataMessage: "canteens.no-data",
      retryAction: { Task { await self.api.loadCanteens() } },
      showRetryOnNoData: true,
      listView: { canteens in
        List {
          if searchQuery.isEmpty, !favorites(in: canteens).isEmpty {
            NavigationLink(value: Selection.weekOverview) {
              Label("week.title", systemImage: "calendar")
            }
            .accessibilityIdentifier("canteens.week-overview")
          }
          ForEach(self.sort(canteens: canteens)) { canteen in
            NavigationLink(value: Selection.canteen(id: canteen.id)) {
              CanteenCell(canteen: canteen)
            }
          }
        }
        .listStyle(PlainListStyle())
      }
    )
    .navigationTitle("canteens.nav")
    .toolbar {
      ToolbarItem {
        Menu(
          content: {
            Button(action: {
              settings.canteenSorting = .default
            }) {
              Label("default", systemImage: "list.bullet")
            }

            Button(action: {
              settings.canteenSorting = .distance
            }) {
              Label("distance", systemImage: "location")
            }

            Button(action: {
              settings.canteenSorting = .alphabetical
            }) {
              Label("alphabetical", systemImage: "abc")
            }
          },
          label: {
            Label("settings.canteen-sorting", systemImage: "arrow.up.arrow.down")
          }
        )
      }
    }
    .searchable(text: $searchQuery)
  }

  @ViewBuilder
  private func content(for selection: Selection) -> some View {
    switch (api.canteens, selection) {
    case (.loading, _):
      ProgressView()
    case (.success(let canteens), .weekOverview):
      WeekOverviewView(canteens: favorites(in: canteens), selectedMeal: shownMeal)
    case (.success(let canteens), .canteen(let id)):
      if let canteen = canteens.first(where: { $0.id == id }) {
        MealListView(canteen: canteen, selectedMeal: shownMeal)
      } else {
        Text("canteens.no-data")
      }
    case (.success(let canteens), .dayMenu(let id, let day)):
      if let canteen = canteens.first(where: { $0.id == id }) {
        CustomDateMealListView(canteen: canteen, selectedDate: day, selectedMeal: shownMeal)
      } else {
        Text("canteens.no-data")
      }
    case (.failure, _):
      // The canteen list shows the error with a retry button.
      Text("canteens.no-data")
    }
  }
}

struct ContentView_Previews: PreviewProvider {
  static var previews: some View {
    let settings = Settings()

    return CanteenListView(path: .constant([]))
      .environment(settings)
      .environment(API(settings: Settings()))
  }
}
