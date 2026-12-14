import Foundation
import Photos
import SwiftUI
import UIKit

// MARK: - 主题：跟随系统，像 Threads 一样简单
// 系统没开深色模式 → 白色；系统打开深色模式 → 黑色。
// 全部用 iOS 系统颜色（systemBackground / secondarySystemBackground /
// label / secondaryLabel / accentColor），不写死任何自定义配色，
// 系统一切换 App 就跟着变，不用重启。
// 再叠加 App 内的「跟随系统 / 浅色 / 深色」设置（见 ThemeStore），默认跟随系统。
extension Color {
    static let mujiBg = Color(.systemBackground)              // 底：白 / 黑
    static let mujiCard = Color(.secondarySystemBackground)  // 卡片：浅灰白 / 深灰
    static let mujiBeige = Color(.tertiarySystemBackground)  // 柔和按钮底
    static let mujiLine = Color(.separator)                  // 细线
    static let mujiInk = Color(.label)                       // 主字：黑 / 白
    static let mujiGray = Color(.secondaryLabel)             // 次要字
    static let mujiAccent = Color.accentColor                // 系统强调色
    static let mujiOnAccent = Color.white                    // 强调色上的字
    static let mujiSoft = Color(.systemGray6)                // 浅灰占位底
}

// MARK: - 外观设置：跟随系统 / 浅色 / 深色（默认跟随系统）
enum AppTheme: String, CaseIterable, Identifiable {
    case system = "system"   // 跟随系统
    case light = "light"     // 浅色（白）
    case dark = "dark"       // 深色（黑）
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

@MainActor
final class ThemeStore: ObservableObject {
    @Published var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "muji.theme") }
    }
    init() {
        let raw = UserDefaults.standard.string(forKey: "muji.theme") ?? AppTheme.system.rawValue
        theme = AppTheme(rawValue: raw) ?? .system
    }
}

