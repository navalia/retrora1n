//
//  AppModel.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import AppKit
import Observation

/// Ties workspace, runner and archives together and implements the three actions of `retrora1n.command`.
@MainActor
@Observable
final class AppModel {

    // MARK: Core
    private static let pythonDownloadURL: URL = URL(string: "https://www.python.org/downloads/")!

    // MARK: Variables

    /// Writable copy of the scripts and their data folders.
    let workspace: Workspace

    /// Runs `build.py`.
    let runner: ScriptRunner

    /// IPSWs in `out/`.
    let archives: ArchiveStore

    /// Environment checks, `nil` until the first run completes.
    public private(set) var report: PreflightReport?

    /// Why the workspace could not be prepared. Every action stays disabled while set.
    public private(set) var setupError: String?

    /// Outcome of the latest import.
    public private(set) var importMessage: String?

    /// Whether an action can start now.
    var canStartAction: Bool {
        setupError == nil && report?.canRun == true && !runner.isRunning
    }

    // MARK: Initialisers

    init() {
        let workspace: Workspace = Workspace()
        self.workspace = workspace
        self.runner = ScriptRunner(workspace: workspace)
        self.archives = ArchiveStore(workspace: workspace)
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [runner] _ in
            MainActor.assumeIsolated { runner.cancel() }
        }
    }

    // MARK: Public methods

    /// Prepares the workspace, lists archives and runs the environment checks.
    func start() async {
        do {
            try workspace.prepare()
        } catch {
            setupError = error.localizedDescription
            return
        }
        archives.reload()
        report = await Preflight.run(volume: workspace.root)
    }

    /// Option 1: verifies the selected IPSW, building the default one first when it does not exist.
    func buildAndVerify() async {
        let target: URL = archives.target
        if !archives.exists(target) {
            guard await runner.run(.build) == 0 else { return }
            archives.reload()
        }
        await verify(target)
    }

    /// Option 2: installs the selected IPSW after a native confirmation, building first when needed.
    func install() async {
        let target: URL = archives.target
        if !archives.exists(target) {
            guard await runner.run(.build) == 0 else { return }
            archives.reload()
        }
        guard EraseConfirmation.ask(archive: target) else { return }
        await runner.run(.install(target))
        archives.reload()
    }

    /// Option 3: tethered boot.
    func boot() async {
        await runner.run(.boot)
    }

    /// Copies files or folders into the workspace and refreshes the archive list.
    ///
    /// - parameter urls: Files and folders picked or dropped by the user.
    func importFiles(_ urls: [URL]) async {
        guard !runner.isRunning else {
            importMessage = "Wait for the running action to finish before importing."
            return
        }
        let importer: ArchiveImporter = ArchiveImporter(workspace: workspace)
        let plan: ImportPlan = importer.plan(for: urls)
        guard !plan.items.isEmpty else {
            importMessage = "Nothing to import: no IPSW, cache file or wheels folder found."
            return
        }
        do {
            let copied: Int = try await importer.perform(plan, shouldOverwrite: {
                EraseConfirmation.askOverwrite(destination: $0)
            })
            importMessage = "Imported \(copied) of \(plan.items.count) item(s)"
                + (plan.skipped.isEmpty ? "." : ", \(plan.skipped.count) unrecognised skipped.")
        } catch {
            importMessage = error.localizedDescription
        }
        archives.reload()
    }

    /// Applies the fix offered for an environment issue.
    func fix(_ issue: PreflightIssue) {
        switch issue {
        case .commandLineTools:
            runner.appendNotice("Starting the Command Line Tools installer. Relaunch the check when it finishes.")
            launchCommandLineToolsInstaller()
        case .python:
            NSWorkspace.shared.open(Self.pythonDownloadURL)
        case .diskSpace:
            break
        }
    }

    /// Repeats the environment checks.
    func recheck() async {
        report = await Preflight.run(volume: workspace.root)
    }

    /// Shows `out/` in Finder.
    func revealOutput() {
        NSWorkspace.shared.open(workspace.output)
    }

    // MARK: Private methods

    private func verify(_ url: URL) async {
        await runner.run(.check(url))
        archives.recordCheck(of: url, output: runner.lastRunLines)
    }

    private func launchCommandLineToolsInstaller() {
        let process: Process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcode-select")
        process.arguments = ["--install"]
        do {
            try process.run()
        } catch {
            runner.appendNotice("Could not start xcode-select --install: \(error.localizedDescription)")
        }
    }

}
