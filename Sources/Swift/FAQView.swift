import SwiftUI
import UIKit

// MARK: - 模型

private enum CheckLevel {
    case ok, warn, fail, info
}

private struct LiveCheck: Identifiable {
    let id: String
    let title: String
    let value: String
    let detail: String
    let level: CheckLevel
}

private struct ChecklistItem: Identifiable {
    let id: String
    let index: String
    let title: String
    let how: String
}

private struct ChecklistGroup: Identifiable {
    let id: String
    let title: String
    let items: [ChecklistItem]
}

private struct FAQEntry: Identifiable {
    let id: String
    let symptom: String
    let fix: String
}

// MARK: - 静态内容

private enum FAQContent {
    static let expectedBundleID = "com.vct.glassforslabs"

    static let checklist: [ChecklistGroup] = [
        ChecklistGroup(id: "install", title: "安装时", items: [
            ChecklistItem(
                id: "c1", index: "1", title: "Bundle ID 按证书选择",
                how: "默认保持 \(expectedBundleID)；使用共享证书导致无法访问时，改成证书对应的包名。"
            ),
            ChecklistItem(
                id: "c2", index: "2", title: "不要添加额外权限",
                how: "重签时保持默认留空，不要额外勾选权限选项。"
            ),
            ChecklistItem(
                id: "c3", index: "3", title: "使用重签后的 IPA 安装",
                how: "用 SideStore、LiveContainer 或证书工具重新签名后再安装。仅支持 iPhone 和 iOS 26.0 以上系统。"
            )
        ]),
        ChecklistGroup(id: "use", title: "使用时", items: [
            ChecklistItem(
                id: "c4", index: "4", title: "打开 iCloud 云盘",
                how: "设置 → Apple 账户 → iCloud → iCloud 云盘，然后打开一次「文件」App。"
            ),
            ChecklistItem(
                id: "c5", index: "5", title: "先打开一次目标应用",
                how: "打开并登录，进入首页后再完全退出。"
            ),
            ChecklistItem(
                id: "c6", index: "6", title: "操作前完全退出目标应用",
                how: "从多任务界面上滑关闭，设置完成后再重新打开。"
            ),
            ChecklistItem(
                id: "c7", index: "7", title: "还原前不要卸载本工具",
                how: "需要卸载或换签名时，先在 关于 → 备份与恢复 里开启 iCloud 云盘镜像或导出备份包。"
            )
        ])
    ]

    static let errors: [FAQEntry] = [
        FAQEntry(
            id: "e1",
            symptom: "打开后白屏、黑屏或闪退",
            fix: "检查是否添加了额外权限；用官方 IPA、权限留空重新签名安装。使用共享证书打不开时，把 Bundle ID 改成证书对应的包名再安装。"
        ),
        FAQEntry(
            id: "e2",
            symptom: "提示未找到数据目录或配置",
            fix: "先打开目标应用登录进首页，完全退出后再点「检查当前状态」。"
        ),
        FAQEntry(
            id: "e3",
            symptom: "显示未连接或一直转圈",
            fix: "确认已开启 iCloud 云盘并打开一次「文件」App，稍等几秒再点「重新检测」；仍不行就重启手机。使用共享证书时，把 Bundle ID 改成证书对应的包名重新安装。"
        ),
        FAQEntry(
            id: "e4",
            symptom: "开启成功但界面没变化",
            fix: "确认操作前已完全退出目标应用、账号和页面正确；小红书仅支持 iOS 27.1 及以上系统，先选直板优化版并断网开启，效果掉了重新开启即可。"
        ),
        FAQEntry(
            id: "e5",
            symptom: "还原失败或找不到备份",
            fix: "还原前不要卸载本工具；可在 关于 → 备份与恢复 开启 iCloud 云盘镜像或导出备份包。"
        ),
        FAQEntry(
            id: "e6",
            symptom: "其它问题",
            fix: "先复现一次，再点下方「导出错误报告」，把文件发给作者。"
        )
    ]
}

// MARK: - 检测逻辑

