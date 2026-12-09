import Foundation
import Photos
import SwiftUI
import UIKit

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
    var fileSizeMB: Double { Double(pixelCount) / 1_000_000.0 }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool { lhs.id == rhs.id }
}

struct SimilarGroup: Identifiable {
    let id = UUID()
    var photos: [PhotoItem]
    var best: PhotoItem { photos.sorted(by: PhotoStore.bestFirst).first ?? photos[0] }
}

struct CustomBook: Identifiable, Codable {
    var id = UUID()
    var title: String
    var coverAssetId: String
    var assetIds: [String]
    var createdAt = Date()
}

// MARK: - 照片库（PhotoKit 直连系统相册）
@MainActor
final class PhotoStore: ObservableObject {
    @Published var status: PHAuthorizationStatus = .notDetermined
    @Published var photos: [PhotoItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var cleanedMonths: Set<String> = []
    @Published var customBooks: [CustomBook] = []
    @Published var pendingDeleteIds: Set<String> = []

    private let cleanedKey = "flipyear.cleanedMonths"
    private let booksKey = "flipyear.customBooks"

    init() {
        if let data = UserDefaults.standard.data(forKey: booksKey),
           let books = try? JSONDecoder().decode([CustomBook].self, from: data) {
            customBooks = books
        }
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
            let loaded = items
            await MainActor.run {
                self.photos = loaded
                self.isLoading = false
            }
        }
    }

    // 年份分组
    func years() -> [Int] {
        let cal = Calendar.current
        let set = Set(photos.map { cal.component(.year, from: $0.creationDate) })
        return set.sorted(by: >)
    }
    func photos(forYear year: Int) -> [PhotoItem] {
        let cal = Calendar.current
        return photos.filter { cal.component(.year, from: $0.creationDate) == year }
    }
    func months(forYear year: Int) -> [Int] {
        let cal = Calendar.current
        let set = Set(photos(forYear: year).map { cal.component(.month, from: $0.creationDate) })
        return set.sorted()
    }
    func photos(forYear year: Int, month: Int) -> [PhotoItem] {
        let cal = Calendar.current
        return photos(forYear: year).filter { cal.component(.month, from: $0.creationDate) == month }
    }
    static func monthKey(year: Int, month: Int) -> String { "\(year)-\(String(format: "%02d", month))" }

    // 那年今日：往年同一月日
    func onThisDay() -> [PhotoItem] {
        let cal = Calendar.current
        let now = Date()
        let m = cal.component(.month, from: now)
        let d = cal.component(.day, from: now)
        return photos.filter {
            let c = cal.dateComponents([.year, .month, .day], from: $0.creationDate)
            return c.month == m && c.day == d && c.year != cal.component(.year, from: now)
        }
    }

    // 相似 / 连拍分组：同一天、拍摄时间相差 5 秒内，或同一个 burst
    static func bestFirst(_ a: PhotoItem, _ b: PhotoItem) -> Bool {
        if a.isFavorite != b.isFavorite { return a.isFavorite }
        if a.pixelCount != b.pixelCount { return a.pixelCount > b.pixelCount }
        return a.creationDate > b.creationDate
    }
    func similarGroups(in list: [PhotoItem]) -> [SimilarGroup] {
        var groups: [SimilarGroup] = []
        var used = Set<String>()
        let sorted = list.sorted { $0.creationDate < $1.creationDate }
        for item in sorted where !used.contains(item.id) {
            var group = [item]
            used.insert(item.id)
            for other in sorted where !used.contains(other.id) {
                let sameBurst = item.asset.burstIdentifier != nil && item.asset.burstIdentifier == other.asset.burstIdentifier
                let close = abs(other.creationDate.timeIntervalSince(item.creationDate)) < 5
                if sameBurst || close { group.append(other); used.insert(other.id) }
            }
            if group.count > 1 { groups.append(SimilarGroup(photos: group.sorted(by: PhotoStore.bestFirst))) }
        }
        return groups
    }

    func saveBooks() {
        if let data = try? JSONEncoder().encode(customBooks) {
            UserDefaults.standard.set(data, forKey: booksKey)
        }
    }
    func addCustomBook(title: String, assetIds: [String]) {
        guard let first = assetIds.first else { return }
        customBooks.append(CustomBook(title: title, coverAssetId: first, assetIds: assetIds))
        saveBooks()
    }
    func markMonthCleaned(year: Int, month: Int) {
        cleanedMonths.insert(Self.monthKey(year: year, month: month))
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
                Rectangle().fill(Color.gray.opacity(0.2))
            }
        }
        .task { image = await PhotoStore.thumbnail(for: item, size: size) }
        .clipped()
    }
}
