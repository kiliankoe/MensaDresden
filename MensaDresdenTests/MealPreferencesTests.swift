import EmealKit
import Foundation
import Testing

struct MealPreferencesTests {
    // MARK: Init

    @Test func defaultsToNoRestrictions() {
        let prefs = MealPreferences()
        #expect(prefs.diet == .all)
        #expect(prefs.unwantedIngredients.isEmpty)
        #expect(prefs.unwantedAllergens.isEmpty)
    }

    @Test func emptyUserDefaultsYieldDefaults() {
        withTemporaryDefaults { defaults in
            #expect(MealPreferences(defaults: defaults) == MealPreferences())
        }
    }

    @Test(arguments: DietType.allCases)
    func readsDietFromUserDefaults(diet: DietType) {
        withTemporaryDefaults { defaults in
            defaults.set(diet.rawValue, forKey: "userDiet")
            #expect(MealPreferences(defaults: defaults).diet == diet)
        }
    }

    @Test func unknownDietFallsBackToAll() {
        withTemporaryDefaults { defaults in
            defaults.set("pescetarian", forKey: "userDiet")
            #expect(MealPreferences(defaults: defaults).diet == .all)
        }
    }

    @Test func readsBlocklistsAndIgnoresUnknownValues() {
        withTemporaryDefaults { defaults in
            defaults.set(["pork", "unicorn", "garlic"], forKey: "ingredientBlacklist")
            defaults.set(["A", "Z", "G"], forKey: "allergenBlacklist")
            let prefs = MealPreferences(defaults: defaults)
            #expect(Set(prefs.unwantedIngredients) == [.pork, .garlic])
            #expect(Set(prefs.unwantedAllergens) == [.gluten, .lactose])
        }
    }

    @Test func readsEveryKnownRawValue() {
        withTemporaryDefaults { defaults in
            defaults.set(Ingredient.allCases.map(\.rawValue), forKey: "ingredientBlacklist")
            defaults.set(Allergen.allCases.map(\.rawValue), forKey: "allergenBlacklist")
            let prefs = MealPreferences(defaults: defaults)
            #expect(Set(prefs.unwantedIngredients) == Set(Ingredient.allCases))
            #expect(Set(prefs.unwantedAllergens) == Set(Allergen.allCases))
        }
    }

    // MARK: Diet

    /// Diet note of the meal (nil for none) and whether each user diet accepts it.
    @Test(arguments: [
        (nil as String?, DietType.all, true),
        (nil, .vegetarian, false),
        (nil, .vegan, false),
        (Notes.vegetarian, .all, true),
        (Notes.vegetarian, .vegetarian, true),
        (Notes.vegetarian, .vegan, false),
        (Notes.vegan, .all, true),
        (Notes.vegan, .vegetarian, true),
        (Notes.vegan, .vegan, true),
    ])
    func dietFilter(dietNote: String?, diet: DietType, allowed: Bool) {
        let meal = makeMeal(notes: [dietNote].compactMap { $0 } + ["Kein Hinweis"])
        #expect(MealPreferences(diet: diet).allows(meal) == allowed)
    }

    // MARK: Blocklists

    @Test(arguments: Ingredient.allCases.map(\.rawValue))
    func rejectsUnwantedIngredient(raw: String) {
        let ingredient = Ingredient(rawValue: raw)!
        let prefs = MealPreferences(unwantedIngredients: [ingredient])
        #expect(!prefs.allows(makeMeal(notes: [Notes.ingredient(ingredient)])))
    }

    @Test(arguments: Ingredient.allCases.map(\.rawValue))
    func acceptsMealWithoutUnwantedIngredient(raw: String) {
        let ingredient = Ingredient(rawValue: raw)!
        let others = Ingredient.allCases.filter { $0 != ingredient }
        let prefs = MealPreferences(unwantedIngredients: [ingredient])
        #expect(prefs.allows(makeMeal(notes: others.map(Notes.ingredient))))
    }

    @Test(arguments: Allergen.allCases.map(\.rawValue))
    func rejectsUnwantedAllergen(raw: String) {
        let allergen = Allergen(rawValue: raw)!
        let prefs = MealPreferences(unwantedAllergens: [allergen])
        #expect(!prefs.allows(makeMeal(notes: [Notes.allergen(allergen)])))
    }

    @Test(arguments: Allergen.allCases.map(\.rawValue))
    func acceptsMealWithoutUnwantedAllergen(raw: String) {
        let allergen = Allergen(rawValue: raw)!
        let others = Allergen.allCases.filter { $0 != allergen }
        let prefs = MealPreferences(unwantedAllergens: [allergen])
        #expect(prefs.allows(makeMeal(notes: others.map(Notes.allergen))))
    }

    @Test func oneUnwantedItemAmongSeveralIsEnoughToReject() {
        let prefs = MealPreferences(unwantedIngredients: [.beef, .alcohol], unwantedAllergens: [.nuts, .soy])
        #expect(!prefs.allows(makeMeal(notes: [Notes.ingredient(.alcohol)])))
        #expect(!prefs.allows(makeMeal(notes: [Notes.allergen(.soy)])))
        #expect(prefs.allows(makeMeal(notes: [Notes.ingredient(.pork), Notes.allergen(.gluten)])))
    }

    @Test func dietAndBlocklistMustBothPass() {
        let prefs = MealPreferences(diet: .vegan, unwantedAllergens: [.gluten])
        #expect(prefs.allows(makeMeal(notes: [Notes.vegan])))
        #expect(!prefs.allows(makeMeal(notes: [Notes.vegan, Notes.allergen(.gluten)])))
        #expect(!prefs.allows(makeMeal(notes: [Notes.vegetarian])))
    }

    @Test func ignoresSoldOutState() {
        var meal = makeMeal(notes: [Notes.vegan])
        meal.isSoldOut = true
        #expect(MealPreferences(diet: .vegan).allows(meal))
    }
}