private enum FAQLogic {
    static func liveChecks(
        systemName: String,
        systemVersion: String,
        major: Int,
        minor: Int,
        machine: String,
        isPhone: Bool,
        bundleID: String,
        groups: [String],
        availableGroup: String?,
        xpcOK: Bool,
        carrierOK: Bool,
        preferWorseQuery: Bool,
        probe: NSDictionary?
    ) -> [LiveCheck] {
        var out: [LiveCheck] = []
        let versionText = "\(systemName) \(systemVersion)"

        // 1. 系统版本
        if major < 26 {
            out.append(LiveCheck(id: "os", title: "系统版本", value: versionText,
                                 detail: "需要 iOS 26.0 或更高版本。", level: .fail))
        } else if major > 27 || (major == 27 && minor > 3) {
            out.append(LiveCheck(id: "os", title: "系统版本", value: versionText,
                                 detail: "系统版本较新，可能会开启失败；若失败请等待后续适配。", level: .warn))
        } else {
            out.append(LiveCheck(id: "os", title: "系统版本", value: versionText,
                                 detail: "满足要求。", level: .ok))
        }

        // 2. 设备
        if isPhone && machine.hasPrefix("iPhone") {
            out.append(LiveCheck(id: "device", title: "设备", value: "iPhone",
                                 detail: "满足要求。", level: .ok))
        } else {
            out.append(LiveCheck(id: "device", title: "设备", value: machine.isEmpty ? "未知" : machine,
                                 detail: "仅支持 iPhone。", level: .fail))
        }

        // 3. Bundle ID：默认保持官方包名；共享证书导致无法访问时改成证书对应的包名。
        if bundleID == FAQContent.expectedBundleID {
            out.append(LiveCheck(id: "bundle", title: "Bundle ID", value: bundleID,
                                 detail: "默认值；若使用共享证书导致无法访问，可改成证书对应的包名。", level: .ok))
        } else {
            out.append(LiveCheck(id: "bundle", title: "Bundle ID",
                                 value: bundleID.isEmpty ? "未知" : bundleID,
                                 detail: "已自定义 Bundle ID：使用共享证书时保持与证书一致即可；改包名会更换容器，旧备份可能看不到。",
                                 level: .info))
        }

        // 4. 安装权限
        if groups.isEmpty || availableGroup != nil {
            out.append(LiveCheck(id: "sign", title: "安装权限", value: "正常",
                                 detail: "重签时保持默认即可，不要添加额外权限。", level: .ok))
        } else {
            out.append(LiveCheck(id: "sign", title: "安装权限", value: "需重签",
                                 detail: "签名里的额外权限不可用：请重新签名，保持权限默认留空。", level: .warn))
        }

        // 5. 访问状态
        if preferWorseQuery {
            let ok = (probe?["ok"] as? NSNumber)?.boolValue ?? false
            out.append(LiveCheck(id: "route", title: "访问状态",
                                 value: ok ? "正常" : "不可用",
                                 detail: ok ? "当前使用备用方式，可以继续操作。"
                                            : "请到 关于 → 沙盒 改回默认方式，然后重新打开本工具。",
                                 level: ok ? .ok : .fail))
        } else if xpcOK && carrierOK {
            out.append(LiveCheck(id: "route", title: "访问状态", value: "正常",
                                 detail: "可以继续操作。", level: .ok))
        } else if xpcOK && !carrierOK {
            out.append(LiveCheck(id: "route", title: "访问状态", value: "需检查",
                                 detail: "请开启 iCloud 云盘（设置 → Apple 账户 → iCloud → iCloud 云盘），打开一次「文件」App，再点重新检测。",
                                 level: .fail))
        } else {
            out.append(LiveCheck(id: "route", title: "访问状态", value: "需检查",
                                 detail: "请稍等几秒再点重新检测；仍不行就重启手机后再试。",
                                 level: .fail))
        }
        return out
    }
}

// MARK: - 页面

struct FAQView: View {
    @State private var liveChecks: [LiveCheck] = []
    @State private var probing = false