// MARK: - 每日状态：16 个水彩小动物状态（Lin 喜欢的那种风格）
// 参考她发的图：水彩小熊（粉腮红 + 小星星 + 柔和圆圈）、水彩圆脸（粉紫渐变、
// 闭眼微笑、腮红）和「我的每日状态是…」16 格小动物。每种状态一张真正生成
// 的水彩小动物图（Assets.xcassets 里的 State* 图片），DailyStateFace 直接
// 显示图片。其余地方保持黑白极简，只有状态区是彩色的。
// 16 个状态：微死 / 生气 / 开心 / 摸鱼 / 难过 / 发呆 / 忙碌 / 打游戏 /
// 搬砖 / 运动 / 熬夜 / 期待中 / 饥饿 / 嘴馋 / 幸运 / 犯困
struct DailyStateInfo {
    let name: String
    let imageName: String  // Assets.xcassets 里的水彩小动物图（StateWeisi 等，真实图片，不是 emoji）
    let bubble: String  // 小气泡里的话（跟原图 16 格里的小字对应）
    let light: (CGFloat, CGFloat, CGFloat)  // 水彩粉彩底色（浅色模式）
    let dark: (CGFloat, CGFloat, CGFloat)   // 水彩粉彩底色（深色模式：柔和一点但还是彩色）
    let ink: (CGFloat, CGFloat, CGFloat)    // 文字/描边用的深一点的同色
    var color: Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
    var inkColor: Color {
        Color(UIColor { traits in
            let c = ink
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

extension DailyStateInfo {
    static let all: [DailyStateInfo] = [
        DailyStateInfo(name: "微死", imageName: "StateWeisi", bubble: "累", light: (1.00, 0.85, 0.62), dark: (0.88, 0.62, 0.35), ink: (0.75, 0.48, 0.15)), // 橘猫，累到微死
        DailyStateInfo(name: "生气", imageName: "StateShengqi", bubble: "生气", light: (1.00, 0.92, 0.62), dark: (0.90, 0.72, 0.30), ink: (0.72, 0.55, 0.10)), // 奶黄兔子，气鼓鼓
        DailyStateInfo(name: "开心", imageName: "StateKaixin", bubble: "开心", light: (1.00, 0.80, 0.62), dark: (0.90, 0.58, 0.35), ink: (0.78, 0.42, 0.18)), // 小熊布丁，开心
        DailyStateInfo(name: "摸鱼", imageName: "StateMoyu", bubble: "摸鱼中", light: (0.88, 0.90, 0.95), dark: (0.62, 0.66, 0.78), ink: (0.45, 0.50, 0.65)), // 白猫抱鱼，摸鱼
        DailyStateInfo(name: "难过", imageName: "StateNanguo", bubble: "呜呜呜", light: (1.00, 0.78, 0.82), dark: (0.85, 0.50, 0.55), ink: (0.80, 0.38, 0.45)), // 粉猪，哭哭
        DailyStateInfo(name: "发呆", imageName: "StateFadai", bubble: "加载中", light: (0.90, 0.92, 0.96), dark: (0.65, 0.68, 0.78), ink: (0.48, 0.52, 0.65)), // 白猫，发呆
        DailyStateInfo(name: "忙碌", imageName: "StateManglu", bubble: "忙", light: (0.78, 0.80, 0.85), dark: (0.58, 0.60, 0.68), ink: (0.42, 0.44, 0.52)), // 灰狼敲电脑，忙碌
        DailyStateInfo(name: "打游戏", imageName: "StateDayouxi", bubble: "游戏局中", light: (0.82, 0.86, 0.98), dark: (0.55, 0.60, 0.85), ink: (0.40, 0.45, 0.70)), // 蓝老鼠，打游戏
        DailyStateInfo(name: "搬砖", imageName: "StateBanzhuan", bubble: "搬砖", light: (1.00, 0.88, 0.55), dark: (0.88, 0.65, 0.28), ink: (0.70, 0.50, 0.10)), // 熊猫戴安全帽，搬砖
        DailyStateInfo(name: "运动", imageName: "StateYundong", bubble: "运动中", light: (1.00, 0.85, 0.88), dark: (0.88, 0.55, 0.60), ink: (0.75, 0.38, 0.45)), // 粉仓鼠，运动
        DailyStateInfo(name: "熬夜", imageName: "StateAoye", bubble: "熬夜中", light: (0.85, 0.87, 0.97), dark: (0.58, 0.62, 0.85), ink: (0.42, 0.46, 0.70)), // 戴睡帽的兔子，熬夜
        DailyStateInfo(name: "期待中", imageName: "StateQidaizhong", bubble: "期待", light: (1.00, 0.76, 0.82), dark: (0.88, 0.50, 0.58), ink: (0.78, 0.35, 0.45)), // 粉熊，期待
        DailyStateInfo(name: "饥饿", imageName: "StateJie", bubble: "饿", light: (1.00, 0.93, 0.78), dark: (0.90, 0.75, 0.45), ink: (0.70, 0.55, 0.20)), // 树懒，饿饿
        DailyStateInfo(name: "嘴馋", imageName: "StateZuichan", bubble: "嘴馋", light: (1.00, 0.82, 0.85), dark: (0.88, 0.55, 0.60), ink: (0.75, 0.40, 0.48)), // 粉猪喝奶茶，嘴馋
        DailyStateInfo(name: "幸运", imageName: "StateXingyun", bubble: "幸运", light: (0.78, 0.92, 0.78), dark: (0.50, 0.72, 0.50), ink: (0.32, 0.60, 0.32)), // 兔子拿四叶草，幸运
        DailyStateInfo(name: "犯困", imageName: "StateFankun", bubble: "困", light: (0.78, 0.86, 0.98), dark: (0.55, 0.65, 0.88), ink: (0.38, 0.48, 0.72)), // 蓝狐狸戴眼镜，犯困
    ]
    static func info(for name: String) -> DailyStateInfo {
        all.first { $0.name == name } ?? all[0]
    }
}

// 兼容旧名：原来叫 MoodInfo 的地方都继续能用
typealias MoodInfo = DailyStateInfo

// MARK: - 水彩小动物脸：真实图片（Assets.xcassets 里的水彩画）
// 以前是 SwiftUI 手绘圆底 + emoji 动物脸，看起来很廉价；现在 16 个状态
// 都是真正生成的水彩小动物图（粉彩圆底 + 粉腮红 + 小星星），直接用 Image 显示。
struct DailyStateFace: View {
    let info: DailyStateInfo
    var size: CGFloat = 56
    var body: some View {
        Image(info.imageName)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(Circle())
    }
}

// MARK: - 照片数据模型（全部本地，不上传）
struct PhotoItem: Identifiable, Hashable {
    let id: String
    let asset: PHAsset
    var creationDate: Date { asset.creationDate ?? Date() }
    var isFavorite: Bool { asset.isFavorite }
    var isVideo: Bool { asset.mediaType == .video }
    var isScreenshot: Bool { asset.mediaSubtypes.contains(.photoScreenshot) }
    var isScreenRecording: Bool { asset.mediaSubtypes.contains(.photoScreenshot) && asset.mediaType == .video }
    var isBurst: Bool { asset.representsBurst }
    var pixelCount: Int64 { Int64(asset.pixelWidth) * Int64(asset.pixelHeight) }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool { lhs.id == rhs.id }
}

struct SimilarGroup: Identifiable {
    let id = UUID()
    var photos: [PhotoItem]
    // 最好的一张；组为空时返回 nil（以前用 photos[0] 兜底，空组会崩溃）
    var best: PhotoItem? { photos.sorted(by: PhotoStore.bestFirst).first }
}

struct AlbumItem: Identifiable, Hashable {
    let id: String  // PHAssetCollection.localIdentifier，稳定唯一
    let title: String
    let count: Int
    let collection: PHAssetCollection
    var cover: PhotoItem?
    // 只按 id 哈希/比较：PHAssetCollection 本身不是 Hashable，
    // 不能直接参与合成 Hashable，否则 CleanupMode 无法编译。
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: AlbumItem, rhs: AlbumItem) -> Bool { lhs.id == rhs.id }
}

struct MonthItem: Identifiable, Hashable {
    let id: String  // "yyyy-MM"，稳定唯一
    let year: Int
    let month: Int
    let count: Int
    var label: String { "\(year)年\(month)月" }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: MonthItem, rhs: MonthItem) -> Bool { lhs.id == rhs.id }
}

// MARK: - 每日目标 + 当日心情（本地 UserDefaults）
struct MoodEntry: Codable {
    var date: String          // yyyy-MM-dd
    var mood: String          // 每日状态：微死 / 生气 / 开心 / 摸鱼 / 难过 / 发呆 / 忙碌 / 打游戏 / 搬砖 / 运动 / 熬夜 / 期待中 / 饥饿 / 嘴馋 / 幸运 / 犯困
    var text: String
}

@MainActor
final class DailyStore: ObservableObject {
    static let moods = DailyStateInfo.all.map { $0.name }  // 16 个每日状态
    static let dailyGoal = 10

    @Published var cleanedToday: Int = 0
    @Published var todayMood: MoodEntry?
    @Published var moodHistory: [MoodEntry] = []

    private let countKey = "muji.dailyCount"
    private let dateKey = "muji.dailyDate"
    private let moodsKey = "muji.moods"
    private let moodPromptedKey = "muji.moodPromptedDate"

    // 当天第一次清理完之后才弹每日状态：今天还没填状态、且今天还没弹过
    var shouldPromptMoodToday: Bool {
        todayMood == nil && UserDefaults.standard.string(forKey: moodPromptedKey) != Self.todayString()
    }
    func markMoodPrompted() {
        UserDefaults.standard.set(Self.todayString(), forKey: moodPromptedKey)
    }

    init() {
        let today = Self.todayString()
        if UserDefaults.standard.string(forKey: dateKey) == today {
            cleanedToday = UserDefaults.standard.integer(forKey: countKey)
        } else {
            UserDefaults.standard.set(today, forKey: dateKey)
            UserDefaults.standard.set(0, forKey: countKey)
            cleanedToday = 0
        }
        if let data = UserDefaults.standard.data(forKey: moodsKey),
           let list = try? JSONDecoder().decode([MoodEntry].self, from: data) {
            moodHistory = list.sorted { $0.date > $1.date }
            todayMood = moodHistory.first { $0.date == today }
        }
    }

    static func todayString() -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date())
    }
    static func todayLabel() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"; return f.string(from: Date())
    }

    func addCleaned(_ n: Int) {
        guard n > 0 else { return }
        cleanedToday += n
        UserDefaults.standard.set(cleanedToday, forKey: countKey)
        UserDefaults.standard.set(Self.todayString(), forKey: dateKey)
    }

    func saveMood(mood: String, text: String) {
        markMoodPrompted()
        let entry = MoodEntry(date: Self.todayString(), mood: mood, text: text)
        moodHistory.removeAll { $0.date == entry.date }
        moodHistory.insert(entry, at: 0)
        todayMood = entry
        if let data = try? JSONEncoder().encode(moodHistory) {
            UserDefaults.standard.set(data, forKey: moodsKey)
        }
    }
}

