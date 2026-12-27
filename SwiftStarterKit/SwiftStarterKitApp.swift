import SwiftUI

@main
struct SwiftStarterKitApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 540, minHeight: 580)
        }
        .windowResizability(.contentSize)
    }
}
