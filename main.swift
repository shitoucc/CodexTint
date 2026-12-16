import AppKit
import SwiftUI
import Darwin

let ink = Color(red: 0.81, green: 0.84, blue: 0.96)
let lilac = Color(red: 203/255, green: 187/255, blue: 224/255)
let apricot = Color(red: 217/255, green: 190/255, blue: 169/255)

struct Swatch: Identifiable {
    let id: String
    let hex: String
    init(_ name: String, _ hex: String) { self.id = name; self.hex = hex }
    var rgb: Int { Int(hex, radix: 16)! }
    var color: Color {
        Color(.sRGB, red: Double(rgb >> 16)/255,
              green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
    }
}
let palette: [Swatch] = [
    Swatch("Rosewater","F5E0DC"), Swatch("Flamingo","F2CDCD"), Swatch("Pink","F5C2E7"),
    Swatch("Mauve","CBA6F7"), Swatch("Red","F38BA8"), Swatch("Maroon","EBA0AC"),
    Swatch("Peach","FAB387"), Swatch("Yellow","F9E2AF"), Swatch("Green","A6E3A1"),
    Swatch("Teal","94E2D5"), Swatch("Sky","89DCEB"), Swatch("Sapphire","74C7EC"),
    Swatch("Blue","89B4FA"), Swatch("Lavender","B4BEFE"), Swatch("Text","CDD6F4"),
    Swatch("Subtext 1","BAC2DE"), Swatch("Subtext 0","A6ADC8"), Swatch("Overlay 2","9399B2"),
    Swatch("Overlay 1","7F849C"), Swatch("Overlay 0","6C7086"), Swatch("Surface 2","585B70"),
    Swatch("Surface 1","45475A"), Swatch("Surface 0","313244"), Swatch("Base","1E1E2E"),
    Swatch("Mantle","181825"), Swatch("Crust","11111B")
]
enum Role: String, CaseIterable, Identifiable {
    case bold, code, fileLink, h1, h2, h3, h4, quote, border, marker
    var id: Self { self }
    var label: String {
        switch self {
        case .fileLink: return "文件链接"; case .bold: return "加粗"; case .code: return "行内代码"; case .h1: return "一级标题"
        case .h2: return "二级标题"; case .h3: return "三级标题"; case .h4: return "四至六级标题"
        case .quote: return "引用文字"; case .border: return "引用边框"; case .marker: return "列表标记"
        }
    }
    var initial: String {
        switch self {
        case .bold,.h2: return "Lavender"; case .code: return "Rosewater"; case .h1: return "Mauve"
        case .h3,.border,.fileLink: return "Blue"; case .h4,.marker: return "Teal"; case .quote: return "Subtext 1"
        }
    }
}

final class Session: ObservableObject {
    @Published var connected = false
    @Published var busy = false
    @Published var active = false
    @Published var message = "准备就绪"
    private var process: Process?
    private var input: FileHandle?
    var running: Bool { process?.isRunning == true }

    @Published private(set) var choices = UserDefaults.standard.dictionary(forKey: "mocha.colors") as? [String: String] ?? [:]
    private var cssFile: URL?
    private var pendingReload = false
    func swatch(_ role: Role) -> Swatch {
        let name = choices[role.rawValue] ?? role.initial
        return palette.first { $0.id == name } ?? palette.first { $0.id == role.initial }!
    }
    func choose(_ value: Swatch, for role: Role) {
        choices[role.rawValue] = value.id
        UserDefaults.standard.set(choices, forKey: "mocha.colors")
        guard let cssFile else { return }
        do { try writeCSS(cssFile) } catch { message = "配色写入失败"; return }
        if busy { pendingReload = true }
        else if active { send("reload") }
    }
    private func writeCSS(_ url: URL) throws {
        let template = Bundle.main.url(forResource: "mocha", withExtension: "css")!
        var css = try String(contentsOf: template, encoding: .utf8)
        for role in Role.allCases {
            css = css.replacingOccurrences(of: "{{" + role.rawValue + "}}", with: "#" + swatch(role).hex)
        }
        try css.write(to: url, atomically: true, encoding: .utf8)
    }

