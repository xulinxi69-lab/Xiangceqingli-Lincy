import SwiftUI

@main
struct FlipYearCloneApp: App {
    @StateObject private var store = PhotoStore()
    @StateObject private var daily = DailyStore()
    @StateObject private var theme = ThemeStore()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(daily)
                .environmentObject(theme)
                // 跟随系统时传 nil（系统自己决定浅色/深色）；手动选浅色/深色时强制对应模式
                .preferredColorScheme(theme.theme.colorScheme)
        }
    }
}
