import SwiftUI
import os.log

struct AppView: View {
  @Environment(API.self) private var api

  enum Tab {
    case menu
    case emeal
    case newsfeed
    case settings
  }

  /// Presented once, see `LaunchNotice.atLaunch()`.
  @Binding var launchNotice: LaunchNotice?

  @State private var selectedTab = Tab.menu
  @State private var menuPath: [CanteenListView.Selection] = []

  var body: some View {
    TabView(selection: $selectedTab) {
      CanteenListView(path: $menuPath)
        .tabItem {
          Label("tab.menu", systemImage: "takeoutbag.and.cup.and.straw")
            .accessibilityIdentifier("tab.menu")
        }
        .tag(Tab.menu)

      EmealView()
        .tabItem {
          Label("tab.emeal", systemImage: "creditcard")
            .accessibilityIdentifier("tab.emeal")
        }
        .tag(Tab.emeal)

      NewsfeedView()
        .tabItem {
          Label("tab.newsfeed", systemImage: "bell")
            .accessibilityIdentifier("tab.newsfeed")
        }
        .tag(Tab.newsfeed)

      SettingsView()
        .tabItem {
          Label("tab.settings", systemImage: "gear")
            .accessibilityIdentifier("tab.settings")
        }
        .tag(Tab.settings)
    }
    .minimizesTabBarOnScroll()
    .tint(.green)
    .sheet(item: $launchNotice, onDismiss: LaunchNotice.markSeen) { notice in
      LaunchNoticeView(notice: notice)
    }
    .onOpenURL(perform: open)
    .onChange(of: PendingLink.shared.url, initial: true) { _, url in
      guard let url else { return }
      open(url)
      PendingLink.shared.url = nil
    }
    .task(id: loadedCanteens.map(\.id)) {
      guard !loadedCanteens.isEmpty else { return }
      await CanteenEntity.index(loadedCanteens)
    }
    .onAppear {
      Logger.breadcrumb.info("Appear AppView")
    }
  }

  private var loadedCanteens: [CanteenEntity] {
    guard case .success(let canteens) = api.canteens else { return [] }
    return canteens.map { CanteenEntity(id: $0.id, name: $0.name) }
  }

  /// Handles the links of the widgets and App Intents, see `WidgetLink`.
  private func open(_ url: URL) {
    Logger.breadcrumb.info("Open URL \(url)")
    guard url.scheme == "mensadresden" else { return }
    switch url.host() {
    case "emeal":
      selectedTab = .emeal
    case "canteen":
      selectedTab = .menu
      if let id = Int(url.lastPathComponent) {
        menuPath = [.canteen(id: id)]
      }
    default:
      break
    }
  }
}

struct AppView_Previews: PreviewProvider {
  static var previews: some View {
    AppView(launchNotice: .constant(nil))
  }
}
