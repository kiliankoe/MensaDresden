import EmealKit
import SwiftUI
import os.log

struct CanteenListView: View {
  @Environment(API.self) var api
  @Environment(Settings.self) var settings
  @Environment(LocationManager.self) var locationManager

  enum Selection: Hashable {
    case weekOverview
    case canteen(id: Int)
  }

  /// What the menu column shows, so widgets can open a canteen.
  @Binding var selection: Selection?

  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  @State private var searchQuery = ""
  @State private var meal: Meal?
  @State private var columnVisibility = NavigationSplitViewVisibility.all
  @State private var compactColumn = NavigationSplitViewColumn.sidebar

  /// How many columns the system lays side by side, which it decides by width.
  @State private var fittingColumns = 1

  /// Opens a meal, or closes it with `nil`.
  private var shownMeal: Binding<Meal?> {
    Binding(
      get: { meal },
      set: { newValue in
        meal = newValue
        // Applied on every tap, since the user can show other columns while a meal is open.
        columnVisibility = preferredVisibility
        if newValue != nil {
          compactColumn = .detail
        } else if compactColumn == .detail {
          compactColumn = selection == nil ? .sidebar : .content
        }
      }
    )
  }

  /// Which columns to show where not all three fit. With room for two, the canteen list makes
  /// room once a canteen is picked. With room for one, a meal shows alone, as the menu would
  /// cover it.
  private var preferredVisibility: NavigationSplitViewVisibility {
    switch fittingColumns {
    case 3...: .all
    case 2: meal != nil || selection != nil ? .doubleColumn : .all
    default: meal != nil ? .detailOnly : .all
    }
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
    NavigationSplitView(columnVisibility: $columnVisibility, preferredCompactColumn: $compactColumn)
    {
      LoadingListView(
        result: filteredCanteens,
        noDataMessage: "canteens.no-data",
        retryAction: { Task { await self.api.loadCanteens() } },
        showRetryOnNoData: true,
        listView: { canteens in
          List(selection: $selection) {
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
    } content: {
      if let selection {
        content(for: selection)
          .id(selection)
      } else {
        ContentUnavailableView(
          "canteens.placeholder", systemImage: "takeoutbag.and.cup.and.straw"
        )
        .accessibilityIdentifier("canteens.placeholder")
      }
    } detail: {
      if let meal {
        MealDetailContainerView(meal: meal)
          .toolbar {
            // Compact widths push the meal, which brings a back button.
            if horizontalSizeClass == .regular {
              ToolbarItem(placement: .cancellationAction) {
                Button("close", systemImage: "xmark") {
                  shownMeal.wrappedValue = nil
                }
                .accessibilityIdentifier("meal-detail.close")
              }
            }
          }
      } else if selection != nil {
        ContentUnavailableView(
          "canteens.placeholder", systemImage: "takeoutbag.and.cup.and.straw"
        )
      }
    }
    .onGeometryChange(for: Int.self) {
      // Measured: an open iPhone Duo in portrait (669 points) fits one, an iPad in portrait
      // (834 points) two, and an iPad in landscape (1210 points) three.
      switch $0.size.width {
      case 1100...: 3
      case 700...: 2
      default: 1
      }
    } action: {
      fittingColumns = $0
    }
    .onChange(of: compactColumn) {
      // Going back from a meal on compact widths closes it.
      if horizontalSizeClass == .compact, compactColumn != .detail {
        meal = nil
      }
    }
    .onChange(of: preferredVisibility) {
      columnVisibility = preferredVisibility
    }
    .onChange(of: columnVisibility) {
      // The system hides the canteen list whenever a screen that fits fewer than three columns
      // lays out, e.g. at launch, and ignores changes until that pass is over.
      guard preferredVisibility == .all, columnVisibility != .all else { return }
      Task {
        try? await Task.sleep(for: .milliseconds(100))
        columnVisibility = preferredVisibility
      }
    }
    .onChange(of: selection) {
      shownMeal.wrappedValue = nil
      // Also closes a canteen list that was opened over the menu.
      columnVisibility = preferredVisibility
    }
    .onAppear {
      Logger.breadcrumb.info("Appear CanteenListView")
    }
  }

  @ViewBuilder
  private func content(for selection: Selection) -> some View {
    switch (api.canteens, selection) {
    case (.loading, _):
      ProgressView()
    case (.success(let canteens), .weekOverview):
      // Its own stack, so a day's menu pushes onto the overview instead of taking the meal's column.
      NavigationStack {
        WeekOverviewView(canteens: favorites(in: canteens), selectedMeal: shownMeal)
      }
    case (.success(let canteens), .canteen(let id)):
      if let canteen = canteens.first(where: { $0.id == id }) {
        MealListView(canteen: canteen, selectedMeal: shownMeal)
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

    return CanteenListView(selection: .constant(nil))
      .environment(settings)
      .environment(API(settings: Settings()))
  }
}
