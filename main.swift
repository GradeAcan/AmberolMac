import SwiftUI
import AppKit
@main
struct AmberolMacApp: App {
    @NSApplicationDelegateAdaptor(FollowURL.self)
    var appDelegate: FollowURL
    var body: some Scene {
        Window("AmberolMac", id: "main") {
            ContentView(appDelegate: appDelegate)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
}
