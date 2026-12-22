import AppKit
import Carbon
import WebKit
import ServiceManagement

private let chatURL = URL(string: "https://chat.deepseek.com/")!

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var panel: ChatPanel!
    private var updateTimer: Timer?
    private var globalHotKey: GlobalHotKey?
    private let contextMenu = NSMenu()
    private let autoStartItem = NSMenuItem(title: "登录时自动启动", action: #selector(toggleAutoStart), keyEquivalent: "")
    private let alwaysOnTopItem = NSMenuItem(title: "置顶显示", action: #selector(toggleAlwaysOnTop), keyEquivalent: "t")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configureMainMenu()
        panel = ChatPanel()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "bubble.left.and.bubble.right.fill",
                                   accessibilityDescription: "DeepSeek Chat，按 Control + Shift + D 打开窗口")
            button.toolTip = "打开/关闭 DeepSeek 聊天窗口（⌃⇧D）"
            button.setAccessibilityHelp("全局快捷键：Control + Shift + D 打开或关闭窗口")
            button.target = self
            button.action = #selector(togglePanel)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        globalHotKey = GlobalHotKey { [weak self] in
            self?.toggleChatWindow()
        }
        globalHotKey?.register(keyCode: UInt32(kVK_ANSI_D),
                               modifiers: UInt32(controlKey | shiftKey))

        configureContextMenu()
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
            UpdateService.shared.checkForUpdates(automatically: true)
        }
        updateTimer = Timer.scheduledTimer(timeInterval: 6 * 60 * 60,
                                           target: self,
                                           selector: #selector(periodicUpdateCheck),
                                           userInfo: nil,
                                           repeats: true)
    }

    /// The app runs as an accessory (menu bar only), so the main menu is not
    /// visible. It still has to exist: AppKit routes ⌘C/⌘V/⌘X/⌘A and the other
    /// standard editing shortcuts through main-menu key equivalents, and
    /// WKWebView handles the resulting copy:/paste: actions.
    private func configureMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 DeepSeek Bar",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 DeepSeek Bar",
                        action: #selector(NSApplication.hide(_:)),
                        keyEquivalent: "h")
        let hideOthersItem = appMenu.addItem(withTitle: "隐藏其他",
                                             action: #selector(NSApplication.hideOtherApplications(_:)),
                                             keyEquivalent: "h")
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "全部显示",
                        action: #selector(NSApplication.unhideAllApplications(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 DeepSeek Bar",
                        action: #selector(NSApplication.terminate(_:)),
                        keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: NSSelectorFromString("undo:"), keyEquivalent: "z")
        let redoItem = editMenu.addItem(withTitle: "重做", action: NSSelectorFromString("redo:"), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(withTitle: "关闭窗口",
                           action: #selector(NSWindow.performClose(_:)),
                           keyEquivalent: "w")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    @objc private func periodicUpdateCheck() {
        UpdateService.shared.checkForUpdates(automatically: true)
    }

    @objc private func togglePanel() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu()
            return
        }
        toggleChatWindow()
    }

    private func toggleChatWindow() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            showPanel()
        }
    }

    func configureContextMenu() {
        contextMenu.addItem(NSMenuItem(title: "在浏览器中打开", action: #selector(openInBrowser), keyEquivalent: "b"))
        contextMenu.addItem(NSMenuItem(title: "检查更新…", action: #selector(checkForUpdates), keyEquivalent: ""))
        alwaysOnTopItem.target = self
        contextMenu.addItem(alwaysOnTopItem)
        autoStartItem.target = self
        contextMenu.addItem(autoStartItem)
        contextMenu.addItem(.separator())
        contextMenu.addItem(NSMenuItem(title: "退出 DeepSeek Bar", action: #selector(quit), keyEquivalent: "q"))
        contextMenu.delegate = self
        refreshAutoStartItem()
        refreshAlwaysOnTopItem()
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
        refreshAlwaysOnTopItem()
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
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            case .notRegistered, .notFound:
                // Some macOS versions report .notFound before the first
                // registration, even though register() is still valid.
                try SMAppService.mainApp.register()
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

    @objc private func toggleAlwaysOnTop() {
        panel.isAlwaysOnTop.toggle()
        refreshAlwaysOnTopItem()
    }

    private func refreshAlwaysOnTopItem() {
        alwaysOnTopItem.state = panel.isAlwaysOnTop ? .on : .off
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
        case .notRegistered, .notFound:
            autoStartItem.title = "登录时自动启动"
            autoStartItem.state = .off
        @unknown default:
            autoStartItem.title = "登录时自动启动"
            autoStartItem.state = .off
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

final class GlobalHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private let action: @MainActor () -> Void

    init(action: @escaping @MainActor () -> Void) {
        self.action = action
    }

    func register(keyCode: UInt32, modifiers: UInt32) {
        unregister()
        let hotKeyID = EventHotKeyID(signature: OSType(0x44534252), id: 1) // "DSBR"
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID,
                                        GetApplicationEventTarget(), 0, &hotKeyRef)
        guard status == noErr else {
            NSLog("[DeepSeekBar] RegisterEventHotKey failed: %d", status)
            hotKeyRef = nil
            return
        }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let hotKey = Unmanaged<GlobalHotKey>.fromOpaque(userData).takeUnretainedValue()
            Task { @MainActor in
                hotKey.action()
            }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }
}

@MainActor
final class ChatPanel: NSPanel, WKNavigationDelegate {
    private let webView: WKWebView
    private let frameKey = "DeepSeekBar.windowFrame"
    private static let alwaysOnTopKey = "DeepSeekBar.alwaysOnTop"

    var isAlwaysOnTop: Bool {
        get { UserDefaults.standard.object(forKey: Self.alwaysOnTopKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.alwaysOnTopKey)
            level = newValue ? .floating : .normal
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let opensNewWindow = action.targetFrame == nil
        if let url = action.request.url,
           let scheme = url.scheme?.lowercased(),
           scheme == "https" || scheme == "http",
           opensNewWindow || (action.navigationType == .linkActivated && url.host != chatURL.host) {
            decisionHandler(.cancel)
            NSWorkspace.shared.open(url)
            return
        }
        decisionHandler(.allow)
    }

    init() {
        let configuration = WKWebViewConfiguration()
        // WebKit can end composition just before dispatching the confirming Enter.
        let imeGuard = """
        (() => {
            if (location.hostname !== 'chat.deepseek.com') return;
            let composing = null;
            let ended = null;
            let blocked = null;
            window.addEventListener('compositionstart', e => {
                composing = e.target;
                ended = null;
            }, true);
            window.addEventListener('compositionend', e => {
                composing = null;
                ended = e.target;
                setTimeout(() => { ended = null; }, 50);
            }, true);
            window.addEventListener('keydown', e => {
                const justEnded = ended === e.target;
                ended = null;
                if (!e.repeat) blocked = null;
                if (e.key !== 'Enter' && e.code !== 'Enter' && e.code !== 'NumpadEnter') return;
                if (e.isComposing || e.keyCode === 229 || composing === e.target ||
                    justEnded || blocked === e.target) {
                    blocked = e.target;
                    // Leave the native IME free to commit its text.
                    e.stopImmediatePropagation();
                }
            }, true);
            for (const type of ['keypress', 'keyup']) {
                window.addEventListener(type, e => {
                    if (type === 'keyup') ended = null;
                    if (blocked !== e.target || e.key !== 'Enter') return;
                    e.stopImmediatePropagation();
                    if (type === 'keyup') blocked = null;
                }, true);
            }
            window.addEventListener('blur', () => {
                composing = ended = blocked = null;
            });
        })();
        """
        configuration.userContentController.addUserScript(
            WKUserScript(source: imeGuard, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        webView = WKWebView(frame: .zero, configuration: configuration)
        let savedFrame = UserDefaults.standard.string(forKey: frameKey).flatMap(NSRectFromString)
        super.init(contentRect: savedFrame ?? NSRect(x: 0, y: 0, width: 440, height: 680),
                   styleMask: [.titled, .closable, .resizable],
                   backing: .buffered,
                   defer: false)

        title = "DeepSeek Chat"
        titleVisibility = .hidden
        isReleasedWhenClosed = false
        // Keep the chat window visible even when another app or window has focus.
        hidesOnDeactivate = false
        level = isAlwaysOnTop ? .floating : .normal
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        minSize = NSSize(width: 360, height: 480)
        webView.navigationDelegate = self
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
        makeFirstResponder(webView)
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
    private let minimumAutomaticCheckInterval: TimeInterval = 60 * 60
    private var isChecking = false
    private var isUpdating = false
    private var isAutomaticCheck = false

    func checkForUpdates(automatically: Bool = false) {
        guard !isChecking, !isUpdating else { return }
        if automatically {
            let key = "DeepSeekBar.lastAutomaticUpdateCheck"
            if let last = UserDefaults.standard.object(forKey: key) as? Date,
               Date().timeIntervalSince(last) < minimumAutomaticCheckInterval {
                return
            }
            UserDefaults.standard.set(Date(), forKey: key)
        }
        isChecking = true
        isAutomaticCheck = automatically
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            isChecking = false
            isAutomaticCheck = false
            if !automatically { showMessage(title: "检查更新失败", message: "更新服务地址无效。") }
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
                    let shouldShow = !self.isAutomaticCheck
                    self.isAutomaticCheck = false
                    if shouldShow { self.showMessage(title: "检查更新失败", message: error.localizedDescription) }
                    return
                }
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode),
                      let data,
                      let release = try? JSONDecoder().decode(GitHubRelease.self, from: data) else {
                    let shouldShow = !self.isAutomaticCheck
                    self.isAutomaticCheck = false
                    if shouldShow { self.showMessage(title: "检查更新失败", message: "无法读取 GitHub Release。") }
                    return
                }
                let silent = self.isAutomaticCheck
                self.isAutomaticCheck = false
                self.handle(release, silent: silent)
            }
        }.resume()
    }

    private func handle(_ release: GitHubRelease, silent: Bool) {
        guard let latestVersion = Self.normalizedVersion(release.tagName),
              let currentVersion = Self.normalizedVersion(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") else {
            report("检查更新失败", "Release 版本号格式无效。", silent: silent)
            return
        }
        guard Self.compare(latestVersion, isNewerThan: currentVersion) else {
            report("已是最新版本", "当前版本：\(currentVersion)", silent: silent)
            return
        }

        guard let asset = release.assets.first(where: { $0.name == "DeepSeek-Bar-\(latestVersion).zip" }),
              let checksumAsset = release.assets.first(where: { $0.name == asset.name + ".sha256" }),
              let downloadURL = URL(string: asset.browserDownloadURL),
              let checksumURL = URL(string: checksumAsset.browserDownloadURL),
              Self.isGitHubReleaseAsset(downloadURL, version: release.tagName),
              Self.isGitHubReleaseAsset(checksumURL, version: release.tagName) else {
            report("发现新版本 \(latestVersion)", "Release 未提供 ZIP 安装包和 SHA-256 校验文件。", silent: silent)
            return
        }

        // Updates are installed without asking: download, verify, then relaunch.
        downloadAndInstall(downloadURL,
                           checksumURL: checksumURL,
                           expectedSize: asset.size,
                           expectedVersion: latestVersion,
                           silent: silent)
    }

    private func downloadAndInstall(_ url: URL, checksumURL: URL, expectedSize: Int, expectedVersion: String, silent: Bool) {
        isUpdating = true
        URLSession.shared.downloadTask(with: url) { [weak self] temporaryURL, response, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.isUpdating = false
                    self.report("下载更新失败", error.localizedDescription, silent: silent)
                    return
                }
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode),
                      let temporaryURL else {
                    self.isUpdating = false
                    self.report("下载更新失败", "GitHub 未返回有效安装包。", silent: silent)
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
                    self.downloadChecksum(checksumURL) { result in
                        switch result {
                        case .success(let expectedHash):
                            do {
                                let actualHash = try Self.sha256(of: archive)
                                guard actualHash.caseInsensitiveCompare(expectedHash) == .orderedSame else {
                                    throw NSError(domain: "DeepSeekBar.Update", code: 2,
                                                  userInfo: [NSLocalizedDescriptionKey: "安装包 SHA-256 校验不匹配。"])
                                }
                                self.install(archive, expectedVersion: expectedVersion, silent: silent)
                            } catch {
                                self.isUpdating = false
                                self.report("更新校验失败", error.localizedDescription, silent: silent)
                            }
                        case .failure(let error):
                            self.isUpdating = false
                            self.report("更新校验失败", error.localizedDescription, silent: silent)
                        }
                    }
                } catch {
                    self.isUpdating = false
                    self.report("更新安装失败", error.localizedDescription, silent: silent)
                }
            }
        }.resume()
    }

    private func downloadChecksum(_ url: URL, completion: @escaping (Result<String, Error>) -> Void) {
        URLSession.shared.dataTask(with: url) { data, response, error in
            Task { @MainActor in
                if let error { completion(.failure(error)); return }
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode),
                      let data,
                      let text = String(data: data, encoding: .utf8),
                      let hash = text.split(whereSeparator: \.isWhitespace).first,
                      hash.count == 64,
                      hash.allSatisfy({ $0.isHexDigit }) else {
                    completion(.failure(NSError(domain: "DeepSeekBar.Update", code: 3,
                                                 userInfo: [NSLocalizedDescriptionKey: "无法读取有效 SHA-256 校验文件。"])))
                    return
                }
                completion(.success(String(hash)))
            }
        }.resume()
    }

    private func install(_ archive: URL, expectedVersion: String, silent: Bool) {
        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension == "app", appURL.lastPathComponent == "DeepSeek Bar.app" else {
            isUpdating = false
            report("暂不能自动更新", "请先将 DeepSeek Bar.app 移入「应用程序」文件夹，再试一次。", silent: silent)
            return
        }
        let parentPath = appURL.deletingLastPathComponent().path
        guard FileManager.default.isWritableFile(atPath: parentPath) else {
            isUpdating = false
            report("暂不能自动更新", "应用所在文件夹没有写入权限。请将应用移到你的个人“应用程序”文件夹后重试。", silent: silent)
            return
        }
        let scriptURL = FileManager.default.temporaryDirectory.appendingPathComponent("deepseekbar-update-\(UUID().uuidString).sh")
        let escapedApp = shellQuote(appURL.path)
        let escapedArchive = shellQuote(archive.path)
        let escapedScript = shellQuote(scriptURL.path)
        let escapedVersion = shellQuote(expectedVersion)
        let body = """
        #!/bin/bash
        set -euo pipefail
        APP=\(escapedApp)
        ARCHIVE=\(escapedArchive)
        EXPECTED_VERSION=\(escapedVersion)
        STAGE="${TMPDIR:-/tmp}/DeepSeekBar-stage-$$"
        BACKUP="${APP}.old-$$"
        cleanup() {
          if [[ -d "$BACKUP" && ! -d "$APP" ]]; then mv "$BACKUP" "$APP"; fi
          rm -rf "$STAGE"
          /usr/bin/open "$APP" 2>/dev/null || true
        }
        trap cleanup EXIT
        mkdir -p "$STAGE"
        ditto -x -k "$ARCHIVE" "$STAGE"
        NEW_APP="$STAGE/DeepSeek Bar.app"
        if [[ ! -d "$NEW_APP" ]]; then echo "Archive is missing DeepSeek Bar.app" >&2; exit 1; fi
        BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$NEW_APP/Contents/Info.plist")
        BUNDLE_VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$NEW_APP/Contents/Info.plist")
        [[ "$BUNDLE_ID" == "com.local.deepseekbar" ]]
        [[ "$BUNDLE_VERSION" == "$EXPECTED_VERSION" ]]
        [[ -x "$NEW_APP/Contents/MacOS/DeepSeekBar" ]]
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
            isUpdating = false
            report("更新安装失败", error.localizedDescription, silent: silent)
        }
    }

    private func report(_ title: String, _ message: String, silent: Bool) {
        NSLog("[DeepSeekBar] %@: %@", title, message)
        guard !silent else { return }
        showMessage(title: title, message: message)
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

    private static func normalizedVersion(_ value: String) -> String? {
        let version = value.hasPrefix("v") || value.hasPrefix("V") ? String(value.dropFirst()) : value
        let parts = version.split(separator: ".")
        guard parts.count == 3,
              parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
        return version
    }

    private static func isGitHubReleaseAsset(_ url: URL, version: String) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == "https",
              components.host == "github.com" else { return false }
        return components.path.hasPrefix("/wjw1-Evan/DeepSeek-Bar/releases/download/\(version)/")
    }

    private static func sha256(of file: URL) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shasum")
        process.arguments = ["-a", "256", file.path]
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let line = String(data: data, encoding: .utf8),
              let hash = line.split(whereSeparator: \.isWhitespace).first,
              hash.count == 64 else {
            throw NSError(domain: "DeepSeekBar.Update", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: "无法计算安装包 SHA-256。"])
        }
        return String(hash)
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let body: String?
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
