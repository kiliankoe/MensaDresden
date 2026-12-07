import AppIntents
import Foundation

enum MealDay: String, AppEnum {
  case today
  case tomorrow

  static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.day")
  static let caseDisplayRepresentations: [MealDay: DisplayRepresentation] = [
    .today: "intent.day.today",
    .tomorrow: "intent.day.tomorrow",
  ]

  func date(calendar: Calendar = .current) -> Date {
    let today = calendar.startOfDay(for: Date())
    switch self {
    case .today: return today
    case .tomorrow: return calendar.date(byAdding: .day, value: 1, to: today)!
    }
  }
}

/// Runs without opening the app, so automations can use it, e.g. for their own meal alerts.
struct GetMealsIntent: AppIntent {
  static let title: LocalizedStringResource = "intent.get-meals.title"
  static let description = IntentDescription("intent.get-meals.description")

  @Parameter(title: "intent.canteen")
  var canteen: CanteenEntity?

  @Parameter(title: "intent.day", default: .today)
  var day: MealDay

  func perform() async throws -> some IntentResult & ReturnsValue<[MealEntity]> & ProvidesDialog {
    let defaults = UserDefaults.mensaDresdenGroup
    let canteens: [CanteenEntity]
    if let canteen {
      canteens = [canteen]
    } else {
      let favorites = defaults.stringArray(forKey: "favoriteCanteens") ?? []
      // Without favorites there is nothing to fall back to, so Shortcuts asks for a canteen instead. Checked before
      // loading so it also asks while offline.
      guard !favorites.isEmpty else { throw $canteen.needsValueError() }
      canteens = CanteenSelection.resolve(
        configuredIDs: [], favoriteNames: favorites, canteens: try await WidgetData.canteens(),
        limit: .max
      ).map { CanteenEntity(id: $0.id, name: $0.name) }
      guard !canteens.isEmpty else { throw $canteen.needsValueError() }
    }

    let preferences = MealPreferences(defaults: defaults)
    let priceType = Settings.PriceType(defaults: defaults)
    let date = day.date()
    var hasMeals = false
    var hasMatchingMeals = false
    var meals: [MealEntity] = []
    for canteen in canteens {
      let canteenMeals = try await WidgetData.meals(for: canteen.id, on: date)
      hasMeals = hasMeals || !canteenMeals.isEmpty
      hasMatchingMeals = hasMatchingMeals || canteenMeals.contains(where: preferences.allows)
      meals += MealEntity.available(
        canteenMeals, at: canteen, preferences: preferences, priceType: priceType)
    }
    let dialog: IntentDialog
    if !hasMeals {
      dialog = day == .today ? "meals.no-meals-today" : "meals.no-meals-tomorrow"
    } else if !hasMatchingMeals {
      dialog = "widget.meals.no-matching-meals"
    } else if meals.isEmpty {
      dialog = "widget.meals.sold-out"
    } else {
      dialog = "\(summary(of: meals, at: canteens))"
    }
    return .result(value: meals, dialog: dialog)
  }

  /// One line per canteen with meals, e.g. "Alte Mensa: Pasta and Curry".
  private func summary(of meals: [MealEntity], at canteens: [CanteenEntity]) -> String {
    canteens.compactMap { canteen -> String? in
      let names = meals.filter { $0.canteen.id == canteen.id }.map(\.name)
      return names.isEmpty ? nil : "\(canteen.name): \(names.formatted(.list(type: .and)))"
    }
    .joined(separator: "\n")
  }
}
