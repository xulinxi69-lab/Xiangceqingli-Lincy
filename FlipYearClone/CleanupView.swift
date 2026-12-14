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
    // 空列表时给用户的提示（不再直接崩溃 / 卡死）
    var emptyHint: String {
        switch self {
        case .random: return "相册里还没有照片，先去拍几张吧。"
        case .all: return "相册里还没有照片。"
        case .month(let m): return "\(m.label)里没有照片。"
        case .album(let a): return "「\(a.title)」这个相册里没有照片。"
        }
    }
}

// MARK: - 通用清理：逐张看，留下 / 待删，相似的归在一起
// v3.5 重写，修了 v3.4 的三个大坑：
// 1. 滑动/按钮没反应：以前用 index + computed remaining，待删后列表会缩水，
//    index 对不上，照片看起来“停在原界面”；现在用一个待看队列 queue，
//    留下/待删就是把队首那张弹出（带左右滑走动画），再也不会错位。
// 2. 其他三个入口一点就卡死：以前 body 里每次刷新都调 O(n²) 的 similarGroups，
//    全部照片几千张时主线程直接冻住；现在相似分组只在加载时算一次，
//    放在后台线程算，算完再回主线程显示。相册照片也在后台取。
// 3. 强制解包：这条路径上不再有任何 !。
struct CleanupSessionView: View {
    @EnvironmentObject var store: PhotoStore
    @EnvironmentObject var daily: DailyStore
    let mode: CleanupMode
    @State private var queue: [PhotoItem] = []          // 还没看过的照片（队首就是当前这张）
    @State private var totalCount = 0
    @State private var groups: [SimilarGroup] = []      // 加载时算好，body 里不再算
    @State private var sortNewestFirst = true
    @State private var showConfirm = false
    @State private var result = ""
    @State private var undoStack: [PhotoItem] = []
    @State private var lastDeletedCount = 0
    @State private var isLoading = true
    @State private var dragOffset: CGFloat = 0
    @State private var isAdvancing = false              // 防抖：一张卡片的动画没走完，不重复处理
    @State private var showMoodPrompt = false           // 当天第一次清理完后自动弹每日状态

    var monthItem: MonthItem? {
        if case .month(let m) = mode { return m }
        return nil
    }
    var current: PhotoItem? { queue.first }

    var body: some View {
        // v3.6 重写布局：以前整个页面是一个不滚动的 VStack，图片写死 380pt，
        // 再加上标题/说明/统计/日期/标签/两行按钮，总高超过屏幕，
        // 底部「留下/撤销」被挤出屏幕 → 看起来“显示不全、按钮点不动”。
        // 现在拆成「可滚动内容区」+「底部固定按钮栏」，按钮永远在屏幕内。
        VStack(spacing: 0) {
            ScrollView {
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

                    if !groups.isEmpty {
                        Text("相似 / 连拍 \(groups.count) 组，已把最好的一张放上面")
                            .font(.caption).foregroundColor(.mujiAccent)
                    }
                    Text("共 \(totalCount) 张 · 待删 \(store.pendingDeleteIds.count) 张 · 今天已清理 \(daily.cleanedToday) 张")
                        .font(.caption).foregroundColor(.mujiGray)

                    if isLoading {
                        ProgressView("正在读取照片…").padding()
                    } else if totalCount == 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(mode.emptyHint).foregroundColor(.mujiGray).padding(.vertical, 8)
                            if store.photos.isEmpty {
                                Button("允许访问相册") { store.requestAccess() }
                                    .padding(12).background(Color.mujiBeige).foregroundColor(.mujiInk).cornerRadius(8)
                            }
                        }
                    } else if queue.isEmpty {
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
                    } else if let item = current {
                        if let g = groups.first(where: { $0.photos.contains(item) }) {
                            Text("这组有 \(g.photos.count) 张相似的，最好的是上面这张")
                                .font(.caption).foregroundColor(.mujiAccent)
                        }
                        // 卡片用 contentShape 保证整块区域都能接收滑动，
                        // 不再出现“图片滑不动”。按钮已挪到底部固定栏，卡片高度写死也不会挤掉按钮。
                        PhotoThumb(item: item, size: CGSize(width: 800, height: 1000))
                            .id(item.id)  // 换照片时强制换新视图，旧图不会赖着不走
                            .frame(height: 380)
                            .contentShape(Rectangle())   // 整块区域可点击/可拖，手势不再“滑不动”
                            .clipped()
                            .cornerRadius(12)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.mujiLine, lineWidth: 0.5))
                            .offset(x: dragOffset)
                            .rotationEffect(.degrees(Double(dragOffset / 20)))
                            .gesture(
                                DragGesture(minimumDistance: 10)
                                    .onChanged { value in dragOffset = value.translation.width }
                                    .onEnded { value in
                                        if value.translation.width < -80 { advance(keep: true) }        // 往左滑 = 留下
                                        else if value.translation.width > 80 { advance(keep: false) }   // 往右滑 = 待删
                                        else { withAnimation(.spring()) { dragOffset = 0 } }              // 没滑够就弹回来
                                    }
                            )

