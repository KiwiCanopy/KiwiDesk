import AppKit
import Combine
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Sync across Macs row shows what the model holds, and the
/// model's one door stores a chosen folder (#4010). Main-actor spend:
/// a test core, four small renders and two pop-ups per catalog.
@Suite("Sync row state (#4010)", .serialized)
@MainActor
struct SyncRowStateTests {
    private func emptyFolder() throws -> URL {
        let url =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-sync-row-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
        return url
    }

    /// Leading, and wider than the row: its long folder name
    /// overflows a narrower frame, and a centered row then loses the
    /// checkbox off the left edge (#4276).
    private func hosted(_ model: SettingsModel) -> NSView {
        let view = NSHostingView(
            rootView: SyncAcrossMacsRow(model: model)
                .frame(width: 1200, height: 320, alignment: .topLeading)
        )
        view.frame = NSRect(x: 0, y: 0, width: 1200, height: 320)
        return view
    }

    private func picture(_ view: NSView) throws -> Data {
        // `onAppear`'s writes land a turn after the first layout.
        for _ in 0..<5 {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date())
        }
        let bitmap = try #require(
            view.bitmapImageRepForCachingDisplay(in: view.bounds)
        )
        view.cacheDisplay(in: view.bounds, to: bitmap)
        return try #require(
            bitmap.representation(using: .png, properties: [:])
        )
    }

    /// A row opened anew reads the model, so it is what the open one
    /// has to look like.
    @Test("Reset All Settings switches the open row's follow off")
    func resetReachesTheOpenRow() throws {
        LocalizationManager.shared.select("en")
        let model = makeTestModel()
        SyncFolderLocation.store(try emptyFolder(), in: model.preferences)
        model.syncFollows = true
        let row = hosted(model)
        _ = try picture(row)
        model.resetAllSettings(trash: {
            try FileManager.default.removeItem(at: $0)
        })
        #expect(!model.syncFollows)
        let anew = try picture(hosted(model))
        #expect(try picture(row) == anew)
        // The control: with the status off either way, only the switch
        // tells these two apart.
        #expect(model.sync.status == .off)
        model.coreHold = .notStarted
        model.syncFollows = true
        #expect(try picture(hosted(model)) != anew)
    }

    @Test("a chosen folder is followed once, and never the old one")
    func chosenFolderIsFollowedOnce() throws {
        let model = makeTestModel()
        let old = try emptyFolder()
        let new = try emptyFolder()
        SyncFolderLocation.store(old, in: model.preferences)
        model.syncFollows = false
        var watched: [URL] = []
        model.core.sync.makeWatch = { paths, _ in
            watched.append(contentsOf: paths.suffix(1))
            return nil
        }
        model.chooseSyncFolder(new)
        // Paths, not URLs: the stored folder comes back as a
        // directory URL, with its trailing slash.
        #expect(
            watched.map(\.standardizedFileURL.path)
                == [new.resolvingSymlinksInPath().standardizedFileURL.path]
        )
        #expect(model.syncFollows)
        #expect(
            model.core.sync.folder?.standardizedFileURL.path
                == new.standardizedFileURL.path
        )
    }

    @Test("forgetting the folder stops following and keeps the switch")
    func noFolder() throws {
        let model = makeTestModel()
        model.chooseSyncFolder(try emptyFolder())
        model.syncFollows = false
        model.chooseSyncFolder(nil)
        #expect(!model.syncFollows)
        model.chooseSyncFolder(try emptyFolder())
        model.chooseSyncFolder(nil)
        #expect(model.syncFollows)
        #expect(model.syncFolder == nil && model.core.sync.folder == nil)
    }

    /// Nothing else publishes before tiling starts: no status moves.
    @Test("each sync write redraws the row")
    func writesArePublished() throws {
        let model = makeTestModel()
        model.coreHold = .notStarted
        var published = 0
        let sink = model.objectWillChange.sink { published += 1 }
        defer { sink.cancel() }
        model.chooseSyncFolder(try emptyFolder())
        #expect(published == 1)
        model.syncFollows = false
        #expect(published == 2)
        #expect(model.core.sync.folder == nil)
    }

    /// The pop-up takes its title's width, so an uncut name pushes
    /// its label and itself out of the card (#4277).
    @Test("a long folder name leaves the row inside its card")
    func longFolderNameFits() throws {
        defer { LocalizationManager.shared.select("en") }
        let model = try ListPagesFixture.general()
        let name = try #require(model.syncFolder?.lastPathComponent)
        #expect(SyncAcrossMacsRow.shortened(name) != name)
        #expect(SyncAcrossMacsRow.shortened("Dropbox") == "Dropbox")
        for code in ListPagesFixture.codes {
            LocalizationManager.shared.select(code)
            func row(_ title: String) -> CGFloat {
                ListPagesFixture.natural(
                    DropdownRow(
                        label: SyncText.folderLabel,
                        spokenValue: title
                    ) {
                        Picker("", selection: .constant(0)) {
                            Label(title, systemImage: "folder").tag(0)
                        }
                    }
                )
            }
            let room = AppRuleRowFit.goalInterior
            let cut = row(SyncAcrossMacsRow.shortened(name))
            #expect(cut > 200, "\(code) drew nothing")
            #expect(cut <= room, "\(code): \(cut) in \(room)")
            #expect(row(name) > room, "\(code): the name needs no cut")
        }
        let source = try ListPagesFitTests.source(
            "Components/General/SyncAcrossMacsRow.swift"
        )
        #expect(
            source.contains(
                "Label(Self.shortened(folder.lastPathComponent),"
            )
        )
    }

    @Test("the row stores a folder through the model alone")
    func rowCallsTheDoor() throws {
        let body = try SourceScan.functionBody(
            of: "store",
            in: "SyncAcrossMacsRow.swift",
            under: "Settings/Components/General",
            root: "Sources/KiwiDesk"
        )
        #expect(body.contains("model.chooseSyncFolder(url)"))
        #expect(!body.contains("SyncFolderLocation."))
    }
}
