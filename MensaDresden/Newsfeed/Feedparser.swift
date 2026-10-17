import Foundation
import Observation
import SyndiKit
import os.log

@Observable
class Feedparser {
  nonisolated static let stuweNewsfeedURL = URL(
    string: "https://www.studentenwerk-dresden.de/feeds/news.rss")!

  var newsItems: LoadingResult<[NewsItem]> = .loading

  func fetchNews() async {
    do {
      Logger.newsfeed.info("Fetching newsfeed data")
      let (feedData, _) = try await URLSession.shared.data(from: Self.stuweNewsfeedURL)
      newsItems = .success(try await Self.parse(feedData))
    } catch {
      Logger.newsfeed.error("Error on fetching newsfeed: \(String(describing: error))")
      // A failed refresh keeps the news already on screen.
      if case .success = newsItems { return }
      newsItems = .failure(error)
    }
  }

  /// Decodes off the main actor, so parsing the feed doesn't block the UI.
  @concurrent
  private nonisolated static func parse(_ feedData: Data) async throws -> [NewsItem] {
    let newsfeed = try SynDecoder().decode(feedData)
    return newsfeed.children.map { entry in
      NewsItem(
        title: entry.title,
        description: entry.summary ?? "",
        date: entry.published ?? Date(),
        detailURL: entry.url ?? stuweNewsfeedURL,
        id: entry.id.description
      )
    }
  }
}

nonisolated struct NewsItem: Identifiable {
  let title: String
  let description: String
  let date: Date
  let detailURL: URL
  let id: String
}
