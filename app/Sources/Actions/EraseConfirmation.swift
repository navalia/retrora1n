//
//  EraseConfirmation.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import AppKit

/// Native replacement for the `Type ERASE to continue` prompt of `build.py install`.
@MainActor
enum EraseConfirmation {

    /// Asks the user to confirm that the iPhone will be erased.
    ///
    /// - parameter archive: The IPSW about to be installed.
    /// - returns: `true` when the user confirmed.
    static func ask(archive: URL) -> Bool {
        let alert: NSAlert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Erase the iPhone and install?"
        alert.informativeText = """
        Installing ERASES ALL DATA on the connected iPhone 7 (iPhone9,1 / iPhone9,3).

        IPSW: \(archive.lastPathComponent)

        Every reboot afterwards needs a tethered boot from DFU.
        """
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Erase and Install")
        alert.buttons[1].hasDestructiveAction = true
        return alert.runModal() == .alertSecondButtonReturn
    }

    /// Asks whether an existing file may be replaced by an import.
    ///
    /// - parameter destination: The file that would be replaced.
    /// - returns: `true` when the user chose to overwrite.
    static func askOverwrite(destination: URL) -> Bool {
        let alert: NSAlert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Replace \(destination.lastPathComponent)?"
        alert.informativeText = "A file with this name already exists in the workspace."
        alert.addButton(withTitle: "Skip")
        alert.addButton(withTitle: "Replace")
        return alert.runModal() == .alertSecondButtonReturn
    }

}
