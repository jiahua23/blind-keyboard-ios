import UIKit
import WebKit

/// WKUserContentController 会强引用 handler，用弱引用代理避免循环引用。
final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?
    init(_ delegate: WKScriptMessageHandler) { self.delegate = delegate }
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

final class ViewController: UIViewController, WKScriptMessageHandler {
    private var webView: WKWebView!
    private var statusBarStyle: UIStatusBarStyle = .lightContent

    // 触觉发生器常驻并提前 prepare()，降低按键震动延迟
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notification = UINotificationFeedbackGenerator()

    override func viewDidLoad() {
        super.viewDidLoad()
        // 初始按系统外观（默认跟随系统），网页加载后会通过 theme 桥校正为用户选择
        let systemLight = traitCollection.userInterfaceStyle == .light
        statusBarStyle = systemLight ? .darkContent : .lightContent
        view.backgroundColor = systemLight
            ? UIColor(red: 0.93, green: 0.95, blue: 0.99, alpha: 1)
            : UIColor(red: 0.04, green: 0.06, blue: 0.13, alpha: 1)

        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        notification.prepare()

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(WeakScriptMessageHandler(self), name: "haptic")
        config.userContentController.add(WeakScriptMessageHandler(self), name: "share")
        config.userContentController.add(WeakScriptMessageHandler(self), name: "theme")
        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        view.addSubview(webView)

        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
    }

    // 网页按键时调用：
    // window.webkit.messageHandlers.haptic.postMessage({kind, level})
    // kind: light 普通按对/删除，medium 偏一位/完成一词，warning 按错，success 结算星级
    // level: off 不震（网页一般不发），weak / medium / strong 强度档位，默认 medium
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        if message.name == "share" { handleShare(message); return }
        if message.name == "theme" { handleTheme(message); return }
        guard message.name == "haptic" else { return }
        var kind = ""
        var level = "medium"
        if let body = message.body as? [String: Any] {
            kind = body["kind"] as? String ?? ""
            level = body["level"] as? String ?? "medium"
        } else if let body = message.body as? String {
            kind = body // 兼容旧版纯字符串调用
        }
        if level == "off" { return }

        func impact(_ gen: UIImpactFeedbackGenerator, _ intensity: CGFloat = 1.0) {
            gen.impactOccurred(intensity: intensity)
            gen.prepare()
        }
        func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
            notification.notificationOccurred(type)
            notification.prepare()
        }

        switch (level, kind) {
        // 弱：整体降一档并减小 intensity，警告/成功也改用轻冲击
        case ("weak", "light"):   impact(lightImpact, 0.45)
        case ("weak", "medium"):  impact(lightImpact, 0.8)
        case ("weak", "warning"): impact(mediumImpact, 0.55)
        case ("weak", "success"): impact(lightImpact, 0.9)
        // 强：整体升一档，警告/成功用通知震 + 重冲击
        case ("strong", "light"):   impact(mediumImpact)
        case ("strong", "medium"):  impact(heavyImpact)
        case ("strong", "warning"): notify(.warning); impact(heavyImpact, 0.8)
        case ("strong", "success"): notify(.success)
        // 中（默认）：与 v1.1 手感一致
        case (_, "light"):   impact(lightImpact)
        case (_, "medium"):  impact(mediumImpact)
        case (_, "warning"): notify(.warning)
        case (_, "success"): notify(.success)
        default:
            break
        }
    }

    // 网页结算页点「分享成绩」时调用：
    // window.webkit.messageHandlers.share.postMessage({image: "<png base64>", filename: "..."})
    // 弹系统分享面板，可存相册 / 发微信 / 发抖音等。
    private func handleShare(_ message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let b64 = body["image"] as? String,
              let data = Data(base64Encoded: b64),
              let image = UIImage(data: data) else { return }
        let vc = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            pop.permittedArrowDirections = []
        }
        present(vc, animated: true)
    }

    // 网页外观切换时调用：
    // window.webkit.messageHandlers.theme.postMessage({style: "light"|"dark", appearance: "system"|"light"|"dark"})
    // 状态栏文字颜色和底色随主题走；跟随系统时不强制界面风格。
    private func handleTheme(_ message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let style = body["style"] as? String else { return }
        let appearance = body["appearance"] as? String ?? "system"
        let light = style == "light"
        overrideUserInterfaceStyle = appearance == "system" ? .unspecified : (light ? .light : .dark)
        statusBarStyle = light ? .darkContent : .lightContent
        view.backgroundColor = light
            ? UIColor(red: 0.93, green: 0.95, blue: 0.99, alpha: 1)
            : UIColor(red: 0.04, green: 0.06, blue: 0.13, alpha: 1)
        setNeedsStatusBarAppearanceUpdate()
    }

    override var prefersStatusBarHidden: Bool { false }
    override var preferredStatusBarStyle: UIStatusBarStyle { statusBarStyle }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = ViewController()
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}

UIApplicationMain(
    CommandLine.argc,
    CommandLine.unsafeArgv,
    nil,
    NSStringFromClass(AppDelegate.self)
)
