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
    static let types = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "css": "text/css; charset=utf-8", "woff2": "font/woff2", "webp": "image/webp", "jpg": "image/jpeg", "png": "image/png", "json": "application/json", "txt": "text/plain; charset=utf-8"]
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

final class GameController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {
    private var web: WKWebView!
    private let home = URL(string: "muanoimua://game/index.html")!
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .bottom }

    override func viewDidLoad() {
        super.viewDidLoad()
        let paper = UIColor(named: "Launch") ?? .systemBackground
        view.backgroundColor = paper
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(GameFiles(), forURLScheme: "muanoimua")
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        c.preferences.isTextInteractionEnabled = false
        let u = c.userContentController
        let lang = String((Locale.preferredLanguages.first ?? "en").prefix(2)).filter { $0.isLetter }
        // Cho game biết đang chạy trong app (phim mở đầu tự chạy, chỉ giữ tranh vùng đang chơi) và ngôn ngữ của máy
        u.addUserScript(WKUserScript(source: "window.MNMAPP=1;window.MNMLANG='\(lang)'", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        #if DEBUG
        u.add(self, name: "log")
        u.addUserScript(WKUserScript(source: "addEventListener('error',e=>webkit.messageHandlers.log.postMessage('LOI '+location.pathname+' '+e.message+' dong '+e.lineno));addEventListener('unhandledrejection',e=>webkit.messageHandlers.log.postMessage('LOI '+e.reason));window.MNLOG=t=>webkit.messageHandlers.log.postMessage(String(t))", injectionTime: .atDocumentStart, forMainFrameOnly: false))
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
        view.addSubview(web)
        web.load(URLRequest(url: home))
    }
    // Máy thiếu bộ nhớ có thể đóng phần vẽ: mở lại, bỏ qua phim mở đầu, game có nút Đi tiếp
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { NSLog("MNLOG LOI phan ve bi dong"); v.load(URLRequest(url: URL(string: home.absoluteString + "?tiep") ?? home)) }
    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.request.url?.scheme == "muanoimua" ? .allow : .cancel)
    }
    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) { NSLog("MNLOG %@", String(describing: m.body)) }
    #if DEBUG
    // Chỉ có trong bản thử trên máy giả lập: chạy đoạn JS truyền vào lúc mở app
    func webView(_ v: WKWebView, didFinish n: WKNavigation!) {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-mnjs"), a.count > i + 1 else { return }
        v.evaluateJavaScript(a[i + 1]) { _, e in if let e = e { NSLog("MNLOG LOI js %@", String(describing: e)) } }
    }
    #endif
}
