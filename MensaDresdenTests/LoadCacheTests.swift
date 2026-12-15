import Foundation
import Observation
import Testing

@MainActor
struct LoadCacheTests {
  private struct TestError: Error {}

  private final class Clock {
    var now = Date(timeIntervalSince1970: 1_790_000_000)
    func advance(by seconds: TimeInterval) { now = now.addingTimeInterval(seconds) }
  }

  /// A fetch whose completion the test controls, so concurrency tests need no sleeps.
  @MainActor
  private final class Gate {
    private(set) var calls = 0
    private var pending: CheckedContinuation<Int, Error>?
    private var startWaiters: [CheckedContinuation<Void, Never>] = []

    func fetch() async throws -> Int {
      calls += 1
      return try await withCheckedThrowingContinuation { continuation in
        pending = continuation
        for waiter in startWaiters {
          waiter.resume()
        }
        startWaiters = []
      }
    }

    /// Returns once a fetch is suspended and waiting to be resumed.
    func waitUntilPending() async {
      if pending != nil { return }
      await withCheckedContinuation { startWaiters.append($0) }
    }

    func succeed(_ value: Int) {
      pending?.resume(returning: value)
      pending = nil
    }
  }

  private let clock = Clock()

  private func makeCache(maxAge: TimeInterval = 60) -> LoadCache<String, Int> {
    let clock = clock
    return LoadCache(maxAge: maxAge, now: { clock.now })
  }

  /// Runs `cache.load` in a task and returns once it has entered `load` and suspended there.
  /// Relies on the main actor running the task's synchronous prefix before the test resumes.
  private func startLoad(
    _ cache: LoadCache<String, Int>, _ key: String, force: Bool = false,
    fetch: @escaping () async throws -> Int
  ) async -> Task<Void, Never> {
    var task: Task<Void, Never>!
    await withCheckedContinuation { entered in
      task = Task {
        entered.resume()
        await cache.load(key, force: force, fetch: fetch)
      }
    }
    return task
  }

  /// Counts how often observers of `result(for:)` were told about a change.
  @MainActor
  private final class Observer {
    private(set) var changes = 0

    /// Observes the results for `keys` until the next change. Observation fires before the change
    /// is applied, so this only counts and leaves reading the new value to the test.
    func observe(_ cache: LoadCache<String, Int>, _ keys: String...) {
      withObservationTracking {
        for key in keys { _ = cache.result(for: key) }
      } onChange: {
        MainActor.assumeIsolated { self.changes += 1 }
      }
    }
  }

  private func value(_ result: LoadingResult<Int>) -> Int? {
    if case .success(let value) = result { return value }
    return nil
  }

  private func isLoading(_ result: LoadingResult<Int>) -> Bool {
    if case .loading = result { return true }
    return false
  }

  // MARK: Storing results

  @Test func isLoadingBeforeAnyLoadFinished() {
    let cache = makeCache()
    #expect(isLoading(cache.result(for: "a")))
  }

  @Test func storesSuccess() async {
    let cache = makeCache()
    await cache.load("a") { 42 }
    #expect(value(cache.result(for: "a")) == 42)
  }

  @Test func storesFailure() async {
    let cache = makeCache()
    await cache.load("a") { throw TestError() }
    guard case .failure(let error) = cache.result(for: "a") else {
      Issue.record("expected failure, got \(cache.result(for: "a"))")
      return
    }
    #expect(error is TestError)
  }

  @Test func keysAreIndependent() async {
    let cache = makeCache()
    var calls = 0
    await cache.load("a") {
      calls += 1
      return 1
    }
    await cache.load("b") {
      calls += 1
      return 2
    }
    #expect(calls == 2)
    #expect(value(cache.result(for: "a")) == 1)
    #expect(value(cache.result(for: "b")) == 2)
    #expect(isLoading(cache.result(for: "c")))
  }

