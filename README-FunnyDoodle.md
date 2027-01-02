# 🖍️ 滑稽简笔画翻译器 · GitHub Actions 上架 App Store

复用本仓库已跑通的 Codemagic 签名流水线与现有 Secrets（`ASC_KEY_P8`、`ASC_KEY_ID`、`ASC_ISSUER_ID`、`ASC_CERT_KEY`、`ASC_TEAM_ID`），**无需重新配置任何密钥，也无需本地 Mac**。

## 三步上架

1. **App Store Connect 新建 App**：https://appstoreconnect.apple.com/apps → 「+」→ iOS App
   - 名称：滑稽简笔画翻译器
   - Bundle ID：`com.huangjunchao.funnydoodletranslator`
   - 主语言：简体中文；类别：参考 / 娱乐；SKU 任意

2. **Actions 一键构建上传**：打开本仓库 → Actions → 「滑稽简笔画翻译器 iOS 自动签名打包并上传」→ **Run workflow**
   - 云端 `macos-26-intel` 自动：生成滑稽简笔画图标 → 从公网链接拉取 10 万条离线语料网页 → Codemagic 生成分发证书与描述文件 → 手动签名 Archive → 导出 IPA → `altool` 上传 App Store Connect
   - 构建号自动取 `github.run_number`，IPA 同时存为 Artifact 可下载

3. **提交审核**：在 App Store Connect 选择刚上传的构建，补 6.9 英寸 iPhone 截图、描述、隐私问卷（选「不收集数据」），提交审核（1–3 天）。

## 后续更新 App 内容
网页更新后，重跑一次 workflow 即可同步最新语料到 App（CI 每次重新拉取 `index.html`）。

## 对应文件
- `FunnyDoodleTranslator.xcodeproj/`：Xcode 工程（含共享 scheme）
- `FunnyDoodleTranslator/`：SwiftUI + WKWebView 主程序、Info.plist、图标资源描述
- `scripts/build_funny_doodle_icon.py`：生成饱和滑稽简笔画图标全套尺寸
- `.github/workflows/funny-doodle-ios-release.yml`：自动签名打包上传流水线
