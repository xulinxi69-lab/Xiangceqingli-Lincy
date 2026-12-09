# 翻页书相册清理（FlipYear 克隆，原生 iOS 版）

这是一个**真正的原生 iOS App**（SwiftUI + PhotoKit），不是网页版。
直接对接系统相册，不用手动导入照片；删除是直接调用系统删除，照片进「最近删除」，30 天内可恢复。

> 仅供个人自用学习。不要把别人的照片上传到任何服务器——本 App 本身也没有服务器、不上传任何照片。

## 功能（v1）

1. **年份转盘 + 自动年鉴**：按拍摄日期把照片按年 / 月 / 日分组，一年一本 3D 翻页书，带月历视图。
2. **边翻边清理**：按月整理，左滑留下、右滑待删，显示待删张数；截图、视频、连拍有标签；按推荐 / 日期 / 大小排序。
3. **相似 / 连拍叠摞**：同一天、5 秒内拍的照片，或同一个连拍，会叠成一组，本机按“收藏优先、像素大优先”挑最好的一张放上面。
4. **安全删除**：先标记待删，点确认后调用 `PHAssetChangeRequest.deleteAssets`，系统会再弹一次确认，删除后进系统「最近删除」，30 天可恢复。确认前可以撤销上一次滑动。
5. **整理完盖章**：一个月整理完点“已清理”，月历上亮星、记入清理记录。
6. **自建翻页书**：给旅行、聚会等主题建一本，换封面、改书名（v1 为简化版：用当年照片建一本）。
7. **那年今日**：往年同一月日的照片。
8. **2026 年度总结**：每月高光幻灯片，在 App 内播放（v1 是 App 内幻灯片，不是导出视频文件）。
9. **每晚 21:00 提醒**：提醒整理一个月；清理记录在「我的」里。

## v1 没做 / 做得简化的地方

- 年度总结是 App 内幻灯片播放，**没有导出成 MP4 视频文件**。
- 相似照片判断用的是“同一天 + 5 秒内 / 同一连拍 + 收藏和像素优先”，不是 FlipYear 那种人脸清晰度 AI 打分；没有做人脸检测。
- 没有桌面小组件、手表端。
- 没有做真正的摇一摇撤销（用“撤销上一次”按钮代替，iOS 网页 / App 里摇一摇手势不可靠）。

## 技术

- SwiftUI，iOS 17.0+（iOS 26 也能用），Xcode 16
- PhotoKit：`PHPhotoLibrary.requestAuthorization(for: .readWrite)`，`PHAsset.fetchAssets`
- 全部本地处理，无服务器、无上传

## 安装（Windows + iPhone，跟装 MeloX 一样）

这个仓库里的 IPA 是**未签名**的，不能直接在 iPhone 上打开安装，要用 Sideloadly 在 Windows 上自己签名：

1. 打开仓库的 **Actions**，找到最新一次成功的 `Build unsigned IPA`，下载 Artifact `FlipYearClone-unsigned-ipa`（里面是 `FlipYearClone-unsigned.ipa`）；或者打开 **Releases**，下载 `v1.0.0` 的 IPA。
2. Windows 电脑安装 Sideloadly（https://sideloadly.io/）和苹果官网版 iTunes。
3. iPhone 用数据线连电脑，解锁，在 Sideloadly 里选你的 iPhone，拖入 IPA，填 Apple ID，点 Start，等 100%。
4. iPhone 上：设置 → 通用 → VPN 与设备管理，信任开发者；设置 → 隐私与安全性，打开开发者模式（如果提示）。
5. 打开 App，点“允许访问相册”，选“允许访问所有照片”，就能直接看到系统相册、翻页和删除了。

免费 Apple ID 签名一般 7 天有效，到期后用 Sideloadly 重新装一次即可。

## 在 Mac 上自己编译

```bash
xcodebuild -project FlipYearClone.xcodeproj -scheme FlipYearClone -sdk iphoneos -configuration Release archive -archivePath build/FlipYearClone.xcarchive
```

## 隐私

- 首次打开会申请相册权限（`NSPhotoLibraryUsageDescription`，中文说明在 Info.plist 里）。
- 所有照片处理都在本机完成，不上传、不联网传照片。
