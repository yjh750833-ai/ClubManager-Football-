# 球队经理 · 鸿蒙（HarmonyOS / HarmonyOS NEXT）与 iOS 使用与打包指南

## 方式一：零门槛 1 秒离线全屏畅玩（推荐 — 适用于纯血鸿蒙 NEXT / 鸿蒙 4.x / iOS）
本项目已内联全量离线 CSS 并配备 PWA 离线缓存，无需任何开发者账号即可像原生 App 一样全屏横屏离线畅玩：
1. 在 **华为浏览器 / Safari** 中打开在线调试版：`https://yjh750833-ai.github.io/ClubManager-Football-/`
2. 点击浏览器菜单中的 **「添加到主屏幕 / 添加至桌面」**。
3. 从桌面新生成的 **「球队经理」** 图标启动，即可自动隐藏浏览器地址栏、全屏横屏离线游玩并持久化保存存档。

> 注：鸿蒙 4.x 及以下兼容安卓环境的华为设备，也可直接下载 GitHub Release 中的最新 `ClubManager-v*.apk` 安装。

## 方式二：原生 HarmonyOS NEXT（`.hap`）本地打包（DevEco Studio 5.0+）
由于华为鸿蒙 NEXT 的 `.hap` 安装包必须使用华为开发者账号证书签名，无法由第三方服务器代签，本目录已为您准备好完整的 **Stage 模型 ArkTS（API 12+）工程**：
1. 用 **Huawei DevEco Studio 5.0+** 打开本仓库下的 `harmonyos/` 目录。
2. 构建时 `entry/hvigorfile.ts` 会自动将 `app/src/main/assets/index.html` 同步到 `entry/src/main/resources/rawfile/index.html`，无需手工拷贝。
3. 在 `File -> Project Structure -> Signing Configs` 中登录华为账号勾选自动签名，连接真机即可一键编译安装原生 `.hap`。
