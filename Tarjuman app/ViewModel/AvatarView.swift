
//
//  AvatarView.swift
//  Tarjuman
//
//  Shows the signing avatar inside the app.
//  The 3D player (three.js) lives in the "AvatarWeb" folder of the app bundle and runs in a WKWebView.
//  Files are served through a custom "tarjuman://" scheme, so the web page can load the
//  character (.glb / .vrm) and the motion files (.json) without internet.
//
//
//  AvatarView.swift
//  Tarjuman
//
//  Shows the signing avatar inside the app.
//  The 3D player (three.js) lives in the "AvatarWeb" folder of the app bundle and runs in a WKWebView.
//  Files are served through a custom "tarjuman://" scheme, so the web page can load the
//  character (.glb / .vrm) and the motion files (.json) without internet.
//

import SwiftUI
import Combine
import WebKit
import UniformTypeIdentifiers

// MARK: - Controller (use this from your screens)

@MainActor
final class AvatarController: NSObject, ObservableObject, WKScriptMessageHandler {
    enum Status: Equatable {
        case loading          // page or character still loading
        case ready            // character on screen, waiting
        case playing          // signing now
        case failed(String)   // something went wrong (message is for debugging)
    }

    @Published private(set) var status: Status = .loading

    /// Character file inside AvatarWeb: "avatars/hind.glb" or "avatars/fahd.glb".
    var avatarPath = "avatars/hind.glb"

    // Events from the player (set these from your ViewModel)
    var onStep: ((Int) -> Void)?           // index of the sign being shown now
    var onProgress: ((Double) -> Void)?    // 0...1
    var onEnded: (() -> Void)?
    var onStarted: (() -> Void)?           // the player really started signing

    fileprivate weak var webView: WKWebView?
    private var pageReady = false
    private var avatarReady = false
    private var waiting: [String] = []   // commands sent before the character finished loading

    /// Prepare a sentence: list of sign ids from SignTranslator (does not start playing).
    func loadSequence(_ ids: [String]) {
        let json = (try? JSONEncoder().encode(ids)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        send("tarjuman.loadSequence(\(json))", needsAvatar: true)
    }

    func play() { send("tarjuman.play()", needsAvatar: true) }
    func pause() { send("tarjuman.pause()", needsAvatar: true) }
    func restart() { send("tarjuman.restart()", needsAvatar: true) }
    func seek(_ fraction: Double) { send("tarjuman.seek(\(fraction))", needsAvatar: true) }
    func setSpeed(_ speed: Double) { send("tarjuman.setSpeed(\(speed))", needsAvatar: true) }
    func stop() { send("tarjuman.stop()", needsAvatar: true) }

    /// Test only: play a motion file inside AvatarWeb/motions (for example "demo.json").
    func play(motionFile name: String, loop: Bool = false, speed: Double = 1) {
        send("tarjuman.playURL('motions/\(name)', {loop: \(loop), speed: \(speed)})", needsAvatar: true)
    }

    /// Switch character.
    func loadAvatar(_ path: String) {
        guard path != avatarPath else { return }
        avatarPath = path
        guard pageReady else { return }          // the page will load avatarPath when it is ready
        avatarReady = false
        status = .loading
        send("tarjuman.loadAvatar('\(path)')", needsAvatar: false)
    }

    // MARK: internal

    fileprivate func attach(_ webView: WKWebView) { self.webView = webView }

    private func send(_ js: String, needsAvatar: Bool) {
        guard pageReady, let webView, (avatarReady || !needsAvatar) else {
            waiting.append(js)
            return
        }
        webView.evaluateJavaScript(js + "; void 0") { _, error in
            if let error { print("Avatar JS error:", error) }
        }
    }

    private func flushWaiting() {
        let queued = waiting
        waiting = []
        queued.forEach { send($0, needsAvatar: false) }
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "ready":
            pageReady = true
            send("tarjuman.loadAvatar('\(avatarPath)')", needsAvatar: false)
        case "avatarLoaded":
            avatarReady = true
            status = .ready
            flushWaiting()
        case "started":
            status = .playing
            onStarted?()
        case "step":
            if let i = body["index"] as? Int { onStep?(i) }
        case "progress":
            if let p = body["value"] as? Double { onProgress?(p) }
        case "ended":
            status = .ready
            onEnded?()
        case "error":
            status = .failed(body["message"] as? String ?? "unknown")
        default:
            break
        }
    }
}

// MARK: - SwiftUI view

struct AvatarView: View {
    @ObservedObject var controller: AvatarController

    var body: some View {
        AvatarWebView(controller: controller)
            // The app is Arabic (right-to-left). SwiftUI mirrors UIKit views in RTL,
            // which would swap the avatar's right and left hands. Keep it unmirrored.
            .environment(\.layoutDirection, .leftToRight)
    }
}

struct AvatarWebView: UIViewRepresentable {
    @ObservedObject var controller: AvatarController

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: "tarjuman")
        config.userContentController.add(WeakMessageHandler(controller), name: "tarjuman")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true }   // Safari > Develop to debug
        #endif

        controller.attach(webView)
        webView.load(URLRequest(url: URL(string: "tarjuman://app/player.html")!))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

// MARK: - Helpers

/// Serves files from the AvatarWeb folder in the app bundle.
@MainActor
private final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    private let root: URL? = Bundle.main.url(forResource: "AvatarWeb", withExtension: nil)

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let path = url.path.hasPrefix("/") ? String(url.path.dropFirst()) : url.path
        guard let file = locate(path), let data = try? Data(contentsOf: file) else {
            print("AvatarWeb: file not found:", path)
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": mime,
                                                      "Content-Length": "\(data.count)",
                                                      "Access-Control-Allow-Origin": "*"])!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    /// Works whether Xcode kept the folder structure (blue folder) or flattened the files.
    private func locate(_ path: String) -> URL? {
        if let root {
            let file = root.appendingPathComponent(path)
            if FileManager.default.fileExists(atPath: file.path) { return file }
        }
        let name = (path as NSString).lastPathComponent
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        return Bundle.main.url(forResource: base, withExtension: ext)
    }
}

/// Avoids a retain cycle (WKUserContentController keeps its handlers strongly).
@MainActor
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: (any WKScriptMessageHandler)?
    init(_ target: any WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
