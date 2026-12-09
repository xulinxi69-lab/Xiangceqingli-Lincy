import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var reminderOn = false
    @State private var message = ""
    var body: some View {
        NavigationStack {
            List {
                Section("清理记录") {
                    if store.cleanedMonths.isEmpty { Text("还没有整理完的月份") }
                    else { ForEach(Array(store.cleanedMonths).sorted(), id: \.self) { Text("\($0) · 已清理 ★") } }
                    Text("共 \(store.photos.count) 张照片（系统图库直读）").foregroundColor(.secondary)
                }
                Section("每晚提醒") {
                    Toggle("每晚 21:00 提醒我整理一个月", isOn: $reminderOn)
                        .onChange(of: reminderOn) { on in
                            if on { scheduleReminder() } else { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }
                        }
                    Text("提醒会挑一个还没整理、照片多的月份。").font(.caption).foregroundColor(.secondary)
                }
                Section("隐私") {
                    Text("全部本地处理，不上传服务器，照片不离开你的手机。删除只是移到系统「最近删除」，30 天内可恢复。")
                        .font(.caption).foregroundColor(.secondary)
                    Button("重新读取相册") { store.loadPhotos() }
                }
                if !message.isEmpty { Text(message).foregroundColor(.secondary) }
            }.navigationTitle("我的")
        }
    }
    func scheduleReminder() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "今晚整理一个月？"
            content.body = "翻翻这个月，滑掉不要的照片，手机又能腾出空间了。"
            var date = DateComponents(); date.hour = 21; date.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
            let req = UNNotificationRequest(identifier: "flipyear.evening", content: content, trigger: trigger)
            UNUserNotificationCenter.current().add(req)
            Task { @MainActor in message = "已开启每晚 21:00 提醒" }
        }
    }
}