// MARK: - 照片库（PhotoKit 直连系统相册）
@MainActor
final class PhotoStore: ObservableObject {
    @Published var status: PHAuthorizationStatus = .notDetermined
    @Published var photos: [PhotoItem] = []
    @Published var albums: [AlbumItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var cleanedMonths: Set<String> = []
    @Published var pendingDeleteIds: Set<String> = []

    private let cleanedKey = "muji.cleanedMonths"

    init() {
        cleanedMonths = Set(UserDefaults.standard.stringArray(forKey: cleanedKey) ?? [])
        status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    func requestAccess() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
            Task { @MainActor in
                self?.status = newStatus
                if newStatus == .authorized || newStatus == .limited {
                    self?.loadPhotos()
                }
            }
        }
    }

    func loadPhotos() {
        isLoading = true
        Task.detached(priority: .userInitiated) {
            let options = PHFetchOptions()
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            options.includeHiddenAssets = false
            let result = PHAsset.fetchAssets(with: options)
            var items: [PhotoItem] = []
            items.reserveCapacity(result.count)
            result.enumerateObjects { asset, _, _ in
                items.append(PhotoItem(id: asset.localIdentifier, asset: asset))
            }
            // 相册列表（系统相册 + 用户相册）
            var albumItems: [AlbumItem] = []
            let smart = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .any, options: nil)
            smart.enumerateObjects { col, _, _ in
                let c = PHAsset.fetchAssets(in: col, options: nil).count
                if c > 0 { albumItems.append(AlbumItem(id: col.localIdentifier, title: col.localizedTitle ?? "相册", count: c, collection: col)) }
            }
            let user = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
            user.enumerateObjects { col, _, _ in
                let c = PHAsset.fetchAssets(in: col, options: nil).count
                if c > 0 { albumItems.append(AlbumItem(id: col.localIdentifier, title: col.localizedTitle ?? "相册", count: c, collection: col)) }
            }
            let loaded = items
            let loadedAlbums = albumItems
            await MainActor.run {
                self.photos = loaded
                self.albums = loadedAlbums
                self.isLoading = false
            }
        }
    }

    func photos(in album: AlbumItem) -> [PhotoItem] {
        Self.fetchPhotos(in: album.collection)
    }

    // 不碰任何 @Published 状态，专门给后台线程调用：取一个相册里的照片
    // 不经过主线程，再大的相册也不会卡住界面
    nonisolated static func fetchPhotos(in collection: PHAssetCollection) -> [PhotoItem] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let result = PHAsset.fetchAssets(in: collection, options: options)
        var items: [PhotoItem] = []
        result.enumerateObjects { asset, _, _ in items.append(PhotoItem(id: asset.localIdentifier, asset: asset)) }
        return items
    }

    // 月份列表（全部年份，按新到旧）
    func months() -> [MonthItem] {
        let cal = Calendar.current
        var counts: [String: Int] = [:]
        var ym: [String: (Int, Int)] = [:]
        for p in photos {
            let y = cal.component(.year, from: p.creationDate)
            let m = cal.component(.month, from: p.creationDate)
            let k = "\(y)-\(String(format: "%02d", m))"
            counts[k, default: 0] += 1
            ym[k] = (y, m)
        }
        return counts.keys.sorted(by: >).compactMap { k in
            guard let (y, m) = ym[k] else { return nil }
            return MonthItem(id: k, year: y, month: m, count: counts[k] ?? 0)
        }
    }
    func photos(forMonth item: MonthItem) -> [PhotoItem] {
        let cal = Calendar.current
        return photos.filter {
            cal.component(.year, from: $0.creationDate) == item.year &&
            cal.component(.month, from: $0.creationDate) == item.month
        }
    }
    static func monthKey(year: Int, month: Int) -> String { "\(year)-\(String(format: "%02d", month))" }

    // 随机清理：打乱后取 20 张
    func randomPhotos(count: Int = 20) -> [PhotoItem] {
        Array(photos.shuffled().prefix(count))
    }

    // 相似 / 连拍分组：同一天、拍摄时间相差 5 秒内，或同一个 burst
    static func bestFirst(_ a: PhotoItem, _ b: PhotoItem) -> Bool {
        if a.isFavorite != b.isFavorite { return a.isFavorite }
        if a.pixelCount != b.pixelCount { return a.pixelCount > b.pixelCount }
        return a.creationDate > b.creationDate
    }
    nonisolated func similarGroups(in list: [PhotoItem]) -> [SimilarGroup] {
        // 按拍摄时间排好序后只扫一遍：和组里上一张在 5 秒内、或同一个连拍，
        // 就归进同一组；否则开新组。O(n log n)，几千张照片也瞬间算完。
        // 注意：不要在 View 的 body 里每刷新一次就调这个函数（以前就是这么卡死的），
        // 只在加载列表时算一次，存起来用。
        let sorted = list.sorted { $0.creationDate < $1.creationDate }
        var groups: [SimilarGroup] = []
        var current: [PhotoItem] = []
        func flush() {
            if current.count > 1 { groups.append(SimilarGroup(photos: current.sorted(by: PhotoStore.bestFirst))) }
            current = []
        }
        for item in sorted {
            if let last = current.last {
                let sameBurst = item.asset.burstIdentifier != nil && item.asset.burstIdentifier == last.asset.burstIdentifier
                let close = abs(item.creationDate.timeIntervalSince(last.creationDate)) < 5
                if sameBurst || close { current.append(item); continue }
                flush()
            }
            current.append(item)
        }
        flush()
        return groups
    }

    func markMonthCleaned(_ item: MonthItem) {
        cleanedMonths.insert(item.id)
        UserDefaults.standard.set(Array(cleanedMonths), forKey: cleanedKey)
    }

    // 删除：移到系统「最近删除」，30 天可恢复，系统会弹确认
    func deletePending(completion: @escaping (Bool) -> Void) {
        let ids = Array(pendingDeleteIds)
        guard !ids.isEmpty else { completion(true); return }
        let assets = photos.filter { ids.contains($0.id) }.map { $0.asset }
        PHPhotoLibrary.shared().performChanges({
            PHAssetChangeRequest.deleteAssets(assets as NSFastEnumeration)
        }) { [weak self] success, error in
            Task { @MainActor in
                if success {
                    self?.photos.removeAll { ids.contains($0.id) }
                    self?.pendingDeleteIds.removeAll()
                } else {
                    self?.errorMessage = error?.localizedDescription ?? "删除失败"
                }
                completion(success)
            }
        }
    }

    static func thumbnail(for item: PhotoItem, size: CGSize = CGSize(width: 400, height: 400)) async -> UIImage? {
        await withCheckedContinuation { cont in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = true
            PHImageManager.default().requestImage(for: item.asset, targetSize: size, contentMode: .aspectFill, options: options) { image, _ in
                cont.resume(returning: image)
            }
        }
    }
}

// MARK: - 异步缩略图
struct PhotoThumb: View {
    let item: PhotoItem
    var size: CGSize = CGSize(width: 400, height: 400)
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Rectangle().fill(Color.mujiSoft)
            }
        }
        .task { image = await PhotoStore.thumbnail(for: item, size: size) }
        .clipped()
    }
}
