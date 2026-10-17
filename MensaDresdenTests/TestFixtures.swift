import EmealKit
import Foundation

func makeMeal(id: Int = 1, notes: [String] = []) -> Meal {
  let url = URL(string: "https://example.com/meal/\(id)")!
  return Meal(
    id: id, name: "Meal \(id)", notes: notes, prices: nil, category: "Hauptgericht", image: url,
    url: url)
}

func makeCanteen(id: Int, name: String? = nil) -> Canteen {
  let url = URL(string: "https://example.com/canteen/\(id)")!
  return Canteen(
    id: id, name: name ?? "Canteen \(id)", city: "Dresden", address: "", coordinates: [], url: url,
    menu: url)
}

func makeTransaction(_ id: Int, date: Date, amount: Double) -> Transaction {
  Transaction(
    clientID: 1, id: id, transactionID: "tx\(id)", date: date, location: "", register: "",
    kind: amount < 0 ? .sale : .cardCharge, amount: amount, positions: [])
}

/// Runs `body` with a fresh, empty defaults suite that is removed afterwards.
func withTemporaryDefaults<T>(_ body: (UserDefaults) throws -> T) rethrows -> T {
  let name = "MensaDresdenTests.\(UUID().uuidString)"
  let defaults = UserDefaults(suiteName: name)!
  defer { defaults.removePersistentDomain(forName: name) }
  return try body(defaults)
}

/// Note texts in the format the Studentenwerk API uses, which EmealKit parses.
nonisolated enum Notes {
  static let vegan = "Menü ist vegan"
  static let vegetarian = "Menü ist vegetarisch"

  static func ingredient(_ ingredient: Ingredient) -> String {
    switch ingredient {
    case .pork: "Menü enthält Schweinefleisch"
    case .beef: "Menü enthält Rindfleisch"
    case .alcohol: "Menü enthält Alkohol"
    case .garlic: "Menü enthält Knoblauch"
    }
  }

  static func allergen(_ allergen: Allergen) -> String {
    "Enthält Allergen (\(allergen.rawValue))"
  }
}

/// Deterministic generator so randomized inputs are reproducible.
struct SeededGenerator: RandomNumberGenerator {
  var state: UInt64
  init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
