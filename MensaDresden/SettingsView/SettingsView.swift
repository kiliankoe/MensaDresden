import SwiftUI
import os.log

struct SettingsView: View {
  @Environment(Settings.self) var settings
  @Environment(API.self) var api
  @State private var showingAutoloadDetails = false
  @State private var shownNotice: LaunchNotice?
  @State private var confirmsHistoryDeletion = false
  @State private var hasDeletedHistory = false

  var shortVersion: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as! String
  }

  var version: String {
    Bundle.main.infoDictionary?["CFBundleVersion"] as! String
  }

  var body: some View {
    @Bindable var settings = settings
    NavigationStack {
      List {
        Section(header: Text("settings.section-canteens")) {
          if !settings.favoriteCanteens.isEmpty {
            NavigationLink(destination: FavoriteCanteensSetting()) {
              Label {
                Text("settings.favorite-canteens")
              } icon: {
                Image(systemName: "star")
              }
            }
          }

          Picker(
            selection: $settings.canteenSorting,
            label:
              Label {
                Text("settings.canteen-sorting")
              } icon: {
                Image(systemName: "list.number")
              }
          ) {
            ForEach(Settings.CanteenSorting.allCases, id: \.self) { sorting in
              Text(LocalizedStringKey(sorting.rawValue)).tag(sorting)
            }
          }
        }

        Section(header: Text("settings.section-meals")) {
          NavigationLink(destination: IngredientsAllergensSetting()) {
            Label {
              Text("settings.ingredients-allergens.title")
            } icon: {
              Image(systemName: "leaf")
            }
          }

          if TranslationService.shared.shouldTranslate {
            Toggle(isOn: $settings.translateMeals) {
              Label {
                Text("settings.translate-meals")
              } icon: {
                Image(systemName: "globe")
              }
            }
          }

          PriceTypePicker()
        }

        #if DEBUG
          Section(
            header: Text(verbatim: "Developer")
          ) {
            Toggle(
              isOn: Binding(
                get: {
                  settings.useFixtureData
                },
                set: { newValue in
                  settings.useFixtureData = newValue
                  api.reloadDataSource()
                }
              )
            ) {
              Label {
                Text(verbatim: "Use fixture data")
              } icon: {
                Image(systemName: "shippingbox")
              }
            }
            .disabled(api.hasDataModeLaunchOverride)
          }
        #endif

        Section(header: Text(verbatim: "Autoload")) {
          TextField(
            "settings.autoload-cardnumber",
            text: $settings.autoloadCardnumber.default("")
          )
          .textContentType(.username)

          SecureField(
            "settings.autoload-password",
            text: $settings.autoloadPassword.default("")
          )

          Text("settings.autoload-description")
            .font(.caption)

          Button {
            showingAutoloadDetails = true
          } label: {
            Label {
              HStack {
                Text("settings.autoload-information")
                Spacer()
                DisclosureIndicator()
              }
              .contentShape(Rectangle())
            } icon: {
              Image(systemName: "info.circle")
            }
          }
          .buttonStyle(.plain)

          Group {
            if hasDeletedHistory {
              Label("settings.autoload-history-deleted", systemImage: "checkmark")
                .foregroundStyle(.secondary)
            } else {
              Button(role: .destructive) {
                confirmsHistoryDeletion = true
              } label: {
                Label("settings.autoload-delete-history", systemImage: "trash")
                  .foregroundStyle(.red)
              }
            }
          }
          .confirmationDialog(
            "settings.autoload-delete-history", isPresented: $confirmsHistoryDeletion
          ) {
            Button("settings.autoload-delete-history", role: .destructive) {
              api.deleteTransactionHistory()
              hasDeletedHistory = true
            }
          } message: {
            Text("settings.autoload-delete-history.message")
          }
        }

        Section(footer: Text(verbatim: "✌️")) {
          Link(
            destination: URL(
              string:
                "mailto:mensadresden@kilian.io?subject=Feedback%20\(shortVersion)%20(\(version))")!
          ) {
            Label {
              HStack {
                Text("info.email")
                Spacer()
                DisclosureIndicator()
              }
              .contentShape(Rectangle())
            } icon: {
              Image(systemName: "envelope")
            }
          }
          .buttonStyle(.plain)

          NavigationLink(destination: LicenseView()) {
            Label {
              Text("licenses.title")
            } icon: {
              Image(systemName: "book.closed")
            }
          }

          Button {
            shownNotice = .onboarding
          } label: {
            Label {
              HStack {
                Text("settings.onboarding")
                Spacer()
                DisclosureIndicator()
              }
              .contentShape(Rectangle())
            } icon: {
              Image(systemName: "hand.wave")
            }
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("settings.onboarding")

          Button {
            shownNotice = .whatsNew
          } label: {
            Label {
              HStack {
                Text("whats-new.title")
                Spacer()
                DisclosureIndicator()
              }
              .contentShape(Rectangle())
            } icon: {
              Image(systemName: "sparkles")
            }
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("settings.whats-new")

          NavigationLink(destination: AboutView()) {
            Label {
              Text("settings.about")
            } icon: {
              Image(systemName: "questionmark.circle")
            }
          }
        }
      }
      .listStyle(GroupedListStyle())
      .navigationTitle("settings.nav")
    }
    .onAppear {
      Logger.breadcrumb.info("Appear SettingsView")
    }
    // Loading the transactions again stores them again.
    .onDisappear {
      hasDeletedHistory = false
    }
    .sheet(isPresented: $showingAutoloadDetails) {
      SafariView(url: .autoloadInformation)
    }
    .sheet(item: $shownNotice) { notice in
      LaunchNoticeView(notice: notice)
    }
  }
}

/// Also offered by the onboarding.
struct PriceTypePicker: View {
  @Environment(Settings.self) var settings

  var body: some View {
    @Bindable var settings = settings
    Picker(
      selection: $settings.priceType,
      label: Label {
        Text("settings.price-type")
      } icon: {
        Image(systemName: "eurosign")
      }
    ) {
      ForEach(Settings.PriceType.allCases, id: \.self) { priceType in
        Text(LocalizedStringKey(priceType.rawValue)).tag(priceType)
      }
    }
  }
}

struct SettingsView_Previews: PreviewProvider {
  static var previews: some View {
    let settings = Settings()
    SettingsView()
      .environment(settings)
      .environment(API(settings: settings))
      .previewLayout(.fixed(width: 375, height: 1000))
  }
}
