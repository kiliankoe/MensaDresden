import CoreNFC
import StoreKit
import SwiftUI
import os.log

struct EmealView: View {
  @Environment(API.self) var api
  @Environment(Settings.self) var settings
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.requestReview) private var requestReview

  @State private var emeal = ObservableEmeal()

  @State private var showingSafari = false
  @State private var selectedTab: EmealTab = .transactions

  enum EmealTab: String, CaseIterable {
    case transactions
    case statistics

    var localizedName: LocalizedStringKey {
      switch self {
      case .transactions: return "emeal.tab.transactions"
      case .statistics: return "emeal.tab.statistics"
      }
    }
  }

  var autoloadHint: some View {
    VStack(alignment: .leading) {
      Text("emeal.autoload-hint")
        .font(.caption)
        .foregroundStyle(.gray)
        .padding(.bottom, 5)

      Button("emeal.autoload-information") {
        showingSafari.toggle()
      }
      .font(.caption)
    }
    .padding(.top)
    .padding(.horizontal)
    .sheet(isPresented: $showingSafari) {
      SafariView(url: .autoloadInformation)
    }
  }

  var shouldShowEmealView: Bool {
    #if targetEnvironment(simulator)
      return true
    #else
      if NFCReaderSession.readingAvailable {
        return true
      }
      return false
    #endif
  }

  var emealBalance: Double {
    guard case .success(let transactions) = api.transactions() else { return emeal.currentBalance }
    // The history may have gaps before that, e.g. if the app wasn't used for a while.
    let oldestDate = EmealBalance.oldestAvailableDate()
    return EmealBalance.estimate(
      scannedBalance: emeal.currentBalance,
      scanDate: emeal.lastScanDate,
      transactions: transactions.filter { $0.date >= oldestDate }
    )
  }

  var emealCardViewWithScanButton: some View {
    Group {
      EmealCardView(
        amount: self.emealBalance,
        actualAmount: emeal.currentBalance,
        lastTransaction: emeal.lastTransaction,
        lastScan: emeal.lastScanDate
      )
      .padding([.horizontal, .bottom])

      LargeButton(content: {
        Text("emeal.scan-button")
      }) {
        self.emeal.beginNFCSession()
      }
      .padding(.horizontal)
    }
  }

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        if settings.areAutoloadCredentialsAvailable {
          Picker("View", selection: $selectedTab) {
            ForEach(EmealTab.allCases, id: \.self) { tab in
              Text(tab.localizedName).tag(tab)
            }
          }
          .pickerStyle(SegmentedPickerStyle())
          .padding()

          if selectedTab == .transactions {
            VStack(spacing: 0) {
              if shouldShowEmealView {
                emealCardViewWithScanButton
              }

              LoadingListView(
                result: api.transactions(),
                noDataMessage: "emeal.no-transactions",
                retryAction: {
                  Task { await self.loadTransactions(force: true) }
                },
                listView: { transactions in
                  List {
                    if let error = api.transactionsReloadError {
                      Label(
                        error.localizedDescription, systemImage: "exclamationmark.triangle"
                      )
                      .font(.caption)
                      .foregroundStyle(.secondary)
                    }
                    ForEach(transactions, id: \.id) { transaction in
                      VStack(alignment: .leading) {
                        Text(transaction.date.formatted(date: .abbreviated, time: .shortened))
                          .font(.caption)
                          .foregroundStyle(.gray)
                        HStack {
                          Text(verbatim: "\(transaction.location), \(transaction.register)")
                          Spacer()
                          Text(transaction.amount.formatted(.euros))
                        }
                        ForEach(transaction.positions, id: \.id) { pos in
                          HStack {
                            Text(verbatim: "\(pos.amount) × \(pos.name)")
                            Spacer()
                            Text((pos.price - (pos.discount ?? 0)).formatted(.euros))
                          }
                          .font(.caption)
                        }
                      }
                    }
                  }
                  .listStyle(PlainListStyle())
                  .accessibilityIdentifier("transaction-list")
                  .refreshable {
                    await self.loadTransactions(force: true)
                  }
                }
              )
            }
          } else {
            LoadingListView(
              result: api.transactions(),
              noDataMessage: "emeal.no-transactions",
              retryAction: {
                Task { await self.loadTransactions(force: true) }
              },
              listView: { transactions in
                EmealStatisticsView(transactions: transactions)
              }
            )
          }
        } else {
          VStack {
            if shouldShowEmealView {
              emealCardViewWithScanButton
            }

            autoloadHint
            Spacer()
          }
        }
      }
      .navigationTitle("tab.emeal")
    }
    .task {
      await loadTransactions()
    }
    // A view left open in the background is otherwise only reloaded when it appears again.
    .onChange(of: scenePhase) { _, phase in
      guard phase == .active else { return }
      Task { await loadTransactions() }
    }
    .onChange(of: emeal.lastScanDate) {
      // Asks only after the NFC sheet has been dismissed.
      Task {
        try? await Task.sleep(for: .seconds(4))
        requestReview()
      }
    }
    .onAppear {
      Logger.breadcrumb.info("Appear EmealView")
    }
  }

  func loadTransactions(force: Bool = false) async {
    guard let cardnumber = settings.autoloadCardnumber,
      let password = settings.autoloadPassword
    else { return }
    await api.loadTransactions(cardnumber: cardnumber, password: password, force: force)
  }
}

struct EmealView_Previews: PreviewProvider {
  static var previews: some View {
    let settings = Settings()

    return EmealView()
      .environment(API(settings: Settings()))
      .environment(settings)
  }
}
