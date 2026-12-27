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
    static let types = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "css": "text/css; charset=utf-8", "woff2": "font/woff2", "webp": "image/webp"]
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
        // Tiến trình chơi đã giữ trong iCloud riêng của người chơi. Không có iCloud thì game vẫn lưu trên máy như thường
        u.add(self, name: "luu")
        u.add(self, name: "thiep")
        cloud.synchronize()
        u.addUserScript(WKUserScript(source: "window.LNMAY=\(js(saved()))", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            self.web.evaluateJavaScript("window.lnMay&&lnMay(\(self.js(self.saved())))")
        }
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
    private let cloud = NSUbiquitousKeyValueStore.default
    private func saved() -> [String: String] {
        cloud.dictionaryRepresentation.reduce(into: [:]) { o, e in if e.key.hasPrefix("ln_") || e.key == "langnghe1", let v = e.value as? String { o[e.key] = v } }
    }
    /// Danh sách nghề đã xong chỉ được gộp thêm, không máy nào xoá bớt của máy khác
    private func union(_ old: String?, _ new: String) -> String {
        func read(_ s: String?) -> (Double, [String]) {
            guard let d = s?.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let v = (o["v"] as? String)?.data(using: .utf8), let l = try? JSONSerialization.jsonObject(with: v) as? [String] else { return (0, []) }
            return ((o["t"] as? NSNumber)?.doubleValue ?? 0, l)
        }
        let a = read(old), b = read(new), all = a.1 + b.1.filter { !a.1.contains($0) }
        return js(["t": max(a.0, b.0), "v": js(all)] as [String: Any])
    }
    private func js(_ v: Any) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: v, options: .fragmentsAllowed), let s = String(data: d, encoding: .utf8) else { return "null" }
        return s
    }
    // ---- Rung nhẹ: gõ đục, dập chiếu, đánh chiêng
    private let soft = UIImpactFeedbackGenerator(style: .soft), light = UIImpactFeedbackGenerator(style: .light), medium = UIImpactFeedbackGenerator(style: .medium)
    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        if m.name == "luu" {
            for (k, v) in (m.body as? [String: String]) ?? [:] where k.hasPrefix("ln_") || k == "langnghe1" { if v.utf8.count < 60_000 { cloud.set(k == "ln_done" ? union(cloud.string(forKey: k), v) : v, forKey: k) } }
            return
        }
        // Bưu thiếp: mở bảng chia sẻ của iPhone. Ảnh chỉ đi tới nơi người chơi tự chọn
        if m.name == "thiep" {
            guard let s = m.body as? String, s.utf8.count < 12_000_000, let d = Data(base64Encoded: s), let img = UIImage(data: d), presentedViewController == nil else { return }
            let v = UIActivityViewController(activityItems: [img], applicationActivities: nil)
            v.popoverPresentationController?.sourceView = view
            v.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            v.popoverPresentationController?.permittedArrowDirections = []
            present(v, animated: true)
            return
        }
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
