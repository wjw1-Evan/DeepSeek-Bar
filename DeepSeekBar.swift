import AppKit
import WebKit
import ServiceManagement
import Security

private let chatURL = URL(string: "https://chat.deepseek.com/")!

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var panel: ChatPanel!
    private let contextMenu = NSMenu()
    private let autoStartItem = NSMenuItem(title: "登录时自动启动", action: #selector(toggleAutoStart), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        panel = ChatPanel()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "bubble.left.and.bubble.right.fill", accessibilityDescription: "DeepSeek Chat")
            button.toolTip = "DeepSeek Chat"
            button.target = self
            button.action = #selector(togglePanel)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        configureContextMenu()
    }

    @objc private func togglePanel() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            showPanel()
        }
    }

    func configureContextMenu() {
        contextMenu.addItem(NSMenuItem(title: "在浏览器中打开", action: #selector(openInBrowser), keyEquivalent: "b"))
        contextMenu.addItem(NSMenuItem(title: "检查更新…", action: #selector(checkForUpdates), keyEquivalent: ""))
        autoStartItem.target = self
        contextMenu.addItem(autoStartItem)
        contextMenu.addItem(.separator())
        contextMenu.addItem(NSMenuItem(title: "退出 DeepSeek Bar", action: #selector(quit), keyEquivalent: "q"))
        contextMenu.delegate = self
        refreshAutoStartItem()
    }

    private func showContextMenu() {
        guard let button = statusItem.button else { return }
        contextMenu.popUp(positioning: nil,
                          at: NSPoint(x: 0, y: button.bounds.height),
                          in: button)
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard menu === contextMenu else { return }
        refreshAutoStartItem()
    }

    func menuDidClose(_ menu: NSMenu) {
        guard menu === contextMenu else { return }
    }

    @objc private func showPanel() {
        panel.showNearMenuBar()
    }

    @objc private func openInBrowser() {
        NSWorkspace.shared.open(chatURL)
    }

    @objc private func checkForUpdates() {
        UpdateService.shared.checkForUpdates()
    }

    @objc private func toggleAutoStart() {
        guard #available(macOS 13.0, *) else {
            let alert = NSAlert()
            alert.messageText = "需要 macOS 13 或更新版本"
            alert.informativeText = "当前系统不支持此应用内自动启动开关。"
            alert.runModal()
            return
        }

        do {
            switch SMAppService.mainApp.status {
            case .enabled:
                try SMAppService.mainApp.unregister()
            case .notRegistered:
                try SMAppService.mainApp.register()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            case .notFound:
                throw NSError(domain: "DeepSeekBar", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "请将 DeepSeek Bar.app 放在稳定的应用文件夹中后再设置自动启动。"])
            @unknown default:
                throw NSError(domain: "DeepSeekBar", code: 2,
                              userInfo: [NSLocalizedDescriptionKey: "无法读取自动启动状态。"])
            }
            refreshAutoStartItem()
        } catch {
            let alert = NSAlert(error: error)
            alert.runModal()
        }
    }

    private func refreshAutoStartItem() {
        guard #available(macOS 13.0, *) else {
            autoStartItem.title = "登录时自动启动（需要 macOS 13+）"
            autoStartItem.state = .off
            autoStartItem.isEnabled = false
            return
        }

        autoStartItem.isEnabled = true
        switch SMAppService.mainApp.status {
        case .enabled:
            autoStartItem.title = "登录时自动启动"
            autoStartItem.state = .on
        case .requiresApproval:
            autoStartItem.title = "自动启动待批准…"
            autoStartItem.state = .off
        case .notRegistered:
            autoStartItem.title = "登录时自动启动"
            autoStartItem.state = .off
        case .notFound:
            autoStartItem.title = "自动启动不可用"
            autoStartItem.state = .off
            autoStartItem.isEnabled = false
        @unknown default:
            autoStartItem.title = "登录时自动启动"
            autoStartItem.state = .off
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

@MainActor
final class ChatPanel: NSPanel {
    private let webView: WKWebView
    private let frameKey = "DeepSeekBar.windowFrame"

    init() {
        let configuration = WKWebViewConfiguration()
        webView = WKWebView(frame: .zero, configuration: configuration)
        let savedFrame = UserDefaults.standard.string(forKey: frameKey).flatMap(NSRectFromString)
        super.init(contentRect: savedFrame ?? NSRect(x: 0, y: 0, width: 440, height: 680),
                   styleMask: [.titled, .closable, .resizable, .utilityWindow],
                   backing: .buffered,
                   defer: false)

        title = "DeepSeek Chat"
        titleVisibility = .hidden
        isReleasedWhenClosed = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        minSize = NSSize(width: 360, height: 480)
        contentView = webView
        webView.load(URLRequest(url: chatURL))

        if let savedFrame {
            setFrame(savedFrame, display: false)
            restoreOnAvailableScreen()
        }

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(persistWindowFrame),
                                               name: NSWindow.didMoveNotification,
                                               object: self)
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(persistWindowFrame),
                                               name: NSWindow.didResizeNotification,
                                               object: self)
    }

    func showNearMenuBar() {
        if UserDefaults.standard.string(forKey: frameKey) == nil {
            guard let screen = NSScreen.main else {
                makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
                return
            }
            let visible = screen.visibleFrame
            let origin = NSPoint(x: visible.maxX - frame.width - 12, y: visible.maxY - frame.height - 8)
            setFrameOrigin(origin)
        }
        makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func persistWindowFrame() {
        UserDefaults.standard.set(NSStringFromRect(frame), forKey: frameKey)
    }

    private func restoreOnAvailableScreen() {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return }
        let hasIntersection = screens.contains { $0.visibleFrame.intersects(frame) }
        guard !hasIntersection, let screen = NSScreen.main ?? screens.first else { return }
        let visible = screen.visibleFrame
        let x = min(max(frame.minX, visible.minX), visible.maxX - frame.width)
        let y = min(max(frame.minY, visible.minY), visible.maxY - frame.height)
        setFrameOrigin(NSPoint(x: x, y: y))
    }
}

@MainActor
final class UpdateService {
    static let shared = UpdateService()
    private let repository = "wjw1-Evan/DeepSeek-Bar"
    private var isChecking = false

    func checkForUpdates() {
        guard !isChecking else { return }
        isChecking = true
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            isChecking = false
            showMessage(title: "检查更新失败", message: "更新服务地址无效。")
            return
        }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("DeepSeekBar", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            Task { @MainActor in
                guard let self else { return }
                self.isChecking = false
                if let error {
                    self.showMessage(title: "检查更新失败", message: error.localizedDescription)
                    return
                }
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode),
                      let data,
                      let release = try? JSONDecoder().decode(GitHubRelease.self, from: data) else {
                    self.showMessage(title: "检查更新失败", message: "无法读取 GitHub Release。")
                    return
                }
                self.handle(release)
            }
        }.resume()
    }

    private func handle(_ release: GitHubRelease) {
        let latestVersion = release.tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        guard Self.compare(latestVersion, isNewerThan: currentVersion) else {
            showMessage(title: "已是最新版本", message: "当前版本：\(currentVersion)")
            return
        }

                guard let asset = release.assets.first(where: { $0.name == "DeepSeek-Bar-\(latestVersion).zip" }),
              let downloadURL = URL(string: asset.browserDownloadURL) else {
            showMessage(title: "发现新版本 \(latestVersion)", message: "Release 未提供 ZIP 安装包。")
            return
        }

        let prompt = NSAlert()
        prompt.messageText = "发现 DeepSeek Bar \(latestVersion)"
        prompt.informativeText = "当前版本：\(currentVersion)\n\n\(release.body)"
        prompt.addButton(withTitle: "立即更新")
        prompt.addButton(withTitle: "稍后")
        guard prompt.runModal() == .alertFirstButtonReturn else { return }
        downloadAndInstall(downloadURL, expectedSize: asset.size)
    }

    private func downloadAndInstall(_ url: URL, expectedSize: Int) {
        URLSession.shared.downloadTask(with: url) { [weak self] temporaryURL, response, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.showMessage(title: "下载更新失败", message: error.localizedDescription)
                    return
                }
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode),
                      let temporaryURL else {
                    self.showMessage(title: "下载更新失败", message: "GitHub 未返回有效安装包。")
                    return
                }
                do {
                    let attributes = try FileManager.default.attributesOfItem(atPath: temporaryURL.path)
                    let actualSize = (attributes[.size] as? NSNumber)?.intValue ?? 0
                    guard actualSize == expectedSize else {
                        throw NSError(domain: "DeepSeekBar.Update", code: 1,
                                      userInfo: [NSLocalizedDescriptionKey: "下载文件大小与 GitHub Release 元数据不符。"])
                    }
                    let archive = FileManager.default.temporaryDirectory.appendingPathComponent("DeepSeekBar-Update.zip")
                    try? FileManager.default.removeItem(at: archive)
                    try FileManager.default.moveItem(at: temporaryURL, to: archive)
                    self.install(archive)
                } catch {
                    self.showMessage(title: "更新安装失败", message: error.localizedDescription)
                }
            }
        }.resume()
    }

    private func install(_ archive: URL) {
        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension == "app", appURL.lastPathComponent == "DeepSeek Bar.app" else {
            showMessage(title: "暂不能自动更新", message: "请先将 DeepSeek Bar.app 移入「应用程序」文件夹，再试一次。")
            return
        }
        let scriptURL = FileManager.default.temporaryDirectory.appendingPathComponent("deepseekbar-update-\(UUID().uuidString).sh")
        let escapedApp = shellQuote(appURL.path)
        let escapedArchive = shellQuote(archive.path)
        let escapedScript = shellQuote(scriptURL.path)
        let body = """
        #!/bin/bash
        set -euo pipefail
        APP=\(escapedApp)
        ARCHIVE=\(escapedArchive)
        STAGE="${TMPDIR:-/tmp}/DeepSeekBar-stage-$$"
        BACKUP="${APP}.old-$$"
        cleanup() {
          if [[ -d "$BACKUP" && ! -d "$APP" ]]; then mv "$BACKUP" "$APP"; fi
          rm -rf "$STAGE"
        }
        trap cleanup EXIT
        mkdir -p "$STAGE"
        ditto -x -k "$ARCHIVE" "$STAGE"
        NEW_APP="$STAGE/DeepSeek Bar.app"
        if [[ ! -d "$NEW_APP" ]]; then echo "Archive is missing DeepSeek Bar.app" >&2; exit 1; fi
        /usr/bin/codesign --verify --deep --strict "$NEW_APP"
        while /usr/bin/killall DeepSeekBar 2>/dev/null; do sleep 0.3; done
        mv "$APP" "$BACKUP"
        if mv "$NEW_APP" "$APP"; then
          rm -rf "$BACKUP"
        else
          mv "$BACKUP" "$APP"
          exit 1
        fi
        rm -rf "$STAGE" "$ARCHIVE"
        trap - EXIT
        /usr/bin/open "$APP"
        rm -f \(escapedScript)
        """
        do {
            try body.write(to: scriptURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: scriptURL.path)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-c", "sleep 1; exec /bin/bash \(escapedScript)"]
            try process.run()
            NSApp.terminate(nil)
        } catch {
            showMessage(title: "更新安装失败", message: error.localizedDescription)
        }
    }

    private func showMessage(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    private static func compare(_ candidate: String, isNewerThan current: String) -> Bool {
        let lhs = candidate.split(separator: ".").compactMap { Int($0) }
        let rhs = current.split(separator: ".").compactMap { Int($0) }
        guard !lhs.isEmpty, !rhs.isEmpty else { return false }
        for index in 0..<max(lhs.count, rhs.count) {
            let left = index < lhs.count ? lhs[index] : 0
            let right = index < rhs.count ? rhs[index] : 0
            if left != right { return left > right }
        }
        return false
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let body: String
    let assets: [Asset]

    struct Asset: Decodable {
        let name: String
        let size: Int
        let browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case name, size
            case browserDownloadURL = "browser_download_url"
        }
    }

    enum CodingKeys: String, CodingKey {
        case body, assets
        case tagName = "tag_name"
    }
}

@main
@MainActor
enum DeepSeekBarMain {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.run()
    }
}
