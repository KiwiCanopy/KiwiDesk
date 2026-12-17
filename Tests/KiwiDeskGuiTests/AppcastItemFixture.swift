import Foundation
import ObjectiveC
import Sparkle
import Testing

@testable import KiwiDesk

/// The one builder of a fake offer (#3614): Sparkle's own reader
/// over a small appcast XML, since `SUAppcastItem` has no public
/// initializer and its dictionary one is deprecated. Every suite's
/// offer therefore carries the keys a real feed would give it.
///
/// `SUAppcast`'s reader is private, so it is called through the
/// ObjC runtime; a Sparkle bump that renames it fails each test
/// here by name rather than crashing the run.
enum AppcastItemFixture {
    /// The error slot is autoreleasing, as the ObjC method's is: a
    /// plain pointer over-releases the error of a refused feed.
    private typealias Reader =
        @convention(c) (
            AnyObject, Selector, NSData, NSURL?, AnyObject?, Int,
            AutoreleasingUnsafeMutablePointer<NSError?>?
        ) -> Unmanaged<AnyObject>?

    static let reader = NSSelectorFromString(
        "initWithXMLData:relativeToURL:stateResolver:"
            + "signingValidationStatus:error:"
    )

    /// One offer at `version`; `notes` is the structured notes'
    /// JSON, under the element `scripts/appcast-sync` writes.
    static func item(
        _ version: String,
        notes: String? = nil
    ) throws -> SUAppcastItem {
        try #require(items(in: xml(version, notes: notes)).first)
    }

    static func items(in xml: String) throws -> [SUAppcastItem] {
        try read(xml).items
    }

    /// Throws Sparkle's own error for a feed it refuses.
    static func read(_ xml: String) throws -> SUAppcast {
        let method = try #require(
            class_getInstanceMethod(SUAppcast.self, reader),
            "Sparkle's private appcast reader moved"
        )
        let read = unsafeBitCast(
            method_getImplementation(method),
            to: Reader.self
        )
        let empty = try #require(
            class_createInstance(SUAppcast.self, 0) as AnyObject?
        )
        var error: NSError?
        // An init consumes the +1 it is given and returns its own;
        // 0 is the feed's "signing not validated" status.
        let built = read(
            Unmanaged.passRetained(empty).takeUnretainedValue(),
            reader,
            Data(xml.utf8) as NSData,
            nil,
            nil,
            0,
            &error
        )
        if let error { throw error }
        return try #require(
            built?.takeRetainedValue() as? SUAppcast,
            "Sparkle read no appcast"
        )
    }

    private static func xml(_ version: String, notes: String?) -> String {
        let element = ReleaseNotes.element
        let body = notes.map {
            "<\(element)><![CDATA[\($0)]]></\(element)>"
        }
        return """
            <rss version="2.0"
              xmlns:sparkle="http://www.andymatuschak.org/\
            xml-namespaces/sparkle"
              xmlns:kiwidesk="https://example.invalid/notes">
            <channel><item>
              <sparkle:version>\(version)</sparkle:version>
              \(body ?? "")
              <enclosure url="https://example.invalid/K.zip"
                length="1" type="application/octet-stream" />
            </item></channel>
            </rss>
            """
    }
}

@Suite("Appcast item fixture")
struct AppcastItemFixtureTests {
    /// A feed Sparkle refuses fails by name, its error intact once
    /// the pool that held it has drained.
    @Test func refusedFeedThrows() {
        for _ in 0..<20 {
            _ = autoreleasepool {
                #expect(throws: (any Error).self) {
                    _ = try AppcastItemFixture.read("<rss><channel>")
                }
            }
        }
    }
}
