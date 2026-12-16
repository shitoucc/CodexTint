<h1 align="center">CodexTint</h1>

<p align="center">给 Codex 的 Markdown 回复调色。重点、代码和文件链接，各有自己的颜色。</p>

<p align="center">
  <a href="https://github.com/shitoucc/CodexTint/releases/latest"><strong>下载 macOS 版</strong></a>
  &nbsp; · &nbsp; <a href="#快速上手">快速上手</a>
  &nbsp; · &nbsp; <a href="#从源码构建">从源码构建</a>
  &nbsp; · &nbsp; <a href="LICENSE">MIT</a>
</p>

![同一段 Go 示例的着色对比。左侧为基础样式，右侧为淡紫色标题、蓝绿色加粗、桃色行内代码和蓝色文件链接。](https://cdn.jsdelivr.net/gh/shitoucc/CodexTint@fa24e9a/docs/images/compare.png)

[查看对比原图](https://github.com/shitoucc/CodexTint/blob/main/docs/images/compare.png) · [查看客户端原图](https://github.com/shitoucc/CodexTint/blob/main/docs/images/client.png)

上图用同一段示例回复并排渲染。右侧应用了 CodexTint 的 [实际样式](Resources/mocha.css)，加粗用 Sapphire，行内代码用 Peach，文件链接用 Blue。代码块继续沿用 Codex 的语法高亮。

## 在菜单栏里调色

<p align="center">
  <img src="https://cdn.jsdelivr.net/gh/shitoucc/CodexTint@fa24e9a/docs/images/client.png" width="460" alt="CodexTint 的 macOS 调色窗口，正在为加粗文字选择 Sapphire，顶部同步预览效果">
</p>

从 **Catppuccin Mocha** 的 26 种颜色里，分别为各级标题、加粗、行内代码、文件链接、引用文字、引用边框和列表标记选色。窗口上方会即时预览，连接后当前对话也会同步更新。偏好自动保存在本机。

## 快速上手

适用于 **Apple 芯片 · macOS 14 及以上**。启动前请核对以下两项。

| 环境 | 客户端查找的位置 |
| --- | --- |
| Node.js | `/opt/homebrew/bin/node` 或 `/usr/local/bin/node`，已测试 v26.5.0 |
| Codex 桌面端 | `/Applications/ChatGPT.app/Contents/MacOS/ChatGPT`，应用标识为 `com.openai.codex` |

1. 在 [Releases](https://github.com/shitoucc/CodexTint/releases/latest) 下载文件名以 `macOS-arm64.zip` 结尾的安装包。解压后将 CodexTint.app 拖进「应用程序」。
2. 打开 CodexTint，点 **启用增强**。如果 Codex 已经打开，先保存工作，切回 Codex 按 ⌘Q。**等 CodexTint 自动重新打开 Codex**，连接会在启动时建立。
3. 从「调色」选择要修改的文字类型，再点色块。关闭调色窗口后，点击菜单栏的调色盘图标即可重新打开。

> 发布包使用本地临时签名，未经 Apple 公证。macOS 可能阻止首次打开，你也可以从源码构建。

### 常用操作

| 想做什么 | 操作 |
| --- | --- |
| 新开窗口或刷新后重新应用配色 | 在菜单栏点「重载样式」 |
| 暂时关闭着色并保留配色偏好 | 点「恢复原样」 |
| 取消等待 Codex 退出 | 点「取消等待」 |
| 完全退出 | 先退出由 CodexTint 启动的 Codex，再从菜单栏退出 CodexTint |

## 从源码构建

安装 Xcode 命令行工具和 Node.js 后运行以下命令。项目只使用 Node.js 内置模块。

```sh
git clone https://github.com/shitoucc/CodexTint.git
cd CodexTint
./build.sh
open build/CodexTint.app
```

脚本在本机编译并签名。构建成功后可将 `build/CodexTint.app` 拖入「应用程序」。

## 工作原理与隐私

[SwiftUI 和 AppKit 客户端](main.swift) 管理调色窗口与菜单栏。[Node.js 脚本](Resources/enhancer.mjs) 通过启动时建立的 CDP 管道，在助手回复区域加载临时样式。工具无需开放 TCP 调试端口，也无需修改 Codex 安装包或 `config.toml`。Codex 更新后，窗口地址和页面结构的变化可能影响样式匹配。

CDP 具备控制渲染页面的权限，请只运行可信来源的构建。窗口发现时，协议会返回标题和 URL。工具按应用 URL 筛选窗口，从页面只取匹配的回复容器数量，不提取聊天正文或凭据。

## 许可与致谢

项目采用 [MIT 许可证](LICENSE)。配色来自 [Catppuccin Mocha](https://catppuccin.com/palette/)，详见[第三方许可](THIRD_PARTY_NOTICES.md)。[图标生成脚本](icon.swift) 随源码提供。

CodexTint 是独立开发的社区项目，与 OpenAI 无隶属关系。
