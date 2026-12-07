import Foundation
import SwiftUI

extension LaunchNotice: Identifiable {
  var id: Self { self }

  static let showOnboardingArgument = "--show-onboarding"
  static let showWhatsNewArgument = "--show-whats-new"

  private static let lastSeenVersionKey = "launchNotice.lastSeenVersion"

  private static let onboardingPendingKey = "launchNotice.onboardingPending"

  /// The notice to present on this launch. Call it before creating `Settings`, whose migrations
  /// write to the standard defaults on every launch.
  static func atLaunch(
    arguments: [String] = CommandLine.arguments,
    environment: [String: String] = ProcessInfo.processInfo.environment,
    defaults: UserDefaults = .standard
  ) -> LaunchNotice? {
    if arguments.contains(showOnboardingArgument) { return .onboarding }
    if arguments.contains(showWhatsNewArgument) { return .whatsNew }

    // UI tests and screenshots expect the app's own screens.
    let isAutomated =
      arguments.contains("--uitesting")
      || defaults.bool(forKey: "FASTLANE_SNAPSHOT")
      || AppDataMode.from(launchEnvironment: environment) != nil
    guard !isAutomated else { return nil }

    let notice = pending(
      lastSeenVersion: defaults.string(forKey: lastSeenVersionKey),
      // The version of the list instead of the app's, so a release that keeps the list doesn't
      // show it again.
      currentVersion: WhatsNewView.version,
      // Every version since 2023 sets this flag on launch, so only fresh installs lack it.
      hasUsedAppBefore: defaults.object(forKey: "appSettingsMigratedToAppGroup") != nil
        && !defaults.bool(forKey: onboardingPendingKey)
    )
    if notice == .onboarding {
      // This launch sets the flag above, and it may end before the onboarding was seen, e.g. when
      // a shortcut launched the app in the background.
      defaults.set(true, forKey: onboardingPendingKey)
    }
    return notice
  }

  /// Keeps either notice from showing again until the next update.
  static func markSeen() {
    UserDefaults.standard.set(WhatsNewView.version, forKey: lastSeenVersionKey)
    UserDefaults.standard.removeObject(forKey: onboardingPendingKey)
  }
}

struct LaunchNoticeView: View {
  let notice: LaunchNotice

  var body: some View {
    Group {
      switch notice {
      case .onboarding:
        OnboardingView()
      case .whatsNew:
        WhatsNewView()
      }
    }
    .tint(.green)
  }
}

/// A scrolling page with its main button pinned below, like the system's own onboarding.
struct NoticePage<Content: View>: View {
  let buttonTitle: LocalizedStringKey
  let buttonIdentifier: String
  let action: () -> Void
  @ViewBuilder let content: Content

  var body: some View {
    content
      .safeAreaInset(edge: .bottom) {
        Button(action: action) {
          Text(buttonTitle)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .padding()
        .background(.bar)
        .accessibilityIdentifier(buttonIdentifier)
      }
  }
}

/// A feature with its symbol, as listed by the onboarding and "What's new".
struct FeatureRow<Accessory: View>: View {
  let systemImage: String
  let title: LocalizedStringKey
  let text: LocalizedStringKey
  @ViewBuilder var accessory: Accessory

  @ScaledMetric private var iconWidth = 40.0
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    // At accessibility sizes the symbol beside the text would leave it too narrow.
    let isStacked = dynamicTypeSize.isAccessibilitySize
    let layout =
      isStacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
    layout {
      Image(systemName: systemImage)
        .font(.title)
        .foregroundStyle(.tint)
        .frame(width: isStacked ? nil : iconWidth)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(title)
          .font(.headline)
        Text(text)
          .foregroundStyle(.secondary)
        accessory
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

extension FeatureRow where Accessory == EmptyView {
  init(systemImage: String, title: LocalizedStringKey, text: LocalizedStringKey) {
    self.init(systemImage: systemImage, title: title, text: text) { EmptyView() }
  }
}
