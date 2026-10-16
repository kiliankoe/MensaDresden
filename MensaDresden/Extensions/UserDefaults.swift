import Foundation

extension UserDefaults {
    static var mensaDresdenGroup = UserDefaults(suiteName: "group.io.kilian.MensaDresden")!

    func moveValues(forKeys keys: [String], to destination: UserDefaults) {
        for key in keys {
            guard let value = object(forKey: key) else { continue }
            destination.set(value, forKey: key)
            removeObject(forKey: key)
        }
    }
}
