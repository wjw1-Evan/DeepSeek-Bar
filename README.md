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

推送格式为 `v1.2.3` 的 tag 会触发 `.github/workflows/release.yml`：编译 macOS 应用、Developer ID 签名、公证并创建含 ZIP 安装包的 GitHub Release。客户端通过 GitHub Releases API 检查版本、下载并安装 Release ZIP，不依赖外部自动更新框架。

在目标仓库设置以下 GitHub Actions secrets 后才能发布：

- `APPLE_CERTIFICATE_P12_BASE64`、`APPLE_CERTIFICATE_PASSWORD`、`APPLE_SIGNING_IDENTITY`、`KEYCHAIN_PASSWORD`
- `APPLE_ID`、`APPLE_TEAM_ID`、`APPLE_APP_SPECIFIC_PASSWORD`

其中 `APPLE_SIGNING_IDENTITY` 填证书的完整名称（例如 `Developer ID Application: Example (TEAMID)`）；p12 先用 `base64 -i certificate.p12 | pbcopy` 编码后填入 `APPLE_CERTIFICATE_P12_BASE64`。GitHub 仓库需允许 Actions 创建 Release（workflow 有 `contents: write` 权限）。

将 Apple Developer ID Application 证书导出为 p12 并 Base64 编码，相关密码、Apple ID、公证专用密码和 Team ID 作为对应 secret 添加。不要提交任何私钥、证书或密码。没有这些 secrets 时，GitHub Actions 无法签名/公证并发布正式安装包。

准备好 secrets 后发布：

```bash
git tag v1.0.1
git push origin v1.0.1
```

首次设置 GitHub 仓库 secrets 和 Apple 凭证后才可正式发布。未完成配置前仅有源码工作流，无法生成可供用户下载的发布版。
