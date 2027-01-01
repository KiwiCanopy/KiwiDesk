import Foundation
import Testing

/// Reading another app's pixels needs Screen Recording, and the
/// first capture call may make macOS ask (#4528). One file captures,
/// one asks, so neither can be reached past the check in
/// `WindowPictures.want`.
@Suite("Screen capture has one home (#4528)", .tags(.census))
struct ScreenCaptureSeamTests {
    private func files(
        spelling needle: String,
        under folder: String = "Sources"
    ) throws -> Set<String> {
        let sources = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(folder)
        var files: Set<String> = []
        for tree in SourceScan.targetTrees(under: sources) {
            for url in try SourceScan.censusSources(under: tree)
            where try SourceScan.strippedSource(at: url).contains(needle) {
                files.insert(url.lastPathComponent)
            }
        }
        return files
    }

    @Test("One file uses ScreenCaptureKit, one makes its backend")
    func oneCapturer() throws {
        #expect(
            try files(spelling: "import ScreenCaptureKit")
                == ["ScreenCaptureBackend.swift"]
        )
        #expect(
            try files(spelling: "ScreenCaptureBackend()")
                == ["WindowPictures.swift"]
        )
    }

    /// The plain initializer captures for real on a Mac that has
    /// the permission; a test hands in a backend of its own.
    @Test("No test makes the live picture source")
    func testsStayOffTheScreen() throws {
        let live = "WindowPictures" + "()"
        let tests = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Tests")
        // A whole name: a core's own reads end in the same words.
        for tree in SourceScan.targetTrees(under: tests) {
            #expect(
                try SourceScan.identifierSites(of: live, under: tree).isEmpty
            )
        }
        #expect(
            try files(spelling: "WindowPictures(", under: "Tests")
                .contains("WindowPicturesTests.swift")
        )
    }

    /// Opening a wallpaper's file can make macOS ask for a folder, so
    /// `WallpaperMachineCopies.readable` judges every URL first.
    @Test("One file reads where a wallpaper's file is")
    func oneWallpaperFile() throws {
        #expect(
            try files(spelling: "desktopImageURL")
                == ["WallpaperDesk.swift"]
        )
    }

    @Test("One file asks macOS for the permission")
    func oneAsker() throws {
        #expect(
            try files(spelling: "CaptureAccess()")
                == ["ScreenCaptureAccess.swift"]
        )
        // Spelled short or in full, the live pair is taken twice: by
        // the permission's home, and by the pictures' own last check.
        #expect(
            try files(spelling: "ScreenCaptureAccess = .live")
                .union(files(spelling: "ScreenCaptureAccess.live"))
                .union(files(spelling: "access: .live"))
                == ["PicturePermission.swift", "WindowPictures.swift"]
        )
    }
}
