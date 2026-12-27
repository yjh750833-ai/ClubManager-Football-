# 球队经理 · iOS 版安装与使用指南

## 方式一：Safari 零门槛添加到主屏幕（推荐，无需电脑/证书）
1. 在 iPhone / iPad 的 **Safari 浏览器** 打开在线调试版：`https://yjh750833-ai.github.io/ClubManager-Football-/`
2. 点击底部 **分享按钮** -> **「添加到主屏幕」**。
3. 从桌面图标启动即可离线全屏横屏游玩，并持久保存所有存档。

## 方式二：安装原生 `.ipa`（GitHub Release 自动构建）
每次推送新版本，GitHub Actions 会自动编译 `ClubManager-v*-unsigned.ipa` 并上传至 GitHub Release：
- 巨魔商店（TrollStore）用户：直接导入 `.ipa` 安装即可永久使用。
- 普通 iOS 用户：使用 **AltStore / Sideloadly / 爱思助手** 通过个人 Apple ID 自签安装即可。
- 拥有 macOS + Xcode 的开发者：进入 `ios/` 目录，先拷贝 `../app/src/main/assets/index.html` 到 `ClubManagerIOS/WebAssets/index.html`，运行 `xcodegen generate` 后用 Xcode 打开 `ClubManagerIOS.xcodeproj` 签名真机运行。
