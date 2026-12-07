import SwiftUI

struct WhatsNewView: View {
  /// The release `features` describes. Raising it shows the sheet to everyone who updates.
  static let version = "2026.4"

  /// The changes of that release, replaced together with `version`.
  static let features:
    [(systemImage: String, title: LocalizedStringKey, text: LocalizedStringKey)] = [
      ("square.grid.2x2", "whats-new.widgets.title", "whats-new.widgets.text"),
      ("calendar", "whats-new.week-overview.title", "whats-new.week-overview.text"),
      ("square.2.layers.3d", "whats-new.shortcuts.title", "whats-new.shortcuts.text"),
      ("rectangle.split.2x1", "whats-new.duo.title", "whats-new.duo.text"),
      ("photo", "whats-new.photos.title", "whats-new.photos.text"),
      ("chart.bar", "whats-new.statistics.title", "whats-new.statistics.text"),
    ]

  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NoticePage(buttonTitle: "continue", buttonIdentifier: "whats-new.continue") {
      dismiss()
    } content: {
      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          Text("whats-new.title")
            .font(.largeTitle.bold())
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.vertical)
            .accessibilityAddTraits(.isHeader)
          ForEach(Self.features.indices, id: \.self) { idx in
            let feature = Self.features[idx]
            FeatureRow(systemImage: feature.systemImage, title: feature.title, text: feature.text)
          }
        }
        .padding()
        .padding(.top)
      }
    }
  }
}

struct WhatsNewView_Previews: PreviewProvider {
  static var previews: some View {
    WhatsNewView()
      .tint(.green)
  }
}
