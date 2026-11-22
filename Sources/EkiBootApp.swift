import SwiftUI

@main
struct EkiBootApp: App {
    init() {
        AppLog.bootstrap()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.titleBar)
    }
}
