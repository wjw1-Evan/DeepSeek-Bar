# DeepSeek Bar（macOS）

一个轻量原生菜单栏壳应用：点击菜单栏图标即可在右上角弹出 DeepSeek Chat，使用系统 WebKit 加载 `https://chat.deepseek.com/`。

## 运行

在 macOS 13 或更新版本、且已安装 Xcode Command Line Tools 的设备上执行：

```bash
./build-and-run.sh
```

首次构建会生成 `DeepSeek Bar.app` 并启动。图标左键直接弹出/收起聊天窗口；右键打开菜单，可检查更新、在默认浏览器打开网站、切换“登录时自动启动”或退出。窗口关闭按钮仅关闭窗口，菜单栏图标仍保留。窗口会自动记住上次的位置和大小；如原显示器不可用，会自动挪回当前可用屏幕。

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
