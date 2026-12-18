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
    let failure: String
}

private struct ChecklistGroup: Identifiable {
    let id: String
    let title: String
    let items: [ChecklistItem]
}

private struct FAQEntry: Identifiable {
    let id: String
    let symptom: String
    let cause: String
    let fix: String
}

// MARK: - 静态内容

private enum FAQContent {
    static let checklist: [ChecklistGroup] = [
        ChecklistGroup(id: "install", title: "自查表 1 · 安装与签名", items: [
            ChecklistItem(
                id: "c1", index: "1", title: "iPhone，iOS 26.0 及以上",
                how: "设置 → 通用 → 关于本机，确认机型为 iPhone，系统版本不低于 26.0。",
                failure: "无法安装或启动。hotd0g 本身覆盖 iOS 15.0–27.3 (RC)，但本工具界面依赖 iOS 26.0+。"
            ),
            ChecklistItem(
                id: "c2", index: "2", title: "使用重新签名的 IPA 安装",
                how: "用 SideStore、LiveContainer 或证书工具对 IPA 重签后安装，不要直接安装原始 ad-hoc 包。",
                failure: "安装失败，或安装后启动即退出。"
            ),
            ChecklistItem(
                id: "c3", index: "3", title: "不要额外注入 App Groups 权限",
                how: "本工具默认构建已移除 App Groups（Entitlements 为空），重签时保持留空即可。付费证书仅在需要 worse_query 时才自行配置真实可用的 App Group。",
                failure: "启动白屏、黑屏或立刻被杀。hotd0g 不需要 App Group。"
            ),
            ChecklistItem(
                id: "c4", index: "4", title: "保持原 Bundle ID，不注入插件",
                how: "使用官方 IPA，不修改 Bundle ID，不注入 tweak 或动态库。SideStore / LCSign 重签时签名标识里的包名与安装 Bundle ID 不同是常见现象，实测不影响 hotd0g，无需为了签名标识去改包名（改包名会更换 App 容器，导致备份丢失）。",
                failure: "无法启动，或容器定位、签名环境异常。"
            )
        ]),
        ChecklistGroup(id: "env", title: "自查表 2 · hotd0g 运行环境", items: [
            ChecklistItem(
                id: "c5", index: "5", title: "已登录 Apple ID 并开启「iCloud 云盘」",
                how: "设置 → Apple 账户 → iCloud → 显示全部 → iCloud 云盘保持开启；打开「文件」App 应能看到「iCloud 云盘」。",
                failure: "状态显示未连接，日志出现 no carrier / no carrier bookmark / carrier bookmark unavailable；Photos 与 fid 两条路由都会失败。开启后回本页重新检测即可，失败结果不会缓存。"
            ),
            ChecklistItem(
                id: "c6", index: "6", title: "「文件」App 的本地存储可用",
                how: "打开「文件」App → 浏览，确认「位置」中能看到「我的 iPhone」。",
                failure: "fid（LocalStorage）路由失败，影响 Containers 之外的路径；多数应用的容器路径走 PhotosFileProvider 路由，不受此项影响。"
            ),
            ChecklistItem(
                id: "c7", index: "7", title: "VoiceShortcuts 服务能及时响应",
                how: "在本页或关于页点重新检测；日志中不应出现 CONTROL getVoiceShortcuts -> NO REPLY within 8s。",
                failure: "状态显示未连接，日志出现 getVoiceShortcuts / resolveBookmarkData 8 秒超时。刚开机或系统繁忙时稍候重试，或重启设备后再试。"
            )
        ]),
        ChecklistGroup(id: "target", title: "自查表 3 · 操作目标应用", items: [
            ChecklistItem(
                id: "c8", index: "8", title: "目标应用已安装，并至少启动过一次",
                how: "先打开目标应用，完成登录并进入首页，再回到本工具操作。",
                failure: "提示未找到 XX 数据目录 / 未找到配置；目标容器或配置文件尚未生成。"
            ),
            ChecklistItem(
                id: "c9", index: "9", title: "操作前完全退出目标应用，操作后再打开",
                how: "在多任务界面上滑关闭目标应用，确认不在后台后再点检查或开启。",
                failure: "目标应用可能把旧配置写回，导致开启无效或重启后又恢复原样。"
            ),
            ChecklistItem(
                id: "c10", index: "10", title: "目标应用版本与账号符合模块说明",
                how: "对照模块详情：哔哩哔哩区分国内版 / 国际版；X、微博、QQ 按账号判断；QQ 9.3.95 需 iOS 27+ 且不支持 SE；小红书先选直板优化版；TikTok 当前仅只读检查，暂不写入。",
                failure: "写入成功但界面无变化，或状态检查显示未开启。"
            ),
            ChecklistItem(
                id: "c11", index: "11", title: "不要连续重复点击检查 / 开关",
                how: "等待上一次操作结束（按钮恢复可点）后再操作；批量操作进行中同理。",
                failure: "同一应用正在运行时新请求会被忽略；批量操作会跳过仍在运行的模块。"
            )
        ]),
        ChecklistGroup(id: "wq", title: "自查表 4 · 降级 worse_query（可选）", items: [
            ChecklistItem(
                id: "c12", index: "12", title: "系统 ≤ iOS 27.3 beta 1，且签名含真实可用的 App Group",
                how: "关于 → 沙盒 → 利用链切换为 worse_query 后看状态；应显示实测授权成功。",
                failure: "日志出现「当前签名不含 App Group」、worse_query failed ... ret=-n 或「可能已被系统修补」。iOS 27.3 beta 2 起该漏洞已修复，切回 hotd0g 即可。"
            )
        ]),
        ChecklistGroup(id: "backup", title: "自查表 5 · 备份与日志", items: [
            ChecklistItem(
                id: "c13", index: "13", title: "还原前不要卸载或更换本工具签名",
                how: "备份默认保存在本工具的 Documents/Backups，还原前保持本工具与备份容器不变；如需卸载或换签名，先在 关于 → 备份与恢复 开启 iCloud 云盘镜像，或导出备份包到「文件」。",
                failure: "找不到原始备份，关闭开关时只能尝试写入关闭值，不保证与修改前完全一致。"
            ),
            ChecklistItem(
                id: "c14", index: "14", title: "遇到问题时导出失败日志",
                how: "关于 → 诊断 → 导出失败日志，或使用本页底部的导出按钮，把生成的 txt 发给开发者。",
                failure: "缺少设备、系统、授权链路与各模块日志，无法快速定位问题。"
            )
        ])
    ]

