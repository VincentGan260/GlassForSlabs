import SwiftUI
import UniformTypeIdentifiers

/// 备份与恢复：本地备份位置、iCloud 云盘镜像、备份包导出/导入。
struct BackupView: View {
    @AppStorage("ZBBackupMirrorEnabled") private var mirrorEnabled = false
    @State private var status = BackupMirrorStatus()
    @State private var busy = false
    @State private var resultText = ""
    @State private var resultOK = true
    @State private var shareItems: [Any] = []
    @State private var showShare = false
    @State private var showImporter = false
    @State private var probed = false

    var body: some View {
        List {
            Section {
                LabeledContent("备份文件", value: "\(status.localFiles) 个")
                Text("Documents/Backups")
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Text("可在「文件」App → 我的 iPhone → 直板也要玻璃 → Backups 中查看。卸载本工具会删除本机容器内的备份。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("本机备份")
            }

            Section {
                Toggle("自动镜像到 iCloud 云盘", isOn: $mirrorEnabled)
                    .disabled(busy)
                    .onChange(of: mirrorEnabled) { _, on in
                        if on {
                            runAsync { BackupStore.syncNow() }
                        } else {
                            BackupStore.resetSession()
                            resultOK = true
                            resultText = "已关闭自动镜像；现有本机备份与导出功能不受影响。"
                            reloadStatus()
                        }
                    }
                LabeledContent("云端状态") {
                    HStack(spacing: 6) {
                        if busy { ProgressView().controlSize(.small) }
                        Text(cloudStatusText)
                            .foregroundStyle(status.cloudReady ? Color.primary : Color.secondary)
                    }
                }
                LabeledContent("云端位置", value: "iCloud 云盘 / 直板也要玻璃备份")
                if status.cloudReady || !status.lastSync.isEmpty {
                    LabeledContent("云端备份", value: "\(status.cloudFiles) 个")
                    if !status.lastSync.isEmpty {
                        LabeledContent("最近同步", value: status.lastSync)
                    }
                }
                if !status.message.isEmpty && mirrorEnabled {
                    Text(status.message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Button {
                    runAsync { BackupStore.syncNow() }
                } label: {
                    Label("立即同步", systemImage: "arrow.triangle.2.circlepath.icloud")
                }
                .disabled(busy)
                Button {
                    runAsync { BackupStore.restoreMissingFromCloud() }
                } label: {
                    Label("从 iCloud 补充缺失备份", systemImage: "arrow.down.circle")
                }
                .disabled(busy)
            } header: {
                Text("iCloud 云盘镜像")
            } footer: {
                Text("开启后会把本机 Documents/Backups 镜像到你自己 iCloud 云盘的「直板也要玻璃备份/Backups」。卸载本工具或更换签名后重新安装，首次连接云端时会自动把云端备份恢复到本机。备份只保存在你的 iCloud 云盘中，不会发送给开发者；使用前需在系统设置中开启 iCloud 云盘。")
            }

            Section {
                Button {
                    exportArchive()
                } label: {
                    Label("导出备份包", systemImage: "square.and.arrow.up")
                }
                .disabled(busy || status.localFiles == 0)
                Button {
                    showImporter = true
                } label: {
                    Label("导入备份包", systemImage: "square.and.arrow.down")
                }
                .disabled(busy)
                if !resultText.isEmpty {
                    Text(resultText)
                        .font(.footnote)
                        .foregroundStyle(resultOK ? Color.primary : Color.orange)
                        .textSelection(.enabled)
                }
            } header: {
                Text("导出与导入")
            } footer: {
                Text("导出会生成本机备份的 .zbbackup 文件（可通过分享面板保存到「文件」或 iCloud 云盘）；导入只补充本地缺失的备份文件，不覆盖已有备份。两种方式都不需要开启 iCloud 云盘镜像。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("备份与恢复")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if busy { ProgressView() }
            }
        }
        .onAppear {
            reloadStatus()
            if mirrorEnabled && !probed {
                probed = true
                busy = true
                DispatchQueue.global(qos: .userInitiated).async {
                    let r = BackupStore.checkCloudAccess()
                    DispatchQueue.main.async {
                        busy = false
                        resultOK = r.ok
                        if !r.ok && resultText.isEmpty { resultText = r.message }
                        reloadStatus()
                    }
                }
            }
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: shareItems)
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                importArchive(from: url)
            case .failure(let err):
                resultOK = false
                resultText = "选择文件失败：\(err.localizedDescription)"
            }
        }
    }

    private var cloudStatusText: String {
        if !mirrorEnabled { return "未开启" }
        if busy { return "检测中…" }
        if status.cloudReady { return "可用" }
        return status.message.isEmpty ? "未检测" : "不可用"
    }

    private func reloadStatus() {
        DispatchQueue.global(qos: .utility).async {
            let s = BackupStore.currentStatus()
            DispatchQueue.main.async {
                status = s
            }
        }
    }

    private func runAsync(_ work: @escaping () -> (ok: Bool, message: String)) {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let r = work()
            DispatchQueue.main.async {
                busy = false
                resultOK = r.ok
                resultText = r.message
                reloadStatus()
            }
        }
    }

    private func exportArchive() {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let url = try BackupStore.makeExportFile()
                DispatchQueue.main.async {
                    busy = false
                    shareItems = [url]
                    showShare = true
                    resultOK = true
                    resultText = "已生成备份包：\(url.lastPathComponent)"
                }
            } catch {
                DispatchQueue.main.async {
                    busy = false
                    resultOK = false
                    resultText = "导出失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private func importArchive(from url: URL) {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let r = try BackupStore.importArchive(data)
                DispatchQueue.main.async {
                    busy = false
                    resultOK = true
                    resultText = "导入完成：新增 \(r.imported) 个，跳过 \(r.skipped) 个（已存在或无效）"
                    reloadStatus()
                    BackupStore.syncAfterOperation()
                }
            } catch {
                DispatchQueue.main.async {
                    busy = false
                    resultOK = false
                    resultText = "导入失败：\(error.localizedDescription)"
                }
            }
        }
    }
}
