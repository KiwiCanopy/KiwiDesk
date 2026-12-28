import Foundation
import Testing

/// `makeScratchDefaults` keeps every value in memory (#4413). It
/// overrides Foundation's keyed methods alone, so each typed accessor
/// is held to going through them. `TestScratch.swift`'s GUI twin is
/// pinned identical (`MachineTouchTests`).
@Suite("Scratch defaults stay in memory (#4413)")
struct ScratchDefaultsTests {
    @Test("every typed accessor goes through the memory store")
    func typedAccessors() {
        let store = makeScratchDefaults()
        let url = URL(fileURLWithPath: "/kd/look.json")
        store.set("de", forKey: "string")
        store.set(true, forKey: "bool")
        store.set(7, forKey: "integer")
        store.set(Float(1.5), forKey: "float")
        store.set(2.5, forKey: "double")
        store.set(url, forKey: "url")
        store.set(Data([1, 2]), forKey: "data")
        store.set(["a", "b"], forKey: "array")
        store.set(["k": 1], forKey: "dictionary")

        #expect(store.string(forKey: "string") == "de")
        #expect(store.bool(forKey: "bool"))
        #expect(store.integer(forKey: "integer") == 7)
        #expect(store.float(forKey: "float") == 1.5)
        #expect(store.double(forKey: "double") == 2.5)
        #expect(store.url(forKey: "url") == url)
        #expect(store.data(forKey: "data") == Data([1, 2]))
        #expect(store.array(forKey: "array")?.count == 2)
        #expect(store.stringArray(forKey: "array") == ["a", "b"])
        #expect(store.dictionary(forKey: "dictionary")?["k"] as? Int == 1)
        // A setter that went round the store would be missing here.
        #expect(
            Set(store.dictionaryRepresentation().keys) == [
                "string", "bool", "integer", "float", "double", "url",
                "data", "array", "dictionary",
            ]
        )
    }

    @Test("a removed value falls back to its registered default")
    func registeredDefaults() {
        let store = makeScratchDefaults()
        store.register(defaults: ["n": 1])
        store.set(2, forKey: "n")
        #expect(store.integer(forKey: "n") == 2)
        store.removeObject(forKey: "n")
        #expect(store.integer(forKey: "n") == 1)
        store.set(3, forKey: "n")
        store.set(nil, forKey: "n")
        #expect(store.integer(forKey: "n") == 1)
    }

    @Test("a store sees neither another store nor the Mac's settings")
    func isolated() {
        let store = makeScratchDefaults()
        store.set(1, forKey: "n")
        #expect(makeScratchDefaults().object(forKey: "n") == nil)
        // Every real suite reads this one through.
        #expect(store.object(forKey: "AppleLanguages") == nil)
    }
}
