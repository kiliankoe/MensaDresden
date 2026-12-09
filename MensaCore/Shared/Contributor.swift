import Foundation

/// Someone who contributed to the app's GitHub repository, credited on the About screen.
struct Contributor: Hashable, Identifiable {
  let login: String
  let avatarURL: URL

  var id: String { login }

  var profileURL: URL {
    URL(string: "https://github.com/")!.appending(path: login)
  }

  static let maintainerLogin = "kiliankoe"

  static let gitHubURL = URL(
    string: "https://api.github.com/repos/kiliankoe/MensaDresden/contributors")!

  /// Shown until the live list loads, and when it can't load.
  static let bundled: [Contributor] = [
    ("hannsadrian", 39_025_456),
    ("pixix4", 23_241_150),
    ("pacocd", 21_128_742),
    ("Feliix42", 9_332_912),
    ("KuNa773", 79_396_719),
  ].map { login, userID in
    Contributor(
      login: login,
      avatarURL: URL(string: "https://avatars.githubusercontent.com/u/\(userID)?v=4")!)
  }

  /// Decodes a response of GitHub's repository contributors endpoint into the people to credit:
  /// everyone except bots and the maintainer, in the response's order.
  /// Throws when the data isn't such a response.
  static func list(fromGitHubResponse data: Data) throws -> [Contributor] {
    struct Entry: Decodable {
      let login: String
      let avatarUrl: URL
      let type: String
    }

    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return try decoder.decode([Entry].self, from: data)
      .filter { $0.type != "Bot" && $0.login != maintainerLogin }
      .map { Contributor(login: $0.login, avatarURL: $0.avatarUrl) }
  }
}
