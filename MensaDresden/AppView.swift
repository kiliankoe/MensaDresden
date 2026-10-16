import SwiftUI
import os.log

struct AppView: View {
    enum Tab {
        case menu
        case emeal
        case newsfeed
        case settings
    }

    @State private var selectedTab = Tab.menu
    @State private var selectedCanteen: Int?

    var body: some View {
        TabView(selection: $selectedTab) {
            CanteenListView(selection: $selectedCanteen)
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
        .accentColor(.green)
        .onOpenURL(perform: open)
        .onAppear {
            Logger.breadcrumb.info("Appear AppView")
        }
    }

    /// Handles the links of the widgets, see `WidgetLink`.
    private func open(_ url: URL) {
        Logger.breadcrumb.info("Open URL \(url)")
        guard url.scheme == "mensadresden" else { return }
        switch url.host() {
        case "emeal":
            selectedTab = .emeal
        case "canteen":
            selectedTab = .menu
            if let id = Int(url.lastPathComponent) {
                selectedCanteen = id
            }
        default:
            break
        }
    }
}

struct AppView_Previews: PreviewProvider {
    static var previews: some View {
        AppView()
    }
}
