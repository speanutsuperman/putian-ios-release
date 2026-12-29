import UIKit
import WebKit

/// 主控制器：以本地 WKWebView 承载游戏，完全离线运行，不请求任何网络资源。
final class ViewController: UIViewController, WKNavigationDelegate {

    private var webView: WKWebView!

    override func loadView() {
        let configuration = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = preferences
        configuration.allowsInlineMediaPlayback = true
        // 允许游戏内的 Web Audio 在用户点击「开始游戏」后直接发声
        configuration.mediaTypesRequiringUserActionForPlayback = []

        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = self
        web.backgroundColor = UIColor(red: 0.96, green: 0.90, blue: 0.78, alpha: 1.0)
        web.isOpaque = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.showsVerticalScrollIndicator = false
        web.scrollView.showsHorizontalScrollIndicator = false
        webView = web
        view = web
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.96, green: 0.90, blue: 0.78, alpha: 1.0)
        loadGame()
    }

    private func loadGame() {
        guard let gameDir = Bundle.main.url(forResource: "Game", withExtension: nil),
              let htmlURL = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Game") else {
            webView.loadHTMLString(
                "<meta charset='utf-8'><body style='font-family:sans-serif;padding:24px'>游戏资源加载失败，请重新安装应用。</body>",
                baseURL: nil
            )
            return
        }
        webView.loadFileURL(htmlURL, allowingReadAccessTo: gameDir)
    }

    // 支持 iPhone/iPad 竖横屏
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .pad ? .all : [.portrait, .landscapeLeft, .landscapeRight]
    }

    override var prefersStatusBarHidden: Bool { false }

    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }
}
