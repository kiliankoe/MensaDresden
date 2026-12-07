import AppIntents
import CoreSpotlight
import os.log

struct MensaShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: GetMealsIntent(),
      phrases: [
        "What's for lunch in \(.applicationName)",
        "Get meals in \(.applicationName)",
        "Get meals at \(\.$canteen) in \(.applicationName)",
      ],
      shortTitle: "intent.get-meals.title",
      systemImageName: "fork.knife"
    )
    AppShortcut(
      intent: OpenCanteenIntent(),
      phrases: [
        "Open a canteen in \(.applicationName)",
        "Open \(\.$target) in \(.applicationName)",
      ],
      shortTitle: "intent.open-canteen.title",
      systemImageName: "takeoutbag.and.cup.and.straw"
    )
  }
}

extension CanteenEntity: IndexedEntity {
  /// Makes the canteens findable in Spotlight and in the phrases that name one.
  static func index(_ canteens: [CanteenEntity]) async {
    do {
      try await CSSearchableIndex.default().indexAppEntities(canteens)
    } catch {
      Logger.intents.error("Failed indexing canteens: \(String(describing: error))")
    }
    MensaShortcuts.updateAppShortcutParameters()
  }
}
