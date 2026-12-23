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
                Text("重签安装时请按证书选择 Bundle ID，不要添加额外权限。详细检测结果可在「导出错误报告」中查看。")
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
                Text("导出内容包含设备与系统信息、检测结果、操作记录和日志，可直接发给开发者定位问题。")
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
        .scrollEdgeEffectStyle(.soft, for: .vertical)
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
        .scrollEdgeEffectStyle(.soft, for: .vertical)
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
                LabeledContent("设备", value: "iPhone")
                LabeledContent("当前系统", value: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
            }
            Section("使用前确认") {
                tipRow("Bundle ID 按证书选择", "默认保持 com.vct.glassforslabs；使用共享证书导致无法访问时，改成证书对应的包名即可。")
                tipRow("不要添加额外权限", "重签时保持默认留空，不要额外勾选权限选项。")
                tipRow("开启 iCloud 云盘", "设置 → Apple 账户 → iCloud → iCloud 云盘，并在「文件」App 中能看到 iCloud 云盘。")
                tipRow("目标应用至少打开过一次", "先打开并登录，进入首页后再完全退出。")
                tipRow("系统版本不要太高", "支持 iOS 26.0 至 iOS 27.3 左右；系统更新后若无法开启，需要等待后续适配。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        .navigationTitle("兼容性")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func tipRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 安装指南

struct InstallGuideView: View {
    var body: some View {
        List {
            Section("安装步骤") {
                guideRow("1", "用 SideStore、LiveContainer 或证书工具对 IPA 重新签名后安装。")
                guideRow("2", "默认保持原 Bundle ID（com.vct.glassforslabs）；使用共享证书导致无法访问时，把 Bundle ID 改成证书对应的包名重新安装。")
                guideRow("3", "不要添加额外权限，保持默认留空。")
                guideRow("4", "仅支持 iPhone 和 iOS 26.0 及以上系统，当前版本 v\(UpdateVersion.current())。")
            }
            Section("使用提示") {
                guideRow("1", "开启某个应用前，先从多任务界面完全退出它。")
                guideRow("2", "首次修改会自动备份，关闭开关即可还原。")
                guideRow("3", "打不开或一直转圈：确认已开启 iCloud 云盘并打开一次「文件」App，稍等几秒后重启本工具或手机再试。")
                guideRow("4", "遇到问题请到 关于 → 导出错误报告，把文件发给作者。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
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
