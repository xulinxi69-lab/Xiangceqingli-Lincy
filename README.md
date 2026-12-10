# 相册清理（原生 iOS 版）

一个**极简的原生 iOS App**（SwiftUI + PhotoKit），黑白分明、没有花哨的颜色和翻页效果。
直接对接系统相册，不用手动导入照片；删除是直接调用系统删除，照片进「最近删除」，30 天内可恢复。

> 仅供个人自用。不要把别人的照片上传到任何服务器——本 App 本身也没有服务器、不上传任何照片。

## 首页：四种清理方式

1. **随机清理照片**：随机抽 20 张照片一张一张看；如果图库里有相似的照片，会自动归在一起，最好的一张放上面，剩下的可以一起删。
2. **清理所有照片**：全部照片一张一张看，可以按**最新 / 最旧**切换排序。
3. **按每个月清理**：选一个月，一个月一个月来，不着急；整理完的月份会记下来。
4. **选择相册清理**：先选一个相册（系统相册或自己建的相册），再清理里面的照片。

每种方式都一样：**留下**就往左，**待删**就往右；确认前可以撤销上一次；点确认删除后，系统会再弹一次确认，删除后照片进「最近删除」，30 天内可恢复。

## 每天 10 张 + 每日状态

- **每天清理 10 张**：首页有今天的进度条（今天已清理 X / 10 张），每天 0 点自动清零，慢慢来，不用一次清完。
- **每日状态**：每天可以选一个状态，标题就是「我的每日状态是…」，一共 16 个，都是水彩小动物风格：每种状态一个小动物 + 水彩粉彩圆底 + 粉腮红 + 小星星，选中的会亮起来。
  - 微死 🐱（橘猫，累到微死）、生气 🐰（奶黄兔子，气鼓鼓）、开心 🐻（小熊布丁）、摸鱼 🐱（白猫抱鱼）、难过 🐷（粉猪哭哭）、发呆 🐱（白猫加载中）、忙碌 🐺（灰狼敲电脑）、打游戏 🐭（蓝老鼠）、搬砖 🐼（熊猫戴安全帽）、运动 🐹（粉仓鼠）、熬夜 🐰（戴睡帽的兔子）、期待中 🐻（粉熊）、饥饿 🦥（树懒饿饿）、嘴馋 🐷（粉猪喝奶茶）、幸运 🐰（兔子拿四叶草）、犯困 🦊（蓝狐狸戴眼镜）
  - 选完状态还可以再写一句今天的状态，存在本机；「我的」里能看到之前每一天的状态记录。
  - 小动物是 App 里用 SwiftUI 手绘的圆底 + 动物脸 + 腮红 + 星星，没有直接用别人的原图；除了状态区，其他地方还是黑白极简风。
- 每晚 21:00 可以提醒一次（在「我的」里开关）。

## 外观：跟随系统，像 Threads 一样

- **系统没开深色模式 → 白色**：白底、黑字、浅灰卡片。
- **系统打开深色模式 → 黑色**：黑底、白字、深灰卡片。
- 默认**跟随系统**：不用在 App 里调，手机系统切浅色/深色，App 就跟着变白/变黑。想固定也可以去「我的」→「外观」里选浅色或深色。所有颜色都是 iOS 系统颜色（`systemBackground` / `secondarySystemBackground` / `label` / `secondaryLabel` / 系统强调色），不是写死的自定义配色；列表和输入框在深色下也不会变白。
- 每日状态的 16 个小动物还是彩色的（水彩粉彩圆底），只在状态区是彩色的，其他地方都是黑白。

## 相似照片怎么判断

同一天、拍摄时间相差 5 秒内拍的照片，或同一个连拍，会归为一组；本机按“收藏优先、像素大优先”挑最好的一张放上面。没有做人脸检测。

## 没做的

- 没有翻页书、没有 3D 效果、没有年度总结视频。
- 没有桌面小组件、手表端（v3 是纯手机版，手表以后再说）。
- 没有导出 MP4。

## 技术

- SwiftUI，iOS 17.0+（iOS 26 也能用），Xcode 16
- PhotoKit：`PHPhotoLibrary.requestAuthorization(for: .readWrite)`，`PHAsset.fetchAssets`，删除用 `PHAssetChangeRequest.deleteAssets`
- 每日目标和心情存在本机 UserDefaults，不上传
- 全部本地处理，无服务器、无上传

## 安装（Windows + iPhone，跟装 MeloX 一样）

这个仓库里的 IPA 是**未签名**的，不能直接在 iPhone 上打开安装，要用 Sideloadly 在 Windows 上自己签名：

1. 打开仓库的 **Actions**，找到最新一次成功的 `Build unsigned IPA`，下载 Artifact `FlipYearClone-unsigned-ipa`（里面是 `FlipYearClone-unsigned.ipa`）；或者打开 **Releases**，下载 `v1.2.3` 的 IPA。
   - 如果 Releases 里没有新版本，是因为自动发 Release 被 GitHub 权限拦住了（Actions 的 Workflow permissions 是只读）：去仓库 Settings → Actions → General → Workflow permissions，改成 **Read and write permissions**，保存，再重新跑一次编译；或者直接从 Actions 的 Artifacts 里下载，一样能装。
2. Windows 电脑安装 Sideloadly（https://sideloadly.io/）和苹果官网版 iTunes。
3. iPhone 用数据线连电脑，解锁，在 Sideloadly 里选你的 iPhone，拖入 IPA，填 Apple ID，点 Start，等 100%。
4. iPhone 上：设置 → 通用 → VPN 与设备管理，信任开发者；设置 → 隐私与安全性，打开开发者模式（如果提示）。
5. 打开 App，点“允许访问相册”，选“允许访问所有照片”，就能直接看到系统相册清理了。

免费 Apple ID 签名一般 7 天有效，到期后用 Sideloadly 重新装一次即可。

## 在 Mac 上自己编译

```bash
xcodebuild -project FlipYearClone.xcodeproj -scheme FlipYearClone -sdk iphoneos -configuration Release archive -archivePath build/FlipYearClone.xcarchive
```

## 隐私

- 首次打开会申请相册权限（`NSPhotoLibraryUsageDescription`，中文说明在 Info.plist 里）。
- 所有照片处理都在本机完成，不上传、不联网传照片。
