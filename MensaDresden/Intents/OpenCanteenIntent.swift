import AppIntents
import Foundation
import Observation

/// Also runs when a canteen is tapped in Spotlight.
struct OpenCanteenIntent: OpenIntent {
  static let title: LocalizedStringResource = "intent.open-canteen.title"

  @Parameter(title: "intent.canteen")
  var target: CanteenEntity

  @MainActor
  func perform() async throws -> some IntentResult {
    PendingLink.shared.url = WidgetLink.canteen(id: target.id)
    return .result()
  }
}

/// Hands links from App Intents to `AppView`, which opens them like the links of the widgets.
@Observable
final class PendingLink {
  static let shared = PendingLink()

  var url: URL?
}
