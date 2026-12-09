import SwiftUI
import Photos
import AVKit

// MARK: - 清理：按月、左滑留、右滑待删
struct CleanupView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var year: Int?
    @State private var month: Int?
    @State private var index = 0
    @State private var offset: CGFloat = 0
    @State private var sortMode = 0 // 0 推荐 1 日期 2 大小
    @State private var showConfirm = false
    @State private var deleteResult = ""
    @State private var undoStack: [String] = []

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("边翻边清理").font(.largeTitle.bold()).padding(.horizontal)
                Text("左滑留下，右滑待删。待删先进「最近删除」，30 天内都能恢复。")
                    .foregroundColor(.secondary).padding(.horizontal)
                // 推荐月份
                let years = store.years()
                if let y = year ?? years.first, let m = month ?? store.months(forYear: y).first {
                    let all = sortedList(year: y, month: m)
                    let remaining = all.filter { !store.pendingDeleteIds.contains($0.id) }
                    Text("\(y)年\(m)月 · \(all.count) 张 · 待删 \(store.pendingDeleteIds.count) 张")
                        .font(.headline).padding(.horizontal)
                    Picker("排序", selection: $sortMode) {
                        Text("推荐").tag(0); Text("日期").tag(1); Text("大小").tag(2)
                    }.pickerStyle(.segmented).padding(.horizontal)
                    // 相似分组提示
                    let groups = store.similarGroups(in: all)
                    if !groups.isEmpty {
                        Text("相似 / 连拍 \(groups.count) 组，已帮你把最好的一张放上面")
                            .font(.caption).foregroundColor(.orange).padding(.horizontal)
                    }
                    if remaining.isEmpty {
                        VStack(spacing: 12) {
                            Text("这个月看完了").font(.title3.bold())
                            Button("盖章：\(y)年\(m)月 已清理") {
                                store.markMonthCleaned(year: y, month: m)
                                deleteResult = "已盖章：\(y)年\(m)月 已清理"
                            }.buttonStyle(.borderedProminent)
                            if !deleteResult.isEmpty { Text(deleteResult).foregroundColor(.secondary) }
                        }.frame(maxWidth: .infinity).padding()
                    } else if index < remaining.count {
                        let item = remaining[min(index, remaining.count - 1)]
                        ZStack {
                            PhotoThumb(item: item, size: CGSize(width: 800, height: 1000))
                                .frame(height: 380).cornerRadius(16)
                                .offset(x: offset)
                                .rotationEffect(.degrees(Double(offset / 20)))
                                .gesture(DragGesture().onChanged { offset = $0.translation.width }
                                    .onEnded { v in
                                        if v.translation.width > 100 {
                                            // 右滑待删
                                            store.pendingDeleteIds.insert(item.id); undoStack.append(item.id); index += 1; offset = 0
                                        } else if v.translation.width < -100 {
                                            index += 1; offset = 0 // 左滑留下
                                        } else { offset = 0 }
                                    })
                            VStack {
                                if item.isScreenshot { Text("截图").font(.caption).padding(6).background(.black.opacity(0.6)).foregroundColor(.white).cornerRadius(6) }
                                if item.isVideo { Text("视频 · 有声").font(.caption).padding(6).background(.black.opacity(0.6)).foregroundColor(.white).cornerRadius(6) }
                                if item.isBurst { Text("连拍").font(.caption).padding(6).background(.black.opacity(0.6)).foregroundColor(.white).cornerRadius(6) }
                            }
                        }.padding(.horizontal)
                        HStack {
                            Button("← 留下") { index += 1 }
                                .buttonStyle(.bordered)
                            Button("摇一摇撤销 / 撤销上一次") {
                                if let last = undoStack.popLast() { store.pendingDeleteIds.remove(last) }
                            }.buttonStyle(.bordered)
                            Button("待删 →") { showConfirm = true }
                                .buttonStyle(.borderedProminent)
                        }.padding(.horizontal)
                        Text(item.creationDate.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundColor(.secondary).padding(.horizontal)
                    }
                    // 月份选择
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(store.months(forYear: y), id: \.self) { m in
                                Button("\(m)月") { month = m; index = 0 }.padding(8)
                                    .background(m == (month ?? store.months(forYear: y).first) ? Color.orange : Color.gray.opacity(0.15))
                                    .foregroundColor(m == (month ?? store.months(forYear: y).first) ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                        }.padding(.horizontal)
                    }
                } else {
                    Text("相册里还没有照片").foregroundColor(.secondary).padding()
                }
                Spacer()
            }
            .navigationTitle("清理")
            .alert("确认删除？", isPresented: $showConfirm) {
                Button("删除 \(store.pendingDeleteIds.count) 张", role: .destructive) {
                    store.deletePending { ok in deleteResult = ok ? "已移到「最近删除」，30 天内可恢复" : "删除失败：\(store.errorMessage ?? "")" }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("系统会再弹一次确认。删除后照片进「最近删除」，30 天内都能找回。")
            }
        }
    }
    func sortedList(year: Int, month: Int) -> [PhotoItem] {
        let list = store.photos(forYear: year, month: month)
        switch sortMode {
        case 1: return list.sorted { $0.creationDate > $1.creationDate }
        case 2: return list.sorted { $0.pixelCount > $1.pixelCount }
        default:
            // 推荐：收藏优先、清晰（像素大）优先，再按相似组最好的一张优先
            return list.sorted(by: PhotoStore.bestFirst)
        }
    }
}

