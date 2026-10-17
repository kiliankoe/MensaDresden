import SwiftUI

extension Binding {
  func `default`<T>(_ defaultValue: T) -> Binding<T> where Value == T? {
    Binding<T>(
      get: {
        wrappedValue ?? defaultValue
      },
      set: { newValue in
        wrappedValue = newValue
      }
    )
  }

  /// On while `element` is not in the array. Turning it off adds `element`, turning it on removes it.
  func excludes<Element: Equatable>(_ element: Element) -> Binding<Bool> where Value == [Element] {
    Binding<Bool>(
      get: {
        !wrappedValue.contains(element)
      },
      set: { excludesElement in
        if excludesElement {
          wrappedValue.removeAll { $0 == element }
        } else if !wrappedValue.contains(element) {
          wrappedValue.append(element)
        }
      }
    )
  }
}
