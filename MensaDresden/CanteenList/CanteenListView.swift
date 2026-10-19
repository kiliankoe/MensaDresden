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

  /// What the detail column shows, so widgets can open a canteen.
  @Binding var selection: Selection?

  @State private var searchQuery = ""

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
    NavigationSplitView {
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
    } detail: {
      if let selection {
        // Each selection gets its own stack, so switching canteens drops pushed meals.
        NavigationStack {
          detail(for: selection)
        }
        .id(selection)
      } else {
        ContentUnavailableView(
          "canteens.placeholder", systemImage: "takeoutbag.and.cup.and.straw"
        )
        .accessibilityIdentifier("canteens.placeholder")
      }
    }
    .onAppear {
      Logger.breadcrumb.info("Appear CanteenListView")
    }
  }

  @ViewBuilder
  private func detail(for selection: Selection) -> some View {
    switch (api.canteens, selection) {
    case (.loading, _):
      ProgressView()
    case (.success(let canteens), .weekOverview):
      WeekOverviewView(canteens: favorites(in: canteens))
    case (.success(let canteens), .canteen(let id)):
      if let canteen = canteens.first(where: { $0.id == id }) {
        MealListView(canteen: canteen)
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
