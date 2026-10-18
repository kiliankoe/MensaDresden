import EmealKit
import SwiftUI

struct CanteenListView: View {
  @Environment(API.self) var api
  @Environment(Settings.self) var settings
  @Environment(LocationManager.self) var locationManager

  var filteredCanteens: LoadingResult<[Canteen]> {
    return api.canteens
  }

  func sort(canteens: [Canteen]) -> [Canteen] {
    let favorites = canteens.filter { settings.favoriteCanteens.contains($0.name) }
    var nonFavorites = canteens.filter { !settings.favoriteCanteens.contains($0.name) }

    let sortedFavorites = favorites.sorted { (lhs, rhs) in
      // Force Unwrap should be safe here, since the list was just filtered based on favorites.
      settings.favoriteCanteens.firstIndex(of: lhs.name)! < settings.favoriteCanteens.firstIndex(
        of: rhs.name)!
    }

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
    NavigationStack {
      List {
        LoadingListView(
          result: filteredCanteens,
          noDataMessage: "canteens.no-data",
          retryAction: { Task { await self.api.loadCanteens() } },
          showRetryOnNoData: true,
          listView: { canteens in
            ForEach(self.sort(canteens: canteens)) { canteen in
              NavigationLink(destination: MealListView(canteen: canteen)) {
                HStack {
                  Text(canteen.name)
                  if settings.favoriteCanteens.contains(canteen.name) {
                    Spacer()
                    Image(systemName: "heart.fill")
                      .foregroundStyle(.red)
                  }
                }
              }
            }
          }
        )

        NavigationLink(destination: SettingsView()) {
          Text("settings.nav")
        }
      }
      .navigationTitle("canteens.nav")
    }
  }
}

struct ContentView_Previews: PreviewProvider {
  static var previews: some View {
    let settings = Settings()

    return CanteenListView()
      .environment(settings)
      .environment(API(settings: Settings()))
  }
}
