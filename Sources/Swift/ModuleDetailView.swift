import SwiftUI

struct ModuleDetailView: View {
    @EnvironmentObject private var state: AppState
    let module: AppModule
    @State private var option = 0
    @State private var showFullLog = false
    @State private var isOn = false
    @State private var xhsMode = 1
    @State private var showXHSConfirm = false
    @State private var igAccount = ""

    private var stateKey: String { "ZBEnabled_\(module.id)" }
    private var moduleInfo: [String: Any] { state.moduleInfo[module.id] ?? [:] }
    private var igAccounts: [[String: Any]] { moduleInfo["accounts"] as? [[String: Any]] ?? [] }
    private var effectiveIGAccount: String {
        if !igAccount.isEmpty { return igAccount }
        return moduleInfo["selectedAccount"] as? String ?? ""
    }
    private var igAccountBinding: Binding<String> {
        Binding(get: { effectiveIGAccount }, set: { newValue in
            igAccount = newValue
            state.run(module, action: .inspect, option: option, account: newValue)
        })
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
                Toggle("液态玻璃", isOn: Binding(
                    get: { isOn },
                    set: { newValue in setSwitch(newValue) }
                ))
                .disabled(running)
                Button {
                    state.run(module, action: .inspect, option: option,
                              account: module.kind == .instagram ? effectiveIGAccount : nil)
                } label: {
                    Label("检查当前状态", systemImage: "magnifyingglass")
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
                    case .x: Text("各账号单独设置，切换账号后请重新检查。")
                    case .tiktok:
                        Text("写入会同步更新 TikTok 的底栏配置、启动快照、settings 缓存与有效辅助缓存；请先从后台完全退出 TikTok，完成后重新打开。")
                    case .facebook:
                        Text("作用于当前安装的全部账号；带 Home 键设备仍受 Facebook 自身设备判断限制。")
                    case .instagram:
                        Text("每个账号单独设置，先在详情页选择账号，再选择样式并开启；默认系统原生样式 2。更改样式后需关闭再开启才会生效。")
                        Text("本地覆盖优先于服务端缓存；恢复只还原当前账号首次操作前的底栏覆盖。")
                    case .youtube:
                        Text("仅影响播放器控制栏、迷你播放器等毛玻璃组件；首页底部导航为自绘底栏，不受该开关影响。")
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
            if module.kind == .instagram, let newValue, !newValue.isEmpty,
               !igAccounts.contains(where: { ($0["id"] as? String) == igAccount }) {
                igAccount = newValue
            }
        }
        .onChange(of: option) { _, _ in
            state.run(module, action: .inspect, option: option,
                      account: module.kind == .instagram ? effectiveIGAccount : nil)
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
        if module.kind == .instagram {
            if !igAccounts.isEmpty {
                Picker("账号", selection: igAccountBinding) {
                    ForEach(igAccounts.indices, id: \.self) { index in
                        let id = igAccounts[index]["id"] as? String ?? ""
                        let stateText = igAccounts[index]["stateText"] as? String ?? ""
                        Text(id.isEmpty ? "未知账号" : "账号 \(id) · \(stateText)").tag(id)
                    }
                }
                .pickerStyle(.menu)
                .disabled(running)
            }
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
        let account = module.kind == .instagram ? effectiveIGAccount : nil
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
