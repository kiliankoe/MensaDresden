import SwiftUI
import Testing

struct BindingExcludesTests {
  /// Backs the array binding the way a settings value would.
  private final class Box {
    var array: [String]
    init(_ array: [String]) { self.array = array }
    var binding: Binding<[String]> { Binding(get: { self.array }, set: { self.array = $0 }) }
  }

  nonisolated static let arrays: [[String]] = [
    [], ["a"], ["b"], ["a", "b"], ["b", "a", "c"], ["a", "a"], ["b", "a", "c", "a"],
  ]
  nonisolated static let elements = ["a", "b", "z"]

  /// Sets `element`'s toggle to `isOn` and checks the array against the expected outcome.
  private func set(_ box: Box, _ element: String, to isOn: Bool) {
    let before = box.array
    let toggle = box.binding.excludes(element)
    toggle.wrappedValue = isOn

    #expect(toggle.wrappedValue == isOn)
    #expect(box.array.contains(element) == !isOn)
    // Other elements keep their order and multiplicity.
    #expect(box.array.filter { $0 != element } == before.filter { $0 != element })
    if !isOn && before.contains(element) {
      #expect(box.array == before)
    } else if !isOn {
      #expect(box.array.filter { $0 == element }.count == 1)
    }
  }

  @Test(arguments: arrays, elements)
  func isOnWhileElementIsAbsent(array: [String], element: String) {
    #expect(Box(array).binding.excludes(element).wrappedValue == !array.contains(element))
  }

  @Test(arguments: arrays, elements)
  func turningOnRemovesEveryOccurrence(array: [String], element: String) {
    let box = Box(array)
    set(box, element, to: true)
    #expect(box.array == array.filter { $0 != element })
  }

  @Test(arguments: arrays, elements)
  func turningOffAddsElementOnce(array: [String], element: String) {
    let box = Box(array)
    set(box, element, to: false)
    set(box, element, to: false)
  }

  @Test(arguments: arrays, elements)
  func settingCurrentValueChangesNothing(array: [String], element: String) {
    let box = Box(array)
    box.binding.excludes(element).wrappedValue = !array.contains(element)
    #expect(box.array == array)
  }

  @Test(arguments: arrays, elements)
  func turningOffThenOnRestoresOtherElements(array: [String], element: String) {
    let box = Box(array)
    set(box, element, to: false)
    set(box, element, to: true)
    #expect(box.array == array.filter { $0 != element })
  }

  /// Toggles that share one array stay consistent through random sequences of changes.
  @Test(arguments: 0..<20)
  func randomTogglesKeepArrayConsistent(seed: Int) {
    var rng = SeededGenerator(seed: UInt64(seed))
    let alphabet = ["a", "b", "c", "d"]
    let start = (0..<Int.random(in: 0...6, using: &rng)).map { _ in
      alphabet.randomElement(using: &rng)!
    }
    let box = Box(start)
    for _ in 0..<30 {
      set(box, alphabet.randomElement(using: &rng)!, to: Bool.random(using: &rng))
    }
  }
}
