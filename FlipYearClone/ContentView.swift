import SwiftUI
import Photos

struct ContentView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            FlipbookView().tabItem { Label("翻页书", systemImage: "book") }.tag(0)
            CleanupView().tabItem { Label("清理", systemImage: "eraser") }.tag(1)
            OnThisDayView().tabItem { Label("那年今日", systemImage: "clock.arrow.circlepath") }.tag(2)
            BookshelfView().tabItem { Label("书架", systemImage: "books.vertical") }.tag(3)
            SettingsView().tabItem { Label("我的", systemImage: "gearshape") }.tag(4)
        }
        .onAppear {
            if store.status == .notDetermined { store.requestAccess() }
            else if store.status == .authorized || store.status == .limited { store.loadPhotos() }
        }
        .alert("需要相册权限", isPresented: .constant(store.status == .denied || store.status == .restricted)) {
            Button("去设置", role: .none) { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }
            Button("知道了", role: .cancel) {}
        } message: {
            Text("请在设置里允许访问照片，才能直接对接图库、翻页和删除。")
        }
    }
}

// MARK: - 翻页书：年份转盘 + 3D 翻页
struct FlipbookView: View {
    @EnvironmentObject var store: PhotoStore
    @State private var year: Int?
    @State private var showCoverPicker = false
    @State private var coverId: String?
    @State private var titleText = ""
    var body: some View {
        NavigationStack {
            VStack {
                if store.isLoading { ProgressView("正在读取相册…").padding() }
                if store.photos.isEmpty && !store.isLoading {
                    VStack(spacing: 16) {
                        Image(systemName: "book").font(.system(size: 60)).foregroundColor(.brown)
                        Text("还没有照片").font(.title2.bold())
                        Text("请先允许访问相册，App 会直接读取系统图库，不用手动导入。")
                            .multilineTextAlignment(.center).foregroundColor(.secondary).padding(.horizontal)
                        Button("允许访问相册") { store.requestAccess() }
                            .buttonStyle(.borderedProminent)
                    }.padding()
                } else {
                    // 年份转盘
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(store.years(), id: \.self) { y in
                                Button("\(y)年") { year = y }
                                    .padding(.horizontal, 18).padding(.vertical, 10)
                                    .background((year ?? store.years().first) == y ? Color.orange : Color.gray.opacity(0.15))
                                    .foregroundColor((year ?? store.years().first) == y ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                        }.padding(.horizontal)
                    }
                    let y = year ?? store.years().first ?? Calendar.current.component(.year, from: Date())
                    let list = store.photos(forYear: y)
                    Text("\(y)年 · 共 \(list.count) 张").font(.headline).padding(.top, 4)
                    // 3D 翻页
                    TabView {
                        ForEach(list) { item in
                            ZStack(alignment: .bottomLeading) {
                                PhotoThumb(item: item, size: CGSize(width: 800, height: 1000))
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                Text(item.creationDate.formatted(date: .abbreviated, time: .omitted))
                                    .padding(8).background(.black.opacity(0.5)).foregroundColor(.white).cornerRadius(8).padding()
                            }
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .automatic))
                    .rotation3DEffect(.degrees(0), axis: (x: 0, y: 1, z: 0))
                    .frame(height: 420)
                    // 月历视图
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(store.months(forYear: y), id: \.self) { m in
                            VStack {
                                Text("\(m)月").bold()
                                Text("\(store.photos(forYear: y, month: m).count) 张").font(.caption).foregroundColor(.secondary)
                                if store.cleanedMonths.contains(PhotoStore.monthKey(year: y, month: m)) {
                                    Text("★ 已清理").font(.caption).foregroundColor(.orange)
                                }
                            }.padding().background(Color.gray.opacity(0.1)).cornerRadius(12)
                        }
                    }.padding()
                    Spacer()
                }
            }
            .navigationTitle("翻页书相册")
            .toolbar {
                Button("换封面") { showCoverPicker = true }
            }
        }
    }
}

// MARK: - 那年今日
struct OnThisDayView: View {
    @EnvironmentObject var store: PhotoStore
    var body: some View {
        NavigationStack {
            ScrollView {
                let list = store.onThisDay()
                if list.isEmpty {
                    Text("往年的今天没有照片").foregroundColor(.secondary).padding()
                } else {
                    Text("往年的今天，你在做什么？").font(.title3.bold()).padding()
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) {
                        ForEach(list) { item in
                            VStack(alignment: .leading) {
                                PhotoThumb(item: item).frame(height: 180).cornerRadius(12)
                                Text(item.creationDate.formatted(date: .long, time: .omitted)).font(.caption)
                            }
                        }
                    }.padding()
                }
            }.navigationTitle("那年今日")
        }
    }
}
