import SwiftUI
import WidgetKit
import EmealKit
import KeychainAccess
import os.log

struct EmealEntry: TimelineEntry {
    let date: Date
    /// Nil until the card has been scanned in the app.
    let scanDate: Date?
    let balance: Double
    let isEstimated: Bool

    static let placeholder = EmealEntry(date: Date(), scanDate: Date(), balance: 12.34, isEstimated: false)
}

struct EmealProvider: TimelineProvider {
    func placeholder(in context: Context) -> EmealEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (EmealEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
            return
        }
        Task { completion(await entry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EmealEntry>) -> Void) {
        Task {
            let entry = await entry()
            // Autoload transactions show up with a delay after paying, so frequent refreshes add little.
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(2 * 60 * 60))))
        }
    }

    private func entry() async -> EmealEntry {
        let defaults = UserDefaults.mensaDresdenGroup
        let scannedBalance = defaults.double(forKey: "emeal.currentbalance")
        let scanDate = defaults.object(forKey: "emeal.lastscan") as? Date

        guard let scanDate,
              defaults.string(forKey: "appDataMode") != AppDataMode.fixtures.rawValue,
              let balance = await AutoloadEstimate.shared.balance(scannedBalance: scannedBalance, scanDate: scanDate)
        else {
            return EmealEntry(date: Date(), scanDate: scanDate, balance: scannedBalance, isEstimated: false)
        }
        return EmealEntry(date: Date(), scanDate: scanDate, balance: balance, isEstimated: balance != scannedBalance)
    }
}

/// Every placed Emeal widget requests its own timeline, often all at once. Sharing one Autoload login between them
/// and caching the result in the app group keeps them from running into the card service's rate limit.
actor AutoloadEstimate {
    static let shared = AutoloadEstimate()

    private static let maxAge: TimeInterval = 60 * 60
    private let defaults = UserDefaults.mensaDresdenGroup
    private var inFlight: Task<Double?, Never>?

    /// The estimated balance, or nil without Autoload credentials or if loading the transactions failed.
    func balance(scannedBalance: Double, scanDate: Date) async -> Double? {
        guard let credentials = Self.credentials() else { return nil }

        // Failures are cached as well, so a changed password doesn't cause a failing login on every refresh.
        // A new scan or changed credentials make the cached result obsolete.
        if let fetchedAt = defaults.object(forKey: "emeal.widget.estimateFetchedAt") as? Date,
           Date().timeIntervalSince(fetchedAt) < Self.maxAge,
           defaults.object(forKey: "emeal.widget.estimateScanDate") as? Date == scanDate,
           defaults.string(forKey: "emeal.widget.estimateCardnumber") == credentials.cardnumber {
            return defaults.object(forKey: "emeal.widget.estimate") as? Double
        }

        if let inFlight {
            return await inFlight.value
        }
        let task = Task { await Self.fetchBalance(scannedBalance: scannedBalance, scanDate: scanDate, credentials: credentials) }
        inFlight = task
        let balance = await task.value
        inFlight = nil

        defaults.set(balance, forKey: "emeal.widget.estimate")
        defaults.set(scanDate, forKey: "emeal.widget.estimateScanDate")
        defaults.set(credentials.cardnumber, forKey: "emeal.widget.estimateCardnumber")
        defaults.set(Date(), forKey: "emeal.widget.estimateFetchedAt")
        return balance
    }

    private static func credentials() -> (cardnumber: String, password: String)? {
        guard let cardnumber = Keychain.autoload.autoloadCardnumber, !cardnumber.isEmpty,
              let password = Keychain.autoload.autoloadPassword, !password.isEmpty,
              // App Review's demo account only exists in the app's offline example data.
              cardnumber != "appledemo"
        else {
            return nil
        }
        return (cardnumber, password)
    }

    private static func fetchBalance(scannedBalance: Double, scanDate: Date, credentials: (cardnumber: String, password: String)) async -> Double? {
        // Matches the app's Autoload history, so both show the same estimate.
        guard let begin = Calendar(identifier: .gregorian).date(byAdding: .day, value: -180, to: Date()) else { return nil }

        do {
            let card = try await Cardservice.login(username: credentials.cardnumber, password: credentials.password)
            let transactions = try await card.transactions(begin: begin)
            return EmealBalance.estimate(scannedBalance: scannedBalance, scanDate: scanDate, transactions: transactions)
        } catch {
            Logger.widgets.error("Failed loading Autoload transactions: \(String(describing: error))")
            return nil
        }
    }
}

struct EmealWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "EmealWidget", provider: EmealProvider()) { entry in
            EmealWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color.emealGreen
                }
                .widgetURL(WidgetLink.emeal)
        }
        .configurationDisplayName("widget.emeal.name")
        .description("widget.emeal.description")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct EmealWidgetView: View {
    let entry: EmealEntry

    @Environment(\.widgetFamily) private var family

    private var balanceText: String {
        Formatter.priceString(for: entry.balance) ?? ""
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(entry.scanDate == nil ? "–" : balanceText, systemImage: "creditcard")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "creditcard")
                        .font(.caption2)
                    Text(verbatim: entry.scanDate == nil ? "–" : entry.balance.formatted(.currency(code: "EUR").precision(.fractionLength(0)).rounded(rule: .down)))
                        .font(.headline)
                        .minimumScaleFactor(0.5)
                }
            }
        case .accessoryRectangular:
            // Matches the meals widget's header and caption sizes, which fit the lock screen's height.
            VStack(alignment: .leading, spacing: 0) {
                Label {
                    Text(verbatim: "Emeal")
                } icon: {
                    Image(systemName: "creditcard")
                }
                .font(.caption.bold())
                if entry.scanDate == nil {
                    Text("widget.emeal.no-scan")
                        .font(.caption)
                } else {
                    Text(verbatim: balanceText)
                        .font(.title3.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    status
                        .font(.caption)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        default:
            VStack(alignment: .leading) {
                Text(verbatim: "Emeal")
                    .font(.headline.smallCaps())
                Spacer()
                if entry.scanDate == nil {
                    Text("widget.emeal.no-scan")
                        .font(.subheadline)
                } else {
                    Text(verbatim: balanceText)
                        .font(.title.bold())
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    status
                        .font(.caption)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var status: some View {
        if entry.isEstimated {
            Text("widget.emeal.estimated")
        } else if let scanDate = entry.scanDate {
            // Absolute, because a relative time would go stale between refreshes.
            Text(scanDate, format: .dateTime.day().month().hour().minute())
        }
    }
}

#Preview(as: .systemSmall) {
    EmealWidget()
} timeline: {
    EmealEntry.placeholder
    EmealEntry(date: Date(), scanDate: nil, balance: 0, isEstimated: false)
}
