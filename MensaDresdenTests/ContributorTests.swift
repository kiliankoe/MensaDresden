import Foundation
import Testing

struct ContributorTests {
  /// Shaped like GitHub's contributors endpoint: sorted by contributions, snake_case keys,
  /// fields the app ignores, and the maintainer and bots mixed in with people.
  private static let response = Data(
    """
    [
      {"login": "kiliankoe", "id": 1, "node_id": "MDQ6VXNlcjE=", "avatar_url": "https://avatars.githubusercontent.com/u/1?v=4", "gravatar_id": "", "url": "https://api.github.com/users/kiliankoe", "html_url": "https://github.com/kiliankoe", "type": "User", "site_admin": false, "contributions": 900},
      {"login": "hannsadrian", "id": 123, "node_id": "MDQ6VXNlcjEyMw==", "avatar_url": "https://avatars.githubusercontent.com/u/123?v=4", "gravatar_id": "", "url": "https://api.github.com/users/hannsadrian", "html_url": "https://github.com/hannsadrian", "type": "User", "site_admin": false, "contributions": 8},
      {"login": "dependabot[bot]", "id": 49699333, "node_id": "MDM6Qm90NDk2OTkzMzM=", "avatar_url": "https://avatars.githubusercontent.com/in/29110?v=4", "gravatar_id": "", "url": "https://api.github.com/users/dependabot%5Bbot%5D", "html_url": "https://github.com/apps/dependabot", "type": "Bot", "site_admin": false, "contributions": 6},
      {"login": "mmauksch", "id": 456, "node_id": "MDQ6VXNlcjQ1Ng==", "avatar_url": "https://avatars.githubusercontent.com/u/456?v=4", "gravatar_id": "", "url": "https://api.github.com/users/mmauksch", "html_url": "https://github.com/mmauksch", "type": "User", "site_admin": false, "contributions": 3},
      {"login": "bdoering", "id": 789, "node_id": "MDQ6VXNlcjc4OQ==", "avatar_url": "https://avatars.githubusercontent.com/u/789?v=4", "gravatar_id": "", "url": "https://api.github.com/users/bdoering", "html_url": "https://github.com/bdoering", "type": "User", "site_admin": false, "contributions": 1}
    ]
    """.utf8)

  @Test func creditsPeopleExceptBotsAndMaintainerInResponseOrder() throws {
    let contributors = try Contributor.list(fromGitHubResponse: Self.response)

    #expect(contributors.map(\.login) == ["hannsadrian", "mmauksch", "bdoering"])
    let first = try #require(contributors.first)
    #expect(first.id == "hannsadrian")
    #expect(first.avatarURL == URL(string: "https://avatars.githubusercontent.com/u/123?v=4"))
    #expect(first.profileURL == URL(string: "https://github.com/hannsadrian"))
  }

  /// GitHub answers with an object instead of an array when, for example, the rate limit is hit.
  @Test func throwsOnErrorResponse() {
    let data = Data(
      #"{"message": "API rate limit exceeded", "documentation_url": "https://docs.github.com/rest"}"#
        .utf8)
    #expect(throws: (any Error).self) { try Contributor.list(fromGitHubResponse: data) }
  }
}
