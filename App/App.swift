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
    // Trở lại từ đa nhiệm: xin lại loa rồi bảo game dựng lại phần tiếng
    func sceneDidBecomeActive(_ scene: UIScene) { (window?.rootViewController as? GameController)?.wakeSound() }
}

/// Đọc các file của game nằm sẵn trong app. Không có gì được tải từ mạng.
final class GameFiles: NSObject, WKURLSchemeHandler {
    func webView(_ v: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let root = Bundle.main.resourceURL?.appendingPathComponent("web") else { return }
        let path = url.path.split(separator: "/").filter { $0 != ".." }.joined(separator: "/")
        let file = root.appendingPathComponent(path.isEmpty ? "index.html" : path)
        guard let data = try? Data(contentsOf: file, options: .mappedIfSafe),
              let r = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [
                "Content-Type": file.pathExtension == "html" ? "text/html; charset=utf-8" : "application/octet-stream",
                "Content-Length": "\(data.count)", "Cache-Control": "no-store"]) else {
            task.didFailWithError(URLError(.fileDoesNotExist)); return
        }
        task.didReceive(r); task.didReceive(data); task.didFinish()
    }
    func webView(_ v: WKWebView, stop task: WKURLSchemeTask) {}
}

final class GameController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {
    private var web: WKWebView!
    private var home = URL(string: "docduong://game/index.html")!
    private let light = UIImpactFeedbackGenerator(style: .light)
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .bottom }

    override func viewDidLoad() {
        super.viewDidLoad()
        let paper = UIColor(named: "Launch") ?? .systemBackground
        view.backgroundColor = paper
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(GameFiles(), forURLScheme: "docduong")
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        c.preferences.isTextInteractionEnabled = false
        c.userContentController.add(self, name: "rung")
        c.userContentController.add(self, name: "anh")
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-ddthu") { home = URL(string: "docduong://game/index.html#thu")! }
        c.userContentController.add(self, name: "log")
        c.userContentController.addUserScript(WKUserScript(source: "addEventListener('error',e=>webkit.messageHandlers.log.postMessage('LOI '+e.message+' dong '+e.lineno));addEventListener('unhandledrejection',e=>webkit.messageHandlers.log.postMessage('LOI '+e.reason));window.DDLOG=t=>webkit.messageHandlers.log.postMessage(String(t))", injectionTime: .atDocumentStart, forMainFrameOnly: true))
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
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(soundInterrupted(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        nc.addObserver(self, selector: #selector(soundReset), name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    }
    // Hết cuộc gọi, hết Siri, đổi loa: tiếng phải chạy lại
    @objc private func soundInterrupted(_ n: Notification) {
        guard let v = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, AVAudioSession.InterruptionType(rawValue: v) == .ended else { return }
        DispatchQueue.main.async { self.wakeSound() }
    }
    @objc private func soundReset() { DispatchQueue.main.async { self.wakeSound() } }
    func wakeSound() {
        guard isViewLoaded, web != nil else { return }
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.ambient, mode: .default)
        try? s.setActive(true)
        for t in [0.15, 1.2] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.web.evaluateJavaScript("window.AMVE&&AMVE()", completionHandler: nil) } }
    }
    // Máy thiếu bộ nhớ có thể đóng phần vẽ: mở lại, game có nút Đi tiếp
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { v.load(URLRequest(url: home)) }
    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.request.url?.scheme == "docduong" ? .allow : .cancel)
    }
    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        if m.name == "anh" { share(m.body as? String ?? "") } else if m.name == "rung" { light.impactOccurred(intensity: 0.7) } else { NSLog("DDLOG %@", String(describing: m.body)) }
    }
    // Bưu thiếp: mở bảng chia sẻ của máy để người chơi lưu ảnh hoặc gửi cho bạn
    private func share(_ s: String) {
        guard let i = s.range(of: ","), let d = Data(base64Encoded: String(s[i.upperBound...])), let img = UIImage(data: d) else { return }
        let a = UIActivityViewController(activityItems: [img], applicationActivities: nil)
        a.popoverPresentationController?.sourceView = view
        a.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        present(a, animated: true)
    }
    #if DEBUG
    // Chỉ có trong bản thử trên máy giả lập: chạy đoạn JS truyền vào lúc mở app
    func webView(_ v: WKWebView, didFinish n: WKNavigation!) {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-ddjs"), a.count > i + 1 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { v.evaluateJavaScript(a[i + 1]) { _, e in if let e = e { NSLog("DDLOG LOI js %@", String(describing: e)) } } }
    }
    #endif
}
