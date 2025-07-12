import SwiftUI

@main
struct WhatsThatSmellApp: App {
    @StateObject private var gameManager = GameManager()
    @StateObject private var statisticsManager = StatisticsManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(gameManager)
                .environmentObject(statisticsManager)
        }
    }
}
