import Foundation

/// What to present when the app opens.
nonisolated enum LaunchNotice: Equatable, Sendable {
  case onboarding
  case whatsNew

  /// - Parameters:
  ///   - lastSeenVersion: The app version that last presented a notice, `nil` if none ever did.
  ///   - currentVersion: The running app version, e.g. "2026.4".
  ///   - hasUsedAppBefore: Whether the app already held data of this user before this launch.
  static func pending(lastSeenVersion: String?, currentVersion: String, hasUsedAppBefore: Bool)
    -> LaunchNotice?
  {
    guard let lastSeenVersion else {
      return hasUsedAppBefore ? .whatsNew : .onboarding
    }
    return isVersion(currentVersion, newerThan: lastSeenVersion) ? .whatsNew : nil
  }

  private static func isVersion(_ lhs: String, newerThan rhs: String) -> Bool {
    let lhsComponents = lhs.split(separator: ".").map { Int($0) ?? 0 }
    let rhsComponents = rhs.split(separator: ".").map { Int($0) ?? 0 }
    for idx in 0..<max(lhsComponents.count, rhsComponents.count) {
      let lhsComponent = idx < lhsComponents.count ? lhsComponents[idx] : 0
      let rhsComponent = idx < rhsComponents.count ? rhsComponents[idx] : 0
      if lhsComponent != rhsComponent {
        return lhsComponent > rhsComponent
      }
    }
    return false
  }
}