// MARK: - 书架：自建翻页书 + 年度总结
struct BookshelfView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var newTitle = ""
    @State private var showRecap = false
    var body: some View {
        NavigationStack {
            List {
                Section("我的翻页书") {
                    ForEach(store.customBooks) { book in
                        VStack(alignment: .leading) {
                            Text(book.title).bold()
                            Text("\(book.assetIds.count) 张 · \(book.createdAt.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundColor(.secondary)
                        }
                    }
                    HStack {
                        TextField("新书名，如：杭州旅行", text: $newTitle)
                        Button("用今年照片建一本") {
                            let ids = store.photos.prefix(20).map { $0.id }
                            if !newTitle.isEmpty { store.addCustomBook(title: newTitle, assetIds: ids); newTitle = "" }
                        }
                    }
                }
                Section("2026 年度总结") {
                    Button("播放年度总结视频（每月高光）") { showRecap = true }
                }
            }
            .navigationTitle("书架")
            .sheet(isPresented: $showRecap) { RecapView() }
        }
    }
}

// 年度总结：每月高光幻灯片，可播放
struct RecapView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var idx = 0
    let timer = Timer.publish(every: 2.5, on: .main, in: .common).autoconnect()
    var highlights: [PhotoItem] {
        var out: [PhotoItem] = []
        for y in store.years() { for m in store.months(forYear: y) { if let first = store.photos(forYear: y, month: m).sorted(by: PhotoStore.bestFirst).first { out.append(first) } } }
        return out
    }
    var body: some View {
        NavigationStack {
            VStack {
                if highlights.isEmpty { Text("还没有照片做总结").padding() }
                else {
                    TabView(selection: $idx) {
                        ForEach(Array(highlights.enumerated()), id: \.offset) { i, item in
                            PhotoThumb(item: item, size: CGSize(width: 800, height: 1000)).tag(i)
                        }
                    }.tabViewStyle(.page(indexDisplayMode: .automatic)).frame(height: 420)
                    Text("2026 年度总结 · 每月高光").font(.headline)
                    Text("第 \(idx + 1) / \(highlights.count) 个月").foregroundColor(.secondary)
                }
            }
            .navigationTitle("年度总结")
            .onReceive(timer) { _ in if !highlights.isEmpty { idx = (idx + 1) % highlights.count } }
        }
    }
}
