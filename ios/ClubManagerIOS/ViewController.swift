import UIKit
import WebKit

final class ViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate {
    private var webView: WKWebView!

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var shouldAutorotate: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 5.0 / 255.0, green: 8.0 / 255.0, blue: 20.0 / 255.0, alpha: 1.0)

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

        let bridgeScript = """
        (function() {
          var usingOta = \(isUsingOtaBundle() ? "true" : "false");
          window.ClubManagerNative = {
            isNativeApp: function() { return true; },
            isUsingOta: function() { return usingOta; },
            exportSaveFile: function(filename, jsonContent) {
              window.webkit.messageHandlers.clubManager.postMessage({
                action: 'exportSaveFile',
                filename: filename || 'club_manager_save.json',
                content: String(jsonContent || '')
              });
            },
            applyOtaUpdate: function(htmlUrl) {
              window.webkit.messageHandlers.clubManager.postMessage({
                action: 'applyOtaUpdate',
                url: String(htmlUrl || '')
              });
            },
            resetOtaUpdate: function() {
              window.webkit.messageHandlers.clubManager.postMessage({ action: 'resetOtaUpdate' });
            },
            reloadOtaApp: function() {
              window.webkit.messageHandlers.clubManager.postMessage({ action: 'reloadOtaApp' });
            }
          };
        })();
        """
        let ucc = WKUserContentController()
        ucc.addUserScript(WKUserScript(source: bridgeScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        ucc.add(self, name: "clubManager")
        config.userContentController = ucc

        let wv = WKWebView(frame: view.bounds, configuration: config)
        wv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        wv.isOpaque = false
        wv.backgroundColor = view.backgroundColor
        wv.scrollView.backgroundColor = view.backgroundColor
        wv.scrollView.bounces = false
        wv.scrollView.isScrollEnabled = false
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.navigationDelegate = self
        view.addSubview(wv)
        self.webView = wv

        loadGameEntry()
    }

    private func otaIndexURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("ota", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("index.html")
    }

    private func installedBuildNumber() -> Int {
        let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        return Int(raw) ?? 0
    }

    private func readOtaVersionCode(at url: URL) -> Int {
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data.prefix(262_144), encoding: .utf8) ?? String(data: data, encoding: .utf8) else {
            return 0
        }
        if let range = text.range(of: "APP_VERSION_CODE") {
            let tail = text[range.upperBound...].prefix(32)
            let digits = tail.filter { $0.isNumber }
            if let v = Int(digits) { return v }
        }
        return 0
    }

    private func isUsingOtaBundle() -> Bool {
        let ota = otaIndexURL()
        guard FileManager.default.fileExists(atPath: ota.path),
              let attrs = try? FileManager.default.attributesOfItem(atPath: ota.path),
              let sz = attrs[.size] as? Int, sz > 100_000 else {
            return false
        }
        return readOtaVersionCode(at: ota) > installedBuildNumber()
    }

    private func loadGameEntry() {
        let ota = otaIndexURL()
        if isUsingOtaBundle() {
            webView.loadFileURL(ota, allowingReadAccessTo: ota.deletingLastPathComponent())
            return
        } else if FileManager.default.fileExists(atPath: ota.path) {
            try? FileManager.default.removeItem(at: ota)
        }
        if let bundled = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(bundled, allowingReadAccessTo: bundled.deletingLastPathComponent())
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "clubManager",
              let body = message.body as? [String: Any],
              let action = body["action"] as? String else { return }

        switch action {
        case "exportSaveFile":
            let name = (body["filename"] as? String) ?? "club_manager_save.json"
            let content = (body["content"] as? String) ?? "{}"
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            do {
                try content.write(to: tmp, atomically: true, encoding: .utf8)
                let activity = UIActivityViewController(activityItems: [tmp], applicationActivities: nil)
                if let pop = activity.popoverPresentationController {
                    pop.sourceView = self.view
                    pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
                }
                present(activity, animated: true) {
                    self.webView.evaluateJavaScript("window.__onNativeExportDone && window.__onNativeExportDone(true)", completionHandler: nil)
                }
            } catch {
                webView.evaluateJavaScript("window.__onNativeExportDone && window.__onNativeExportDone(false)", completionHandler: nil)
            }

        case "applyOtaUpdate":
            guard let urlStr = body["url"] as? String, let url = URL(string: urlStr) else {
                notifyOtaResult(ok: false, msg: "Invalid URL")
                return
            }
            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            URLSession.shared.dataTask(with: req) { [weak self] data, resp, err in
                guard let self = self else { return }
                if let err = err {
                    self.notifyOtaResult(ok: false, msg: err.localizedDescription)
                    return
                }
                if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
                    self.notifyOtaResult(ok: false, msg: "HTTP \(http.statusCode)")
                    return
                }
                guard let data = data, data.count > 100_000,
                      let head = String(data: data.prefix(512), encoding: .utf8),
                      head.contains("<!DOCTYPE html>") else {
                    self.notifyOtaResult(ok: false, msg: "Invalid bundle")
                    return
                }
                do {
                    try data.write(to: self.otaIndexURL(), options: .atomic)
                    self.notifyOtaResult(ok: true, msg: "OK")
                } catch {
                    self.notifyOtaResult(ok: false, msg: error.localizedDescription)
                }
            }.resume()

        case "resetOtaUpdate":
            try? FileManager.default.removeItem(at: otaIndexURL())
            loadGameEntry()

        case "reloadOtaApp":
            loadGameEntry()

        default:
            break
        }
    }

    private func notifyOtaResult(ok: Bool, msg: String) {
        let safe = msg.replacingOccurrences(of: "'", with: "\\'").replacingOccurrences(of: "\n", with: " ")
        DispatchQueue.main.async {
            self.webView.evaluateJavaScript(
                "window.__onOtaUpdateResult && window.__onOtaUpdateResult(\(ok ? "true" : "false"), '\(safe)')",
                completionHandler: nil
            )
        }
    }
}