    var body: some View {
        List {
            bundleIDNotice
            liveSection
            checklistSections
            errorSection
            exportSection
        }
        .listStyle(.insetGrouped)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        .navigationTitle("常见问题与自查")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            refreshChecks()
        }
    }

    // MARK: Bundle ID 提醒

    private var bundleIDNotice: some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("重签时 Bundle ID 怎么填")
                        .font(.subheadline.weight(.semibold))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("默认保持 \(FAQContent.expectedBundleID)。")
                        Text("使用共享证书导致无法访问时，把 Bundle ID 改成证书对应的包名即可；改包名会更换容器，旧备份可能看不到。")
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: 本机自查

    private var liveSection: some View {
        Section {
            if liveChecks.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(probing ? "正在检测…" : "尚未检测")
                        .foregroundStyle(.secondary)
                }
            } else {
                ForEach(liveChecks) { item in
                    liveRow(item)
                }
            }
            Button {
                refreshChecks()
            } label: {
                Label(probing ? "正在检测…" : "重新检测", systemImage: "arrow.clockwise")
            }
            .disabled(probing)
        } header: {
            Text("本机自查")
        } footer: {
            Text("点「重新检测」会自动检查。更详细的结果会写进导出的错误报告。")
        }
    }

    private func liveRow(_ item: LiveCheck) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon(for: item.level))
                .foregroundStyle(color(for: item.level))
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(item.value)
                        .font(.footnote)
                        .foregroundStyle(color(for: item.level))
                        .multilineTextAlignment(.trailing)
                }
                Text(item.detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }

    private func icon(for level: CheckLevel) -> String {
        switch level {
        case .ok: return "checkmark.circle.fill"
        case .warn: return "exclamationmark.triangle.fill"
        case .fail: return "xmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }

    private func color(for level: CheckLevel) -> Color {
        switch level {
        case .ok: return .green
        case .warn: return .orange
        case .fail: return .red
        case .info: return .gray
        }
    }

    private func refreshChecks() {
        guard !probing else { return }
        probing = true
        let device = UIDevice.current
        let systemName = device.systemName
        let systemVersion = device.systemVersion
        let machine = DiagnosticsCenter.deviceModelIdentifier()
        let isPhone = device.userInterfaceIdiom == .phone || machine.hasPrefix("iPhone")
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        let preferWorseQuery = UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery")
        DispatchQueue.global(qos: .userInitiated).async {
            let backend = ZBBackend.shared()
            let groups: [String] = backend.entitledAppGroups()
            var availableGroup: String?
            for group in groups where FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil {
                availableGroup = group
                break
            }
            let prereq = backend.hotd0gPrereqStatus() as NSDictionary
            let xpcOK = (prereq["xpc"] as? NSNumber)?.boolValue ?? false
            let carrierOK = (prereq["carrier"] as? NSNumber)?.boolValue ?? false
            let probe: NSDictionary? = preferWorseQuery ? (backend.probeSandboxStatus() as NSDictionary) : nil
            let items = FAQLogic.liveChecks(
                systemName: systemName,
                systemVersion: systemVersion,
                major: os.majorVersion,
                minor: os.minorVersion,
                machine: machine,
                isPhone: isPhone,
                bundleID: bundleID,
                groups: groups,
                availableGroup: availableGroup,
                xpcOK: xpcOK,
                carrierOK: carrierOK,
                preferWorseQuery: preferWorseQuery,
                probe: probe
            )
            DispatchQueue.main.async {
                liveChecks = items
                probing = false
            }
        }
    }

    // MARK: 按顺序检查

    private var checklistSections: some View {
        ForEach(FAQContent.checklist) { group in
            Section {
                ForEach(group.items) { item in
                    checklistRow(item)
                }
            } header: {
                Text(group.title)
            }
        }
    }

    private func checklistRow(_ item: ChecklistItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(item.index)
                    .font(.footnote.bold().monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 20, alignment: .leading)
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(item.how)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.leading, 28)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 3)
    }

    // MARK: 遇到问题这样做

    private var errorSection: some View {
        Section {
            ForEach(FAQContent.errors) { entry in
                errorRow(entry)
            }
        } header: {
            Text("遇到问题这样做")
        }
    }

    private func errorRow(_ entry: FAQEntry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(entry.symptom)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text(entry.fix)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 3)
    }

    // MARK: 导出与相关页面

    private var exportSection: some View {
        Section {
            ExportLogRow()
            NavigationLink {
                CompatibilityView()
            } label: {
                Label("查看兼容性", systemImage: "iphone")
            }
            NavigationLink {
                InstallGuideView()
            } label: {
                Label("查看安装指南", systemImage: "questionmark.circle")
            }
        } header: {
            Text("还是不行？")
        } footer: {
            Text("先复现一次，再导出错误报告发给作者。报告里已经有设备信息、检测结果和详细日志。")
        }
    }
}
