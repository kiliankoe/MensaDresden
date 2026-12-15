import Foundation
import Observation

/// Keeps the latest result of an async load per key. Views can request a load on every appearance:
/// a load already running for the key is joined, and a fresh result is reused instead of fetched again.
/// Views reading `result(for:)` are updated when a result is stored or removed.
@Observable
final class LoadCache<Key: Hashable, Value> {
  private struct Entry {
    let result: Result<Value, Error>
    let date: Date
    /// Why a later reload of a successful result failed.
    var reloadError: Error?
  }

  private struct RunningLoad {
    let id: UUID
    let task: Task<Void, Never>
  }

  private let maxAge: TimeInterval
  private let now: () -> Date
  private var entries: [Key: Entry] = [:]
  @ObservationIgnored private var running: [Key: RunningLoad] = [:]

  init(maxAge: TimeInterval, now: @escaping () -> Date = Date.init) {
    self.maxAge = maxAge
    self.now = now
  }

  /// Latest result for `key`, or `.loading` if no load has finished for it yet.
  func result(for key: Key) -> LoadingResult<Value> {
    guard let entry = entries[key] else { return .loading }
    return LoadingResult(from: entry.result)
  }

  /// Why the latest load failed while an earlier value is still available.
  func reloadError(for key: Key) -> Error? {
    entries[key]?.reloadError
  }

  /// Provides a value stored by an earlier launch, which ages from its own date.
  /// `stored` is only called if there's no result for `key` yet.
  func restore(_ key: Key, from stored: () -> (value: Value, date: Date)?) {
    guard entries[key] == nil, let stored = stored() else { return }
    entries[key] = Entry(result: .success(stored.value), date: stored.date)
  }

  /// Loads `key` unless a successful result younger than `maxAge` exists. `force` loads regardless of age.
  /// A failed load doesn't replace an earlier successful result.
  /// If a load for `key` is already running, waits for it instead of calling `fetch`.
  func load(_ key: Key, force: Bool = false, fetch: @escaping () async throws -> Value) async {
    if let load = running[key] {
      await load.task.value
      return
    }
    if !force, let entry = entries[key], case .success = entry.result,
      // A negative age means the device's clock has been changed.
      (0..<maxAge).contains(now().timeIntervalSince(entry.date))
    {
      return
    }

    // Shows that a retry is running.
    if case .failure = entries[key]?.result {
      entries[key] = nil
    }

    let id = UUID()
    let task = Task {
      let result: Result<Value, Error>
      do {
        result = .success(try await fetch())
      } catch {
        result = .failure(error)
      }
      // `removeAll()` may have replaced or dropped this load in the meantime.
      guard running[key]?.id == id else { return }
      running[key] = nil
      // A failure keeps an earlier value on screen. It keeps its date, so it's still reloaded once old.
      if case .failure(let error) = result, case .success = entries[key]?.result {
        entries[key]?.reloadError = error
        return
      }
      entries[key] = Entry(result: result, date: now())
    }
    running[key] = RunningLoad(id: id, task: task)
    await task.value
  }

  /// Drops all results. Loads still running finish without storing their result.
  func removeAll() {
    running = [:]
    entries = [:]
  }
}
