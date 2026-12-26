import SwiftUI

@main
struct TimeMachine99App: App {
    @StateObject private var store = TimeMachineStore()
    @StateObject private var windowManager = WindowManager()

    var body: some Scene {
        WindowGroup {
            RootShellView()
                .environmentObject(store)
                .environmentObject(windowManager)
                .preferredColorScheme(.light)
        }
    }
}
