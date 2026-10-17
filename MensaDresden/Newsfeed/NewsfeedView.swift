import SwiftUI
import os.log

struct NewsfeedView: View {
  @Environment(Feedparser.self) private var feedparser
  @State private var selectedDetail: URL? = nil

  var body: some View {
    NavigationStack {
      LoadingListView(
        result: feedparser.newsItems,
        noDataMessage: "",
        retryAction: {
          Task { await feedparser.fetchNews() }
        },
        listView: { newsItems in
          List(newsItems) { item in
            Button {
              selectedDetail = item.detailURL
            } label: {
              NewsItemView(newsItem: item)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
          .refreshable {
            await feedparser.fetchNews()
          }
        }
      )
      .navigationTitle("tab.newsfeed")
    }
    .sheet(item: $selectedDetail) { detailURL in
      SafariView(url: detailURL)
    }
    .task {
      await feedparser.fetchNews()
    }
    .onAppear {
      Logger.breadcrumb.info("Appear NewsfeedView")
    }
  }
}

struct NewsItemView: View {
  let newsItem: NewsItem

  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: 5) {
        Text(newsItem.date.formatted(date: .numeric, time: .shortened))
          .font(.caption)
          .foregroundStyle(.gray)
        Text(newsItem.title)
          .bold()
        Text(newsItem.description)
      }
    }
  }
}

struct NewsfeedView_Previews: PreviewProvider {
  static var previews: some View {
    NewsfeedView()
      .environment(Feedparser())
  }
}