    @Published private(set) var waiting = false
    private var waitTimer: Timer?
    private func codexIsOpen() -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex")
            .contains { !$0.isTerminated }
    }
    func cancelWait() {
        waitTimer?.invalidate()
        waitTimer = nil
        waiting = false
        message = "已取消等待"
    }
    private func waitForExit() {
        guard !waiting else { return }
        waiting = true
        message = "等待退出 Codex。请切到 Codex 按 ⌘Q，CodexTint会自动重新打开它。"
        waitTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, !self.codexIsOpen(), self.process == nil else { return }
            self.cancelWait()
            self.start()
        }
    }
    func start() {
        if codexIsOpen() && !running { waitForExit(); return }
        guard !busy && !running else { return }
        let paths = ["/opt/homebrew/bin/node", "/usr/local/bin/node"]
        guard let node = paths.first(where: FileManager.default.isExecutableFile(atPath:)),
              let script = Bundle.main.url(forResource: "enhancer", withExtension: "mjs") else {
            message = "未找到 Node.js 或内置增强工具"; return
        }
        let child = Process(), commands = Pipe(), output = Pipe()
        child.executableURL = URL(fileURLWithPath: node)
        child.arguments = [script.path, "enable"]
        child.standardInput = commands
        child.standardOutput = output
        child.standardError = output
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("modu-" + UUID().uuidString + ".css")
        var env = ProcessInfo.processInfo.environment
        env["MODU_CSS_FILE"] = file.path
        child.environment = env
        do { try writeCSS(file); try child.run(); cssFile = file } catch { try? FileManager.default.removeItem(at: file); message = "启动失败：" + error.localizedDescription; return }
        process = child
        input = commands.fileHandleForWriting
        busy = true
        message = "正在连接 Codex…"
        output.fileHandleForWriting.closeFile()
        DispatchQueue.global(qos: .utility).async {
            var buffer = Data()
            let reader = output.fileHandleForReading
            while true {
                let part = reader.availableData
                if part.isEmpty { break }
                buffer.append(part)
                while let end = buffer.firstIndex(of: 10) {
                    let line = String(decoding: buffer[..<end], as: UTF8.self)
                    buffer.removeSubrange(...end)
                    DispatchQueue.main.async { self.receive(line) }
                }
            }
            child.waitUntilExit()
            DispatchQueue.main.async {
                self.connected = false
                self.active = false
                self.busy = false
                try? FileManager.default.removeItem(at: file)
                self.cssFile = nil
                self.pendingReload = false
                self.input = nil
                self.process = nil
                if child.terminationStatus == 0 { self.message = "本次连接已结束" }
            }
        }
    }

    private func receive(_ line: String) {
        if line.hasPrefix("请保持终端") { return }
        busy = false
        if line.contains("Codex 正在运行") {
            waitForExit()
        } else if line.hasPrefix("尚未找到") {
            connected = true
            message = "打开 Codex 对话后，点击重载"
        } else if ["enable 完成", "reload 完成", "restore 完成"].contains(where: line.hasPrefix) {
            connected = true
            active = !line.hasPrefix("restore")
            if !active { message = "已恢复原样" }
            else if line.hasSuffix("assistant 标记数 0") { message = "样式已加载，等待打开对话" }
            else { message = "样式已加载" }
            if pendingReload {
                pendingReload = false
                if active { send("reload") }
            }
        } else { message = line.replacingOccurrences(of: "；可重试当前命令。", with: "，可重试。") }
    }

    func send(_ command: String) {
        guard connected, !busy, let input else { return }
        do {
            try input.write(contentsOf: Data((command + "\n").utf8))
            busy = true
            message = "正在应用…"
        } catch { message = "连接已结束，请重新启用"; connected = false; busy = false }
    }
}

