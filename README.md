# DeepSeek Bar（macOS）

一个轻量原生菜单栏壳应用：点击菜单栏图标即可在右上角弹出 DeepSeek Chat，使用系统 WebKit 加载 `https://chat.deepseek.com/`。

## 安装（普通用户）

1. 打开 [最新版本下载页](https://github.com/wjw1-Evan/DeepSeek-Bar/releases/latest)，下载 `DeepSeek-Bar-版本号.zip`。
2. 在 Finder 中双击 ZIP 解压。把 `DeepSeek Bar.app` 移到用户目录下的 `~/Applications` 文件夹；如果该文件夹不存在，可先在 Finder 中新建。推荐安装到这里，以便应用有权限自动替换更新。
3. 双击 `DeepSeek Bar.app` 启动。由于应用未经过 Apple Developer ID 签名和公证，macOS 可能会提示无法验证开发者：在 Finder 中按住 Control 并点按应用，选择“打开”，再在确认框中点“打开”。如果仍被拦截，可到「系统设置 → 隐私与安全性」的安全性区域查看并选择“仍要打开”。只对从本项目 GitHub Release 下载的版本执行此操作。
4. 启动后在菜单栏找到气泡图标：左键打开/收起聊天窗口；右键可检查更新、打开浏览器、设置登录时自动启动或退出。

应用启动后每日静默检查一次更新，也可在右键菜单中手动检查。旧版本如果没有“检查更新…”菜单项，请从上面的最新版本页重新下载并安装。

## 从源码构建（开发者）

在 macOS 13 或更新版本、且已安装 Xcode Command Line Tools 的设备上执行：

```bash
./build-and-run.sh
```

构建会生成 `DeepSeek Bar.app` 并启动。窗口关闭按钮仅关闭窗口，菜单栏图标仍保留。窗口会自动记住上次的位置和大小；如原显示器不可用，会自动挪回当前可用屏幕。

登录状态由 WebKit 网站数据保存。该原型不绕过网站的反自动化、地区或登录限制；如网站不支持嵌入式 WebView，可选“在浏览器中打开”。

开启“登录时自动启动”时，macOS 可能要求到「系统设置 → 通用 → 登录项」批准；菜单项会显示待批准状态。自动启动开关依赖 macOS 13+。

## GitHub 自动发布

推送格式为 `v1.2.3` 的 tag 会触发 `.github/workflows/release.yml`：编译 macOS 应用并创建含 ZIP 安装包和 SHA-256 校验文件的 GitHub Release，不需要 Apple Developer ID 或公证凭证，也不需要额外 Actions secrets。客户端启动后每日静默检查一次，右键菜单也可手动检查；更新时下载 ZIP/校验文件，验证 SHA-256、GitHub 官方下载地址、bundle ID 和版本后替换应用。

发布工作流只需要 GitHub Actions 自带的 `contents: write` 权限，不需要配置 Apple 签名、公证或其他 Actions secrets。推送 tag 即可发布：

```bash
git tag v1.0.1
git push origin v1.0.1
```

**安全提示：** ZIP 未经过 Apple Developer ID 签名和公证，因此 macOS Gatekeeper 可能阻止首次打开，需要用户自行在系统设置中手动允许。更新器会校验 HTTPS 下载的 SHA-256 与同一 GitHub Release 提供的校验文件，并检查应用包标识和版本；同源哈希用于发现传输损坏，不是独立的发布者数字签名。不要通过脚本自动移除隔离属性或关闭 Gatekeeper。
