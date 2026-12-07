import Testing

struct LaunchNoticeTests {
  @Test func freshInstallGetsOnboarding() {
    #expect(
      LaunchNotice.pending(lastSeenVersion: nil, currentVersion: "2026.4", hasUsedAppBefore: false)
        == .onboarding)
  }

  /// Versions that predate the notices stored nothing, so their users look like a fresh install
  /// except for the data they already hold.
  @Test func existingUserWithoutStoredVersionGetsWhatsNew() {
    #expect(
      LaunchNotice.pending(lastSeenVersion: nil, currentVersion: "2026.4", hasUsedAppBefore: true)
        == .whatsNew)
  }

  nonisolated static let storedVersions:
    [(lastSeen: String, current: String, expected: LaunchNotice?)] = [
      ("2026.3", "2026.4", .whatsNew),
      ("2026.4", "2026.4", nil),
      ("2026.5", "2026.4", nil),
      // A string comparison gets these two wrong.
      ("2026.4", "2026.10", .whatsNew),
      ("2026.10", "2026.4", nil),
      // The first component outweighs the second.
      ("2025.12", "2026.1", .whatsNew),
      ("2026.1", "2025.12", nil),
    ]

  /// Once a version is stored it alone decides. That covers the fresh install that saw the
  /// onboarding and must not get "what's new" for the same version.
  @Test(arguments: storedVersions, [false, true])
  func storedVersionShowsWhatsNewOnlyForNewerVersion(
    versions: (lastSeen: String, current: String, expected: LaunchNotice?), hasUsedAppBefore: Bool
  ) {
    #expect(
      LaunchNotice.pending(
        lastSeenVersion: versions.lastSeen, currentVersion: versions.current,
        hasUsedAppBefore: hasUsedAppBefore) == versions.expected)
  }
}
