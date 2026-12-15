# 选词翻译

本仓库包含两个可以单独使用的版本，均以简体中文为目标语言。

| 使用场景 | 安装方式 |
| --- | --- |
| Chrome 网页正文、daily.dev 等网站 | [安装 Chrome 扩展](extension/README.md)，无需运行 Mac 应用 |
| Folo 桌面客户端及其他 Mac 应用 | 按下方说明构建 macOS 版 |

## Chrome 扩展

在 `chrome://extensions/` 开启开发者模式，选择「加载已解压的扩展程序」，选取仓库中的 `extension` 目录，然后刷新网页。拖选文字或双击单词即可使用。Chrome 的本机语言包需要单独下载。开发测试见 [扩展说明](extension/README.md#测试)。

## macOS 版

在 Mac 上把选中的单词、句子或段落翻译成简体中文。使用 Apple Translation 在本机翻译，首次使用可能需要联网下载语言包。无需 API 密钥。

### 使用

- **右键翻译**　选中文字，右键选择「服务 → 翻译成中文」。适用于 Folo 和支持 macOS 文本服务的应用，无需辅助功能权限。
- **划词翻译**　打开「选词翻译」，或点译文窗口右上角的齿轮。开启「划词后显示『翻译』按钮」，在「系统设置 → 隐私与安全性 → 辅助功能」中允许「选词翻译」。回到 Folo 拖选文字或双击单词，点鼠标旁的「翻译」。
- **使用范围**　划词功能默认关闭。开启后默认仅在 Folo 生效。取消「仅在 Folo 中使用」可扩展到其他支持辅助功能选区的应用。点击其他位置、滚动、切换应用或等待 9 秒，浮动按钮会消失。
- **译文窗口**　短英文词组优先按英语处理，可从左上角更改原文语言。按 ⌘Return 复制译文，按 Esc 或 ⌘W 关闭窗口。
- **退出**　启用划词后应用在菜单栏运行。通过菜单栏可关闭划词或退出。重启电脑后需手动打开应用，也可通过一次右键翻译启动。未开启划词时，关闭窗口即退出。

### 从源码构建

需要 macOS 15 或更新版本、Swift 6 工具链和支持 Apple Translation 的 macOS SDK。无需第三方依赖。可在 Xcode 打开 `Package.swift`，系统服务和权限测试请使用打包后的应用。

```sh
make test
make install
open "$HOME/Applications/选词翻译.app"
```

| 命令 | 功能 |
| --- | --- |
| `make test` | 运行语言识别、长文本切分、选区判定和屏幕边界测试 |
| `make build` | 生成并验证 `build/选词翻译.app` |
| `make install` | 构建并安装到 `~/Applications`，向 macOS 注册服务 |
| `make check-service` | 使用独立粘贴板和示例英文调用已安装的服务，打开译文窗口 |

默认使用本机临时签名。若有代码签名证书，可通过环境变量 `SIGN_IDENTITY` 指定。更新前先退出已运行的版本。重新签名后若浮动按钮失效，请在系统辅助功能列表中移除旧条目，再添加安装在个人应用程序目录的新版。

### 权限与隐私

应用使用 [Apple Translation](https://developer.apple.com/documentation/translation/translationsession)，没有第三方翻译服务，不保存选中内容或翻译历史。只有主动点击「复制译文」才会改写通用剪贴板。

划词功能需要用户明确开启和授权。它接收鼠标点击和滚动事件，在符合条件的拖选或双击后尝试读取前台应用提供的选中文字，跳过已标记为安全或受保护的控件。它不监听键盘、不模拟复制。Folo 使用 Electron，程序通过 [AXManualAccessibility](https://www.electronjs.org/docs/latest/tutorial/accessibility) 请求该进程提供辅助功能树。浮动按钮只在取得有效文字时出现，点击后才翻译。

### 常见问题

- 右键没有对应服务时，退出并重新打开目标应用，检查「系统设置 → 键盘 → 键盘快捷键 → 服务 → 文本」。
- 个别页面没有提供选区，或只用键盘选中文字时，可继续用右键服务。开启划词后可在菜单栏检查授权和使用范围。
- 语言包可在「系统设置 → 通用 → 语言与地区 → 翻译语言」中管理。
- 卸载时退出应用，将个人应用程序目录中的「选词翻译」移到废纸篓，并在辅助功能设置中移除授权。

### 源码导览

`Sources/SelectionTranslate` 下，`App.swift` 负责系统服务和窗口，`SelectionController.swift` 协调权限、鼠标事件和浮动按钮，`SelectionReader.swift` 读取选区，`SelectionPolicy.swift` 管理触发条件与位置，`TranslateBubble.swift`、`SettingsView.swift` 和 `ResultView.swift` 分别提供浮动按钮、设置和翻译界面，`Text.swift` 处理语言识别与长文本切分。
