import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The support strip (#1536): the three community links point at
/// `SupportLinks`' URLs and nowhere else, the marks ship as
/// template images, the footer's About goes through the shell's
/// action rather than a sheet of the strip's own, and the footer
/// carries the tour's permanent door (#1754).
///
/// `@MainActor` for `BrandAssets`' image loads; nothing else.
@Suite("Support strip", .tags(.census))
@MainActor
struct SupportStripTests {
    private var strip: String {
        get throws {
            let url = SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Support/SupportStrip.swift"
                )
            return try SourceScan.blankedSource(at: url)
        }
    }

    @Test("The three links are SupportLinks', each drawn once")
    func linksAreTheSupportLinks() throws {
        let source = try strip
        for needle in [
            "url:SupportLinks.discord", "url:SupportLinks.gitHub",
            "url:SupportLinks.koFi",
        ] {
            #expect(
                source.split(whereSeparator: \.isWhitespace).joined()
                    .occurrences(of: needle) == 1,
                Comment(rawValue: needle)
            )
        }
        // No URL is spelled beside the strip: a link is a
        // `SupportLinks` constant or it does not exist.
        #expect(!source.contains("URL(string:"))
    }

    @Test("The Discord link is the server invite, on discord.gg")
    func discordLinkIsTheServer() {
        #expect(SupportLinks.discord.host == "discord.gg")
        #expect(SupportLinks.discord.pathComponents.count == 2)
        #expect(SupportLinks.website.host == "kiwidesk.kiwicanopy.com")
    }

    @Test("The marks ship, and as template images")
    func marksAreTemplates() throws {
        for (name, mark) in [
            ("MarkDiscord", BrandAssets.markDiscord),
            ("MarkGitHub", BrandAssets.markGitHub),
            ("MarkKofi", BrandAssets.markKofi),
        ] {
            let image = try #require(mark, Comment(rawValue: name))
            #expect(image.isTemplate, Comment(rawValue: name))
        }
    }

    /// The banner's door retires after one use, so the footer is
    /// the tour's permanent one (#1754): it replays the tour where
    /// the banner does, never through the grant-step door, and it
    /// sits before About.
    @Test("The footer carries the tour's permanent door, before About")
    func footerCarriesTheTourDoor() throws {
        let source = try strip.split(whereSeparator: \.isWhitespace)
            .joined()
        let tour = try #require(
            source.range(of: "Button(action:{model.onShowTour()})")
        )
        let about = try #require(source.range(of: "Button(action:openAbout)"))
        #expect(tour.upperBound < about.lowerBound)
    }

    /// One permanent door (#1754 ruling): the tour replays from
    /// the first-run banner and the footer, and nowhere else, so a
    /// second standing door cannot appear beside them unruled.
    @Test("The tour replays from the banner and the footer only")
    func tourDoorsAreRuled() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 50)
        var callers: Set<String> = []
        for url in files {
            let text = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            if text.contains(".onShowTour()") {
                callers.insert(url.lastPathComponent)
            }
        }
        #expect(
            callers == ["FirstRunBanner.swift", "SupportStrip.swift"]
        )
    }

    /// What's new sits beside the version it describes, ahead of
    /// the tour and About (#2308), and opens through the
    /// coordinator's one browse door.
    @Test("The footer leads with What's new, through the browse door")
    func footerLeadsWithWhatsNew() throws {
        let source = try strip.split(whereSeparator: \.isWhitespace)
            .joined()
        let whatsNew = try #require(
            source.range(
                of: "Button(action:{model.updater.whatsNew?.browse()})"
            )
        )
        let tour = try #require(
            source.range(of: "Button(action:{model.onShowTour()})")
        )
        #expect(whatsNew.upperBound < tour.lowerBound)
    }

    /// The bug form's one door (#3214): the footer link, between
    /// the tour and About, and no second caller beside it.
    @Test("The footer carries Report a problem, its one door")
    func footerCarriesTheReportDoor() throws {
        let source = try strip.split(whereSeparator: \.isWhitespace)
            .joined()
        let tour = try #require(
            source.range(of: "Button(action:{model.onShowTour()})")
        )
        let report = try #require(
            source.range(
                of: "Button(action:{Task{awaitmodel.reportProblem()}})"
            )
        )
        let about = try #require(source.range(of: "Button(action:openAbout)"))
        #expect(tour.upperBound < report.lowerBound)
        #expect(report.upperBound < about.lowerBound)
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let files = try SourceScan.censusSources(under: root)
        #expect(files.count > 50)
        var callers: Set<String> = []
        var readers: Set<String> = []
        for url in files {
            let text = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            if text.contains(".reportProblem") {
                callers.insert(url.lastPathComponent)
            }
            // The form's address has one reader, the action itself:
            // a door that opened it past the action would pass above.
            if text.contains("problemReport") {
                readers.insert(url.lastPathComponent)
            }
        }
        #expect(callers == ["SupportStrip.swift"])
        // `open_whats_new`'s door is the app delegate's hook alone
        // (#4185).
        var verbCallers: Set<String> = []
        for url in try SourceScan.censusSources(under: root) {
            let text = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            if text.contains(".browse(at:") {
                verbCallers.insert(url.lastPathComponent)
            }
        }
        #expect(verbCallers == ["AppDelegate.swift"])
        #expect(readers == ["SettingsModel+ReportProblem.swift"])
    }

    /// One door to the notes (#2308, amending #1536's exclusive
    /// placement): the strip's footer browses, and About no longer
    /// carries a Release Notes link beside it.
    @Test("the strip's footer is the one door to the notes")
    func notesHaveOneDoor() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var callers: Set<String> = []
        for url in try SourceScan.censusSources(under: root) {
            let text = SourceScan.stripComments(
                try String(contentsOf: url, encoding: .utf8)
            )
            if text.contains(".browse()") {
                callers.insert(url.lastPathComponent)
            }
        }
        #expect(callers == ["SupportStrip.swift"])
        // About's links are License, Acknowledgements and Website:
        // a fourth, whatever its URL, is a second door.
        let about = try SourceScan.blankedSource(
            at: root.appendingPathComponent(
                "Settings/Support/AboutSheet.swift"
            )
        ).split(whereSeparator: \.isWhitespace).joined()
        #expect(about.occurrences(of: "link(L(") == 3)
        // The helper's own `Link` is the one; no other opener.
        #expect(about.occurrences(of: "Link(destination:") == 1)
        #expect(!about.contains("NSWorkspace"))
        #expect(!about.contains("SupportLinks.releases"))
    }

    @Test("About is the shell's action, not a sheet of the strip's")
    func aboutGoesThroughTheShell() throws {
        let source = try strip
        #expect(source.contains("@Environment(\\.openAbout)"))
        #expect(!source.contains(".sheet("))
    }
}
