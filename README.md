# 选词翻译

在网页或 Mac 应用中选中单词、句子或段落，直接查看简体中文译文。两端分别调用 Chrome 和 macOS 的本机翻译引擎，无需注册账号或配置 API 密钥。

| 想在哪里翻译？ | 下载 | 系统要求 |
| --- | --- | --- |
| 网页正文，例如 daily.dev | [Chrome 扩展](https://github.com/7sings/selection-translate/releases/latest/download/selection-translate-chrome.zip) | 桌面版 Chrome 138+ |
| Folo 桌面端、备忘录等 Mac 应用 | [macOS 应用](https://github.com/7sings/selection-translate/releases/latest/download/selection-translate-macos-arm64.zip) | Apple 芯片，macOS 15+ |

两个版本可以单独使用。首次翻译时按提示下载语言包，Chrome 和 macOS 各自管理下载。

<p align="center"><img src="docs/mac.png" width="460" alt="macOS 译文窗口，显示英文原文、简体中文译文和复制按钮"></p>

## 在网页中使用

1. 解压 Chrome 扩展包，将文件夹放在长期保留的位置。
2. 在地址栏打开 `chrome://extensions/`，开启「开发者模式」，点「加载已解压的扩展程序」，选择包含 `manifest.json` 的文件夹。
3. 刷新网页，双击单词或拖选一段正文，点击选区旁的「翻译」。也可以右键选中内容，选择「翻译成中文」。
4. 在译文面板左上角更改原文语言，点击「复制译文」复制，按 `Esc` 关闭。

若网页限制翻译接口，可点「独立窗口翻译」重试。Chrome 内部页面、应用商店、内置 PDF 阅读器以及图片中的文字不在支持范围内。[扩展权限与使用说明](extension/README.md)

## 在 Mac 上使用

下载的应用采用临时签名，未经 Apple 公证，macOS 可能阻止打开。遇到这种情况，建议[从源码构建](#从源码构建)。[了解 macOS 应用安全提示](https://support.apple.com/zh-cn/102445)

解压后将「选词翻译.app」移入个人「应用程序」目录（`~/Applications`），打开一次即可使用。更新前请先退出旧版本。

- **右键翻译**　在支持 macOS 文本服务的应用中选中文字，右键选择「服务 → 翻译成中文」。无需辅助功能权限。
- **划词按钮**　在设置中开启「划词后显示『翻译』按钮」，并在「系统设置 → 隐私与安全性 → 辅助功能」中授权。回到 Folo 拖选文字或双击单词，点击浮动按钮。
- **应用范围**　划词默认关闭。开启后默认只在 Folo 中生效。取消「仅在 Folo 中使用」可尝试其他应用。若同时使用 Chrome 扩展，建议保留此选项。
- **译文窗口**　左上角可调整原文语言。按 ⌘Return 复制译文，点击其他应用或桌面即可关闭，也可按 Esc 或 ⌘W 关闭。启用划词后，关闭窗口仍可从菜单栏管理应用。
- **退出与卸载**　从菜单栏退出应用。要卸载，将应用移到废纸篓，并在辅助功能设置中移除授权。

### 没看到翻译按钮？

- **右键服务缺失**　退出并重新打开目标应用，检查「系统设置 → 键盘 → 键盘快捷键 → 服务 → 文本」。
- **有些应用无法划词**　浮动按钮依赖目标应用提供选中文字。遇到无法读取的控件或用键盘选词时，可改用右键服务。更新应用后若授权失效，请在辅助功能设置中移除旧条目，再添加新版。
- **缺少语言包**　Mac 版可在「系统设置 → 通用 → 语言与地区 → 翻译语言」中管理。Chrome 版请在扩展提示时点击「开始翻译」。

## 隐私与权限

项目使用 [Apple Translation](https://developer.apple.com/documentation/translation/translationsession) 和 [Chrome Translator API](https://developer.chrome.com/docs/ai/translator-api) 在本机处理文字。应用和扩展不保存翻译历史，不模拟复制，仅在点击「复制译文」或使用复制快捷键时改写剪贴板。

- Mac 版显示译文时监听其他应用的鼠标按下事件，用于关闭译文窗口。开启划词并授权后，还会监听鼠标点击和滚动。遇到合适的选词手势时，它尝试读取目标应用的选区，跳过标记为安全或受保护的控件。对 Folo 使用 Electron 的 [AXManualAccessibility](https://www.electronjs.org/docs/latest/tutorial/accessibility) 接口。
- Chrome 扩展在匹配的 HTTP 和 HTTPS 页面中读取选区，点击翻译后才调用翻译引擎。你可以在扩展详情中将「网站访问权限」限制为指定站点。

## 从源码构建

Mac 版需要 macOS 15+、Swift 6 和支持 Translation 的 macOS SDK。在仓库根目录运行以下命令。

```sh
make test
make install
open "$HOME/Applications/选词翻译.app"
```

`make build` 仅构建并验证 `build/选词翻译.app`。可通过 `SIGN_IDENTITY` 指定签名证书。`make check-service` 使用独立粘贴板调用已安装的右键服务，打开英文示例。

Chrome 扩展无需编译，直接加载 [extension](extension) 目录。用 Node.js 24 运行扩展测试。

```sh
cd extension-tests
npm ci --ignore-scripts
npm test
```

扩展测试使用 jsdom 和模拟翻译器。真实语言包下载、网页兼容性及 macOS 跨应用选区读取需要在对应环境中验证。

## 源码导览

| 目录 | 内容 |
| --- | --- |
| [Sources/SelectionTranslate](Sources/SelectionTranslate) | SwiftUI 译文窗口、系统服务、选区读取和浮动按钮 |
| [Scripts](Scripts) · [Tests](Tests) | Mac 构建脚本和测试 |
| [extension](extension) · [extension-tests](extension-tests) | Chrome 扩展和网页选区测试 |

## 许可证

[MIT](LICENSE) © 2026 7sings
