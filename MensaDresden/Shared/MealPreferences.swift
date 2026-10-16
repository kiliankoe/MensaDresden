import Foundation
import EmealKit

enum DietType: String, CaseIterable, Identifiable {
    case all
    case vegetarian
    case vegan

    var id: String {
        self.rawValue
    }
}

/// The user's diet and ingredient/allergen blocklist, readable without `Settings` so the widgets can use it.
struct MealPreferences: Equatable {
    var diet: DietType
    var unwantedIngredients: [Ingredient]
    var unwantedAllergens: [Allergen]

    init(diet: DietType = .all, unwantedIngredients: [Ingredient] = [], unwantedAllergens: [Allergen] = []) {
        self.diet = diet
        self.unwantedIngredients = unwantedIngredients
        self.unwantedAllergens = unwantedAllergens
    }

    init(defaults: UserDefaults) {
        self.diet = defaults.string(forKey: "userDiet").flatMap(DietType.init(rawValue:)) ?? .all
        self.unwantedIngredients = (defaults.array(forKey: "ingredientBlacklist") as? [String])?
            .compactMap(Ingredient.init(rawValue:)) ?? []
        self.unwantedAllergens = (defaults.array(forKey: "allergenBlacklist") as? [String])?
            .compactMap(Allergen.init(rawValue:)) ?? []
    }

    func allows(_ meal: Meal) -> Bool {
        switch diet {
        case .all:
            break
        case .vegetarian:
            guard meal.diet.contains(.vegetarian) || meal.diet.contains(.vegan) else { return false }
        case .vegan:
            guard meal.diet.contains(.vegan) else { return false }
        }
        return !meal.contains(unwantedIngredients: unwantedIngredients, unwantedAllergens: unwantedAllergens)
    }
}
