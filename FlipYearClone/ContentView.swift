import SwiftUI
import Photos

struct ContentView: View {
    @EnvironmentObject var store: PhotoStore
    @EnvironmentObject var daily: DailyStore
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            HomeView().tabItem { Label("首页", systemImage: "house") }.tag(0)
            MyView().tabItem { Label("我的", systemImage: "person") }.tag(1)
        }
        .tint(.mujiAccent)
        .onAppear {
            if store.status == .notDetermined { store.requestAccess() }
            else if store.status == .authorized || store.status == .limited { store.loadPhotos() }
        }
        .alert("需要相册权限", isPresented: .constant(store.status == .denied || store.status == .restricted)) {
            Button("去设置", role: .none) { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            Button("知道了", role: .cancel) {}
        } message: {
            Text("请在设置里允许访问照片，才能直接对接图库清理。照片只在本地处理，不上传。")
        }
    }
}

// MARK: - 首页：无印良品极简
struct HomeView: View {
    @EnvironmentObject var store: PhotoStore
    @EnvironmentObject var daily: DailyStore
    @State private var showMood = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 标题
                    VStack(alignment: .leading, spacing: 4) {
                        Text(DailyStore.todayLabel())
                            .font(.subheadline).foregroundColor(.mujiGray)
                        Text("相册清理")
                            .font(.system(size: 32, weight: .light))
                            .foregroundColor(.mujiInk)
                        Text("今天也整理一点吧。")
                            .font(.subheadline).foregroundColor(.mujiGray)
                    }
                    .padding(.top, 8)

                    // 今日目标：每天 10 张
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("今日清理").font(.headline).foregroundColor(.mujiInk)
                            Spacer()
                            Text("\(min(daily.cleanedToday, DailyStore.dailyGoal)) / \(DailyStore.dailyGoal) 张")
                                .font(.subheadline).foregroundColor(.mujiGray)
                        }
                        ProgressView(value: Double(min(daily.cleanedToday, DailyStore.dailyGoal)), total: Double(DailyStore.dailyGoal))
                            .tint(.mujiAccent)
                        Text(daily.cleanedToday >= DailyStore.dailyGoal ? "今天的目标完成了，很好。" : "还差 \(DailyStore.dailyGoal - daily.cleanedToday) 张就完成今天的目标。")
                            .font(.caption).foregroundColor(.mujiGray)
                    }
                    .padding(16)
                    .background(Color.mujiCard)
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.mujiLine, lineWidth: 0.5))

                    // 今日状态（水彩小动物脸）
                    Button { showMood = true } label: {
                        HStack {
                            // 有状态就显示它自己的水彩小动物脸（粉腮红 + 小星星），没有就显示灰色小脸
                            if let m = daily.todayMood {
                                DailyStateFace(info: MoodInfo.info(for: m.mood), size: 52)
                            } else {
                                Text("🙂").font(.system(size: 28))
                                    .frame(width: 52, height: 52)
                                    .background(Color.mujiSoft.opacity(0.55)).clipShape(Circle())
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("今日状态").font(.headline).foregroundColor(.mujiInk)
                                Text(daily.todayMood.map { "\($0.mood)\($0.text.isEmpty ? "" : " · \($0.text)")" } ?? "今天的状态是……？点一下选一个")
                                    .font(.subheadline).foregroundColor(.mujiGray)
                                    .lineLimit(2)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.mujiGray)
                        }
                        .padding(16)
                        .background(Color.mujiCard)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.mujiLine, lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .sheet(isPresented: $showMood) { MoodEditorView() }

                    // 四种清理方式
                    Text("清理方式").font(.headline).foregroundColor(.mujiInk)
                    VStack(spacing: 12) {
                        NavigationLink { CleanupSessionView(mode: .random) } label: {
                            ModeRow(icon: "shuffle", title: "随机清理照片", detail: "随机抽 20 张，相似的照片会归在一起")
                        }
                        NavigationLink { CleanupSessionView(mode: .all) } label: {
                            ModeRow(icon: "square.stack.3d.up", title: "清理所有照片", detail: "全部照片，可按最新 / 最旧排序")
                        }
                        NavigationLink { MonthPickerView() } label: {
                            ModeRow(icon: "calendar", title: "按每个月清理", detail: "一个月一个月来，不着急")
                        }
                        NavigationLink { AlbumPickerView() } label: {
                            ModeRow(icon: "folder", title: "选择相册清理", detail: "先选一个相册，再清理里面")
                        }
                    }

                    // 相册概况
                    if store.isLoading {
                        ProgressView("正在读取相册…").padding()
                    } else {
                        Text("相册里共 \(store.photos.count) 张照片 · \(store.albums.count) 个相册")
                            .font(.caption).foregroundColor(.mujiGray)
                    }
                    if store.photos.isEmpty && !store.isLoading {
                        Button("允许访问相册") { store.requestAccess() }
                            .padding(12).background(Color.mujiBeige).foregroundColor(.mujiInk).cornerRadius(8)
                    }
                    Spacer(minLength: 20)
                }
                .padding(.horizontal, 20)
            }
            .background(Color.mujiBg)
            .navigationTitle("")
            .navigationBarHidden(true)
        }
    }
}

