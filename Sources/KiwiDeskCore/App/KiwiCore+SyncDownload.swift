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
        fetchByReading(unasked, in: folder)
        return true
    }

    /// Another sync app's file downloads when it is read, so it is
    /// read off the main actor, one round at a time for a folder. A
    /// round that brought everything owes the pass that was held; a
    /// failed one waits for the watch, or it would repeat at once.
    private func fetchByReading(_ urls: [URL], in folder: URL) {
        guard !urls.isEmpty, sync.fetching.insert(folder).inserted
        else { return }
        Task { [weak self] in
            let whole = await BlockingCall.run(qos: .utility) {
                urls.map(Self.reads).allSatisfy { $0 }
            }
            guard let self else { return }
            sync.fetching.remove(folder)
            if whole, sync.folder == folder { scheduleSyncPass() }
        }
    }

    nonisolated private static func reads(_ url: URL) -> Bool {
        (try? Data(contentsOf: url)) != nil
            || (try? FileManager.default.contentsOfDirectory(
                atPath: url.path
            )) != nil
    }
}
