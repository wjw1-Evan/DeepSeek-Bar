# deepseek-bar-macos

Install the DeepSeek Bar menu bar app on macOS from npm. The package includes the versioned app ZIP and its SHA-256 checksum; no postinstall script runs automatically.

## Install

```bash
npm install --global deepseek-bar-macos
deepseek-bar install
```

Or run it without a global install:

```bash
npx --yes deepseek-bar-macos install
```

The installer verifies the bundled archive hash and app bundle metadata, then installs into `~/Applications` and opens the app. It never removes Gatekeeper quarantine or changes macOS security settings. Because releases are unsigned and not notarized, macOS may require you to Control-click the app in Finder and choose **Open** the first time.

To replace an existing copy using a newer npm package, quit DeepSeek Bar first and run:

```bash
deepseek-bar install --replace
```

If the app is already installed, its built-in updater can also check GitHub Releases from the menu bar context menu.

## Source

[GitHub repository](https://github.com/wjw1-Evan/DeepSeek-Bar)
