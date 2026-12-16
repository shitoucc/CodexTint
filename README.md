# CodexTint

CodexTint 是一款独立开发的 macOS 菜单栏工具，用 Catppuccin Mocha 的 26 种颜色调整 Codex 桌面端的 Markdown 回复。你可以分别设置标题、加粗、行内代码、文件链接、引用文字与边框、列表标记的颜色。调色窗口提供即时预览，偏好保存在本机。

## 下载

从 [GitHub Releases](https://github.com/shitoucc/CodexTint/releases/latest) 下载适用于 Apple 芯片的 macOS 压缩包，解压后将 CodexTint.app 拖入“应用程序”。运行时需要 Node.js 和下方列出的 Codex 安装路径。发布包使用本地临时签名，未经 Apple 公证，macOS 可能阻止首次打开。也可以自行编译。

## 从源码运行

需要 Apple 芯片的 Mac、macOS 14 或更新版本、Xcode 命令行工具和 Node.js。客户端会在 `/opt/homebrew/bin/node` 和 `/usr/local/bin/node` 查找 Node.js。已验证的 Node.js 版本为 26.5.0，无需安装 npm 包。

本版适配的 Codex 桌面端可执行文件位于 `/Applications/ChatGPT.app/Contents/MacOS/ChatGPT`，应用标识为 `com.openai.codex`。桌面端版本和安装位置会影响兼容性。

```sh
git clone https://github.com/shitoucc/CodexTint.git
cd CodexTint
./build.sh
open build/CodexTint.app
```

脚本在本机编译并签名。构建成功后可以把 `build/CodexTint.app` 拖到“应用程序”。

## 使用

1. 在调色窗口选择文字类型，点击色块预览。例如，选择「文件链接」可以单独调整带行号的代码引用。
2. 点「启用增强」。如果 Codex 已打开，先保存工作，在 Codex 中按 ⌘Q。CodexTint 会等待退出并自动重新启动 Codex。等待期间可以取消。
3. 连接成功后，选色会同步到当前窗口。新开窗口或刷新页面后，可从菜单栏调色盘选择「重载样式」。
4. 「恢复原样」会移除本次加载的样式并保留配色偏好。关闭调色窗口后，菜单栏仍可使用。要完全退出，请先退出由 CodexTint 启动的 Codex。

## 原理与隐私

SwiftUI 和 AppKit 负责调色窗口与菜单栏。Node.js 子进程通过启动时创建的 CDP 管道加载临时 CSS，工具无需开放 TCP 调试端口，也无需修改 Codex 安装包或 config.toml。样式限定在助手回复区域，并排除代码块和导航区域。

CDP 具备控制渲染页面的权限，请只运行可信来源的构建。窗口发现会返回标题和 URL，工具按应用 URL 筛选目标，只从页面返回匹配的回复容器数量。工具不提取聊天正文或凭据。应用更新可能改变页面结构，导致部分样式失效。

## 源码与许可

界面与配色逻辑在 [main.swift](main.swift)，管道通信在 [enhancer.mjs](Resources/enhancer.mjs)，样式模板在 [mocha.css](Resources/mocha.css)。[icon.swift](icon.swift) 用于生成图标素材，常规构建直接使用随附图标。

项目采用 [MIT 许可证](LICENSE)。Catppuccin 调色板的版权声明见 [第三方许可](THIRD_PARTY_NOTICES.md)。CodexTint 与 OpenAI 无隶属关系。
