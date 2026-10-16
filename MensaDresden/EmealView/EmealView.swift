import SwiftUI
import Combine
import CoreNFC
import os.log

struct EmealView: View {
    @EnvironmentObject var api: API
    @EnvironmentObject var settings: Settings

    @ObservedObject var emeal = ObservableEmeal()

    @State private var showingSafari = false
    @State private var selectedTab: EmealTab = .transactions
    
    private let currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "EUR"
        formatter.maximumFractionDigits = 2
        return formatter
    }()
    
    private func formatCurrency(_ value: Double) -> String {
        currencyFormatter.string(from: NSNumber(value: value)) ?? "€0.00"
    }
    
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
                .foregroundColor(.gray)
                .padding(.bottom, 5)

            Button("emeal.autoload-information") {
                showingSafari.toggle()
            }
            .font(.caption)
        }
        .padding(.top)
        .padding(.horizontal)
        .sheet(isPresented: $showingSafari) {
            SafariView(url: URL(string: "https://www.studentenwerk-dresden.de/mensen/emeal-autoload.html")!)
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
        return EmealBalance.estimate(
            scannedBalance: emeal.currentBalance,
            scanDate: emeal.lastScanDate,
            transactions: transactions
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
        NavigationView {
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
                                    Task { await self.loadTransactions() }
                                },
                                listView: { transactions in
                                    List(transactions, id: \.id) { transaction in
                                        VStack(alignment: .leading) {
                                            Text(Formatter.string(for: transaction.date, dateStyle: .medium, timeStyle: .short))
                                                .font(.caption)
                                                .foregroundColor(.gray)
                                            HStack {
                                                Text("\(transaction.location), \(transaction.register)")
                                                Spacer()
                                                Text(formatCurrency(transaction.amount))
                                            }
                                            ForEach(transaction.positions, id: \.id) { pos in
                                                HStack {
                                                    Text("\(pos.amount) × \(pos.name)")
                                                    Spacer()
                                                    Text(formatCurrency(pos.price - (pos.discount ?? 0)))
                                                }
                                                .font(.caption)
                                            }
                                        }
                                    }
                                    .listStyle(PlainListStyle())
                                    .refreshable {
                                        await self.loadTransactions()
                                    }
                                }
                            )
                        }
                    } else {
                        LoadingListView(
                            result: api.transactions(),
                            noDataMessage: "emeal.no-transactions",
                            retryAction: {
                                Task { await self.loadTransactions() }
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
            .navigationBarTitle("Emeal")
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .task {
            await loadTransactions()
        }
        .onAppear {
            Logger.breadcrumb.info("Appear EmealView")
        }
    }

    func loadTransactions() async {
        guard let cardnumber = settings.autoloadCardnumber,
              let password = settings.autoloadPassword
        else { return }
        await api.loadTransactions(cardnumber: cardnumber, password: password)
    }
}

struct EmealView_Previews: PreviewProvider {
    static var previews: some View {
        let settings = Settings()

        return EmealView()
            .environmentObject(API())
            .environmentObject(settings)
    }
}
