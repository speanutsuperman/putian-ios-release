import UIKit
import WebKit

/// 转发 WKScriptMessageHandler，避免 WKUserContentController 强引用 ViewController 造成循环引用
final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

/// 主控制器：以本地 WKWebView 承载游戏，完全离线运行，不请求任何网络资源。
/// 唯一的外部交互是「全球分享」：由页面调用系统分享面板（UIActivityViewController）把邀请文案 / 战绩海报交给用户自选渠道。
final class ViewController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {

    private var webView: WKWebView!

    override func loadView() {
        let configuration = WKWebViewConfiguration()
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = preferences
        configuration.allowsInlineMediaPlayback = true
        // 允许游戏内的 Web Audio 在用户点击「开始游戏」后直接发声
        configuration.mediaTypesRequiringUserActionForPlayback = []
        // 全球分享桥接：页面调用 window.webkit.messageHandlers.share.postMessage({text, url, image})
        configuration.userContentController.add(WeakScriptMessageHandler(delegate: self), name: "share")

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

    // MARK: - 全球分享（系统分享面板）

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "share", let body = message.body as? [String: Any] else { return }
        var items: [Any] = []
        if let b64 = body["image"] as? String,
           let data = Data(base64Encoded: b64),
           let image = UIImage(data: data) {
            items.append(image)
        }
        if let text = body["text"] as? String, !text.isEmpty {
            items.append(text)
        } else if let urlString = body["url"] as? String, let url = URL(string: urlString) {
            items.append(url)
        }
        guard !items.isEmpty else { return }
        let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.presentedViewController == nil else { return }
            self.present(activity, animated: true)
        }
    }

    // 支持 iPhone/iPad 竖横屏
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .pad ? .all : [.portrait, .landscapeLeft, .landscapeRight]
    }

    override var prefersStatusBarHidden: Bool { false }

    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }
}
