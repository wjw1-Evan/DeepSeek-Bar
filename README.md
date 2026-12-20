# DeepSeek Bar（macOS）

一个轻量原生菜单栏壳应用：点击菜单栏图标即可在右上角弹出 DeepSeek Chat，使用系统 WebKit 加载 `https://chat.deepseek.com/`。

## 安装（普通用户）

1. 打开 [最新版本下载页](https://github.com/wjw1-Evan/DeepSeek-Bar/releases/latest)，下载 `DeepSeek-Bar-版本号.zip`。
2. 在 Finder 中双击 ZIP 解压。把 `DeepSeek Bar.app` 移到用户目录下的 `~/Applications` 文件夹；如果该文件夹不存在，可先在 Finder 中新建。推荐安装到这里，以便应用有权限自动替换更新。
3. 双击 `DeepSeek Bar.app` 启动。由于应用未经过 Apple Developer ID 签名和公证，macOS 可能会提示无法验证开发者：在 Finder 中按住 Control 并点按应用，选择“打开”，再在确认框中点“打开”。如果仍被拦截，可到「系统设置 → 隐私与安全性」的安全性区域查看并选择“仍要打开”。只对从本项目 GitHub Release 下载的版本执行此操作。
4. 启动后在菜单栏找到气泡图标：左键打开/收起聊天窗口；右键可切换「置顶显示」、检查更新、打开浏览器、设置登录时自动启动或退出。在任意应用中按全局快捷键 `⌃⇧D`（Control + Shift + D）可打开或关闭聊天窗口。聊天窗口在切换到其他应用或窗口时不会自动隐藏；关闭「置顶显示」后它会像普通窗口一样排在后面。

应用启动后以及运行期间每 6 小时自动检查一次更新：发现新版本会静默下载、校验并自行替换重启，全程不需要用户确认。也可在右键菜单中手动检查。旧版本如果没有“检查更新…”菜单项，请从上面的最新版本页重新下载并安装。

如果已安装 Node.js 18 或更新版本，也可以通过 npm 安装：

```bash
npm install --global deepseek-bar-macos
deepseek-bar install
```

或直接运行 `npx --yes deepseek-bar-macos install`。安装器会把应用放进 `~/Applications` 并启动它。替换已有应用前先退出 DeepSeek Bar，再执行 `deepseek-bar install --replace`。

## 从源码构建（开发者）

在 macOS 13 或更新版本、且已安装 Xcode Command Line Tools 的设备上执行：

```bash
./build-and-run.sh
```

构建会生成 `DeepSeek Bar.app` 并启动。窗口关闭按钮仅关闭窗口，菜单栏图标仍保留。窗口会自动记住上次的位置和大小；如原显示器不可用，会自动挪回当前可用屏幕。

登录状态由 WebKit 网站数据保存。该原型不绕过网站的反自动化、地区或登录限制；如网站不支持嵌入式 WebView，可选“在浏览器中打开”。

开启“登录时自动启动”时，macOS 可能要求到「系统设置 → 通用 → 登录项」批准；菜单项会显示待批准状态。自动启动开关依赖 macOS 13+。

## GitHub 与 npm 自动发布

推送格式为 `v1.2.3` 的 tag 会触发 `.github/workflows/release.yml`：编译 macOS 应用、创建含 ZIP 和 SHA-256 校验文件的 GitHub Release，并将同版本 app ZIP 与 npm 安装 CLI 发布为 `deepseek-bar-macos`。不需要 Apple Developer ID 或公证凭证。客户端启动后及运行期间每 6 小时自动检查更新，右键菜单也可手动检查；更新时下载 ZIP/校验文件，验证 SHA-256、GitHub 官方下载地址、bundle ID 和版本后自动替换并重启应用。

GitHub Release 使用 Actions 自带的 `contents: write` 权限；发布到 npm 需要先配置一个 npm 发布 token：

1. 在 npmjs.com 登录或创建 npm 账号，为 `deepseek-bar-macos` 创建具有发布权限的 granular access token。
2. 在 GitHub 仓库「Settings → Secrets and variables → Actions」新增 repository secret，名称设为 `NPM_TOKEN`，值填入 npm token。**不要把 token 发到聊天或提交进源码。**
3. 配置完成后推送新的版本 tag（版本号换成要发布的新版本）：

```bash
git tag v1.0.9
git push origin v1.0.9
```

npm 包与 GitHub Release 使用同一个 tag 版本号同步发布。workflow 使用 npm provenance。

**安全提示：** ZIP 未经过 Apple Developer ID 签名和公证，因此 macOS Gatekeeper 可能阻止首次打开，需要用户自行在系统设置中手动允许。更新器和 npm 安装器会校验 SHA-256 与同一 Release/ npm 包中的校验文件，并检查应用包标识和版本；同源哈希用于发现传输损坏，不是独立的发布者数字签名。不要通过脚本自动移除隔离属性或关闭 Gatekeeper。
