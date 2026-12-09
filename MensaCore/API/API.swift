import EmealKit
import Foundation
import Observation
import os.log

@Observable
class API {
  private let settings: Settings
  private let launchDataModeOverride: AppDataMode?

  var hasDataModeLaunchOverride: Bool {
    launchDataModeOverride != nil
  }

  private var dataMode: AppDataMode {
    launchDataModeOverride ?? settings.appDataMode
  }

  private var usesFixtureData: Bool {
    dataMode == .fixtures
  }

  init(settings: Settings) {
    self.settings = settings
    self.launchDataModeOverride = AppDataMode.from(
      launchEnvironment: ProcessInfo.processInfo.environment)

    Task {
      await loadCanteens()
    }
  }

  func reloadDataSource() {
    mealCache.removeAll()
    transactionCache.removeAll()

    Task {
      await loadCanteens()
    }
  }

  // MARK: Canteens

  // Canteens are cached indefinitely since they're not expected to change during the app's runtime.
  var canteens: LoadingResult<[Canteen]> = .loading

  /// Get a list of available canteens, stored in `API.canteens`. Observe that value for updates.
  func loadCanteens() async {
    Logger.api.info("Loading canteens")
    self.canteens = .loading

    if usesFixtureData {
      let fixtureCanteens = FixtureData.canteens
      Logger.api.info("Successfully loaded \(fixtureCanteens.count) fixture canteens")
      self.canteens = .success(fixtureCanteens)
      return
    }

    do {
      let canteens = try await Canteen.all()
      Logger.api.info("Successfully loaded \(canteens.count) canteens")
      self.canteens = .success(canteens)
    } catch {
      Logger.api.error("Failed loading canteens: \(error.localizedDescription)")
      self.canteens = .failure(error)
      track(error: error, signalType: .apiFailedCanteenLoading)
    }
  }

  // MARK: Meals

  struct MealCacheKey: Hashable {
    let canteenId: Int
    let date: Date
  }

  // Meals are reloaded after two minutes, since they can sell out during the day.
  private let mealCache = LoadCache<MealCacheKey, [Meal]>(maxAge: 2 * 60)

  /// Loads meals unless a result younger than two minutes is cached. `force` reloads regardless.
  func loadMeals(for canteenId: Int, on date: Date, force: Bool = false) async {
    let fixtureMode = usesFixtureData
    await mealCache.load(MealCacheKey(canteenId: canteenId, date: date), force: force) {
      Logger.api.info("Loading meals for canteen \(canteenId) on \(date)")

      if fixtureMode {
        let fixtureMeals = FixtureData.meals(for: canteenId)
        Logger.api.info("Successfully loaded \(fixtureMeals.count) fixture meals")
        return fixtureMeals
      }

      do {
        let meals = try await Meal.for(canteen: canteenId, on: date)
        Logger.api.info("Successfully loaded \(meals.count) meals")
        return meals
      } catch {
        Logger.api.error("Failed loading meals: \(String(describing: error))")
        self.track(
          error: error, signalType: .apiFailedMealLoading,
          with: [
            "canteenID": String(canteenId),
            "date": date.formatted(
              Date.ISO8601FormatStyle(timeZone: .current).year().month().day()),
          ])
        throw error
      }
    }
  }

  /// Meals available at a canteen on a date, as far as they have been loaded with `loadMeals(for:on:force:)`.
  func meals(for canteenId: Int, on date: Date) -> LoadingResult<[Meal]> {
    let result = mealCache.result(for: MealCacheKey(canteenId: canteenId, date: date))
    // Sorted on every read, since the order depends on the time of day and the user's preferences.
    guard case .success(let meals) = result else { return result }
    return .success(meals.sorted(by: mealComparator()))
  }

  private func mealComparator() -> (Meal, Meal) -> Bool {
    let fixtureMode = usesFixtureData
    let preferences = MealPreferences(defaults: .mensaDresdenGroup)

    return { lhs, rhs in
      let lhsIsSoldOut = lhs.isSoldOut ?? false
      let rhsIsSoldOut = rhs.isSoldOut ?? false
      if lhsIsSoldOut != rhsIsSoldOut {
        return !lhsIsSoldOut
      }

      let lhsIsBad = !preferences.allows(lhs)
      let rhsIsBad = !preferences.allows(rhs)

      switch (lhsIsBad, rhsIsBad) {
      case (true, true), (false, false):
        let currentTime = fixtureMode ? 12 : Calendar.current.component(.hour, from: Date())

        switch (lhs.isDinner, rhs.isDinner) {
        case (true, true), (false, false):
          // Both are good/bad and both are dinner or not, so we're sorting based on name
          return lhs.category < rhs.category
        case (true, false):
          // Dinner should be at bottom before 3pm, at top after
          return currentTime > 15
        case (false, true):
          return currentTime < 15
        }
      case (true, false):
        return false
      case (false, true):
        return true
      }
    }
  }

