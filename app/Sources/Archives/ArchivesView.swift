//
//  ArchivesView.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import SwiftUI
import UniformTypeIdentifiers

/// IPSW list with import and reveal buttons. Accepts dropped files and folders.
struct ArchivesView: View {

    // MARK: Variables
    @Environment(AppModel.self) private var model: AppModel
    @State private var isImporterPresented: Bool = false

    var body: some View {
        @Bindable var archives: ArchiveStore = model.archives
        VStack(alignment: .leading, spacing: 8) {
            Text("Archives").font(.headline)
            if let error = archives.loadError {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            List(archives.archives, selection: $archives.selection) { archive in
                row(archive)
            }
            .overlay {
                if archives.archives.isEmpty {
                    Text("No IPSW in out/ yet.\nBuild one or import files.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("Import…", systemImage: "square.and.arrow.down") { isImporterPresented = true }
                Button("Show in Finder", systemImage: "folder") { model.revealOutput() }
            }
            .disabled(model.setupError != nil)
            if let message = model.importMessage {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .dropDestination(for: URL.self) { urls, _ in
            Task { await model.importFiles(urls) }
            return true
        }
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.item, .folder],
            allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            Task { await model.importFiles(urls) }
        }
    }

    // MARK: Private methods

    private func row(_ archive: Archive) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(archive.name).lineLimit(1).truncationMode(.middle)
                Text(ByteCountFormatter.string(fromByteCount: archive.size, countStyle: .file))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            badge(for: model.archives.kinds[archive.url])
        }
        .tag(archive.url)
    }

    @ViewBuilder
    private func badge(for kind: ArchiveKind?) -> some View {
        switch kind {
        case .patched: Label("Patched", systemImage: "checkmark.seal.fill").foregroundStyle(.green).font(.caption)
        case .stock:   Label("Stock", systemImage: "xmark.seal.fill").foregroundStyle(.orange).font(.caption)
        case nil:      EmptyView()
        }
    }

}
