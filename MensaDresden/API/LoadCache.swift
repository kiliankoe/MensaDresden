import Foundation

/// Keeps the latest result of an async load per key. Views can request a load on every appearance:
/// a load already running for the key is joined, and a fresh result is reused instead of fetched again.
@MainActor
final class LoadCache<Key: Hashable, Value> {
  private struct Entry {
    let result: Result<Value, Error>
    let date: Date
  }

  private struct RunningLoad {
    let id: UUID
    let task: Task<Void, Never>
  }

  private let maxAge: TimeInterval
  private let now: () -> Date
  private var entries: [Key: Entry] = [:]
  private var running: [Key: RunningLoad] = [:]

  /// Called after a result was stored or results were removed.
  var onChange: () -> Void = {}

  init(maxAge: TimeInterval, now: @escaping () -> Date = Date.init) {
    self.maxAge = maxAge
    self.now = now
  }

  /// Latest result for `key`, or `.loading` if no load has finished for it yet.
  func result(for key: Key) -> LoadingResult<Value> {
    guard let entry = entries[key] else { return .loading }
    return LoadingResult(from: entry.result)
  }

  /// Loads `key` unless a successful result younger than `maxAge` exists. `force` loads regardless of age.
  /// If a load for `key` is already running, waits for it instead of calling `fetch`.
  func load(_ key: Key, force: Bool = false, fetch: @escaping () async throws -> Value) async {
    if let load = running[key] {
      await load.task.value
      return
    }
    if !force, let entry = entries[key], case .success = entry.result,
      now().timeIntervalSince(entry.date) < maxAge
    {
      return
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
      entries[key] = Entry(result: result, date: now())
      onChange()
    }
    running[key] = RunningLoad(id: id, task: task)
    await task.value
  }

  /// Drops all results. Loads still running finish without storing their result.
  func removeAll() {
    running = [:]
    entries = [:]
    onChange()
  }
}
