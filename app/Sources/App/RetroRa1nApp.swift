//
//  RetroRa1nApp.swift
//  retrora1n
//
//  Created by Pierluigi Galdi on 25/12/2026.
//  Copyright © 2026 Pierluigi Galdi. All rights reserved.
//

import SwiftUI

@main
struct RetroRa1nApp: App {

    // MARK: Variables
    @State private var model: AppModel = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
                .frame(minWidth: 900, minHeight: 560)
                .task { await model.start() }
        }
        .windowResizability(.contentMinSize)
    }

}
