import EmealKit
import Foundation
import Testing

struct MealEntityTests {
  private let canteen = CanteenEntity(id: 4, name: "Alte Mensa")

  @Test func keepsOnlyAvailableMealsThePreferencesAllow() {
    var soldOut = makeMeal(id: 3, notes: [Notes.vegan])
    soldOut.isSoldOut = true
    let meals = [makeMeal(id: 1, notes: [Notes.vegan]), makeMeal(id: 2), soldOut]
    let result = MealEntity.available(
      meals, at: canteen, preferences: MealPreferences(diet: .vegan), priceType: .student)
    #expect(result.map(\.name) == ["Meal 1"])
  }

  @Test(arguments: [(Settings.PriceType.student, 2.5), (.employee, 4.9)])
  func usesThePriceOfThePriceType(priceType: Settings.PriceType, price: Double) {
    var meal = makeMeal()
    meal.prices = Meal.Prices(students: 2.5, employees: 4.9)
    let result = MealEntity.available(
      [meal], at: canteen, preferences: MealPreferences(), priceType: priceType)
    #expect(result.map(\.price) == [price])
  }
}
