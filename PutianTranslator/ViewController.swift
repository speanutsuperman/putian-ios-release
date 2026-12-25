import UIKit
import WebKit
import Network

/// 原生外壳：完整加载网页版（真人语音 / TTS / 语音识别 / 文字翻译全部继承），
/// 并补上网页做不到的 iOS 原生能力：静音键下语音播放、断网提示、麦克风授权、外链 Safari 打开等。
final class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {

    // 平台发布后要求 sharecode 访问校验，必须带完整参数，否则页面会显示「链接不完整」
    private let homeURL = URL(string: "https://putian-translator.app.workbuddy.host/?sharecode=FOQ3VXS4ZA")!
    private let homeHost = "putian-translator.app.workbuddy.host"

    private var webView: WKWebView!
    private var refreshControl: UIRefreshControl!
    private var offlinePanel: UIView!
    private let netMonitor = NWPathMonitor()
    private var hasLoadedOnce = false

    override func loadView() {
        let container = UIView()
        container.backgroundColor = .white

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        // 允许网页内音频/视频自动播放，真人语音无需用户二次手势
        config.mediaTypesRequiringUserActionForPlayback = []
        config.applicationNameForUserAgent = "PutianTranslator/1.0"

        let web = WKWebView(frame: .zero, configuration: config)
        web.translatesAutoresizingMaskIntoConstraints = false
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.backgroundColor = .white
        container.addSubview(web)
        self.webView = web

        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: container.safeAreaLayoutGuide.topAnchor),
            web.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        let menuButton = UIButton(type: .system)
        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuButton.setImage(UIImage(systemName: "ellipsis.circle.fill"), for: .normal)
        menuButton.tintColor = UIColor(red: 0.17, green: 0.40, blue: 0.95, alpha: 1.0)
        menuButton.backgroundColor = UIColor.white.withAlphaComponent(0.94)
        menuButton.layer.cornerRadius = 22
        menuButton.layer.shadowColor = UIColor.black.cgColor
        menuButton.layer.shadowOpacity = 0.18
        menuButton.layer.shadowOffset = CGSize(width: 0, height: 2)
        menuButton.accessibilityLabel = "更多"
        menuButton.addTarget(self, action: #selector(showMenu), for: .touchUpInside)
        container.addSubview(menuButton)
        NSLayoutConstraint.activate([
            menuButton.widthAnchor.constraint(equalToConstant: 44),
            menuButton.heightAnchor.constraint(equalToConstant: 44),
            menuButton.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            menuButton.bottomAnchor.constraint(equalTo: container.safeAreaLayoutGuide.bottomAnchor, constant: -18)
        ])

        buildOfflinePanel(in: container)
        view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        refreshControl = UIRefreshControl()
        refreshControl.tintColor = UIColor(red: 0.17, green: 0.40, blue: 0.95, alpha: 1.0)
        refreshControl.addTarget(self, action: #selector(reloadPage), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl
        startNetworkMonitor()
        loadHome()
    }

    deinit {
        netMonitor.cancel()
    }

    // MARK: - 断网提示

    private func buildOfflinePanel(in container: UIView) {
        let panel = UIView()
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.backgroundColor = UIColor(white: 0.97, alpha: 1.0)
        panel.layer.cornerRadius = 16
        panel.isHidden = true
        container.addSubview(panel)

        let icon = UIImageView(image: UIImage(systemName: "wifi.slash"))
        icon.tintColor = .gray
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(icon)

        let label = UILabel()
        label.text = "网络连接不可用\n请检查网络后重试"
        label.numberOfLines = 0
        label.textAlignment = .center
        label.textColor = .darkGray
        label.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(label)

        let button = UIButton(type: .system)
        button.setTitle("重新加载", for: .normal)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(retry), for: .touchUpInside)
        panel.addSubview(button)

        NSLayoutConstraint.activate([
            panel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            panel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            panel.widthAnchor.constraint(equalToConstant: 280),
            icon.topAnchor.constraint(equalTo: panel.topAnchor, constant: 24),
            icon.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            icon.widthAnchor.constraint(equalToConstant: 44),
            icon.heightAnchor.constraint(equalToConstant: 44),
            label.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 14),
            label.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -20),
            button.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 18),
            button.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            button.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -24)
        ])
        self.offlinePanel = panel
    }

    private func startNetworkMonitor() {
        netMonitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if path.status == .satisfied {
                    self.offlinePanel.isHidden = true
                    if !self.hasLoadedOnce {
                        self.loadHome()
                    }
                } else {
                    self.offlinePanel.isHidden = false
                    self.refreshControl?.endRefreshing()
                }
            }
        }
        netMonitor.start(queue: DispatchQueue.global(qos: .background))
    }

    // MARK: - 动作

    private func loadHome() {
        webView.load(URLRequest(url: homeURL))
    }

    @objc private func reloadPage() {
        // 总是从带 sharecode 的首页重新加载，确保访问校验 cookie 重新种上
        loadHome()
    }

    @objc private func retry() {
        offlinePanel.isHidden = true
        loadHome()
    }

    @objc private func showMenu() {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "返回首页", style: .default) { [weak self] _ in
            self?.loadHome()
        })
        sheet.addAction(UIAlertAction(title: "刷新页面", style: .default) { [weak self] _ in
            self?.loadHome()
        })
        sheet.addAction(UIAlertAction(title: "🎁 邀请好友", style: .default) { [weak self] _ in
            guard let self = self else { return }
            // 优先打开网页内的邀请弹窗（含邀请码 / 复制 / 系统分享 / 统计）
            self.webView.evaluateJavaScript("window.PTShare && window.PTShare.open()") { result, error in
                let ok = (error == nil)
                if !ok {
                    UIPasteboard.general.string = self.homeURL.absoluteString
                    let a = UIAlertController(title: "邀请链接已复制",
                                              message: "发给好友，注册后你和好友各得 +100 次/天额度",
                                              preferredStyle: .alert)
                    a.addAction(UIAlertAction(title: "知道了", style: .default, handler: nil))
                    self.present(a, animated: true, completion: nil)
                }
            }
        })
        sheet.addAction(UIAlertAction(title: "在 Safari 中打开", style: .default) { [weak self] _ in
            guard let self = self else { return }
            UIApplication.shared.open(self.homeURL, options: [:], completionHandler: nil)
        })
        sheet.addAction(UIAlertAction(title: "分享", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let activity = UIActivityViewController(
                activityItems: ["莆译 · 莆仙话翻译器", self.homeURL],
                applicationActivities: nil
            )
            activity.popoverPresentationController?.sourceView = self.view
            activity.popoverPresentationController?.sourceRect = CGRect(
                x: self.view.bounds.width - 60,
                y: self.view.bounds.height - 80,
                width: 1, height: 1
            )
            self.present(activity, animated: true, completion: nil)
        })
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        sheet.popoverPresentationController?.sourceView = view
        sheet.popoverPresentationController?.sourceRect = CGRect(
            x: view.bounds.width - 60, y: view.bounds.height - 80, width: 1, height: 1
        )
        present(sheet, animated: true, completion: nil)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        if let scheme = url.scheme, ["tel", "mailto", "sms"].contains(scheme) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }
        if navigationAction.navigationType == .linkActivated, url.host != homeHost {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView,
                 createWebViewWithConfiguration configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
        return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refreshControl?.endRefreshing()
        hasLoadedOnce = true
        offlinePanel.isHidden = true
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        refreshControl?.endRefreshing()
        if !hasLoadedOnce {
            offlinePanel.isHidden = false
        }
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        refreshControl?.endRefreshing()
        offlinePanel.isHidden = false
    }

    // MARK: - 麦克风授权（网页端语音识别）

    @available(iOS 15.0, *)
    func webView(_ webView: WKWebView,
                 requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(origin.host == homeHost ? .grant : .deny)
    }

    // MARK: - WKUIDelegate（网页 alert / confirm / prompt）

    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: "提示", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler() })
        present(alert, animated: true, completion: nil)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "确认", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        present(alert, animated: true, completion: nil)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { textField in textField.text = defaultText }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        present(alert, animated: true, completion: nil)
    }
}