    static let errors: [FAQEntry] = [
        FAQEntry(
            id: "e1",
            symptom: "状态显示「未连接」，日志有 no carrier / no carrier bookmark",
            cause: "未开启 iCloud 云盘、未登录 Apple ID，或 com~apple~CloudDocs 尚未就绪，hotd0g 拿不到书签载体。",
            fix: "设置 → Apple 账户 → iCloud → iCloud 云盘开启；打开一次「文件」App 后回到本页重新检测。仍不行可开关一次 iCloud 云盘或重启设备，无需重新安装。"
        ),
        FAQEntry(
            id: "e2",
            symptom: "提示「VoiceShortcuts 未响应」/ 日志 getVoiceShortcuts 或 resolveBookmarkData 8 秒超时",
            cause: "com.apple.siri.VoiceShortcuts.xpc 在 8 秒内没有回复：刚开机、系统繁忙或服务异常。SideStore / LCSign 重签后签名标识与安装 Bundle ID 不同是常见现象，不影响 hotd0g，无需改包名。",
            fix: "解锁设备稍等几秒再检测；划掉大量后台应用或重启设备。连接超时后不会再被误判为已连接，重新检测会重建连接。"
        ),
        FAQEntry(
            id: "e3",
            symptom: "未找到 XX 数据目录 / 未找到 XX，请先安装并打开首页一次",
            cause: "目标应用未安装、装了但从未启动（没有 Data 容器），或选错了版本（如哔哩哔哩国内版 / 国际版），或容器发现失败。",
            fix: "打开目标应用并登录进入首页 → 完全退出 → 回来点检查当前状态。确认安装的是对应版本；仍失败请导出日志，查看 grant / container 相关行。"
        ),
        FAQEntry(
            id: "e4",
            symptom: "无法访问 XX 数据目录 / 日志 grant failed path=...",
            cause: "该路径的所有授权通道都失败：hotd0g 前置条件不满足（见上两条），或当前处于 worse_query 降级模式但 App Group / 系统版本不满足。",
            fix: "先在本页确认 VoiceShortcuts 与 iCloud 云盘两项通过；到 关于 → 沙盒 确认利用链为 hotd0g；切回 hotd0g 并清空授权缓存后重试。"
        ),
        FAQEntry(
            id: "e5",
            symptom: "日志 hotd0g-photos / hotd0g-fid handle=… 但无法打开",
            cause: "授权句柄已拿到，但目标路径本身不存在或已失效（应用刚安装还没生成数据、容器刚变化）。",
            fix: "先启动一次目标应用生成数据并完全退出，再重试；仍失败请导出日志。"
        ),
        FAQEntry(
            id: "e6",
            symptom: "找不到配置 / 未找到账号配置",
            cause: "未登录账号或配置尚未生成；部分应用要进入首页或切换账号后才会写入配置。",
            fix: "打开目标应用登录并进入首页，完全退出后再检查。若刚更新过应用，新版本可能改了配置键，需等待模块适配。"
        ),
        FAQEntry(
            id: "e7",
            symptom: "降级 worse_query 失败（当前签名不含 App Group / ret=-1…-6 / 可能已被系统修补）",
            cause: "worse_query 依赖签名里真实可用的 App Group 容器，且 iOS 27.3 beta 2 起已修复。",
            fix: "保持默认 hotd0g（不需要 App Group，也不需要降级）。只有付费证书且系统 ≤ iOS 27.3 beta 1 时才考虑 worse_query；修好 iCloud 云盘后 hotd0g 即可恢复。"
        ),
        FAQEntry(
            id: "e8",
            symptom: "安装后打开白屏 / 黑屏 / 立刻退出",
            cause: "旧版 IPA 或某些证书工具保留了 App Groups entitlement，与描述文件冲突；或系统低于 iOS 26.0、改了 Bundle ID、注入了插件。",
            fix: "使用 v2.1 及之后默认不含 App Groups 的 IPA；自行重签时清空 Entitlements（留空字典），使用原始 Bundle ID 与官方 IPA，不注入插件，系统保持 26.0 以上，然后重新安装。"
        ),
        FAQEntry(
            id: "e9",
            symptom: "开启成功但界面没变化 / 重启目标应用又变回原样",
            cause: "操作前目标应用没有完全退出，旧配置被写回；或看错了账号 / 页面；或目标应用版本不受支持、自身回写缓存。",
            fix: "多任务上滑完全退出目标应用后重新开启；确认对应账号和页面；小红书先选直板优化版。反复回退时对照模块说明并导出日志。"
        ),
        FAQEntry(
            id: "e10",
            symptom: "提示「操作未完成：原始备份属于另一次小红书安装」",
            cause: "重装或恢复后小红书容器 UUID 变化，旧备份记录的容器与当前不一致。",
            fix: "当前版本会自动归档旧状态并重建基线；更新到最新修复版后重新关闭 / 开启即可，该提示不会再阻止操作。"
        ),
        FAQEntry(
            id: "e11",
            symptom: "点了检查或开关没有反应",
            cause: "该模块上一次操作尚未结束（正在运行），或处于批量操作中。",
            fix: "等按钮 / 开关恢复可点后重试；若长时间卡住，划掉本工具重新打开并导出日志。"
        ),
        FAQEntry(
            id: "e12",
            symptom: "一直「找不到沙盒」/ 需要自己选沙盒目录吗？",
            cause: "本工具不需要也不提供手动选择文件夹；它通过 hotd0g 自动申请目标应用容器的访问权限并定位容器。「找不到沙盒」通常是 iCloud 云盘未开、VoiceShortcuts 超时，或目标应用未启动 / 未完全退出。",
            fix: "按本页「本机自查」和自查表从上到下检查；状态正常后，对已启动过的目标应用再点检查当前状态。仍失败时导出日志。"
        ),
        FAQEntry(
            id: "e13",
            symptom: "还原失败 / 找不到备份",
            cause: "备份默认保存在本工具的 Documents/Backups；卸载本工具、换签名导致容器变化，或首次修改未成功时会没有可用备份。",
            fix: "还原前不要卸载本工具；如需卸载或换签名，先在 关于 → 备份与恢复 开启「自动镜像到 iCloud 云盘」或导出 .zbbackup 备份包；重装后再从 iCloud 补充或导入备份包即可。保持目标应用已安装并完全退出后再关闭开关；没有备份时工具会尝试写入关闭值，但不保证与最初完全一致。"
        ),
        FAQEntry(
            id: "e14",
            symptom: "TikTok 开关没有效果",
            cause: "TikTok 模块当前版本仅提供只读检查，写入功能暂未启用，不会改动或复制任何数据。",
            fix: "这是预期行为，等待后续适配；旧版本留下的备份可通过还原清理，其他应用不受影响。"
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
        groups: [String],
        availableGroup: String?,
        signature: NSDictionary?,
        xpcOK: Bool,
        carrierOK: Bool,
        prereqError: String,
        preferWorseQuery: Bool,
        probe: NSDictionary?,
        lastRoute: String,
        cachedCount: Int
    ) -> [LiveCheck] {
        var out: [LiveCheck] = []
        let versionText = "\(systemName) \(systemVersion)"
        let sigMismatch = (signature?["mismatch"] as? NSNumber)?.boolValue ?? false

        // 1. 系统版本
        if major < 26 {
            out.append(LiveCheck(id: "os", title: "系统版本", value: versionText,
                                 detail: "低于 iOS 26.0：本工具无法运行。hotd0g 本身支持 iOS 15.0–27.3 (RC)，但界面依赖 iOS 26.0+。",
                                 level: .fail))
        } else if major > 27 || (major == 27 && minor > 3) {
            out.append(LiveCheck(id: "os", title: "系统版本", value: versionText,
                                 detail: "高于 hotd0g 标称支持的 iOS 27.3 (RC)；若授权失败，请留意系统是否已修补。",
                                 level: .warn))
        } else {
            out.append(LiveCheck(id: "os", title: "系统版本", value: versionText,
                                 detail: "在 hotd0g 标称范围（iOS 15.0–27.3 RC）内，且满足本工具 iOS 26.0+ 要求。",
                                 level: .ok))
        }

        // 2. 设备
        if isPhone && machine.hasPrefix("iPhone") {
            out.append(LiveCheck(id: "device", title: "设备", value: "iPhone（\(machine)）",
                                 detail: "arm64 iPhone，满足要求。", level: .ok))
        } else {
            out.append(LiveCheck(id: "device", title: "设备", value: machine.isEmpty ? "未知" : machine,
                                 detail: "需要在 iPhone（arm64）上运行。", level: .fail))
        }

        // 3. 签名 App Group
        if groups.isEmpty {
            out.append(LiveCheck(id: "sign", title: "安装签名", value: "无 App Group",
                                 detail: "hotd0g 不需要 App Group，免费签名推荐保持为空；仅 worse_query 回退需要真实可用的 App Group（且系统 ≤ iOS 27.3 beta 1）。",
                                 level: .ok))
        } else if let group = availableGroup {
            out.append(LiveCheck(id: "sign", title: "安装签名", value: "App Group 可用",
                                 detail: "检测到可用的 \(group)。hotd0g 不依赖它；系统 ≤ iOS 27.3 beta 1 时可用 worse_query 回退。",
                                 level: .ok))
        } else {
            out.append(LiveCheck(id: "sign", title: "安装签名", value: "声明 \(groups.count) 个但容器不可用",
                                 detail: "hotd0g 不受影响，但 worse_query 不可用。免费签名请清空 App Groups 权限，避免启动白屏 / 黑屏。",
                                 level: .warn))
        }

        // 3b. 签名标识与安装 Bundle ID 是否一致：仅作信息展示。
        // SideStore / LCSign 使用原证书固定包名重签时两者常不同，实测不影响 hotd0g，
        // 不能据此判失败；是否可用以 VoiceShortcuts 探测与当前利用链结果为准。
        if let signature {
            let sigBundle = signature["signatureBundleID"] as? String ?? ""
            let sigDetail = signature["detail"] as? String ?? ""
            if sigMismatch {
                out.append(LiveCheck(id: "sigid", title: "签名身份",
                                     value: xpcOK ? "签名标识不同（可用）" : "签名标识不同",
                                     detail: sigDetail, level: xpcOK ? .ok : .warn))
            } else if !sigBundle.isEmpty {
                out.append(LiveCheck(id: "sigid", title: "签名身份", value: "一致",
                                     detail: sigDetail, level: .ok))
            } else {
                out.append(LiveCheck(id: "sigid", title: "签名身份", value: "未读取",
                                     detail: sigDetail, level: .info))
            }
        }

        // 4. 当前利用链
        if preferWorseQuery {
            let ok = (probe?["ok"] as? NSNumber)?.boolValue ?? false
            let detail = probe?["detail"] as? String ?? "未返回状态"
            out.append(LiveCheck(id: "route", title: "当前利用链", value: ok ? "worse_query 可用" : "worse_query 不可用",
                                 detail: "\(detail)（最近成功通道：\(lastRoute)）", level: ok ? .ok : .fail))
        } else {
            let ok = xpcOK && carrierOK
            out.append(LiveCheck(id: "route", title: "当前利用链", value: ok ? "hotd0g 可用" : "hotd0g 不可用",
                                 detail: ok ? "VoiceShortcuts 与 iCloud 云盘载体均就绪（最近成功通道：\(lastRoute)）。"
                                            : "见下方 VoiceShortcuts 与 iCloud 云盘两项。",
                                 level: ok ? .ok : .fail))
        }

        // 5. VoiceShortcuts XPC
        if xpcOK {
            out.append(LiveCheck(id: "xpc", title: "hotd0g · VoiceShortcuts 服务", value: "可响应",
                                 detail: "getVoiceShortcuts 已在 8 秒内回复。", level: .ok))
        } else {
            let detail = prereqError.isEmpty
                ? "8 秒内无回复；稍候重试或重启设备。"
                : "连接失败：\(prereqError)。稍候重试或重启设备。"
            out.append(LiveCheck(id: "xpc", title: "hotd0g · VoiceShortcuts 服务", value: "未响应",
                                 detail: detail, level: .fail))
        }

        // 6. iCloud 云盘载体
        if !xpcOK {
            out.append(LiveCheck(id: "carrier", title: "hotd0g · iCloud 云盘载体", value: "未检测",
                                 detail: "载体解析依赖 VoiceShortcuts 服务；先解决上一项后重新检测。",
                                 level: .warn))
        } else if carrierOK {
            out.append(LiveCheck(id: "carrier", title: "hotd0g · iCloud 云盘载体", value: "书签载体可用",
                                 detail: "com~apple~CloudDocs 可用，Photos 与 fid 两条路由的前提满足。",
                                 level: .ok))
        } else {
            out.append(LiveCheck(id: "carrier", title: "hotd0g · iCloud 云盘载体", value: "书签载体不可用",
                                 detail: "请开启 iCloud 云盘（设置 → Apple 账户 → iCloud → iCloud 云盘），打开一次「文件」App 后回到本页重新检测；失败结果不会缓存。",
                                 level: .fail))
        }

        // 7. 授权缓存
        out.append(LiveCheck(id: "cache", title: "授权缓存", value: "\(cachedCount) 条",
                             detail: "切换利用链或清空授权缓存后，下次操作会重新申请授权。",
                             level: .info))
        return out
    }
}

// MARK: - 页面

struct FAQView: View {
    @State private var liveChecks: [LiveCheck] = []
    @State private var probing = false

