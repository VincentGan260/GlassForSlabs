import SwiftUI

struct ModuleDetailView: View {
    @EnvironmentObject private var state: AppState
    let module: AppModule
    @State private var option = 0
    @State private var showFullLog = false
    @State private var isOn = false
    @State private var xhsMode = 1
    @State private var showXHSConfirm = false

    private var stateKey: String { "ZBEnabled_\(module.id)" }

    private var outcome: OperationOutcome? { state.outcomes[module.id] }
    private var running: Bool { state.isRunning(module) }
    private var logText: String { state.logs[module.id] ?? "" }

    var body: some View {
        Form {
            if module.kind == .tiktok {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("暂时不生效", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.orange)
                            .accessibilityLabel("提示：TikTok 液态玻璃暂时不生效")
                        Text("TikTok 的液态玻璃写入暂未启用；当前仅保留只读检查入口，不会写入或复制任何文件。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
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
                .disabled(running || module.kind == .tiktok)
                Button {
                    state.run(module, action: .inspect, option: option)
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
                        Text("开启前请务必断网（飞行模式或关闭 Wi‑Fi 与蜂窝数据）并彻底退出小红书；写入后先断网启动小红书确认玻璃出现，再恢复网络，否则联网同步很容易把配置覆盖回去。")
                            .foregroundStyle(.orange)
                        Text("写入前会校验最近运行版本与配置是否仍在变化；不锁定配置文件以确保小红书能正常加载 MMKV。")
                    case .qq: Text("QQ 9.3.95 需要 iOS 27 或更高版本，不支持 SE 机型。")
                    case .dp: Text("开启后会锁定配置文件，还原时解锁。")
                    case .wechat: Text("开启后会锁定当前账号的缓存，还原时解锁。")
                    case .wecom: Text("关闭时追加关闭值，保留企业微信后来追加的配置条目；原始备份保存在本 App 内。")
                    case .jd: Text("开启后会锁定灰度配置文件。")
                    case .x: Text("各账号单独设置，切换账号后请重新检查。")
                    case .tiktok: Text("当前版本只读检查，不会修改 TikTok 配置；如未找到配置，请先启动 TikTok，再退出并点“检查当前状态”。")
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
        .onChange(of: option) { _, _ in
            state.run(module, action: .inspect, option: option)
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
        let selectedOption = module.kind == .xhs && on ? xhsMode : option
        let prev = isOn
        isOn = on
        state.setToggle(module, on: on, option: selectedOption) { ok in
            if ok {
                UserDefaults.standard.set(on, forKey: stateKey)
            } else {
                isOn = prev
            }
        }
    }
}
