import Foundation

/// The files a sync folder holds only in the cloud (#4370). Reading
/// one waits for its download, which on the main actor hangs the app,
/// so every door asks here before its first read of the folder.
extension KiwiCore {
    /// Whether `folder` lacks a file, asking for each one it lacks.
    func awaitsSyncDownload(_ folder: URL) -> Bool {
        let missing = SyncScan.notDownloaded(in: folder)
        guard !missing.isEmpty else {
            endFetchRetries()
            return false
        }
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
    /// read off the main actor, one round at a time for a folder.
    private func fetchByReading(_ urls: [URL], in folder: URL) {
        guard !urls.isEmpty, sync.fetching.insert(folder).inserted
        else { return }
        Task { [weak self] in
            await BlockingCall.run(qos: .utility) {
                for url in urls { Self.read(url) }
            }
            guard let self else { return }
            sync.fetching.remove(folder)
            retryAfterFetch(folder)
        }
    }

    /// Owes `folder` another pass, whatever the reads brought: the
    /// watch hears a file that arrives, never a network that returns.
    /// Each round waits longer, since a placeholder left behind reads
    /// well and never downloads.
    private func retryAfterFetch(_ folder: URL) {
        guard sync.folder == folder else { return }
        sync.retry?.cancel()
        let pass = DispatchWorkItem { [weak self] in
            guard let self, sync.folder == folder else { return }
            scheduleSyncPass()
        }
        sync.retry = pass
        DispatchQueue.main.asyncAfter(
            deadline: .now()
                + Self.fetchRetryDelay(
                    after: sync.fetchRounds,
                    quiet: sync.quietDelay
                ),
            execute: pass
        )
        sync.fetchRounds += 1
    }

    /// Nothing is missing, or another folder is followed.
    func endFetchRetries() {
        sync.retry?.cancel()
        sync.retry = nil
        sync.fetchRounds = 0
    }

    /// Doubles per round, up to 256 times the quiet wait: about four
    /// minutes.
    nonisolated static func fetchRetryDelay(
        after rounds: Int,
        quiet: TimeInterval
    ) -> TimeInterval {
        quiet * pow(2, Double(min(rounds, 8)))
    }

    nonisolated private static func read(_ url: URL) {
        if (try? Data(contentsOf: url)) != nil { return }
        _ = try? FileManager.default.contentsOfDirectory(atPath: url.path)
    }
}
