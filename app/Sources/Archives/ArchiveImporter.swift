//
//  ArchiveImporter.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation

/// One file or folder to copy into the workspace.
struct ImportItem: Hashable {
    let source: URL
    let destination: URL
}

/// What an import will do, decided before anything is copied.
struct ImportPlan: Equatable {
    var items: [ImportItem] = []

    /// Sources that matched no known file.
    var skipped: [URL] = []
}

/// Failure while copying an import item.
struct ImportError: LocalizedError {
    let item: ImportItem
    let cause: CocoaError

    var errorDescription: String? {
        "Could not copy \(item.source.path) to \(item.destination.path): \(cause.localizedDescription)"
    }

}

/// Copies existing firmware, cache files and built IPSWs into the workspace.
///
/// Files are copied, never moved. On APFS a copy within the same volume is a clone and
/// takes no extra space; across volumes it costs the full size.
struct ArchiveImporter {

    // MARK: Core

    /// Names `build.py` looks for in `inputs/ipsw`.
    static let cacheNames: Set<String> = [
        "iPhone5,1_6.1.4_10B350_Restore.ipsw",
        "iPhone_7_10.2.1_14D27_Restore.ipsw",
        "skeuse-overlay.tar",
        "skeuse-tools.tar.gz",
        "wheels",
    ]

    // MARK: Variables

    /// Destination layout.
    let workspace: Workspace

    // MARK: Public methods

    /// Decides where each dropped or picked item goes.
    ///
    /// Known cache names go to `inputs/ipsw`, any other `.ipsw` is a built archive and goes to `out/`.
    /// A folder is expanded to its children, or to the children of its `ipsw` subfolder when it has one.
    ///
    /// - parameter urls: Files and folders chosen by the user.
    func plan(for urls: [URL]) -> ImportPlan {
        var plan: ImportPlan = ImportPlan()
        for url in urls {
            if let item = classify(url) {
                plan.items.append(item)
            } else if isDirectory(url) {
                classifyChildren(of: url, into: &plan)
            } else {
                plan.skipped.append(url)
            }
        }
        return plan
    }

    /// Copies the planned items.
    ///
    /// - parameter plan: Result of `plan(for:)`.
    /// - parameter shouldOverwrite: Asked when the destination already exists; return `false` to skip the item.
    /// - returns: The number of items copied.
    /// - throws: `ImportError` on the first failing item.
    func perform(_ plan: ImportPlan, shouldOverwrite: @MainActor (URL) async -> Bool) async throws -> Int {
        var copied: Int = 0
        for item in plan.items {
            guard item.source.standardizedFileURL != item.destination.standardizedFileURL else { continue }
            if FileManager.default.fileExists(atPath: item.destination.path) {
                guard await shouldOverwrite(item.destination) else { continue }
            }
            try await copy(item)
            copied += 1
        }
        return copied
    }

    // MARK: Private methods

    private func classify(_ url: URL) -> ImportItem? {
        let name: String = url.lastPathComponent
        if Self.cacheNames.contains(name) {
            return ImportItem(source: url, destination: workspace.cache.appendingPathComponent(name))
        }
        if url.pathExtension.lowercased() == "ipsw" {
            return ImportItem(source: url, destination: workspace.output.appendingPathComponent(name))
        }
        return nil
    }

    private func classifyChildren(of folder: URL, into plan: inout ImportPlan) {
        let nested: URL = folder.appendingPathComponent("ipsw", isDirectory: true)
        let source: URL = isDirectory(nested) ? nested : folder
        let children: [URL] = (try? FileManager.default.contentsOfDirectory(
            at: source, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        )) ?? [] // an unreadable folder yields nothing to import, reported as skipped below
        if children.isEmpty { plan.skipped.append(folder) }
        for child in children {
            if let item = classify(child) {
                plan.items.append(item)
            } else {
                plan.skipped.append(child)
            }
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false // a missing item is not a folder
    }

    private func copy(_ item: ImportItem) async throws {
        try await Task.detached {
            do {
                let manager: FileManager = FileManager.default
                try manager.createDirectory(at: item.destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                if manager.fileExists(atPath: item.destination.path) {
                    try manager.removeItem(at: item.destination)
                }
                try manager.copyItem(at: item.source, to: item.destination)
            } catch let error as CocoaError {
                throw ImportError(item: item, cause: error)
            }
        }.value
    }

}