  @Test func notifiesOnceWhenStoringResult() async {
    let cache = makeCache()
    let gate = Gate()
    let load = await startLoad(cache, "a") { try await gate.fetch() }
    await gate.waitUntilPending()
    // Observing only once the fetch is running isolates the notification for storing its result.
    let observer = Observer()
    observer.observe(cache, "a")

    gate.succeed(7)
    await load.value

    #expect(observer.changes == 1)
    #expect(value(cache.result(for: "a")) == 7)
  }

  // MARK: Freshness

  @Test func reusesResultYoungerThanMaxAge() async {
    let cache = makeCache(maxAge: 60)
    var calls = 0
    await cache.load("a") {
      calls += 1
      return calls
    }
    clock.advance(by: 59)
    await cache.load("a") {
      calls += 1
      return calls
    }
    #expect(calls == 1)
    #expect(value(cache.result(for: "a")) == 1)
  }

  @Test func refetchesResultOlderThanMaxAge() async {
    let cache = makeCache(maxAge: 60)
    var calls = 0
    await cache.load("a") {
      calls += 1
      return calls
    }
    clock.advance(by: 61)
    await cache.load("a") {
      calls += 1
      return calls
    }
    #expect(calls == 2)
    #expect(value(cache.result(for: "a")) == 2)
  }

  @Test func forceRefetchesFreshResult() async {
    let cache = makeCache(maxAge: 60)
    var calls = 0
    await cache.load("a") {
      calls += 1
      return calls
    }
    await cache.load("a", force: true) {
      calls += 1
      return calls
    }
    #expect(calls == 2)
    #expect(value(cache.result(for: "a")) == 2)
  }

  // MARK: Concurrency

  @Test func joinsRunningLoadForSameKey() async {
    // A zero max age keeps the stored result from counting as fresh, so only joining avoids a second fetch.
    let cache = makeCache(maxAge: 0)
    let gate = Gate()
    let first = await startLoad(cache, "a") { try await gate.fetch() }
    await gate.waitUntilPending()
    let second = await startLoad(cache, "a") { try await gate.fetch() }

    gate.succeed(5)
    // The joined load must not return before the result is stored.
    await second.value
    #expect(value(cache.result(for: "a")) == 5)
    await first.value

    #expect(gate.calls == 1)
  }

  @Test func keepsPreviousResultReadableDuringReload() async {
    let cache = makeCache()
    await cache.load("a") { 1 }
    let gate = Gate()
    let reload = await startLoad(cache, "a", force: true) { try await gate.fetch() }
    await gate.waitUntilPending()

    #expect(value(cache.result(for: "a")) == 1)

    gate.succeed(2)
    await reload.value
    #expect(value(cache.result(for: "a")) == 2)
  }

  // MARK: removeAll

  @Test func removeAllDropsResultsAndNotifies() async {
    let cache = makeCache()
    await cache.load("a") { 1 }
    await cache.load("b") { 2 }
    let observerOfA = Observer()
    observerOfA.observe(cache, "a")
    let observerOfB = Observer()
    observerOfB.observe(cache, "b")

    cache.removeAll()

    #expect(isLoading(cache.result(for: "a")))
    #expect(isLoading(cache.result(for: "b")))
    #expect(observerOfA.changes == 1)
    #expect(observerOfB.changes == 1)
  }

  @Test func loadAfterRemoveAllFetchesAgain() async {
    let cache = makeCache(maxAge: 60)
    var calls = 0
    await cache.load("a") {
      calls += 1
      return calls
    }
    cache.removeAll()
    await cache.load("a") {
      calls += 1
      return calls
    }
    #expect(calls == 2)
    #expect(value(cache.result(for: "a")) == 2)
  }

  @Test func loadRunningDuringRemoveAllDoesNotStoreItsResult() async {
    let cache = makeCache()
    let gate = Gate()
    let load = await startLoad(cache, "a") { try await gate.fetch() }
    await gate.waitUntilPending()

    cache.removeAll()
    let observer = Observer()
    observer.observe(cache, "a")
    gate.succeed(9)
    await load.value

    #expect(isLoading(cache.result(for: "a")))
    #expect(observer.changes == 0)
  }

