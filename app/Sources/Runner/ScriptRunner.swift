//
//  ScriptRunner.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation
import Observation

/// Runs `build.py` actions as a subprocess and publishes their output.
@MainActor
@Observable
final class ScriptRunner {

    /// Lifecycle of the latest run.
    enum State: Equatable {
        case idle
        case running(String)
        case succeeded(String)
        case failed(String, Int32)
        case cancelled(String)
    }

    // MARK: Core
    private static let killDelay: Duration = .seconds(10)
    private static let eraseAnswer: String = "ERASE\n"
    private var process: Process?
    private var cancelRequested: Bool = false

    // MARK: Variables

    /// Folder the scripts run from.
    let workspace: Workspace

    /// State of the latest run.
    public private(set) var state: State = .idle

    /// Console content.
    public private(set) var log: LogBuffer = LogBuffer()

    /// Latest recognised device message of the current run.
    public private(set) var hint: DeviceHint?

    /// Completed lines of the latest run, used to read the result of `check`.
    public private(set) var lastRunLines: [String] = []

    /// Whether a run is in progress.
    var isRunning: Bool { process != nil }

    // MARK: Initialisers

    /// - parameter workspace: Folder holding `build.py`, `tools/`, `inputs/` and `out/`.
    init(workspace: Workspace) {
        self.workspace = workspace
    }

    // MARK: Public methods

    /// Runs one action and waits for it to end.
    ///
    /// For `install`, the `ERASE` confirmation is written to stdin: the caller must have
    /// obtained the user's consent before calling.
    ///
    /// - parameter command: The action to run.
    /// - returns: The exit status, or `-1` when the process could not start or another run is active.
    @discardableResult
    func run(_ command: BuildCommand) async -> Int32 {
        guard process == nil else { return -1 }
        let process: Process = makeProcess(for: command)
        let output: Pipe = Pipe()
        let input: Pipe = Pipe()
        process.standardOutput = output
        process.standardError = output
        process.standardInput = input
        begin(command, process: process)
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data: Data = handle.availableData
            guard !data.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            let text: String = String(decoding: data, as: UTF8.self)
            Task { @MainActor in self?.consume(text) }
        }
        return await withCheckedContinuation { continuation in
            process.terminationHandler = { [weak self] finished in
                output.fileHandleForReading.readabilityHandler = nil
                let rest: String = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                let status: Int32 = finished.terminationStatus
                Task { @MainActor in
                    self?.consume(rest)
                    self?.finish(command, status: status)
                    continuation.resume(returning: status)
                }
            }
            do {
                try process.run()
                answerPrompts(of: command, through: input)
            } catch {
                output.fileHandleForReading.readabilityHandler = nil
                fail(command, reason: "Could not start python3 for \(command.title): \(error.localizedDescription)")
                continuation.resume(returning: -1)
            }
        }
    }

    /// Asks the running process to stop with SIGINT, which `build.py` handles as Ctrl-C.
    ///
    /// Escalates to SIGTERM when the process is still alive after ten seconds.
    func cancel() {
        guard let process = process else { return }
        cancelRequested = true
        process.interrupt()
        Task { [weak process] in
            try? await Task.sleep(for: Self.killDelay) // cancelled sleep only means we skip the escalation
            if let process = process, process.isRunning { process.terminate() }
        }
    }

    /// Appends a line written by the app itself to the console.
    ///
    /// - parameter text: The notice to show.
    func appendNotice(_ text: String) {
        log.appendNotice(text)
    }

    // MARK: Private methods

    private func makeProcess(for command: BuildCommand) -> Process {
        let process: Process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3"] + command.arguments
        process.currentDirectoryURL = workspace.root
        process.environment = PythonEnvironment.variables
        return process
    }

    private func begin(_ command: BuildCommand, process: Process) {
        self.process = process
        cancelRequested = false
        hint = nil
        lastRunLines = []
        state = .running(command.title)
        log.appendNotice("$ python3 \(command.arguments.joined(separator: " "))")
    }

    /// Writes the only answer `build.py` ever waits for, then closes stdin so any other prompt reads EOF and cancels.
    private func answerPrompts(of command: BuildCommand, through input: Pipe) {
        do {
            if command.needsEraseConfirmation {
                try input.fileHandleForWriting.write(contentsOf: Data(Self.eraseAnswer.utf8))
            }
            try input.fileHandleForWriting.close()
        } catch {
            log.appendNotice("Could not answer the script prompt on stdin: \(error.localizedDescription)")
        }
    }

    private func consume(_ text: String) {
        guard !text.isEmpty else { return }
        let lines: [String] = log.append(text)
        lastRunLines += lines
        if let latest = lines.compactMap(DeviceHint.parse).last {
            hint = latest
        }
    }

    private func finish(_ command: BuildCommand, status: Int32) {
        let flushed: [String] = log.flush()
        lastRunLines += flushed
        process = nil
        hint = nil
        if cancelRequested {
            state = .cancelled(command.title)
        } else if status == 0 {
            state = .succeeded(command.title)
        } else {
            state = .failed(command.title, status)
        }
        log.appendNotice("[\(command.title): exit \(status)]")
    }

    private func fail(_ command: BuildCommand, reason: String) {
        process = nil
        state = .failed(command.title, -1)
        log.appendNotice(reason)
    }

}