struct Panel: View {
    @ObservedObject var session: Session
    @State private var role: Role = .bold
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "text.alignleft").font(.system(size: 23, weight: .medium)).foregroundStyle(lilac)
                VStack(alignment: .leading, spacing: 3) {
                    Text("CodexTint").font(.system(size: 24, weight: .semibold))
                    Text("Codex Markdown").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 7) {
                    Circle().fill(lilac).frame(width: 7, height: 7)
                    Text("Catppuccin Mocha").font(.system(size: 12))
                }.foregroundStyle(.secondary)
            }
            Spacer().frame(height: 28)
            VStack(alignment: .leading, spacing: 15) {
                Text([Role.h1,.h2,.h3,.h4].contains(role) ? role.label : "阅读预览").font(.system(size: 21, weight: .semibold)).foregroundStyle(session.swatch([Role.h1,.h2,.h3,.h4].contains(role) ? role : .h2).color)
                (Text("一段正文里，") + Text("值得留意的细节").bold().foregroundColor(session.swatch(.bold).color) + Text("可以一眼找到。"))
                    .font(.system(size: 15)).foregroundStyle(ink)
                HStack(spacing: 5) {
                    Text("行内代码")
                    Text("user_id").font(.system(size: 13, design: .monospaced)).foregroundStyle(session.swatch(.code).color)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
                    Text("嵌在句子里。")
                }.font(.system(size: 15)).foregroundStyle(ink)
                HStack(spacing: 12) {
                    Capsule().fill(session.swatch(.border).color).frame(width: 3)
                    Text("引用单独成段。").font(.system(size: 14)).foregroundStyle(session.swatch(.quote).color)
                }.frame(height: 23)
                HStack(spacing: 8) {
                    Text("1.").foregroundStyle(session.swatch(.marker).color)
                    Text("查看调用位置").foregroundStyle(ink)
                    (Text(Image(systemName: "chevron.left.forwardslash.chevron.right")) + Text(" main.go (line 57)"))
                        .foregroundStyle(session.swatch(.fileLink).color)
                }.font(.system(size: 14))
            }.frame(maxWidth: .infinity, alignment: .leading).padding(24)
                .background(Color(red: 30/255, green: 30/255, blue: 46/255), in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Picker("调色", selection: $role) {
                        ForEach(Role.allCases) { item in Text(item.label).tag(item) }
                    }.fixedSize()
                    Spacer()
                    Text(session.swatch(role).id + "  ·  #" + session.swatch(role).hex)
                        .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 13), spacing: 7) {
                    ForEach(palette) { swatch in
                        Button {
                            session.choose(swatch, for: role)
                        } label: {
                            ZStack {
                                Circle().fill(swatch.color)
                                Circle().strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                                if session.swatch(role).id == swatch.id {
                                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                                        .foregroundStyle((swatch.rgb >> 16) > 144 ? .black : .white)
                                }
                            }.frame(width: 22, height: 22).frame(maxWidth: .infinity)
                        }.buttonStyle(.plain).accessibilityLabel(swatch.id)
                            .accessibilityValue(session.swatch(role).id == swatch.id ? "已选" : "")
                            .help(swatch.id + " · #" + swatch.hex)
                    }
                }
            }.padding(.top, 20)
            HStack(spacing: 8) {
                Circle().fill(session.active ? Color.green : Color.secondary.opacity(0.5)).frame(width: 6, height: 6)
                Text(session.message).font(.system(size: 12)).foregroundStyle(.secondary).textSelection(.enabled)
            }.frame(height: 44)
            HStack {
                Button("恢复原样") { session.send("restore") }.disabled(!session.connected || !session.active || session.busy)
                Spacer()
                Button(session.waiting ? "取消等待" : session.active ? "重载样式" : "启用增强") {
                    if session.waiting { session.cancelWait() }
                    else if session.connected { session.send(session.active ? "reload" : "enable") }
                    else { session.start() }
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.40, green: 0.35, blue: 0.53)).disabled(session.busy)
            }.controlSize(.large)
        }.padding(28).frame(width: 490)
    }
}

final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let session = Session()
    var window: NSWindow!
    private var statusItem: NSStatusItem!
    private let statusMenu = NSMenu()

    private func installStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = NSImage(systemSymbolName: "paintpalette", accessibilityDescription: "CodexTint")
        icon?.isTemplate = true
        statusItem.button?.image = icon
        statusItem.button?.toolTip = "CodexTint"
        statusMenu.delegate = self
        statusMenu.autoenablesItems = false
        statusItem.menu = statusMenu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === statusMenu else { return }
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, enabled: Bool = true) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.isEnabled = enabled
        }
        add("打开调色窗口", #selector(showPanel))
        menu.addItem(.separator())
        add(session.waiting ? "取消等待" : session.active ? "重载样式" : "启用增强",
            #selector(applyOrCancel), enabled: !session.busy)
        add("恢复原样", #selector(restore), enabled: session.connected && session.active && !session.busy)
        menu.addItem(.separator())
        add("退出 CodexTint", #selector(quit))
    }

    @objc func showPanel() {
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    @objc private func applyOrCancel() {
        if session.waiting { session.cancelWait() }
        else if session.connected { session.send(session.active ? "reload" : "enable") }
        else { showPanel(); session.start() }
    }
    @objc private func restore() { session.send("restore") }
    @objc private func quit() { NSApp.terminate(nil) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let item = NSMenuItem()
        menu.addItem(item)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "退出 CodexTint", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = appMenu
        NSApp.mainMenu = menu
        window = NSWindow(contentViewController: NSHostingController(rootView: Panel(session: session)))
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.title = "CodexTint"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        installStatusItem()
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if CommandLine.arguments.contains("--enable") { session.start() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel(); return true
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if session.running {
            let alert = NSAlert()
            alert.messageText = "Codex 会话仍在运行"
            alert.informativeText = "请先保存工作并退出由 CodexTint启动的 Codex，再退出 CodexTint。关闭CodexTint窗口可以让它继续在后台运行。"
            alert.addButton(withTitle: "知道了")
            alert.runModal()
            return .terminateCancel
        }
        return .terminateNow
    }
}

signal(SIGPIPE, SIG_IGN)
let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
