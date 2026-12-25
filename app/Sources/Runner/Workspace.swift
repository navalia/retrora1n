//
//  Workspace.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation

/// Failures raised while preparing the writable workspace.
enum WorkspaceError: LocalizedError {
    case missingBundledScripts
    case failed(URL, CocoaError)

    var errorDescription: String? {
        switch self {
        case .missingBundledScripts:
            return "The app bundle has no Scripts folder. Rebuild the app so the bundling build phase runs."
        case .failed(let url, let cause):
            return "Could not prepare \(url.path): \(cause.localizedDescription)"
        }
    }

}

/// Writable copy of the bundled scripts, plus the `inputs/` and `out/` folders `build.py` works on.
///
/// The `.app` bundle is read-only and replaced on every update, while the cache is
/// around 20 GiB. The scripts are therefore copied to Application Support and run from there.
struct Workspace {

    // MARK: Core
    private static let bundledFolderName: String = "Scripts"
    private static let stampFileName: String = ".scripts-stamp"
    private static let scripts: [String] = ["build.py", "tools"]

    // MARK: Variables

    /// Folder used as working directory for every `build.py` run.
    let root: URL

    /// Folder `build.py` uses as firmware cache (`inputs/ipsw`).
    var cache: URL { root.appendingPathComponent("inputs/ipsw", isDirectory: true) }

    /// Folder `build.py` writes IPSWs to.
    var output: URL { root.appendingPathComponent("out", isDirectory: true) }

    /// Path `build.py build` writes to when no `--out` is given.
    var defaultArchive: URL { output.appendingPathComponent("D10-unsigned.ipsw") }

    /// `~/Library/Application Support/retrora1n`.
    static var defaultRoot: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("retrora1n", isDirectory: true)
    }

    // MARK: Initialisers

    /// - parameter root: Folder to use as workspace. Defaults to Application Support.
    init(root: URL = Workspace.defaultRoot) {
        self.root = root
    }

    // MARK: Public methods

    /// Creates `inputs/ipsw` and `out`, and refreshes `build.py` and `tools/` when the bundled copy changed.
    ///
    /// `inputs/` and `out/` are never touched by the refresh.
    ///
    /// - parameter bundle: Bundle holding the `Scripts` resource folder.
    /// - throws: `WorkspaceError` when the bundle has no scripts or a file operation fails.
    func prepare(bundle: Bundle = .main) throws {
        guard let bundled = bundle.resourceURL?.appendingPathComponent(Self.bundledFolderName, isDirectory: true),
              FileManager.default.fileExists(atPath: bundled.path) else {
            throw WorkspaceError.missingBundledScripts
        }
        do {
            try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            let stamp: String = try readStamp(in: bundled)
            guard !isCurrent(stamp: stamp) else { return }
            try install(from: bundled, stamp: stamp)
        } catch let error as CocoaError {
            throw WorkspaceError.failed(root, error)
        }
    }

    // MARK: Private methods

    private var stampURL: URL { root.appendingPathComponent(Self.stampFileName) }

    private func readStamp(in bundled: URL) throws -> String {
        try String(contentsOf: bundled.appendingPathComponent("stamp"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isCurrent(stamp: String) -> Bool {
        let installed: String? = try? String(contentsOf: stampURL, encoding: .utf8) // missing file just means "not installed yet"
        let complete: Bool = Self.scripts.allSatisfy({
            FileManager.default.fileExists(atPath: root.appendingPathComponent($0).path)
        })
        return complete && installed == stamp
    }

    private func install(from bundled: URL, stamp: String) throws {
        for name in Self.scripts {
            let destination: URL = root.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: bundled.appendingPathComponent(name), to: destination)
        }
        try stamp.write(to: stampURL, atomically: true, encoding: .utf8)
    }

}
