//
//  ContentView.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import SwiftUI

/// Main window: archives and actions on the left, status and console on the right.
struct ContentView: View {

    // MARK: Variables
    @Environment(AppModel.self) private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            PreflightBanner()
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    ArchivesView()
                    Divider()
                    ActionsView()
                }
                .frame(width: 320)
                Divider()
                VStack(spacing: 0) {
                    StatusBanner()
                    Divider()
                    ConsoleView()
                }
            }
        }
        .toolbar {
            ToolbarItem {
                if model.runner.isRunning {
                    Button("Cancel", systemImage: "stop.fill") { model.runner.cancel() }
                }
            }
        }
    }

}

/// Lists unmet requirements and setup failures, with a fix button where one exists.
struct PreflightBanner: View {

    // MARK: Variables
    @Environment(AppModel.self) private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            if let error = model.setupError {
                row(error, fixTitle: nil, action: {})
            }
            ForEach(model.report?.issues ?? []) { issue in
                row(issue.message, fixTitle: issue.fixTitle, action: { model.fix(issue) })
            }
            if model.report?.canRun == false {
                Button("Check again") { Task { await model.recheck() } }
                    .padding(8)
            }
        }
    }

    // MARK: Private methods

    private func row(_ message: String, fixTitle: String?, action: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
            Text(message)
            Spacer()
            if let fixTitle = fixTitle {
                Button(fixTitle, action: action)
            }
        }
        .padding(10)
        .background(.yellow.opacity(0.12))
    }

}

#Preview {
    ContentView()
        .environment(AppModel())
}
