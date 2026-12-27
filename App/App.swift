import AVFoundation
import StoreKit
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
    static let types = ["html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8"]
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
    private let home = URL(string: "xuoidong://game/index.html")!
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .bottom }

    override func viewDidLoad() {
        super.viewDidLoad()
        let paper = UIColor(named: "Launch") ?? .systemBackground
        view.backgroundColor = paper
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(GameFiles(), forURLScheme: "xuoidong")
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        c.preferences.isTextInteractionEnabled = false
        // Cho game biết ngôn ngữ máy, tiến trình đã giữ trên iCloud, và máy có rung hay không
        let u = c.userContentController
        u.add(self, name: "luu")
        u.add(self, name: "rung")
        u.add(self, name: "anh")
        u.add(self, name: "thuc")
        u.add(self, name: "sao")
        cloud.synchronize()
        u.addUserScript(WKUserScript(source: "window.XDLANG=\(js(Locale.preferredLanguages.first ?? "en"));window.XDCHU=\(traitCollection.preferredContentSizeCategory >= .extraExtraLarge);window.XDRUNG=\(UIDevice.current.userInterfaceIdiom == .phone);window.XDMAY=\(js(saved()));", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            self.web.evaluateJavaScript("window.xdMay&&xdMay(\(self.js(self.saved())))")
        }
        #if DEBUG
        c.userContentController.add(self, name: "log")
        if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-xdpf"), ProcessInfo.processInfo.arguments.count > i + 1 {
            c.userContentController.addUserScript(WKUserScript(source: "window.XDPF=" + ProcessInfo.processInfo.arguments[i + 1], injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        c.userContentController.addUserScript(WKUserScript(source: "addEventListener('error',e=>webkit.messageHandlers.log.postMessage('LOI '+e.message+' dong '+e.lineno));addEventListener('unhandledrejection',e=>webkit.messageHandlers.log.postMessage('LOI '+e.reason));window.XDLOG=t=>webkit.messageHandlers.log.postMessage(String(t))", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        #endif
        web = WKWebView(frame: view.bounds, configuration: c)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.isOpaque = false
        web.backgroundColor = paper
        web.scrollView.backgroundColor = paper
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsLinkPreview = false
        web.navigationDelegate = self
        view.addSubview(web)
        web.load(URLRequest(url: home))
    }
    // Máy thiếu bộ nhớ có thể đóng phần vẽ: mở lại, game có nút Đi tiếp
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { v.load(URLRequest(url: home)) }
    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.request.url?.scheme == "xuoidong" ? .allow : .cancel)
    }
    // ---- iCloud: chỉ giữ tiến trình chơi, trong iCloud riêng của người chơi. Không có iCloud thì game vẫn lưu trên máy như thường
    private let cloud = NSUbiquitousKeyValueStore.default
    private func saved() -> [String: String] {
        cloud.dictionaryRepresentation.reduce(into: [:]) { o, e in if e.key.hasPrefix("xuoidong"), let v = e.value as? String { o[e.key] = v } }
    }
    private func js(_ v: Any) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: v, options: .fragmentsAllowed), let s = String(data: d, encoding: .utf8) else { return "null" }
        return s
    }
    // ---- Bưu thiếp, hình nền: mở bảng chia sẻ của máy, người chơi tự chọn lưu hay gửi
    private func chiaSe(_ i: UIImage) {
        guard presentedViewController == nil else { return }
        let a = UIActivityViewController(activityItems: [i], applicationActivities: nil)
        a.popoverPresentationController?.sourceView = view
        a.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        a.popoverPresentationController?.permittedArrowDirections = []
        present(a, animated: true)
    }
    // ---- Rung nhẹ: khua chèo, nhặt đồ, gõ chiêng, thắp đèn
    private let soft = UIImpactFeedbackGenerator(style: .soft), light = UIImpactFeedbackGenerator(style: .light), medium = UIImpactFeedbackGenerator(style: .medium)
    private func rung(_ k: String) {
        switch k {
        case "n": soft.impactOccurred(intensity: 0.4)
        case "l": light.impactOccurred(intensity: 0.7)
        case "v": medium.impactOccurred(intensity: 0.6)
        case "g": medium.impactOccurred(intensity: 0.95)
        default:
            soft.impactOccurred(intensity: 0.6)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in self?.soft.impactOccurred(intensity: 0.95) }
        }
    }
    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        switch m.name {
        case "anh": if let s = m.body as? String, let d = Data(base64Encoded: s), let i = UIImage(data: d) { chiaSe(i) }
        case "thuc": UIApplication.shared.isIdleTimerDisabled = (m.body as? Bool) ?? false
        // Bảng chấm sao có sẵn của Apple. Máy tự quyết có hiện hay không, tối đa ba lần một năm
        case "sao": if presentedViewController == nil, let s = view.window?.windowScene { AppStore.requestReview(in: s) }
        case "rung": if let k = m.body as? String { rung(k) }
        case "luu":
            for (k, v) in (m.body as? [String: String]) ?? [:] where k.hasPrefix("xuoidong") && v.utf8.count < 60_000 { cloud.set(v, forKey: k) }
            cloud.synchronize()
        default: NSLog("XDLOG %@", String(describing: m.body))
        }
    }
    #if DEBUG
    // Chỉ có trong bản thử trên máy giả lập: chạy đoạn JS truyền vào lúc mở app
    func webView(_ v: WKWebView, didFinish n: WKNavigation!) {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-xdjs"), a.count > i + 1 else { return }
        v.evaluateJavaScript(a[i + 1]) { _, e in if let e = e { NSLog("XDLOG LOI js %@", String(describing: e)) } }
    }
    #endif
}
