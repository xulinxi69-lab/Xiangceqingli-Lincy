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

// MARK: - 每日状态编辑（v3.6 贴近参考图：4×4 完整小动物 + 名字在下）
struct MoodEditorView: View {
    @EnvironmentObject var daily: DailyStore
    @Environment(\.dismiss) var dismiss
    @State private var mood = "开心"
    @State private var text = ""

    // 4 列，和参考图一致；间距收紧，让 16 格尽量一屏放下
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        // 标题 + 副标题，跟参考图同一句话
                        VStack(alignment: .center, spacing: 6) {
                            Text("我的每日状态是…")
                                .font(.system(size: 26, weight: .medium, design: .serif))
                                .foregroundColor(.mujiInk)
                                .frame(maxWidth: .infinity)
                            Text("点击选择今天的心情 · 16 种状态")
                                .font(.subheadline)
                                .foregroundColor(.mujiGray)
                        }
                        .padding(.top, 4)

                        // 16 个完整水彩小动物，点选；选中的放大加描边
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(MoodInfo.all, id: \.name) { info in
                                Button { mood = info.name } label: {
                                    VStack(spacing: 4) {
                                        DailyStateFace(info: info, size: 62)
                                            .opacity(mood == info.name ? 1 : 0.82)
                                            .scaleEffect(mood == info.name ? 1.06 : 1.0)
                                        Text(info.name)
                                            .font(.subheadline)
                                            .foregroundColor(mood == info.name ? info.inkColor : .mujiInk)
                                            .fontWeight(mood == info.name ? .semibold : .regular)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(mood == info.name ? info.color.opacity(0.28) : Color.clear)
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

                        // 写一句今天的状态
                        Text("写一句今天的状态").font(.headline).foregroundColor(.mujiInk)
                        TextEditor(text: $text)
                            .frame(height: 90)
                            .padding(8)
                            .scrollContentBackground(.hidden)
                            .background(Color.mujiCard)
                            .cornerRadius(8)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.mujiLine, lineWidth: 0.5))
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                }

                // 底部「取消 / 完成」，和参考图一致，始终在屏幕内
                HStack(spacing: 12) {
                    Button("取消") { dismiss() }
                        .frame(maxWidth: .infinity).padding(14)
                        .background(Color.mujiCard).foregroundColor(.mujiInk).cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.mujiLine, lineWidth: 0.5))
                    Button("完成") {
                        daily.saveMood(mood: mood, text: text)
                        dismiss()
                    }
                    .frame(maxWidth: .infinity).padding(14)
                    .background(Color.mujiAccent).foregroundColor(.mujiOnAccent).cornerRadius(10)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Color.mujiBg)
                .overlay(Divider(), alignment: .top)
            }
            .background(Color.mujiBg)
            .onAppear {
                if let t = daily.todayMood { mood = t.mood; text = t.text }
            }
        }
    }
}
