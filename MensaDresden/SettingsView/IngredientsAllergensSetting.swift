import EmealKit
import SwiftUI

struct IngredientsAllergensSetting: View {

  @Environment(Settings.self) var settings

  var body: some View {
    @Bindable var settings = settings
    Form {
      Text("settings.ingredients-description")
        .font(.caption)

      Section(header: Text("settings.user-diet")) {
        Picker("settings.user-diet", selection: $settings.userDiet) {
          ForEach(DietType.allCases) { dietType in
            Text(LocalizedStringKey(dietType.rawValue)).tag(dietType)
          }
        }
        .pickerStyle(SegmentedPickerStyle())
      }

      Section(header: Text("settings.ingredients")) {
        ForEach(Ingredient.allCases, id: \.self) { ingredient in
          Toggle(isOn: $settings.ingredientBlacklist.excludes(ingredient)) {
            Text(LocalizedStringKey(String(describing: ingredient)))
          }
        }
      }

      Section(header: Text("settings.allergens")) {
        ForEach(Allergen.allCases, id: \.self) { allergen in
          Toggle(isOn: $settings.allergenBlacklist.excludes(allergen)) {
            Text(LocalizedStringKey(String(describing: allergen)))
          }
        }
      }
    }
    .navigationTitle("settings.ingredients-allergens.title")
    .navigationBarTitleDisplayMode(.inline)
  }
}

struct IngredientsAllergensSetting_Previews: PreviewProvider {
  static var previews: some View {
    IngredientsAllergensSetting()
  }
}