                        HStack(spacing: 8) {
                            if item.isScreenshot { TagChip("截图") }
                            if item.isVideo { TagChip("视频") }
                            if item.isBurst { TagChip("连拍") }
                            if item.isFavorite { TagChip("收藏") }
                        }
                        Text(item.creationDate.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption).foregroundColor(.mujiGray)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }

            // 底部固定栏：无论上面内容多长，这两个按钮始终在屏幕内、点得到。
            if current != nil {
                VStack(spacing: 10) {
                    HStack(spacing: 12) {
                        Button("留下") { advance(keep: true) }
                            .frame(maxWidth: .infinity).padding(14)
                            .background(Color.mujiCard).foregroundColor(.mujiInk).cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.mujiLine, lineWidth: 0.5))
                        Button("待删") { advance(keep: false) }
                            .frame(maxWidth: .infinity).padding(14)
                            .background(Color.mujiBeige).foregroundColor(.mujiInk).cornerRadius(10)
                    }
                    HStack {
                        Button("撤销上一次") {
                            if let last = undoStack.popLast() {
                                store.pendingDeleteIds.remove(last.id)
                                queue.insert(last, at: 0)
                            }
                        }
                        .font(.subheadline).foregroundColor(.mujiGray)
                        .disabled(undoStack.isEmpty)
                        Spacer()
                        Button("确认删除 \(store.pendingDeleteIds.count) 张") { showConfirm = true }
                            .font(.subheadline).foregroundColor(.mujiAccent)
                            .disabled(store.pendingDeleteIds.isEmpty)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(Color.mujiBg)
                .overlay(Divider(), alignment: .top)
            }
        }
        .background(Color.mujiBg)
        .onAppear { load() }
        .sheet(isPresented: $showMoodPrompt) { MoodEditorView() }
        .alert("确认删除？", isPresented: $showConfirm) {
            Button("删除 \(store.pendingDeleteIds.count) 张", role: .destructive) {
                let n = store.pendingDeleteIds.count
                store.deletePending { ok in
                    if ok {
                        daily.addCleaned(n)
                        lastDeletedCount = n
                        result = "已删 \(n) 张，移到「最近删除」，30 天内可恢复"
                        load()
                        // 当天第一次清理完：自动弹出每日状态让她填，今天只弹一次
                        if daily.shouldPromptMoodToday {
                            daily.markMoodPrompted()
                            showMoodPrompt = true
                        }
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

    // 留下 = 卡片往左滑走，待删 = 往右滑走，然后弹出队首、看下一张
    func advance(keep: Bool) {
        guard let item = queue.first, !isAdvancing else { return }
        isAdvancing = true
        if !keep {
            store.pendingDeleteIds.insert(item.id)
            undoStack.append(item)
        }
        let direction: CGFloat = keep ? -1 : 1
        withAnimation(.easeIn(duration: 0.22)) { dragOffset = direction * 500 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            if !queue.isEmpty { queue.removeFirst() }
            dragOffset = 0
            isAdvancing = false
        }
    }

    func load() {
        isLoading = true
        undoStack = []
        Task.detached(priority: .userInitiated) {
            // 相册那路最重：PHAsset.fetchAssets 放在后台线程做，不占主线程
            var list: [PhotoItem]
            switch mode {
            case .random:
                list = await MainActor.run { store.randomPhotos(count: 20) }
            case .all:
                list = await MainActor.run { store.photos }
            case .month(let m):
                list = await MainActor.run { store.photos(forMonth: m) }
            case .album(let a):
                list = PhotoStore.fetchPhotos(in: a.collection)
            }
            // 相似分组也在后台算一次（新版是 O(n log n)，不再卡主线程）
            let foundGroups = store.similarGroups(in: list)
            await MainActor.run {
                queue = list
                totalCount = list.count
                groups = foundGroups
                isLoading = false
            }
        }
    }
    func applySort() {
        queue.sort { sortNewestFirst ? $0.creationDate > $1.creationDate : $0.creationDate < $1.creationDate }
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

// MARK: - 按月选（月份列表只算一次，不再每次刷新都重算）
struct MonthPickerView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var months: [MonthItem] = []
    @State private var loaded = false
    var body: some View {
        Group {
            if !loaded {
                ProgressView("正在读取…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if months.isEmpty {
                Text("还没有照片，没法按月分").foregroundColor(.mujiGray).padding()
            } else {
                List {
                    ForEach(months) { m in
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
            }
        }
        .background(Color.mujiBg)
        .navigationTitle("按每个月清理")
        .onAppear {
            guard !loaded else { return }
            Task.detached(priority: .userInitiated) {
                let list = await MainActor.run { store.months() }
                await MainActor.run { months = list; loaded = true }
            }
        }
    }
}

// MARK: - 选相册（相册列表来自已加载的 store，不再现取现卡）
struct AlbumPickerView: View {
    @EnvironmentObject var store: PhotoStore
    var body: some View {
        Group {
            if store.isLoading {
                ProgressView("正在读取相册…").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.albums.isEmpty {
                Text("还没有相册，请先允许访问照片").foregroundColor(.mujiGray).padding()
            } else {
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
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color.mujiBg)
        .navigationTitle("选择相册清理")
    }
}
