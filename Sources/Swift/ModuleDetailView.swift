import SwiftUI

struct ModuleDetailView: View {
    @EnvironmentObject private var state: AppState
    let module: AppModule
    @State private var option = 0
    @State private var showFullLog = false
    @State private var isOn = false
    @State private var xhsMode = 1
    @State private var showXHSConfirm = false
    @State private var selectedAccount = ""

    private var stateKey: String { "ZBEnabled_\(module.id)" }
    private var moduleInfo: [String: Any] { state.moduleInfo[module.id] ?? [:] }
    /// 支持按账号选择的模块（Instagram / X）。
    private var supportsAccountSelection: Bool { module.kind == .instagram || module.kind == .x }
    private var accounts: [[String: Any]] { moduleInfo["accounts"] as? [[String: Any]] ?? [] }
    private var effectiveAccount: String {
        if !selectedAccount.isEmpty { return selectedAccount }
        return moduleInfo["selectedAccount"] as? String ?? ""
    }
    private var currentAccount: [String: Any]? {
        accounts.first { ($0["id"] as? String) == effectiveAccount }
    }
    private var accountBinding: Binding<String> {
        Binding(get: { effectiveAccount }, set: { newValue in
            selectedAccount = newValue
            state.run(module, action: .inspect, option: option, account: newValue)
        })
    }
    private var operationAccount: String? {
        supportsAccountSelection ? effectiveAccount : nil
    }
    private var xAccountNeedsCompletion: Bool {
        guard module.kind == .x, let account = currentAccount,
              account["enabled"] as? Bool == true else { return false }
        let configurationReady = account["configurationReady"] as? Bool ?? true
        let localSettingsReady = account["localSettingsReady"] as? Bool ?? true
        return !configurationReady || !localSettingsReady
    }
    private var xAccountNeedsConfiguration: Bool {
        guard module.kind == .x else { return false }
        return currentAccount?["configurationReady"] as? Bool == false
    }

    private var outcome: OperationOutcome? { state.outcomes[module.id] }
    private var running: Bool { state.isRunning(module) }
    private var logText: String { state.logs[module.id] ?? "" }

