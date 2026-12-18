import SwiftUI
import UIKit

// MARK: - 分享面板

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

// MARK: - 应用图标

/// 应用图标卡片（与来源与致谢页原先同款：圆角描边，资源缺失时回退 SF Symbol）。
struct AppLogoMark: View {
    var size: CGFloat = 60

    var body: some View {
        Group {
            if let path = Bundle.main.path(forResource: "AppLogo", ofType: "png"),
               let logo = UIImage(contentsOfFile: path) {
                Image(uiImage: logo).resizable().scaledToFit()
            } else {
                Image(systemName: "switch.2").font(.title).foregroundStyle(.tint)
            }
        }
        .frame(width: size, height: size)
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.233, style: .continuous)
                .strokeBorder(.primary.opacity(0.12))
        }
        .accessibilityHidden(true)
    }
}

/// GitHub 猫头标志（资源缺失时回退 SF Symbol）。使用模板渲染以跟随链接配色。
struct GitHubMarkIcon: View {
    var body: some View {
        Group {
            if let path = Bundle.main.path(forResource: "GitHubMark", ofType: "png"),
               let mark = UIImage(contentsOfFile: path) {
                Image(uiImage: mark)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "link")
            }
        }
        .foregroundStyle(.green)
        .frame(width: 22, height: 22)
        .frame(width: 24)
        .accessibilityHidden(true)
    }
}

/// 酷安图标（资源缺失时回退 SF Symbol）。
struct CoolapkIconView: View {
    var body: some View {
        Group {
            if let path = Bundle.main.path(forResource: "CoolapkIcon", ofType: "png"),
               let icon = UIImage(contentsOfFile: path) {
                Image(uiImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .foregroundStyle(.green)
            }
        }
        .frame(width: 22, height: 22)
        .frame(width: 24)
        .accessibilityHidden(true)
    }
}

// MARK: - 关于

struct AboutView: View {
    @AppStorage("ZBPreferWorseQuery") private var preferWorseQuery = false
    @StateObject private var updater = UpdateChecker()
    @State private var statusOK = false
    @State private var statusDetail = ""
    @State private var probing = true

    private var appVersion: String { UpdateVersion.current() }
    private var appBuild: String { UpdateVersion.currentBuild() }