struct ModeRow: View {
    let icon: String
    let title: String
    let detail: String
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22))
                .foregroundColor(.mujiAccent)
                .frame(width: 40, height: 40)
                .background(Color.mujiSoft)
                .cornerRadius(10)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline).foregroundColor(.mujiInk)
                Text(detail).font(.subheadline).foregroundColor(.mujiGray)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundColor(.mujiGray)
        }
        .padding(16)
        .background(Color.mujiCard)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.mujiLine, lineWidth: 0.5))
    }
}

// MARK: - 每日状态编辑
struct MoodEditorView: View {
    @EnvironmentObject var daily: DailyStore
    @Environment(\.dismiss) var dismiss
    @State private var mood = "开心"
    @State private var text = ""
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text(DailyStore.todayLabel()).foregroundColor(.mujiGray)
                Text("我的每日状态是…").font(.title2).foregroundColor(.mujiInk)
                // 16 个水彩小动物状态：每种一个小动物 + 粉彩圆底 + 粉腮红 + 小星星，
                // 选中是实色圆底 + 同色描边 + 小气泡
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                    ForEach(MoodInfo.all, id: \.name) { info in
                        Button { mood = info.name } label: {
                            VStack(spacing: 6) {
                                DailyStateFace(info: info, size: 56)
                                    .opacity(mood == info.name ? 1 : 0.75)
                                    .scaleEffect(mood == info.name ? 1.08 : 1.0)
                                Text(info.name)
                                    .font(.subheadline)
                                    .foregroundColor(mood == info.name ? info.inkColor : .mujiInk)
                                    .fontWeight(mood == info.name ? .semibold : .regular)
                                Text(info.bubble)
                                    .font(.system(size: 10))
                                    .foregroundColor(.mujiGray)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .background(Color.mujiCard)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(mood == info.name ? info.inkColor : Color.mujiLine,
                                            lineWidth: mood == info.name ? 2 : 0.5)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("写一句今天的状态").font(.headline).foregroundColor(.mujiInk)
                TextEditor(text: $text)
                    .frame(height: 120)
                    .padding(8)
                    .scrollContentBackground(.hidden)
                    .background(Color.mujiCard)
                    .cornerRadius(8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.mujiLine, lineWidth: 0.5))
                Spacer()
                Button("保存今天的状态") {
                    daily.saveMood(mood: mood, text: text)
                    dismiss()
                }
                .frame(maxWidth: .infinity).padding(14)
                .background(Color.mujiAccent).foregroundColor(.mujiOnAccent).cornerRadius(10)
            }
            .padding(20)
            .background(Color.mujiBg)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("关闭") { dismiss() } }
            .onAppear {
                if let t = daily.todayMood { mood = t.mood; text = t.text }
            }
        }
    }
}
