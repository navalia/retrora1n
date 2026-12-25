//
//  ArchiveStore.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation
import Observation

/// Result of `build.py check`.
enum ArchiveKind: Equatable {
    case patched
    case stock
}

/// An IPSW in `out/`.
struct Archive: Identifiable, Hashable {
    let url: URL
    let size: Int64

    var id: URL { url }
    var name: String { url.lastPathComponent }
}

/// The IPSWs found in `out/`, the current selection and the latest verification results.
@MainActor
@Observable
final class ArchiveStore {

    // MARK: Variables

    /// Folder layout the archives live in.
    let workspace: Workspace

    /// IPSWs in `out/`, sorted by name.
    public private(set) var archives: [Archive] = []

    /// Archive picked in the list.
    var selection: URL?

    /// Verification results, keyed by archive path.
    public private(set) var kinds: [URL: ArchiveKind] = [:]

    /// Why `out/` could not be listed, when it could not.
    public private(set) var loadError: String?

    /// Archive every action works on: the selection, or the default output path when nothing exists yet.
    var target: URL { selection ?? workspace.defaultArchive }

    // MARK: Initialisers

    /// - parameter workspace: Folder layout to read from.
    init(workspace: Workspace) {
        self.workspace = workspace
    }

    // MARK: Public methods

    /// Rescans `out/` and repairs the selection.
    ///
    /// Same rule as the `.command` script: a single default archive is picked automatically.
    func reload() {
        do {
            let urls: [URL] = try FileManager.default.contentsOfDirectory(
                at: workspace.output,
                includingPropertiesForKeys: [.fileSizeKey],
                options: [.skipsHiddenFiles]
            )
            archives = try urls
                .filter({ $0.pathExtension.lowercased() == "ipsw" })
                .sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
                .map({ Archive(url: $0, size: Int64(try $0.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)) })
            loadError = nil
        } catch {
            // Surfaced in the archive list, so the failure is shown rather than swallowed.
            archives = []
            loadError = "Could not list \(workspace.output.path): \(error.localizedDescription)"
        }
        repairSelection()
    }

    /// Whether the file exists on disk.
    func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
            || (try? FileManager.default.destinationOfSymbolicLink(atPath: url.path)) != nil // dangling links count as existing for build.py
    }

    /// Stores the result of a `check` run.
    ///
    /// - parameter url: The checked archive.
    /// - parameter output: Console lines printed by `build.py check`.
    func recordCheck(of url: URL, output: [String]) {
        if output.contains(where: { $0.contains("patched kernel + rootfs") }) {
            kinds[url] = .patched
        } else if output.contains(where: { $0.contains("stock unpatched kernel") }) {
            kinds[url] = .stock
        } else {
            kinds[url] = nil
        }
    }

    // MARK: Private methods

    private func repairSelection() {
        if let selection = selection, archives.contains(where: { $0.url == selection }) { return }
        selection = archives.first(where: { $0.url == workspace.defaultArchive })?.url ?? archives.first?.url
    }

}
