import Foundation

final class ScopedFileAccess: @unchecked Sendable {
    let url: URL
    let refreshedBookmark: Data?
    private let active: Bool

    init(selectedURL: URL) {
        url = selectedURL.standardizedFileURL
        refreshedBookmark = nil
        active = url.startAccessingSecurityScopedResource()
    }

    init(bookmark: Data) throws {
        var stale = false
        let resolved = try URL(resolvingBookmarkData: bookmark,
            options: [.withSecurityScope, .withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale)
        guard resolved.isFileURL else { throw Self.unavailable() }
        url = resolved.standardizedFileURL
        active = url.startAccessingSecurityScopedResource()
        guard active || !AppDistribution.isAppStore else { throw Self.unavailable() }
        do {
            refreshedBookmark = stale ? try Self.bookmark(for: url) : nil
        } catch {
            if active { url.stopAccessingSecurityScopedResource() }
            throw error
        }
    }

    deinit {
        if active { url.stopAccessingSecurityScopedResource() }
    }

    static func bookmark(for url: URL) throws -> Data {
        try url.bookmarkData(options: [.withSecurityScope],
            includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    static func unavailable() -> NSError {
        NSError(domain: "SuperDictate.FileAccess", code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Choose the file or folder again to restore access."])
    }
}

final class SelectedAudioFiles: @unchecked Sendable {
    let urls: [URL]
    private let access: [ScopedFileAccess]

    init(_ urls: [URL]) {
        access = urls.map { ScopedFileAccess(selectedURL: $0) }
        self.urls = access.map(\.url)
    }
}
