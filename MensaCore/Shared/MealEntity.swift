import AppIntents
import EmealKit

/// A meal as App Intents return it. Transient, since meals can't be looked up again by ID without their day.
struct MealEntity: TransientAppEntity {
  static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.meal")

  @Property(title: "intent.meal.name")
  var name: String

  @Property(title: "intent.canteen")
  var canteen: CanteenEntity

  @Property(title: "intent.meal.category")
  var category: String

  /// In the user's price type.
  @Property(title: "intent.meal.price")
  var price: Double?

  @Property(title: "intent.meal.vegetarian")
  var isVegetarian: Bool

  @Property(title: "intent.meal.vegan")
  var isVegan: Bool

  init() {}

  init(meal: Meal, canteen: CanteenEntity, priceType: Settings.PriceType) {
    name = meal.allergenStrippedTitle
    self.canteen = canteen
    category = meal.category
    price =
      switch priceType {
      case .student: meal.prices?.students
      case .employee: meal.prices?.employees
      }
    isVegan = meal.diet.contains(.vegan)
    isVegetarian = isVegan || meal.diet.contains(.vegetarian)
  }

  var displayRepresentation: DisplayRepresentation {
    DisplayRepresentation(title: "\(name)", subtitle: "\(canteen.name)")
  }

  /// The meals the user can still get that match their preferences, like the widget shows them.
  static func available(
    _ meals: [Meal], at canteen: CanteenEntity, preferences: MealPreferences,
    priceType: Settings.PriceType
  ) -> [MealEntity] {
    meals
      .filter { !($0.isSoldOut ?? false) && preferences.allows($0) }
      .map { MealEntity(meal: $0, canteen: canteen, priceType: priceType) }
  }
}
