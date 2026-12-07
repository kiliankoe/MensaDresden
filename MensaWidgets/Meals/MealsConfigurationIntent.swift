import AppIntents

struct MealsConfigurationIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "widget.meals.intent.title"
  static let description = IntentDescription("widget.meals.intent.description")

  @Parameter(title: "widget.meals.intent.canteens")
  var canteens: [CanteenEntity]?
}
