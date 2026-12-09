import SwiftUI

@main
struct FlipYearCloneApp: App {
    @StateObject private var store = PhotoStore()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
