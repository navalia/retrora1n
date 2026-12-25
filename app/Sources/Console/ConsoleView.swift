//
//  ConsoleView.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import SwiftUI

/// Run state, device hint and DFU instructions.
struct StatusBanner: View {

    // MARK: Variables
    @Environment(AppModel.self) private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if model.runner.isRunning { ProgressView().controlSize(.small) }
                Text(statusText).font(.headline)
                Spacer()
            }
            if let hint = model.runner.hint {
                Text(hint.message)
                if hint.showsDFUInstructions {
                    Text(DeviceHint.dfuInstructions)
                        .font(.callout)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Private methods

    private var statusText: String {
        switch model.runner.state {
        case .idle:                        return "Ready"
        case .running(let title):          return "\(title)…"
        case .succeeded(let title):        return "\(title): done"
        case .failed(let title, let code): return "\(title): failed (exit \(code))"
        case .cancelled(let title):        return "\(title): cancelled"
        }
    }

}

/// Live `build.py` output.
struct ConsoleView: View {

    // MARK: Variables
    @Environment(AppModel.self) private var model: AppModel

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.runner.log.entries) { entry in
                        Text(entry.text.isEmpty ? " " : entry.text)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(entry.id)
                    }
                }
                .textSelection(.enabled)
                .padding(8)
            }
            .background(Color(nsColor: .textBackgroundColor))
            .onChange(of: model.runner.log.entries.last?.id) { _, id in
                guard let id = id else { return }
                proxy.scrollTo(id, anchor: .bottom)
            }
        }
    }

}