  @Test func loadAfterRemoveAllDoesNotJoinOutdatedLoad() async {
    let cache = makeCache()
    let outdated = Gate()
    let outdatedLoad = await startLoad(cache, "a") { try await outdated.fetch() }
    await outdated.waitUntilPending()

    cache.removeAll()
    await cache.load("a") { 2 }
    #expect(value(cache.result(for: "a")) == 2)

    outdated.succeed(1)
    await outdatedLoad.value
    #expect(value(cache.result(for: "a")) == 2)
  }

  // MARK: Failed reloads

  private func isFailure(_ result: LoadingResult<Int>) -> Bool {
    if case .failure(let error) = result { return error is TestError }
    return false
  }

  @Test func failedForcedReloadKeepsEarlierValue() async {
    let cache = makeCache()
    await cache.load("a") { 1 }
    await cache.load("a", force: true) { throw TestError() }
    #expect(value(cache.result(for: "a")) == 1)
  }

  @Test func failedReloadOfOldValueKeepsItAndFetchesAgainNextTime() async {
    let cache = makeCache(maxAge: 60)
    await cache.load("a") { 1 }
    clock.advance(by: 61)
    await cache.load("a") { throw TestError() }
    #expect(value(cache.result(for: "a")) == 1)

    // The failure must not make the kept value count as fresh.
    var calls = 0
    await cache.load("a") {
      calls += 1
      return 2
    }
    #expect(calls == 1)
    #expect(value(cache.result(for: "a")) == 2)
  }

  @Test func failureReplacesEarlierFailure() async {
    let cache = makeCache()
    await cache.load("a") { throw TestError() }
    await cache.load("a", force: true) { throw TestError() }
    #expect(isFailure(cache.result(for: "a")))
  }

  @Test func failureAfterRemoveAllIsStored() async {
    let cache = makeCache()
    await cache.load("a") { 1 }
    cache.removeAll()
    await cache.load("a") { throw TestError() }
    #expect(isFailure(cache.result(for: "a")))
  }

  @Test func retryAfterFailureIsLoading() async {
    let cache = makeCache()
    await cache.load("a") { throw TestError() }
    let gate = Gate()
    let retry = await startLoad(cache, "a", force: true) { try await gate.fetch() }
    await gate.waitUntilPending()

    #expect(isLoading(cache.result(for: "a")))

    gate.succeed(1)
    await retry.value
  }

  @Test func reloadErrorLastsUntilNextSuccess() async {
    let cache = makeCache()
    await cache.load("a") { 1 }
    await cache.load("a", force: true) { throw TestError() }
    #expect(cache.reloadError(for: "a") is TestError)

    await cache.load("a", force: true) { 2 }
    #expect(cache.reloadError(for: "a") == nil)
  }

  @Test func noReloadErrorWithoutEarlierValue() async {
    let cache = makeCache()
    await cache.load("a") { throw TestError() }
    #expect(cache.reloadError(for: "a") == nil)
  }

  // MARK: Restoring stored values

  @Test func restoredValueAgesFromItsDate() async {
    let cache = makeCache(maxAge: 60)
    cache.restore("a") { (value: 1, date: clock.now.addingTimeInterval(-30)) }
    #expect(value(cache.result(for: "a")) == 1)

    var calls = 0
    await cache.load("a") {
      calls += 1
      return 2
    }
    #expect(calls == 0)

    clock.advance(by: 31)
    await cache.load("a") {
      calls += 1
      return 2
    }
    #expect(calls == 1)
    #expect(value(cache.result(for: "a")) == 2)
  }

  @Test func valueFromTheFutureIsNotFresh() async {
    let cache = makeCache(maxAge: 60)
    cache.restore("a") { (value: 1, date: clock.now.addingTimeInterval(3600)) }
    await cache.load("a") { 2 }
    #expect(value(cache.result(for: "a")) == 2)
  }

  @Test func restoreKeepsExistingResult() async {
    let cache = makeCache()
    await cache.load("a") { 1 }
    cache.restore("a") { (value: 2, date: clock.now) }
    #expect(value(cache.result(for: "a")) == 1)
  }
}
