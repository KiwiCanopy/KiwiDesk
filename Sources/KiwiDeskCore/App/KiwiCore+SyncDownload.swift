import Foundation

/// The files a sync folder holds only in the cloud (#4370). Reading
/// one waits for its download, which on the main actor hangs the app,
/// so every door asks here before its first read of the folder.
extension KiwiCore {
    /// Whether `folder` lacks a file, asking for each one it lacks.
    func awaitsSyncDownload(_ folder: URL) -> Bool {
        let missing = SyncScan.notDownloaded(in: folder)
        guard !missing.isEmpty else { return false }
        var unasked: [URL] = []
        for url in missing {
            do {
                try FileManager.default.startDownloadingUbiquitousItem(
                    at: url
                )
            } catch {
                unasked.append(url)
            }
        }
        fetchByReading(unasked)
        return true
    }

    /// Another sync app's file downloads when it is read, so it is
    /// read off the main actor, one round at a time.
    private func fetchByReading(_ urls: [URL]) {
        guard !urls.isEmpty, !sync.isFetching else { return }
        sync.isFetching = true
        Task { [weak self] in
            await BlockingCall.run(qos: .utility) {
                for url in urls { _ = try? Data(contentsOf: url) }
            }
            self?.sync.isFetching = false
        }
    }
}
