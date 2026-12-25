import AVFoundation
import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Tôn trọng nút im lặng và nhạc đang nghe của người chơi
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        return true
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: s)
        w.rootViewController = GameController()
        w.makeKeyAndVisible()
        window = w
    }
}

/// Đọc các file của game nằm sẵn trong app. Không có gì được tải từ mạng.
final class GameFiles: NSObject, WKURLSchemeHandler {
    static let types = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "css": "text/css; charset=utf-8", "woff2": "font/woff2"]
    func webView(_ v: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let root = Bundle.main.resourceURL?.appendingPathComponent("web") else { return }
        let path = url.path.split(separator: "/").filter { $0 != ".." }.joined(separator: "/")
        let file = root.appendingPathComponent(path.isEmpty ? "index.html" : path)
        guard let data = try? Data(contentsOf: file, options: .mappedIfSafe),
              let r = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [
                "Content-Type": Self.types[file.pathExtension] ?? "application/octet-stream",
                "Content-Length": "\(data.count)", "Cache-Control": "no-store"]) else {
            task.didFailWithError(URLError(.fileDoesNotExist)); return
        }
        task.didReceive(r); task.didReceive(data); task.didFinish()
    }
    func webView(_ v: WKWebView, stop task: WKURLSchemeTask) {}
}

final class GameController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private var web: WKWebView!
    private let home = URL(string: "langnghe://game/index.html")!
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .bottom }

    override func viewDidLoad() {
        super.viewDidLoad()
        let paper = UIColor(named: "Launch") ?? .systemBackground
        view.backgroundColor = paper
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(GameFiles(), forURLScheme: "langnghe")
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        c.preferences.isTextInteractionEnabled = false
        let u = c.userContentController
        if UIDevice.current.userInterfaceIdiom == .phone { u.add(self, name: "rung") }
        let lang = String((Locale.preferredLanguages.first ?? "en").prefix(2)).filter { $0.isLetter }
        u.addUserScript(WKUserScript(source: "window.LNLANG='\(lang)'", injectionTime: .atDocumentStart, forMainFrameOnly: false))
        #if DEBUG
        u.add(self, name: "log")
        u.addUserScript(WKUserScript(source: "addEventListener('error',e=>webkit.messageHandlers.log.postMessage('LOI '+location.pathname+' '+e.message+' dong '+e.lineno));addEventListener('unhandledrejection',e=>webkit.messageHandlers.log.postMessage('LOI '+e.reason));window.LNLOG=t=>webkit.messageHandlers.log.postMessage(String(t))", injectionTime: .atDocumentStart, forMainFrameOnly: false))
        #endif
        web = WKWebView(frame: view.bounds, configuration: c)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.isOpaque = false
        web.backgroundColor = paper
        web.scrollView.backgroundColor = paper
        web.scrollView.bounces = false
        web.scrollView.showsVerticalScrollIndicator = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsLinkPreview = false
        web.navigationDelegate = self
        web.uiDelegate = self
        view.addSubview(web)
        web.load(URLRequest(url: home))
    }
    // Máy thiếu bộ nhớ có thể đóng phần vẽ: mở lại, game có nút Chơi tiếp
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { v.load(URLRequest(url: home)) }
    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.request.url?.scheme == "langnghe" ? .allow : a.targetFrame == nil ? .allow : .cancel)
    }
    // Link nguồn trong trang Nguồn gốc: chỉ khi người chơi tự chạm mới mở bằng trình duyệt của máy
    func webView(_ v: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures w: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url, a.navigationType == .linkActivated, u.scheme == "https" || u.scheme == "http" { UIApplication.shared.open(u) }
        return nil
    }
    // ---- Rung nhẹ: gõ đục, dập chiếu, đánh chiêng
    private let soft = UIImpactFeedbackGenerator(style: .soft), light = UIImpactFeedbackGenerator(style: .light), medium = UIImpactFeedbackGenerator(style: .medium)
    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        guard m.name == "rung" else { NSLog("LNLOG %@", String(describing: m.body)); return }
        switch m.body as? String {
        case "l": light.impactOccurred(intensity: 0.6)
        case "v": medium.impactOccurred(intensity: 0.6)
        case "g": medium.impactOccurred(intensity: 0.95)
        default: soft.impactOccurred(intensity: 0.4)
        }
    }
    #if DEBUG
    // Chỉ có trong bản thử trên máy giả lập: chạy đoạn JS truyền vào lúc mở app
    func webView(_ v: WKWebView, didFinish n: WKNavigation!) {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-lnjs"), a.count > i + 1 else { return }
        v.evaluateJavaScript(a[i + 1]) { _, e in if let e = e { NSLog("LNLOG LOI js %@", String(describing: e)) } }
    }
    #endif
}
