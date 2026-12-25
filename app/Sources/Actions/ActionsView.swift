//
//  ActionsView.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import SwiftUI

/// The three actions of `retrora1n.command`.
struct ActionsView: View {

    // MARK: Variables
    @Environment(AppModel.self) private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Actions").font(.headline)
            action("Build and verify", "Build the IPSW if missing, then verify it.", "hammer") {
                await model.buildAndVerify()
            }
            action("Install", "Erase the iPhone and restore iOS 6.1.4. Needs DFU.", "arrow.down.circle") {
                await model.install()
            }
            action("Just boot", "Tethered boot after install and after every reboot. Needs DFU.", "power") {
                await model.boot()
            }
        }
        .padding(12)
        .disabled(!model.canStartAction)
    }

    // MARK: Private methods

    private func action(
        _ title: String, _ detail: String, _ symbol: String, perform: @escaping () async -> Void
    ) -> some View {
        Button {
            Task { await perform() }
        } label: {
            HStack {
                Image(systemName: symbol).frame(width: 24)
                VStack(alignment: .leading) {
                    Text(title).bold()
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
    }

}