    private var updateStatusColor: Color {
        if updater.checking { return .secondary }
        if updater.hasUpdateAvailable { return .green }
        if updater.statusText.hasPrefix("检查失败") { return .orange }
        return .secondary
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    AppLogoMark(size: 60)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("直板也要玻璃").font(.headline)
                        Text("版本 \(appVersion)（\(appBuild)）")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                Link(destination: UpdateChecker.repoURL) {
                    HStack(spacing: 12) {
                        GitHubMarkIcon()
                        Text("GitHub 仓库")
                            .foregroundStyle(.green)
                        Spacer(minLength: 8)
                        Text("VincentGan260/GlassForSlabs")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: "arrow.up.right")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("GitHub 仓库 VincentGan260/GlassForSlabs")

                Link(destination: UpdateChecker.coolapkURL) {
                    HStack(spacing: 12) {
                        CoolapkIconView()
                        Text("酷安主页")
                            .foregroundStyle(.green)
                        Spacer(minLength: 8)
                        Text("酷安 @2247624")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Image(systemName: "arrow.up.right")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("酷安主页 2247624")
            } footer: {
                Text("配置仅在本机修改，不上传配置数据；仅在手动检查更新或下载 IPA 时访问 GitHub。")
            }

            Section {
                NavigationLink {
                    FAQView()
                } label: {
                    Label("常见问题与自查", systemImage: "checklist")
                }
                NavigationLink {
                    CompatibilityView()
                } label: {
                    LabeledContent("兼容性", value: "iPhone · iOS 26.0+")
                }
                NavigationLink {
                    InstallGuideView()
                } label: {
                    Label("安装指南", systemImage: "questionmark.circle")
                }
            } footer: {
                Text("侧载 .ipa 默认走 hotd0g，无需 App Group；worse_query 仅作回退，需真实 App Group 且系统不高于 iOS 27.3 beta 1。")
            }

            Section {
                Button {
                    updater.handleRowTap()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .foregroundStyle(.tint)
                            .frame(width: 24)
                        Text("检查更新")
                            .foregroundStyle(.primary)
                        Spacer(minLength: 8)
                        if updater.checking {
                            ProgressView().controlSize(.small)
                        }
                        Text(updater.checking ? "正在检查…" : updater.statusText)
                            .font(.subheadline)
                            .foregroundStyle(updateStatusColor)
                            .multilineTextAlignment(.trailing)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(updater.checking)
                .accessibilityLabel("检查更新")
                .accessibilityValue(updater.checking ? "正在检查" : updater.statusText)
            } header: {
                Text("更新")
            } footer: {
                Text("从 GitHub Release 检查新版本，可复制下载链接或下载 IPA；IPA 无法直接安装，需用 SideStore 等重签。")
                #if ZB_MOCK_UPDATE
                Text("模拟更新测试包：检查更新固定返回假版本 v9.9.9，用于验证弹窗、复制链接与下载进度。")
                #endif
            }

            Section {
                Picker("利用链", selection: $preferWorseQuery) {
                    Text("hotd0g").tag(false)
                    Text("worse_query").tag(true)
                }
                .pickerStyle(.menu)
                .onChange(of: preferWorseQuery) { _, _ in
                    // 清掉已缓存的路径授权，让后续访问按新模式重新申请。
                    ZBBackend.shared().resetGrantCache()
                    refreshStatus()
                }
                LabeledContent("状态") {
                    HStack(spacing: 6) {
                        if probing {
                            ProgressView().controlSize(.small)
                        }
                        Text(probing ? "检测中…" : (statusOK ? "已连接" : "未连接"))
                            .foregroundStyle(probing ? Color.secondary : (statusOK ? Color.primary : Color.orange))
                    }
                }
                NavigationLink {
                    SandboxTokenView()
                } label: {
                    Label("沙盒 Token", systemImage: "key.horizontal")
                }
                NavigationLink {
                    SandboxSettingsView()
                } label: {
                    Label("沙盒设置", systemImage: "gearshape")
                }
            } header: {
                Text("沙盒")
            } footer: {
                if !statusDetail.isEmpty {
                    Text(statusDetail)
                }
            }

            Section {
                NavigationLink {
                    BackupView()
                } label: {
                    Label("备份与恢复", systemImage: "externaldrive.badge.icloud")
                }
            } header: {
                Text("备份")
            } footer: {
                Text("备份默认保存在本机 Documents/Backups；可开启 iCloud 云盘镜像或导出备份包，避免卸载工具或更换签名后丢失。")
            }

            Section {
                ExportLogRow()
                NavigationLink {
                    SourcesView()
                } label: {
                    Label("来源与致谢", systemImage: "info.circle")
                }
            } header: {
                Text("诊断")
            } footer: {
                Text("导出内容包含设备与系统信息、沙盒链路、本次各应用操作结果与日志、历史失败记录、调试日志和备份清单，可直接发给开发者定位问题。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        .navigationTitle("关于")
        .task {
            refreshStatus()
        }
        .sheet(item: $updater.availableRelease) { release in
            UpdateSheet(release: release, checker: updater)
        }
        .alert("检查更新失败", isPresented: Binding(
            get: { updater.errorMessage != nil },
            set: { if !$0 { updater.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(updater.errorMessage ?? "")
        }
    }

    // MARK: 状态刷新

    private func refreshStatus() {
        probing = true
        statusDetail = ""
        DispatchQueue.global(qos: .userInitiated).async {
            // 探测可能涉及 XPC 往返，统一放到后台；探针内部按当前模式选择路线。
            let info = ZBBackend.shared().probeSandboxStatus() as NSDictionary
            let ok = (info["ok"] as? NSNumber)?.boolValue ?? false
            let detail = info["detail"] as? String ?? ""
            let route = info["route"] as? String ?? ""
            DispatchQueue.main.async {
                probing = false
                statusOK = ok
                statusDetail = detail.isEmpty ? "" : "[\(route)] \(detail)"
            }
        }
    }
}

// MARK: - 沙盒 Token

struct SandboxTokenView: View {
    @State private var entries: [(path: String, handle: Int64)] = []
    @State private var lastRoute = "none"

    var body: some View {
        List {
            Section {
                LabeledContent("当前利用链", value: UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery") ? "worse_query" : "hotd0g")
                LabeledContent("最近通道", value: lastRoute)
                LabeledContent("已缓存授权", value: "\(entries.count)")
            } footer: {
                Text("授权句柄在当前进程生命周期内复用，用于访问目标应用容器。切换利用链或手动清空后，下一次操作会重新申请。")
            }

            Section("已授权路径") {
                if entries.isEmpty {
                    Text("暂无已缓存的授权句柄。对任意应用执行开启或检查操作后会出现在这里。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.path)
                                .font(.footnote.monospaced())
                                .textSelection(.enabled)
                            Text("handle \(entry.handle)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Section {
                Button(role: .destructive) {
                    ZBBackend.shared().resetGrantCache()
                    reload()
                } label: {
                    Label("清空授权缓存", systemImage: "trash")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("沙盒 Token")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
    }

    private func reload() {
        lastRoute = ZBBackend.shared().lastRoute()
        var list: [(String, Int64)] = []
        let raw = ZBBackend.shared().grantedEntries() as NSArray
        for case let d as NSDictionary in raw {
            let p = d["path"] as? String ?? "?"
            let h = (d["handle"] as? NSNumber)?.int64Value ?? -1
            list.append((p, h))
        }
        entries = list
    }
}

// MARK: - 沙盒设置

struct SandboxSettingsView: View {
    @AppStorage("ZBPreferWorseQuery") private var preferWorseQuery = false
    @State private var entriesCount = 0
    @State private var lastRoute = "none"
    @State private var diagnosticText = ""

    var body: some View {
        List {
            Section("利用链") {
                Picker("利用链", selection: $preferWorseQuery) {
                    Text("hotd0g（默认）").tag(false)
                    Text("worse_query（降级）").tag(true)
                }
                .onChange(of: preferWorseQuery) { _, _ in
                    ZBBackend.shared().resetGrantCache()
                    reload()
                }
                Text(preferWorseQuery
                     ? "只使用 worse_query（App Group 方案）。需要签名包含真实可用的 App Group，且系统不高于 iOS 27.3 beta 1。"
                     : "优先 hotd0g（PhotosFileProvider / LocalStorage fid），失败时回退 worse_query。不需要 App Group。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("后端诊断") {
                Text(diagnosticText)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
                LabeledContent("最近通道", value: lastRoute)
                LabeledContent("已缓存授权", value: "\(entriesCount)")
                LabeledContent("调试日志", value: "Documents/zb_debug.log")
            }

            Section {
                Button {
                    ZBBackend.shared().resetGrantCache()
                    reload()
                } label: {
                    Label("清空授权缓存", systemImage: "trash")
                }
                ExportLogRow()
            } footer: {
                Text("切换利用链、重置授权后，下一次操作会重新走一遍授权流程，可能稍慢。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("沙盒设置")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
    }

    private func reload() {
        let backend = ZBBackend.shared()
        diagnosticText = backend.diagnostic()
        lastRoute = backend.lastRoute()
        entriesCount = (backend.grantedEntries() as NSArray).count
    }
}

// MARK: - 兼容性

struct CompatibilityView: View {
    var body: some View {
        List {
            Section("系统要求") {
                LabeledContent("最低系统", value: "iOS 26.0")
                LabeledContent("架构", value: "arm64 · iPhone")
                LabeledContent("当前系统", value: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
            }
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("hotd0g").font(.headline)
                    Text("适用于 iOS 15.0 – 27.3 (RC)，不依赖 App Group。默认通道，优先使用。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("worse_query").font(.headline)
                    Text("App Group 方案，需要签名含真实可用的 App Group；iOS 27.3 beta 2 起已修补，仅作为回退。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("沙盒访问")
            } footer: {
                Text("系统版本高于 iOS 27.3 beta 1 或签名不含 App Group 时，worse_query 不可用；hotd0g 还需要开启 iCloud 云盘。")
            }
            Section("hotd0g 使用前提") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("1. 已登录 Apple ID 并开启「iCloud 云盘」")
                        .font(.subheadline.weight(.medium))
                    Text("设置 → Apple 账户 → iCloud → iCloud 云盘。hotd0g 需要用 iCloud 云盘目录（com~apple~CloudDocs）生成书签载体；未开启时所有授权都会失败，日志出现 no carrier / no carrier bookmark。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("2. 「文件」App 与本地存储可用")
                        .font(.subheadline.weight(.medium))
                    Text("fid 路由依赖 com.apple.FileProvider.LocalStorage（“我的 iPhone”）；多数容器路径走 PhotosFileProvider 路由，不受此项影响。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("3. 快捷指令 / VoiceShortcuts 服务可响应")
                        .font(.subheadline.weight(.medium))
                    Text("8 秒内无回包会被判为未连接；刚重启或系统繁忙时稍候重试。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("4. 目标应用至少启动过一次")
                        .font(.subheadline.weight(.medium))
                    Text("目标容器和配置文件必须已存在；请先打开目标应用再完全退出。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("兼容性")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 安装指南

struct InstallGuideView: View {
    var body: some View {
        List {
            Section("侧载安装（免费签名 / SideStore / LiveContainer）") {
                guideRow("1", "用 SideStore、LiveContainer 或证书工具对 IPA 重新签名后安装。")
                guideRow("2", "本工具 v\(UpdateVersion.current())（build \(UpdateVersion.currentBuild())）默认不含 App Groups；重签时保持 Entitlements 留空即可，不要额外注入 App Groups，否则可能出现启动即白屏/黑屏退出。")
                guideRow("3", "此方式只走 hotd0g 主力通道，worse_query 不可用。")
            }
            Section("带 App Group 的签名（付费开发者证书）") {
                guideRow("1", "在 App ID 开启 App Groups 并注册一个 group，把它写进签名 entitlements。")
                guideRow("2", "系统不高于 iOS 27.3 beta 1 时，worse_query 可用于回退或在「利用链」中手动降级。")
                guideRow("3", "若系统已更新到更高版本，worse_query 被修补，保持 hotd0g 即可。")
            }
            Section("使用提示") {
                guideRow("1", "开启某个应用前，请先在多任务界面上滑完全退出该应用。")
                guideRow("2", "首次修改前会自动备份原始配置；关闭开关即可尝试还原。")
                guideRow("3", "状态显示未连接 / 日志出现 no carrier：先到 设置 → Apple 账户 → iCloud → iCloud 云盘 开启它，再彻底退出本 App 重新打开。")
                guideRow("4", "遇到失败或白屏，进入「关于 → 导出失败日志」，把导出的文本文件发给开发者。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("安装指南")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func guideRow(_ index: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(index)
                .font(.footnote.bold().monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 18, alignment: .leading)
            Text(text).font(.subheadline)
        }
        .padding(.vertical, 2)
    }
}
