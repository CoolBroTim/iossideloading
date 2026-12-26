import SwiftUI

@main
struct CyberdeckOSApp: App {
    @StateObject private var storage = AppletStorage()
    @StateObject private var runtime = CyberRuntime()
    @StateObject private var webIDE = LocalWebUploader()

    var body: some Scene {
        WindowGroup {
            CyberdeckRootView()
                .environmentObject(storage)
                .environmentObject(runtime)
                .environmentObject(webIDE)
        }
    }
}
