import EmealKit
import SwiftUI
import os.log

/// The menus of the favorite canteens for the coming weekdays.
struct WeekOverviewView: View {
  let canteens: [Canteen]
  @Binding var selectedMeal: Meal?

  @Environment(API.self) var api

  @ScaledMetric private var cardWidth = 160.0

  private var days: [Date] {
    WeekOverview.days(from: Date(), calendar: Calendar(identifier: .gregorian))
  }

  var body: some View {
    Group {
      if canteens.isEmpty {
        // The last favorite can be removed while the overview is open.
        ContentUnavailableView("week.no-favorites", systemImage: "heart")
      } else {
        // Orientation instead of size class, since smaller iPhones stay compact in landscape.
        GeometryReader { geometry in
          if geometry.size.width > geometry.size.height {
            canteenSections(width: geometry.size.width)
          } else {
            daySections
          }
        }
        // The keyboard of the sidebar's search field would otherwise switch the layout.
        .ignoresSafeArea(.keyboard)
      }
    }
    .background(Color(.systemGroupedBackground))
    .navigationDestination(for: DayMenu.self) { menu in
      if let canteen = canteens.first(where: { $0.id == menu.canteenID }) {
        CustomDateMealListView(
          canteen: canteen, selectedDate: menu.day, selectedMeal: $selectedMeal)
      }
    }
    .navigationTitle("week.title")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear {
      Logger.breadcrumb.info("Appear WeekOverviewView")
    }
  }

  /// A section per day, with a row of meal cards per canteen that scrolls sideways.
  private var daySections: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 20, pinnedViews: .sectionHeaders) {
        ForEach(days) { day in
          Section {
            // One child per section, since lazy stacks mix up rows with the same ID across sections.
            VStack(alignment: .leading, spacing: 20) {
              ForEach(canteens) { canteen in
                VStack(alignment: .leading, spacing: 8) {
                  MenuLink(canteen: canteen, day: day) {
                    Text(canteen.name)
                      .font(.headline)
                  }
                  .padding(.horizontal)
                  ScrollView(.horizontal) {
                    DayMeals(
                      canteen: canteen, date: day, axis: .horizontal, cardWidth: cardWidth,
                      selectedMeal: $selectedMeal
                    )
                    .padding(.horizontal)
                  }
                  .scrollIndicators(.hidden)
                }
              }
            }
          } header: {
            DayHeader(day: day)
              .sectionHeaderStyle()
              .accessibilityAddTraits(.isHeader)
          }
        }
      }
    }
    .refreshable { await reload() }
  }

  /// A section per canteen, with the days side by side as columns of meal cards.
  private func canteenSections(width: CGFloat) -> some View {
    let spacing: CGFloat = 12
    // Fits all days on most screens, so the columns of all canteens stay aligned.
    let columns = CGFloat(max(days.count, 1))
    let cardWidth = max((width - 32 - spacing * (columns - 1)) / columns, 120)

    return ScrollView {
      LazyVStack(alignment: .leading, spacing: 20, pinnedViews: .sectionHeaders) {
        ForEach(canteens) { canteen in
          Section {
            ScrollView(.horizontal) {
              HStack(alignment: .top, spacing: spacing) {
                ForEach(days) { day in
                  VStack(alignment: .leading, spacing: 8) {
                    MenuLink(canteen: canteen, day: day) {
                      DayHeader(day: day, stacked: true)
                    }
                    .frame(width: cardWidth, alignment: .leading)
                    DayMeals(
                      canteen: canteen, date: day, axis: .vertical, cardWidth: cardWidth,
                      selectedMeal: $selectedMeal)
                  }
                }
              }
              .padding(.horizontal)
            }
            .scrollIndicators(.hidden)
          } header: {
            Text(canteen.name)
              .font(.title3.bold())
              .sectionHeaderStyle()
              .accessibilityAddTraits(.isHeader)
          }
        }
      }
    }
    .refreshable { await reload() }
  }

  private func reload() async {
    await withTaskGroup { group in
      for canteen in canteens {
        for day in days {
          group.addTask { await api.loadMeals(for: canteen.id, on: day, force: true) }
        }
      }
    }
  }
}

extension View {
  fileprivate func sectionHeaderStyle() -> some View {
    self
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal)
      .padding(.vertical, 8)
      .background(.bar)
  }
}

private struct DayHeader: View {
  let day: Date
  /// Puts the date below the day's name, for narrow columns.
  var stacked = false

  /// "Today" and "Tomorrow" match the day picker of the menu, other days are named by weekday.
  private var name: String {
    let calendar = Calendar(identifier: .gregorian)
    let offset = calendar.dateComponents([.day], from: .today, to: day).day ?? 0
    if (0...1).contains(offset) {
      return Date.relativeDayName(daysFromToday: offset)
    }
    return day.formatted(.dateTime.weekday(.wide))
  }