    var body: some View {
        List {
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

    // MARK: 本机自查

    private var liveSection: some View {
        Section {
            if liveChecks.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(probing ? "正在检测本机环境…" : "尚未检测")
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
            Text("自动核对系统与签名、hotd0g 的 VoiceShortcuts 服务与 iCloud 云盘书签载体，以及当前利用链状态。检测可能耗时数秒；刚开机或服务未就绪时，稍候再点「重新检测」。")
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
        let preferWorseQuery = UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery")
        DispatchQueue.global(qos: .userInitiated).async {
            let backend = ZBBackend.shared()
            let groups: [String] = backend.entitledAppGroups()
            var availableGroup: String?
            for group in groups where FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil {
                availableGroup = group
                break
            }
            let signature = backend.signatureIdentityStatus() as NSDictionary
            let prereq = backend.hotd0gPrereqStatus() as NSDictionary
            let xpcOK = (prereq["xpc"] as? NSNumber)?.boolValue ?? false
            let carrierOK = (prereq["carrier"] as? NSNumber)?.boolValue ?? false
            let prereqError = prereq["error"] as? String ?? ""
            let probe: NSDictionary? = preferWorseQuery ? (backend.probeSandboxStatus() as NSDictionary) : nil
            let lastRoute = backend.lastRoute()
            let cachedCount = (backend.grantedEntries() as NSArray).count
            let items = FAQLogic.liveChecks(
                systemName: systemName,
                systemVersion: systemVersion,
                major: os.majorVersion,
                minor: os.minorVersion,
                machine: machine,
                isPhone: isPhone,
                groups: groups,
                availableGroup: availableGroup,
                signature: signature,
                xpcOK: xpcOK,
                carrierOK: carrierOK,
                prereqError: prereqError,
                preferWorseQuery: preferWorseQuery,
                probe: probe,
                lastRoute: lastRoute,
                cachedCount: cachedCount
            )
            DispatchQueue.main.async {
                liveChecks = items
                probing = false
            }
        }
    }

    // MARK: 自查表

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
            VStack(alignment: .leading, spacing: 4) {
                Text("怎么查：\(item.how)")
                    .foregroundStyle(.secondary)
                Text("不满足：\(item.failure)")
                    .foregroundStyle(.orange)
            }
            .font(.footnote)
            .padding(.leading, 28)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 3)
    }

    // MARK: 常见报错

    private var errorSection: some View {
        Section {
            ForEach(FAQContent.errors) { entry in
                errorRow(entry)
            }
        } header: {
            Text("常见报错与处理")
        } footer: {
            Text("日志可在本页底部导出；报告包含设备与系统、沙盒链路、各模块最近操作、历史失败记录、备份清单和调试日志。")
        }
    }

    private func errorRow(_ entry: FAQEntry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(entry.symptom)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text("原因：\(entry.cause)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("处理：\(entry.fix)")
                .font(.footnote)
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
            Text("仍然无法解决？")
        } footer: {
            Text("请先复现一次失败，再导出日志并把文本文件发给开发者；文件包含设备型号、系统版本、签名 App Group、授权链路与最近日志。")
        }
    }
}

