//
//  DeviceHint.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation

/// What the phone is expected to do next, recognised from known `device.py` output lines.
///
/// Only a handful of stable lines are matched; everything else stays plain console text.
enum DeviceHint: Equatable {
    case waitingForDFU
    case reenterDFU
    case recoveryMode
    case booting

    /// Steps printed by `device.dfu_instructions()`.
    static let dfuInstructions: String = """
    Enter DFU mode on iPhone 7:
    1. Hold Power + Volume Down for 8s
    2. Release Power, keep holding Volume Down for about 5s (black screen)
    """

    /// Short sentence for the status banner.
    var message: String {
        switch self {
        case .waitingForDFU: return "Waiting for the iPhone in DFU mode."
        case .reenterDFU:    return "Put the iPhone back in DFU mode to retry."
        case .recoveryMode:  return "The iPhone is in Recovery mode. Enter DFU instead."
        case .booting:       return "iPhone detected over USB. Booting iOS 6."
        }
    }

    /// Whether the DFU instructions should be shown next to the message.
    var showsDFUInstructions: Bool {
        switch self {
        case .waitingForDFU, .reenterDFU, .recoveryMode: return true
        case .booting:                                   return false
        }
    }

    /// Matches one console line against the known messages.
    ///
    /// - parameter line: A completed console line.
    /// - returns: The hint, or `nil` when the line is not one of the known messages.
    static func parse(_ line: String) -> DeviceHint? {
        if line.contains("PongoOS stalled") { return .reenterDFU }
        if line.contains("Re-enter DFU") || line.contains("Dropped to DFU") { return .reenterDFU }
        if line.contains("Recovery mode") { return .recoveryMode }
        if line.contains("Waiting for DFU") { return .waitingForDFU }
        if line.contains("booting iOS 6") { return .booting }
        return nil
    }

}
