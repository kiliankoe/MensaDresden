import EmealKit
import Foundation

/// Data access for the widgets and App Intents, which run without the app's `API`. Honors the app's fixture data
/// mode so screenshots and previews are stable.
nonisolated enum WidgetData {
  private static var usesFixtureData: Bool {
    UserDefaults.mensaDresdenGroup.string(forKey: "appDataMode") == AppDataMode.fixtures.rawValue
  }

  static func canteens() async throws -> [Canteen] {
    let canteens = usesFixtureData ? FixtureData.canteens : try await Canteen.all()
    UserDefaults.mensaDresdenGroup.set(
      Dictionary(
        canteens.map { (String($0.id), $0.name) }, uniquingKeysWith: { first, _ in first }),
      forKey: "widget.canteenNames"
    )
    return canteens
  }

  /// Names of all canteens by ID from the last successful `canteens()` call, so configured canteens can be shown
  /// without waiting for the network.
  static var cachedCanteenNames: [Int: String] {
    let names =
      UserDefaults.mensaDresdenGroup.dictionary(forKey: "widget.canteenNames") as? [String: String]
      ?? [:]
    return Dictionary(
      names.compactMap { key, name in Int(key).map { ($0, name) } },
      uniquingKeysWith: { first, _ in first })
  }

  static func meals(for canteenId: Int, on day: Date) async throws -> [Meal] {
    if usesFixtureData {
      return FixtureData.meals(for: canteenId)
    }
    return try await Meal.for(canteen: canteenId, on: day)
  }
}
