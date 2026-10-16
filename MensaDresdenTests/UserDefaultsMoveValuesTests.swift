import Foundation
import Testing

struct UserDefaultsMoveValuesTests {
    @Test func movesValuesAndRemovesThemFromSource() {
        withTemporaryDefaults { source in
            withTemporaryDefaults { destination in
                source.set("vegan", forKey: "userDiet")
                source.set(["pork", "beef"], forKey: "ingredientBlacklist")
                source.set(true, forKey: "flag")
                source.set(4.5, forKey: "balance")
                source.set(Data([1, 2, 3]), forKey: "blob")
                let keys = ["userDiet", "ingredientBlacklist", "flag", "balance", "blob"]

                source.moveValues(forKeys: keys, to: destination)

                #expect(destination.string(forKey: "userDiet") == "vegan")
                #expect(destination.stringArray(forKey: "ingredientBlacklist") == ["pork", "beef"])
                #expect(destination.object(forKey: "flag") as? Bool == true)
                #expect(destination.double(forKey: "balance") == 4.5)
                #expect(destination.data(forKey: "blob") == Data([1, 2, 3]))
                for key in keys {
                    #expect(source.object(forKey: key) == nil)
                }
            }
        }
    }

    @Test func overwritesExistingDestinationValues() {
        withTemporaryDefaults { source in
            withTemporaryDefaults { destination in
                source.set("new", forKey: "key")
                destination.set("old", forKey: "key")
                source.moveValues(forKeys: ["key"], to: destination)
                #expect(destination.string(forKey: "key") == "new")
            }
        }
    }

    @Test func missingSourceValueLeavesDestinationUntouched() {
        withTemporaryDefaults { source in
            withTemporaryDefaults { destination in
                destination.set("keep", forKey: "key")
                source.moveValues(forKeys: ["key", "absent"], to: destination)
                #expect(destination.string(forKey: "key") == "keep")
                #expect(destination.object(forKey: "absent") == nil)
            }
        }
    }

    @Test func leavesUnlistedKeysAlone() {
        withTemporaryDefaults { source in
            withTemporaryDefaults { destination in
                source.set(1, forKey: "moved")
                source.set(2, forKey: "stays")
                source.moveValues(forKeys: ["moved"], to: destination)
                #expect(source.integer(forKey: "stays") == 2)
                #expect(destination.object(forKey: "stays") == nil)
            }
        }
    }

    @Test func emptyKeyListChangesNothing() {
        withTemporaryDefaults { source in
            withTemporaryDefaults { destination in
                source.set(1, forKey: "a")
                destination.set(2, forKey: "a")
                source.moveValues(forKeys: [], to: destination)
                #expect(source.integer(forKey: "a") == 1)
                #expect(destination.integer(forKey: "a") == 2)
            }
        }
    }

    @Test func movingTwiceIsHarmless() {
        withTemporaryDefaults { source in
            withTemporaryDefaults { destination in
                source.set("value", forKey: "key")
                source.moveValues(forKeys: ["key"], to: destination)
                source.moveValues(forKeys: ["key"], to: destination)
                #expect(destination.string(forKey: "key") == "value")
                #expect(source.object(forKey: "key") == nil)
            }
        }
    }
}