    var body: some View {
        Form {
            if module.kind == .xhs {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("开启前必须断网并退出小红书", systemImage: "airplane.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.orange)
                        Text("1. 从后台彻底划掉小红书\n2. 打开飞行模式（或关闭 Wi‑Fi 与蜂窝数据）\n3. 回到本页开启\n4. 保持断网打开小红书，确认玻璃出现后再恢复网络")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("仅支持 iOS 27.1 及以上系统；效果可能比较容易掉，失效后重新开启一次即可。")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 2)
                }
            }
            Section {
                HStack(spacing: 14) {
                    ModuleIcon(module: module, size: 48)
                    Text("请先完全退出\(module.title)，设置后再重新打开。")
                        .font(.subheadline)
                }
                optionCard
                if module.kind == .spotify {
                    Toggle("注入 RC 底栏开关（实验）", isOn: Binding(
                        get: { isOn },
                        set: { newValue in setSwitch(newValue) }
                    ))
                    .disabled(running)
                } else {
                    Toggle("液态玻璃", isOn: Binding(
                        get: { isOn },
                        set: { newValue in setSwitch(newValue) }
                    ))
                    .disabled(running)
                }
                if xAccountNeedsCompletion {
                    Button {
                        state.run(module, action: .enable, option: option, account: effectiveAccount)
                    } label: {
                        Label(xAccountNeedsConfiguration ? "补齐液态玻璃配置" : "同步启动设置", systemImage: "sparkles")
                    }
                    .disabled(running)
                }
                Button {
                    state.run(module, action: .inspect, option: option, account: operationAccount)
                } label: {
                    Label(module.kind == .spotify ? "抓取容器并搜索" : "检查当前状态",
                          systemImage: module.kind == .spotify ? "doc.text.magnifyingglass" : "magnifyingglass")
                }
                .disabled(running)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("关闭时优先恢复原始设置。")
                    switch module.kind {
                    case .xhs:
                        Text(xhsMode == 1
                            ? "直板优化版保留首页、底栏、消息、我的和直播的玻璃效果，笔记、搜索和视频使用直板布局。"
                            : "全局版开启所有已识别的玻璃效果。")
                        if isOn { Text("更改模式后，关闭再开启才会生效。") }
                        Text("仅支持 iOS 27.1 及以上系统。效果可能比较容易掉，失效后重新开启一次即可。")
                            .foregroundStyle(.orange)
                        Text("开启前请务必断网（飞行模式或关闭 Wi‑Fi 与蜂窝数据）并彻底退出小红书；写入后先断网启动小红书确认玻璃出现，再恢复网络，否则联网同步很容易把配置覆盖回去。")
                            .foregroundStyle(.orange)
                        Text("写入前会确认最近运行版本和配置正常；不会锁定文件，避免小红书无法加载配置。")
                    case .qq: Text("QQ 9.3.95 需要 iOS 27 或更高版本，不支持 SE 机型。")
                    case .dp: Text("开启后会锁定配置文件，还原时解锁。")
                    case .wechat: Text("开启后会锁定当前账号的缓存，还原时解锁。")
                    case .wecom: Text("关闭时追加关闭值，保留企业微信后来追加的配置条目；原始备份保存在本 App 内。")
                    case .jd: Text("开启后会锁定灰度配置文件。")
                    case .x:
                        Text("每个账号单独设置；为其他账号预设后，切换到该账号，再回本页检查并补齐本地设置。")
                        Text("官方高光入口已开放；Highlight selected tab 默认关闭，可在 X 的“设置和隐私 → 外观”中开启。")
                    case .tiktok:
                        Text("写入会同步更新 TikTok 的底栏配置、启动快照、settings 缓存与有效辅助缓存；请先从后台完全退出 TikTok，完成后重新打开。")
                    case .facebook:
                        Text("作用于当前安装的全部账号；带 Home 键设备仍受 Facebook 自身设备判断限制。")
                    case .instagram:
                        Text("每个账号单独设置，先在详情页选择账号，再选择样式并开启；默认系统原生样式 2。更改样式后需关闭再开启才会生效。")
                        Text("本地覆盖优先于服务端缓存；恢复只还原当前账号首次操作前的底栏覆盖。")
                    case .messenger:
                        Text("自动读取 Messenger 全部 adminMc 参数映射，在所有实验组（含 mios_liquid_glass、fds_ios_liquid_glass 等）中查找液态玻璃底栏开关并连同参数 176 一起写入；若当前版本映射不含相关开关则只调整交互。")
                        Text("Messenger 的悬浮底栏本身为客户端自绘视图，外观仍由 Messenger 客户端决定。")
                        Text("作用于当前安装的全部账号；请先完全退出 Messenger 再操作，完成后重新打开。")
                    case .youtube:
                        Text("仅影响播放器控制栏、迷你播放器等毛玻璃组件；首页底部导航为自绘底栏，不受该开关影响。")
                    case .spotify:
                        Text("「抓取容器并搜索」只读扫描 Spotify 容器，结果导出到本 App 的 Documents/SpotifyProbe/。")
                        Text("「注入 RC 底栏开关」会先备份，再向 remote-config 的 GranularConfiguration、PersistentCache properties.bin、NSURLCache 缓存响应和偏好 plist 写入 ios-navigationui-tabbar-impl.is_liquid_glass_tab_bar_enabled=true；关闭时按备份还原原文件。")
                        Text("请先完全退出 Spotify，操作完成后重新打开验证；若 Spotify 联网后重新拉取 RC 可能覆盖本地注入。")
                    case .tencentvideo:
                        Text("警告：界面适配存在较多问题，会把整机识别为折叠屏 iPhone，导航、首页、搜索、播放器等多个页面可能出现布局错乱或功能异常，请谨慎开启。")
                            .foregroundStyle(.orange)
                        Text("需要 iOS 26 及以上；开启前彻底退出腾讯视频，写入后重新打开才生效，出现异常时关闭开关即可还原。")
                        Text("开启时会锁定偏好文件防止被写回，锁定期间腾讯视频其他设置可能无法保存；关闭/还原时自动解锁。")
                    default: EmptyView()
                    }
                }
            }

