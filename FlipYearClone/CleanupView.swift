import SwiftUI
import Photos

enum CleanupMode: Hashable {
    case random
    case all
    case month(MonthItem)
    case album(AlbumItem)
    var title: String {
        switch self {
        case .random: return "随机清理"
        case .all: return "清理所有照片"
        case .month(let m): return m.label
        case .album(let a): return a.title
        }
    }
}

// MARK: - 通用清理：逐张看，留下 / 待删，相似的归在一起
struct CleanupSessionView: View {
    @EnvironmentObject var store: PhotoStore
    @EnvironmentObject var daily: DailyStore
    let mode: CleanupMode
    @State private var list: [PhotoItem] = []
    @State private var index = 0
    @State private var sortNewestFirst = true
    @State private var showConfirm = false
    @State private var result = ""
    @State private var undoStack: [String] = []
    @State private var lastDeletedCount = 0

    var monthItem: MonthItem? {
        if case .month(let m) = mode { return m }
        return nil
    }

    var remaining: [PhotoItem] {
        list.filter { !store.pendingDeleteIds.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(mode.title).font(.system(size: 26, weight: .light)).foregroundColor(.mujiInk)
            Text("留下就往左，待删就往右。确认前都可以撤销，删了进「最近删除」，30 天内能找回。")
                .font(.subheadline).foregroundColor(.mujiGray)

            if mode == .all {
                Picker("排序", selection: $sortNewestFirst) {
                    Text("最新").tag(true); Text("最旧").tag(false)
                }
                .pickerStyle(.segmented)
                .onChange(of: sortNewestFirst) { _, _ in applySort() }
            }

            let groups = store.similarGroups(in: list)
            if !groups.isEmpty {
                Text("相似 / 连拍 \(groups.count) 组，已把最好的一张放上面")
                    .font(.caption).foregroundColor(.mujiAccent)
            }
            Text("共 \(list.count) 张 · 待删 \(store.pendingDeleteIds.count) 张 · 今天已清理 \(daily.cleanedToday) 张")
                .font(.caption).foregroundColor(.mujiGray)

            if list.isEmpty {
                Text("这里还没有照片").foregroundColor(.mujiGray).padding()
            } else if remaining.isEmpty {
                VStack(spacing: 12) {
                    Text("看完了").font(.title3).foregroundColor(.mujiInk)
                    Text("待删 \(store.pendingDeleteIds.count) 张，确认后会移到「最近删除」。")
                        .font(.subheadline).foregroundColor(.mujiGray)
                    Button("确认删除") { showConfirm = true }
                        .padding(12).background(Color.mujiAccent).foregroundColor(.mujiOnAccent).cornerRadius(10)
                    if let m = monthItem {
                        Button("这个月已清理") { store.markMonthCleaned(m); result = "\(m.label) 已清理" }
                            .padding(12).background(Color.mujiBeige).foregroundColor(.mujiInk).cornerRadius(10)
                    }
                    if !result.isEmpty { Text(result).foregroundColor(.mujiGray) }
                }
                .frame(maxWidth: .infinity).padding()
            } else if index < remaining.count {
                let item = remaining[min(index, remaining.count - 1)]
                // 相似组提示：这张有相似的
                if let g = groups.first(where: { $0.photos.contains(item) }) {
                    Text("这组有 \(g.photos.count) 张相似的，最好的是上面这张")
                        .font(.caption).foregroundColor(.mujiAccent)
                }
                PhotoThumb(item: item, size: CGSize(width: 800, height: 1000))
                    .frame(height: 380).cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.mujiLine, lineWidth: 0.5))
                HStack {
                    Button("留下") { index += 1 }
                        .frame(maxWidth: .infinity).padding(12)
                        .background(Color.mujiCard).foregroundColor(.mujiInk).cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.mujiLine, lineWidth: 0.5))
                    Button("待删") {
                        store.pendingDeleteIds.insert(item.id)
                        undoStack.append(item.id)
                        index += 1
                    }
                    .frame(maxWidth: .infinity).padding(12)
                    .background(Color.mujiBeige).foregroundColor(.mujiInk).cornerRadius(10)
                }
                HStack {
                    Button("撤销上一次") {
                        if let last = undoStack.popLast() { store.pendingDeleteIds.remove(last) }
                    }
                    .font(.subheadline).foregroundColor(.mujiGray)
                    Spacer()
                    Button("确认删除 \(store.pendingDeleteIds.count) 张") { showConfirm = true }
                        .font(.subheadline).foregroundColor(.mujiAccent)
                        .disabled(store.pendingDeleteIds.isEmpty)
                }
                Text(item.creationDate.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption).foregroundColor(.mujiGray)
                HStack(spacing: 8) {
                    if item.isScreenshot { TagChip("截图") }
                    if item.isVideo { TagChip("视频") }
                    if item.isBurst { TagChip("连拍") }
                    if item.isFavorite { TagChip("收藏") }
                }
            }
            Spacer()
        }
        .padding(20)
        .background(Color.mujiBg)
        .onAppear { load() }
        .alert("确认删除？", isPresented: $showConfirm) {
            Button("删除 \(store.pendingDeleteIds.count) 张", role: .destructive) {
                let n = store.pendingDeleteIds.count
                store.deletePending { ok in
                    if ok {
                        daily.addCleaned(n)
                        lastDeletedCount = n
                        result = "已删 \(n) 张，移到「最近删除」，30 天内可恢复"
                        index = 0
                        load()
                    } else {
                        result = "删除失败：\(store.errorMessage ?? "")"
                    }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("系统会再弹一次确认。删除后照片进「最近删除」，30 天内都能找回。")
        }
    }

    func load() {
        switch mode {
        case .random:
            list = store.randomPhotos(count: 20)
        case .all:
            list = store.photos
            applySort()
        case .month(let m):
            list = store.photos(forMonth: m)
        case .album(let a):
            list = store.photos(in: a)
        }
        index = 0
    }
    func applySort() {
        list.sort { sortNewestFirst ? $0.creationDate > $1.creationDate : $0.creationDate < $1.creationDate }
    }
}

struct TagChip: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.caption).padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color.mujiSoft).foregroundColor(.mujiGray).cornerRadius(6)
    }
}

// MARK: - 按月选
struct MonthPickerView: View {
    @EnvironmentObject var store: PhotoStore
    var body: some View {
        List {
            ForEach(store.months()) { m in
                NavigationLink { CleanupSessionView(mode: .month(m)) } label: {
                    HStack {
                        Text(m.label).foregroundColor(.mujiInk)
                        Spacer()
                        if store.cleanedMonths.contains(m.id) {
                            Text("已清理").font(.caption).foregroundColor(.mujiAccent)
                        }
                        Text("\(m.count) 张").font(.caption).foregroundColor(.mujiGray)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.mujiBg)
        .navigationTitle("按每个月清理")
    }
}

// MARK: - 选相册
struct AlbumPickerView: View {
    @EnvironmentObject var store: PhotoStore
    var body: some View {
        List {
            ForEach(store.albums) { a in
                NavigationLink { CleanupSessionView(mode: .album(a)) } label: {
                    HStack {
                        Text(a.title).foregroundColor(.mujiInk)
                        Spacer()
                        Text("\(a.count) 张").font(.caption).foregroundColor(.mujiGray)
                    }
                }
            }
            if store.albums.isEmpty {
                Text("还没有相册，请先允许访问照片").foregroundColor(.mujiGray)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.mujiBg)
        .navigationTitle("选择相册清理")
    }
}
