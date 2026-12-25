//
//  BuildCommand.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation

/// One `build.py` action.
enum BuildCommand: Equatable {
    case build
    case check(URL)
    case install(URL)
    case boot

    /// Human readable name shown in the status banner.
    var title: String {
        switch self {
        case .build:   return "Building IPSW"
        case .check:   return "Verifying IPSW"
        case .install: return "Installing"
        case .boot:    return "Booting"
        }
    }

    /// Arguments passed to `python3`.
    var arguments: [String] {
        switch self {
        case .build:             return ["-B", "build.py", "build"]
        case .check(let url):    return ["-B", "build.py", "check", url.path]
        case .install(let url):  return ["-B", "build.py", "install", url.path]
        case .boot:              return ["-B", "build.py", "boot"]
        }
    }

    /// Whether `build.py` stops to ask for the `ERASE` confirmation on stdin.
    var needsEraseConfirmation: Bool {
        if case .install = self { return true }
        return false
    }

    /// Whether the command talks to the phone over USB.
    var usesDevice: Bool {
        switch self {
        case .install, .boot: return true
        case .build, .check:  return false
        }
    }

}

/// Environment shared by every Python process the app starts.
enum PythonEnvironment {

    /// Same `PATH` extension the `.command` script applies, plus unbuffered output so lines arrive live.
    static var variables: [String: String] {
        var environment: [String: String] = ProcessInfo.processInfo.environment
        let extra: String = "/opt/homebrew/bin:/usr/local/bin:/opt/local/bin"
        environment["PATH"] = extra + ":" + (environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin")
        environment["PYTHONUNBUFFERED"] = "1"
        return environment
    }

}