            if let outcome {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label {
                            Text(outcome.ok ? "操作成功" : "操作未完成").font(.headline)
                        } icon: {
                            Image(systemName: outcome.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(outcome.ok ? Color.green : Color.orange)
                        }
                        Text(outcome.message).font(.subheadline).textSelection(.enabled)
                        Text(outcome.date, style: .time).font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                DisclosureGroup("配置说明") {
                    Text(module.detail)
                    ForEach(Array(module.notes.enumerated()), id: \.offset) { _, note in
                        Text(note).foregroundStyle(.secondary)
                    }
                }
                if !logText.isEmpty || outcome != nil {
                    DisclosureGroup("操作日志") {
                        if logText.count > 600 {
                            Button(showFullLog ? "收起" : "展开全部") {
                                withAnimation(.easeInOut(duration: 0.2)) { showFullLog.toggle() }
                            }
                        }
                        let shown = (showFullLog || logText.count <= 1800) ? logText : String(logText.suffix(1800))
                        Text(shown.isEmpty ? "（无日志）" : shown)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        .alert("请先断网并完全退出小红书", isPresented: $showXHSConfirm) {
            Button("取消", role: .cancel) {}
            Button("已断网并退出，继续开启") { performSwitch(true) }
        } message: {
            Text("请确认：已从后台彻底划掉小红书，并已打开飞行模式或关闭 Wi‑Fi 与蜂窝数据。\n\n写入后请保持断网打开小红书，确认玻璃效果出现后再恢复网络；联网状态开启容易被小红书服务端配置覆盖。")
        }
        .navigationTitle(module.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            isOn = state.enabledStates[module.id] ?? UserDefaults.standard.bool(forKey: stateKey)
            state.run(module, action: .inspect, option: option)
        }
        .onChange(of: state.enabledStates[module.id]) { _, newValue in
            if let newValue { isOn = newValue }
        }
        .onChange(of: (state.moduleInfo[module.id]?["selectedAccount"] as? String)) { _, newValue in
            if supportsAccountSelection, let newValue, !newValue.isEmpty,
               !accounts.contains(where: { ($0["id"] as? String) == selectedAccount }) {
                selectedAccount = newValue
            }
        }
        .onChange(of: option) { _, _ in
            state.run(module, action: .inspect, option: option, account: operationAccount)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if running {
                    ProgressView()
                }
            }
        }
    }

    @ViewBuilder
    private var optionCard: some View {
        if module.kind == .xhs {
            Picker(isOn ? "下次开启模式" : "开启模式", selection: $xhsMode) {
                Text("直板优化版（推荐）").tag(1)
                Text("全局版").tag(0)
            }
            .pickerStyle(.menu)
            .disabled(running)
        }
        if supportsAccountSelection && !accounts.isEmpty {
            Picker("账号", selection: accountBinding) {
                ForEach(accounts.indices, id: \.self) { index in
                    let id = accounts[index]["id"] as? String ?? ""
                    let stateText = accounts[index]["stateText"] as? String ?? ""
                    Text(id.isEmpty ? "未知账号" : "账号 \(id) · \(stateText)").tag(id)
                }
            }
            .pickerStyle(.menu)
            .disabled(running)
        }
        if module.kind == .instagram {
            Picker(isOn ? "下次开启样式" : "开启样式", selection: $option) {
                Text("系统原生 · 样式 2（推荐）").tag(0)
                Text("Instagram · 样式 1").tag(1)
            }
            .pickerStyle(.menu)
            .disabled(running)
        }
    }

    private func setSwitch(_ on: Bool) {
        guard !running else { return }
        if on && module.kind == .xhs && !isOn {
            showXHSConfirm = true
            return
        }
        performSwitch(on)
    }

    private func performSwitch(_ on: Bool) {
        guard !running else { return }
        let selectedOption: Int
        if module.kind == .xhs && on { selectedOption = xhsMode } else { selectedOption = option }
        let account = operationAccount
        let prev = isOn
        isOn = on
        state.setToggle(module, on: on, option: selectedOption, account: account) { ok in
            if ok {
                UserDefaults.standard.set(on, forKey: stateKey)
            } else {
                isOn = prev
            }
        }
    }
}
