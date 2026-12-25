//
//  Preflight.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation

/// A requirement of `retrora1n.command` that the machine does not meet.
enum PreflightIssue: Identifiable, Equatable {
    case commandLineTools
    case python
    case diskSpace(available: Int64)

    var id: String {
        switch self {
        case .commandLineTools: return "clt"
        case .python:           return "python"
        case .diskSpace:        return "disk"
        }
    }

    /// What is missing and what to do about it.
    var message: String {
        switch self {
        case .commandLineTools:
            return "Xcode Command Line Tools are not installed."
        case .python:
            return "Python 3.10 or newer was not found."
        case .diskSpace(let available):
            let free: String = ByteCountFormatter.string(fromByteCount: available, countStyle: .file)
            return "Only \(free) free; building needs at least 20 GiB."
        }
    }

    /// Label of the button that fixes the issue, when there is one.
    var fixTitle: String? {
        switch self {
        case .commandLineTools: return "Install"
        case .python:           return "Download Python"
        case .diskSpace:        return nil
        }
    }

    /// Whether every action must stay disabled until the issue is fixed.
    var blocksActions: Bool {
        switch self {
        case .commandLineTools, .python: return true
        case .diskSpace:                 return false
        }
    }

}

/// Result of the environment checks.
struct PreflightReport: Equatable {
    var issues: [PreflightIssue]

    /// `false` when a missing tool makes every action fail.
    var canRun: Bool { !issues.contains(where: { $0.blocksActions }) }
}

/// Mirrors the checks at the top of `retrora1n.command`.
enum Preflight {

    // MARK: Core
    private static let requiredBytes: Int64 = 20 * 1024 * 1024 * 1024

    // MARK: Public methods

    /// Runs every check.
    ///
    /// - parameter volume: A folder on the volume where IPSWs will be built.
    static func run(volume: URL) async -> PreflightReport {
        var issues: [PreflightIssue] = []
        let toolsInstalled: Bool = await exitStatus(of: "/usr/bin/xcode-select", ["-p"]) == 0
        if !toolsInstalled {
            issues.append(.commandLineTools)
        } else if await exitStatus(of: "/usr/bin/env", pythonVersionCheck) != 0 {
            // Only probed once the tools exist: /usr/bin/python3 is a stub that pops an installer dialog without them.
            issues.append(.python)
        }
        if let available = availableBytes(at: volume), available < requiredBytes {
            issues.append(.diskSpace(available: available))
        }
        return PreflightReport(issues: issues)
    }

    // MARK: Private methods

    private static let pythonVersionCheck: [String] = [
        "python3", "-c", "import sys; raise SystemExit(sys.version_info < (3, 10))"
    ]

    /// - returns: The exit status, or `nil` when the executable could not be started.
    private static func exitStatus(of executable: String, _ arguments: [String]) async -> Int32? {
        await Task.detached {
            let process: Process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.environment = PythonEnvironment.variables
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
            } catch {
                return nil
            }
            process.waitUntilExit()
            return process.terminationStatus
        }.value
    }

    private static func availableBytes(at url: URL) -> Int64? {
        let values: URLResourceValues? = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]) // unknown capacity just skips the warning
        return values?.volumeAvailableCapacityForImportantUsage
    }

}
