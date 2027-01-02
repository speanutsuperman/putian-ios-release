import SwiftUI
import WebKit

@main
struct FunnyDoodleTranslatorApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @State private var showShare = false
    @State private var showAbout = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.965, green: 0.957, blue: 0.937).ignoresSafeArea()
                TranslatorWebView()
                    .ignoresSafeArea(edges: .bottom)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color(red: 0.965, green: 0.957, blue: 0.937), for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showAbout = true } label: {
                        Label("关于", systemImage: "info.circle")
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text("🖍️ 滑稽简笔画翻译器")
                        .font(.headline.bold())
                        .foregroundColor(Color(red: 0.17, green: 0.16, blue: 0.15))
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showShare = true } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .sheet(isPresented: $showShare) {
                ShareSheet(items: ["憨批翻译官 · 滑稽简笔画翻译器", "https://funny-doodle-translator.app.workbuddy.host/?sharecode=AMDJ76WYU2"])
            }
            .alert("滑稽简笔画翻译器", isPresented: $showAbout) {
                Button("好", role: .cancel) {}
            } message: {
                Text("100,634 条本地语料全内置，无需联网即可翻译；提供滑稽简笔画、沙雕直译、武林大侠等 7 种风格。译文仅供娱乐。")
            }
        }
    }
}

/// 内嵌单文件 HTML，完全离线运行（无网络依赖、无第三方 SDK）
struct TranslatorWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.javaScriptEnabled = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        let web = WKWebView(frame: .zero, configuration: config)
        web.backgroundColor = UIColor(red: 0.965, green: 0.957, blue: 0.937, alpha: 1)
        web.scrollView.keyboardDismissMode = .interactive
        web.scrollView.contentInsetAdjustmentBehavior = .automatic
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            // 用 loadHTMLString + baseURL：兼容本地文件与 localStorage 持久化
            if let html = try? String(contentsOf: url, encoding: .utf8) {
                web.loadHTMLString(html, baseURL: url.deletingLastPathComponent())
            } else {
                web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
            }
        }
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