  // MARK: Transactions

  // Each load logs in to the Cardservice, which rate limits logins.
  private let transactionCache = LoadCache<String, [Transaction]>(maxAge: 10 * 60)

  /// Loads transactions unless a result younger than ten minutes is cached. `force` reloads regardless.
  func loadTransactions(cardnumber: String, password: String, force: Bool = false) async {
    let fixtureMode = usesFixtureData
    await transactionCache.load(cardnumber, force: force) {
      Logger.api.info("Loading transactions for \(cardnumber, privacy: .private)")
      if fixtureMode || (cardnumber == "appledemo" && password == "appledemo") {
        Logger.api.info("Returning example transactions")
        return Transaction.extensiveExampleValues.reversed()
      }

      let calendar = Calendar(identifier: .gregorian)
      let hundredEightyDaysAgo = calendar.date(byAdding: .day, value: -180, to: Date()) ?? Date()

      do {
        let card = try await Cardservice.login(username: cardnumber, password: password)
        let transactions = try await card.transactions(begin: hundredEightyDaysAgo)
        Logger.api.info("Successfully loaded \(transactions.count) transactions")
        return transactions.reversed()
      } catch {
        Logger.api.error("Failed loading transactions: \(String(describing: error))")
        self.track(error: error, signalType: .apiFailedAutoloadTransactionsLoading)
        if let cardserviceError = error as? CardserviceError {
          throw CardserviceErrorWrapper(error: cardserviceError)
        }
        throw error
      }
    }
  }

  /// Transactions of the card in the Autoload settings, as far as they have been loaded with
  /// `loadTransactions(cardnumber:password:force:)`.
  func transactions() -> LoadingResult<[Transaction]> {
    transactionCache.result(for: settings.autoloadCardnumber ?? "")
  }

  // MARK: Contributors

  /// The repository's contributors from GitHub, or the bundled list when they can't be loaded.
  func loadContributors() async -> [Contributor] {
    if usesFixtureData {
      return Contributor.bundled
    }

    do {
      let (data, _) = try await URLSession.shared.data(from: Contributor.gitHubURL)
      return try Contributor.list(fromGitHubResponse: data)
    } catch {
      // Not tracked, the bundled list is an adequate fallback.
      Logger.api.error("Failed loading contributors: \(error.localizedDescription)")
      return Contributor.bundled
    }
  }

  // MARK: Error Analytics

  func track(error: Error, signalType: Analytics, with otherData: [String: String] = [:]) {
    // These are errors that I don't care about, no need to track them.
    let allowedErrorCodes = [
      NSURLErrorNotConnectedToInternet,
      NSURLErrorTimedOut,
      NSURLErrorCallIsActive,
      NSURLErrorDataNotAllowed,
      NSURLErrorInternationalRoamingOff,
    ]
    let description: String
    switch error {
    case let error as EmealError:
      switch error {
      case .other(let wrapped):
        track(error: wrapped, signalType: signalType, with: otherData)
        return
      case .unknown:
        description = String(describing: error)
      }
    case let error as CardserviceError:
      switch error {
      case .network(let wrapped):
        if let wrapped {
          track(error: wrapped, signalType: signalType, with: otherData)
          return
        } else {
          description = String(describing: error)
        }
      case .decoding(let wrapped):
        switch wrapped {
        case .other(let otherError):
          track(error: otherError, signalType: signalType, with: otherData)
          return
        case .unknownPaymentType, .unexpectedDateFormat:
          description = String(describing: error)
        }
      case .invalidURL, .noCardDetails, .invalidLoginCredentials, .rateLimited, .server:
        description = String(describing: error)
      }
    case let error as DecodingError:
      // TODO: Is there anything more helpful I can do here instead?
      // This is the error that keeps popping up on Monday evenings for the Meal API.
      description = String(describing: error)
    default:
      let nsError = error as NSError
      guard !allowedErrorCodes.contains(nsError.code) else { return }
      description = "\(nsError.code)"
    }
    Analytics.send(
      signalType,
      with: [
        "error": description,
        "errorCode": "\(error._code)",
      ].merging(otherData, uniquingKeysWith: { lhs, _ in lhs }))
  }
}
