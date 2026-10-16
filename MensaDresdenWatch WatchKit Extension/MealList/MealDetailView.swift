import SwiftUI
import EmealKit

struct MealDetailView: View {
    let meal: Meal

    @EnvironmentObject var settings: Settings

    var passesFilters: Bool {
        settings.mealPreferences.allows(meal)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                MealImage(meal: meal, contentMode: .fit)
            
                HStack {
                    ZStack(alignment: .bottomLeading) {
                        if settings.priceTypeIsStudent {
                            PriceLabel(price: meal.prices?.students, shadow: 2)
                        } else {
                            PriceLabel(price: meal.prices?.employees, shadow: 2)
                        }
                    }
                    
                    HStack {
                        ForEach(meal.ingredients, id: \.rawValue) { ingredient in
                            Text(ingredient.emoji)
                                .font(.system(size: 30))
                                .accessibility(label: Text(LocalizedStringKey(ingredient.rawValue)))
                        }
                    }
                    .padding(.horizontal)
                }
                
                ForEach(meal.diet, id: \.self) { diet in
                    Text(LocalizedStringKey(String(describing: diet)))
                        .font(Font.caption.smallCaps())
                        .bold()
                        .foregroundColor(.green)
                        .lineLimit(1)
                        .padding(.horizontal)
                }
                
                if meal.isDinner {
                    Image(systemName: "moon.fill")
                        .font(.headline)
                        .foregroundColor(.yellow)
                        .accessibility(label: Text("meal.dinner"))
                }

                Text(meal.allergenStrippedTitle)
                    .padding(.horizontal)

                if !passesFilters {
                    Text("meal.ingredient-warning")
                        .foregroundColor(.red)
                        .padding(.horizontal)
                }


                VStack(alignment: .leading) {
                    ForEach(meal.notes, id: \.self) { note in
                        Text(note)
                            .font(.caption)
                    }
                }.padding(.horizontal)
            }
        }.navigationTitle(meal.category.uppercased()).navigationBarTitleDisplayMode(.inline)
    }
}

struct MealDetailView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            EmptyView()
            MealDetailView(meal: Meal.examples[0])
                .environmentObject(Settings())
        }
        .accentColor(.green)
    }
}
