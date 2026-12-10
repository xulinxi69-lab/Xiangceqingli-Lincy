import SwiftUI
import UserNotifications

struct MyView: View {
    @EnvironmentObject var store: PhotoStore
    @EnvironmentObject var daily: DailyStore
    @EnvironmentObject var theme: ThemeStore
    @State private var reminderOn = false
    @State private var message = ""
    @State private var showMood = false
    var body: some View {
        NavigationStack {
            List {
                Section("今天") {
                    Text("\(DailyStore.todayLabel()) · 已清理 \(daily.cleanedToday) / \(DailyStore.dailyGoal) 张")
                    if let m = daily.todayMood {
                        HStack(spacing: 8) {
                            DailyStateFace(info: MoodInfo.info(for: m.mood), size: 32)
                            Text("状态：\(m.mood)\(m.text.isEmpty ? "" : " · \(m.text)")")
                        }
                    } else {
                        Button("选今天的状态") { showMood = true }
                    }
                }
                Section("外观") {
                    Picker("主题", selection: $theme.theme) {
                        ForEach(AppTheme.allCases) { t in
                            Text(t.label).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text("默认「跟随系统」：系统没开深色模式 App 就是白色，系统打开深色模式 App 就变黑，像 Threads 一样；也可以在这里手动固定浅色或深色。")
                        .font(.caption).foregroundColor(.mujiGray)
                }
                Section("每日状态记录") {
                    if daily.moodHistory.isEmpty {
                        Text("还没有状态记录").foregroundColor(.mujiGray)
                    } else {
                        ForEach(daily.moodHistory, id: \.date) { e in
                            HStack(alignment: .top, spacing: 8) {
                                DailyStateFace(info: MoodInfo.info(for: e.mood), size: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(e.date) · \(e.mood)").foregroundColor(.mujiInk)
                                    if !e.text.isEmpty { Text(e.text).font(.subheadline).foregroundColor(.mujiGray) }
                                }
                            }
                        }
                    }
                }
                Section("清理记录") {
                    if store.cleanedMonths.isEmpty {
                        Text("还没有整理完的月份").foregroundColor(.mujiGray)
                    } else {
                        ForEach(Array(store.cleanedMonths).sorted(), id: \.self) { Text("\($0) · 已清理") }
                    }
                    Text("相册里共 \(store.photos.count) 张照片").foregroundColor(.mujiGray)
                }
                Section("每晚提醒") {
                    Toggle("每晚 21:00 提醒我整理 10 张", isOn: $reminderOn)
                        .onChange(of: reminderOn) { _, on in
                            if on { scheduleReminder() } else { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }
                        }
                    Text("每天 10 张，不多不少，慢慢来。").font(.caption).foregroundColor(.mujiGray)
                }
                Section("隐私") {
                    Text("全部本地处理，不上传服务器，照片不离开你的手机。删除只是移到系统「最近删除」，30 天内可恢复。")
                        .font(.caption).foregroundColor(.mujiGray)
                    Button("重新读取相册") { store.loadPhotos() }
                }
                if !message.isEmpty { Text(message).foregroundColor(.mujiGray) }
            }
            .scrollContentBackground(.hidden)
            .background(Color.mujiBg)
            .navigationTitle("我的")
            .sheet(isPresented: $showMood) { MoodEditorView() }
        }
    }
    func scheduleReminder() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "今晚整理 10 张照片？"
            content.body = "翻翻相册，删掉不要的，顺便选一下今天的状态。"
            var date = DateComponents(); date.hour = 21; date.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
            let req = UNNotificationRequest(identifier: "muji.evening", content: content, trigger: trigger)
            UNUserNotificationCenter.current().add(req)
            Task { @MainActor in message = "已开启每晚 21:00 提醒" }
        }
    }
}

// 兼容旧名
typealias SettingsView = MyView