  var body: some View {
    let layout =
      stacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
    layout {
      Text(name)
        .font(stacked ? .headline : .title3.bold())
        .foregroundStyle(day.isToday ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
      Text(day.formatted(.dateTime.day().month()))
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
    .lineLimit(1)
    .accessibilityElement(children: .combine)
  }
}

/// A canteen's full menu for a day.
private struct DayMenu: Hashable {
  let canteenID: Int
  let day: Date
}

/// Opens the canteen's full menu for the day.
private struct MenuLink<Label: View>: View {
  let canteen: Canteen
  let day: Date
  @ViewBuilder let label: Label

  var body: some View {
    // A value link, since a destination link would take the split view's meal column.
    NavigationLink(value: DayMenu(canteenID: canteen.id, day: day)) {
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        label
        Image(systemName: "chevron.right")
          .font(.footnote.bold())
          .foregroundStyle(.tertiary)
          .accessibilityHidden(true)
      }
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("week-overview.menu")
  }
}

/// The meal cards of one canteen on one day.
private struct DayMeals: View {
  let canteen: Canteen
  let date: Date
  let axis: Axis
  let cardWidth: CGFloat
  @Binding var selectedMeal: Meal?

  @Environment(API.self) var api
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    Group {
      switch api.meals(for: canteen.id, on: date) {
      case .loading:
        placeholder { ProgressView() }
      case .failure:
        placeholder {
          Label("week.load-failed", systemImage: "exclamationmark.triangle")
        }
      case .success(let meals) where meals.isEmpty:
        placeholder { Text("week.no-meals") }
      case .success(let meals):
        let layout =
          axis == .horizontal
          ? AnyLayout(HStackLayout(alignment: .top, spacing: 12))
          : AnyLayout(VStackLayout(spacing: 12))
        layout {
          ForEach(meals) { meal in
            Button {
              selectedMeal = meal
            } label: {
              MealCard(meal: meal, width: cardWidth)
            }
            .buttonStyle(.plain)
          }
        }
        // Stretches the cards of a row to the tallest one.
        .fixedSize(horizontal: false, vertical: true)
      }
    }
    .task(id: API.MealCacheKey(canteenId: canteen.id, date: date)) {
      await api.loadMeals(for: canteen.id, on: date)
    }
    .onChange(of: scenePhase) { _, phase in
      guard phase == .active else { return }
      Task { await api.loadMeals(for: canteen.id, on: date) }
    }
  }

  private func placeholder(@ViewBuilder content: () -> some View) -> some View {
    content()
      .font(.subheadline)
      .foregroundStyle(.secondary)
      .frame(width: cardWidth)
      .frame(minHeight: 80)
      .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 12))
  }
}

/// A compact version of `MealCell`, so several meals fit next to each other.
private struct MealCard: View {
  let meal: Meal
  let width: CGFloat

  @Environment(Settings.self) var settings

  private var price: Double? {
    settings.priceType == .student ? meal.prices?.students : meal.prices?.employees
  }

  private var isSoldOut: Bool {
    meal.isSoldOut ?? false
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      ZStack(alignment: .bottomLeading) {
        MealImage(meal: meal, width: width, height: width * 0.6, contentMode: .fill)
          .frame(width: width, height: width * 0.6)
          .clipped()
        PriceLabel(price: price)
          .padding(.bottom, 6)
      }

      VStack(alignment: .leading, spacing: 4) {
        Text(meal.allergenStrippedTitle)
          .font(.subheadline)
          // Reserving the space keeps the cards in a row the same height.
          .lineLimit(3, reservesSpace: true)

        HStack(spacing: 4) {
          ForEach(meal.diet, id: \.self) { diet in
            Text(LocalizedStringKey(String(describing: diet)))
              .font(.caption.smallCaps().bold())
              .foregroundStyle(.green)
          }
          ForEach(meal.ingredients, id: \.rawValue) { ingredient in
            Text(ingredient.emoji)
              .font(.caption)
              .accessibilityLabel(Text(LocalizedStringKey(ingredient.rawValue)))
          }
          Spacer(minLength: 0)
          if meal.isDinner {
            Image(systemName: "moon.fill")
              .font(.caption)
              .foregroundStyle(.yellow)
              .accessibilityLabel(Text("meal.dinner"))
          }
          if isSoldOut {
            Text("meal.sold-out")
              .font(.caption.bold())
              .foregroundStyle(.red)
              .layoutPriority(1)
          }
        }
        .lineLimit(1)
      }
      .padding(.horizontal, 8)
      .padding(.bottom, 8)
    }
    .frame(width: width, alignment: .leading)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Color(.secondarySystemGroupedBackground))
    .clipShape(.rect(cornerRadius: 12))
    // Grayed out like in the menu, so both show the same meals.
    .saturation(isSoldOut ? 0.2 : 1)
    .opacity(isSoldOut ? 0.5 : 1)
    .compositingGroup()
    .opacity(settings.mealPreferences.allows(meal) ? 1 : 0.5)
    .accessibilityElement(children: .combine)
  }
}
