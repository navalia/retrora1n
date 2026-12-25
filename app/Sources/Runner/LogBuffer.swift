//
//  LogBuffer.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import Foundation

/// A single console line.
struct LogEntry: Identifiable, Equatable {
    let id: Int
    var text: String

    /// `true` for a line ended by `\r`, which the next line replaces.
    var isProgress: Bool
}

/// Turns raw process output into console lines.
///
/// Splits on `\n` and `\r`, strips ANSI escapes, and lets a `\r`-terminated line
/// be overwritten by the next one, like a terminal does.
struct LogBuffer {

    // MARK: Core
    private static let capacity: Int = 5000
    private static let trimCount: Int = 500
    private static let ansiPattern: String = "\u{1B}\\[[0-9;?]*[A-Za-z]"
    private var pending: String = ""
    private var nextID: Int = 0

    // MARK: Variables

    /// Lines shown in the console, oldest first.
    private(set) var entries: [LogEntry] = []

    // MARK: Public methods

    /// Feeds a chunk of output.
    ///
    /// - parameter chunk: Raw text, possibly ending mid-line.
    /// - returns: The non-empty lines completed by this chunk.
    @discardableResult
    mutating func append(_ chunk: String) -> [String] {
        pending += chunk.replacingOccurrences(of: "\r\n", with: "\n")
        var completed: [String] = []
        while let index = pending.firstIndex(where: { $0 == "\n" || $0 == "\r" }) {
            let isProgress: Bool = pending[index] == "\r"
            let line: String = Self.stripANSI(String(pending[..<index]))
            pending.removeSubrange(...index)
            commit(line, isProgress: isProgress)
            if !line.isEmpty { completed.append(line) }
        }
        return completed
    }

    /// Commits the unterminated tail, if any. Call when the process ends.
    ///
    /// - returns: The flushed line, when there was one.
    @discardableResult
    mutating func flush() -> [String] {
        guard !pending.isEmpty else { return [] }
        return append("\n")
    }

    /// Appends a line written by the app itself rather than by the process.
    mutating func appendNotice(_ text: String) {
        commit(text, isProgress: false)
    }

    // MARK: Private methods

    private static func stripANSI(_ text: String) -> String {
        text.replacingOccurrences(of: ansiPattern, with: "", options: .regularExpression)
    }

    private mutating func commit(_ line: String, isProgress: Bool) {
        if let last = entries.indices.last, entries[last].isProgress {
            if line.isEmpty && !isProgress {
                entries[last].isProgress = false
                return
            }
            entries[last].text = line
            entries[last].isProgress = isProgress
            return
        }
        entries.append(LogEntry(id: nextID, text: line, isProgress: isProgress))
        nextID += 1
        if entries.count > Self.capacity {
            entries.removeFirst(Self.trimCount)
        }
    }

}
