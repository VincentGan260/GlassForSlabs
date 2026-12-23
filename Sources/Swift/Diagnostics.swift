import Foundation
import SwiftUI
import UIKit

// MARK: - 诊断快照

/// 主线程采集的 UI 状态快照，交给后台线程生成导出报告。
struct DiagnosticSnapshot {
    struct OutcomeItem {
        let id: String
        let title: String
        let ok: Bool
        let message: String
        let date: Date
    }
    struct LogItem {
        let id: String
        let title: String
        let text: String
    }
    let outcomes: [OutcomeItem]
    let logs: [LogItem]
    let enabled: [String: Bool]
}

// MARK: - 诊断中心

/// 负责失败日志持久化与错误报告导出（任何步骤失败都能被记录并导出）。
enum DiagnosticsCenter {
    private static let fm = FileManager.default

    static var docsDir: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    static var logsDir: URL { docsDir.appendingPathComponent("Logs", isDirectory: true) }
    static var failuresURL: URL { docsDir.appendingPathComponent("zb_failures.log") }
    static var lifecycleURL: URL { docsDir.appendingPathComponent("zb_app.log") }
    static var backupsDir: URL { docsDir.appendingPathComponent("Backups", isDirectory: true) }

    private static let stampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        df.locale = Locale(identifier: "en_US_POSIX")
        return df
    }()

    private static let fileStampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd-HHmmss"
        df.locale = Locale(identifier: "en_US_POSIX")
        return df
    }()

    /// DateFormatter 非线程安全：主线程与后台操作线程都会写日志，统一加锁后再格式化 / 追加。
    private static let ioLock = NSRecursiveLock()

    private static func formatted(_ date: Date) -> String {
        ioLock.lock(); defer { ioLock.unlock() }
        return stampFormatter.string(from: date)
    }

    /// 追加日志文件上限；超过后只保留尾部，避免长期使用无限增长。
    private static let maxLogBytes = 512 * 1024

    private static func append(_ text: String, to url: URL) {
        guard let data = text.data(using: .utf8) else { return }
        ioLock.lock(); defer { ioLock.unlock() }
        if !fm.fileExists(atPath: url.path) {
            fm.createFile(atPath: url.path, contents: nil)
        }
        // 超过上限时按行裁掉前半部分（保留约一半内容）。
        if let attrs = try? fm.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? NSNumber, size.intValue > maxLogBytes,
           let old = try? Data(contentsOf: url) {
            let keepFrom = old.count - maxLogBytes / 2
            var cut = keepFrom
            if let nl = old.range(of: Data([0x0A]), options: [], in: keepFrom..<old.count) {
                cut = nl.upperBound
            }
            try? old.subdata(in: cut..<old.count).write(to: url, options: .atomic)
        }
        guard let fh = try? FileHandle(forWritingTo: url) else { return }
        defer { try? fh.close() }
        _ = try? fh.seekToEnd()
        try? fh.write(contentsOf: data)
    }

    /// 从界面状态采集诊断快照（供「关于」页与「沙盒设置」页共用）。
    @MainActor
    static func snapshot(from state: AppState) -> DiagnosticSnapshot {
        var outcomes: [DiagnosticSnapshot.OutcomeItem] = []
        var logs: [DiagnosticSnapshot.LogItem] = []
        for module in AppModule.all {
            if let o = state.outcomes[module.id] {
                outcomes.append(.init(id: module.id, title: module.title, ok: o.ok, message: o.message, date: o.date))
            }
            let text = state.logs[module.id] ?? ""
            if !text.isEmpty || state.outcomes[module.id] != nil {
                logs.append(.init(id: module.id, title: module.title, text: text))
            }
        }
        var enabled: [String: Bool] = [:]
        for module in AppModule.all {
            enabled[module.id] = state.enabledStates[module.id]
                ?? UserDefaults.standard.bool(forKey: "ZBEnabled_\(module.id)")
        }
        return DiagnosticSnapshot(outcomes: outcomes, logs: logs, enabled: enabled)
    }

    /// 异步生成报告文件，completion 在主线程回调。
    static func exportReport(snapshot: DiagnosticSnapshot, completion: @escaping (URL?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let url = writeReport(snapshot: snapshot)
            DispatchQueue.main.async { completion(url) }
        }
    }

    /// 记录一次模块操作（成功也保留最近一份日志，失败额外追加到 zb_failures.log）。
    static func record(moduleID: String, title: String, action: String, ok: Bool, message: String, log: String) {
        let stamp = formatted(Date())
        let entry = """
        ===== [\(stamp)] \(title) (\(moduleID)) · \(action) · \(ok ? "成功" : "失败") =====
        结果: \(message)
        \(log.isEmpty ? "(无详细日志)" : log)

        """
        ioLock.lock()
        defer { ioLock.unlock() }
        try? fm.createDirectory(at: logsDir, withIntermediateDirectories: true)
        try? entry.write(to: logsDir.appendingPathComponent("last_\(moduleID).log"),
                         atomically: true, encoding: .utf8)
        if !ok {
            append(entry, to: failuresURL)
        }
    }

    /// 记录 App 生命周期事件（启动、开通提示确认等），用于排查闪退 / 白屏。
    static func recordLifecycle(_ event: String) {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        let mode = UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery") ? "worse_query-only" : "hotd0g-first"
        let line = "[\(formatted(Date()))] v\(version)(\(build)) mode=\(mode) \(event)\n"
        append(line, to: lifecycleURL)
    }

    // MARK: 导出

    /// 生成错误报告文本文件；耗时操作，请勿在主线程调用。
    static func writeReport(snapshot: DiagnosticSnapshot) -> URL? {
        let text = buildReport(snapshot: snapshot)
        let name = "直板也要玻璃_错误报告_\(fileStampFormatter.string(from: Date())).txt"
        let url = fm.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    static func buildReport(snapshot: DiagnosticSnapshot) -> String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        let bundleID = info["CFBundleIdentifier"] as? String ?? "?"
        let device = UIDevice.current
        let backend = ZBBackend.shared()
        let preferWQ = UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery")

        var out = ""
        out += "直板也要玻璃 · 错误报告\n"
        out += "生成时间: \(formatted(Date()))\n"
        out += "App: \(version) (\(build))  Bundle: \(bundleID)\n"
        out += "系统: \(device.systemName) \(device.systemVersion)  (\(ProcessInfo.processInfo.operatingSystemVersionString))\n"
        out += "设备: \(device.model) / \(deviceModelIdentifier())\n"
        out += "区域: \(Locale.current.identifier)  时区: \(TimeZone.current.identifier)\n"
        out += "利用链设置: \(preferWQ ? "仅 worse_query（已降级）" : "hotd0g 优先，worse_query 回退")\n"
        let sig = backend.signatureIdentityStatus() as NSDictionary
        let sigAppID = sig["applicationIdentifier"] as? String ?? ""
        let sigSignID = sig["signingIdentifier"] as? String ?? ""
        let sigBundleID = sig["signatureBundleID"] as? String ?? ""
        let sigMismatch = (sig["mismatch"] as? NSNumber)?.boolValue ?? false
        out += "签名身份: application-identifier=\(sigAppID.isEmpty ? "(none)" : sigAppID)  signing-identifier=\(sigSignID.isEmpty ? "(none)" : sigSignID)  签名BundleID=\(sigBundleID.isEmpty ? "(none)" : sigBundleID)  \(sigMismatch ? "与安装 Bundle ID 不同（SideStore/LCSign 重签常见，不代表 hotd0g 不可用）" : "一致或未读取")\n"
        out += "后端诊断: \(backend.diagnostic())\n"
        out += "最近成功通道: \(backend.lastRoute())\n"

        let rawEntries = backend.grantedEntries() as NSArray
        var entryLines: [String] = []
        for case let d as NSDictionary in rawEntries {
            let p = d["path"] as? String ?? "?"
            let h = (d["handle"] as? NSNumber)?.int64Value ?? -1
            entryLines.append("  - handle=\(h) path=\(p)")
        }
        out += "已授权路径 (\(entryLines.count)):\n"
        out += entryLines.isEmpty ? "  (无)\n" : entryLines.joined(separator: "\n") + "\n"
        out += "\n"

        out += "===== 一、各应用启用状态偏好 =====\n"
        for module in AppModule.all {
            let on = snapshot.enabled[module.id] ?? UserDefaults.standard.bool(forKey: "ZBEnabled_\(module.id)")
            out += "\(module.title) (\(module.id)): \(on ? "开启" : "关闭")\n"
        }
        out += "\n"

        out += "===== 二、本次运行最近一次操作结果 =====\n"
        if snapshot.outcomes.isEmpty {
            out += "(本次运行尚未执行任何操作)\n"
        } else {
            for item in snapshot.outcomes {
                out += "[\(formatted(item.date))] \(item.title) (\(item.id)): \(item.ok ? "成功" : "失败") - \(item.message)\n"
            }
        }
        out += "\n"

        out += "===== 三、本次运行各应用最近一次操作日志 =====\n"
        if snapshot.logs.isEmpty {
            out += "(无)\n"
        } else {
            for item in snapshot.logs {
                out += "----- \(item.title) (\(item.id)) -----\n"
                out += item.text.isEmpty ? "(无日志)\n" : item.text + "\n"
                out += "\n"
            }
        }

        out += "===== 四、历史失败记录（Documents/zb_failures.log）=====\n"
        out += tailText(url: failuresURL, maxChars: 120_000)
        out += "\n"

        out += "===== 五、各应用磁盘上的最近日志（Documents/Logs）=====\n"
        out += logsDirectoryListing()
        out += "\n"

        out += "===== 六、备份目录清单（Documents/Backups）=====\n"
        out += directoryListing(backupsDir, prefix: "Backups/", depth: 0, limit: 400)
        out += "\n"

        out += "===== 七、App 生命周期记录（Documents/zb_app.log）=====\n"
        out += tailText(url: lifecycleURL, maxChars: 20_000)
        out += "\n"

        out += "===== 八、调试日志（Documents/zb_debug.log，取末尾部分）=====\n"
        out += tailText(url: URL(fileURLWithPath: backend.debugLogPath()), maxChars: 200_000)
        out += "\n"

        return out
    }

    private static func logsDirectoryListing() -> String {
        guard let items = try? fm.contentsOfDirectory(at: logsDir, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) else {
            return "(目录不存在)\n"
        }
        var lines: [String] = []
        for url in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            let size = values?.fileSize ?? 0
            let date = values?.contentModificationDate.map { formatted($0) } ?? "?"
            lines.append("  - \(url.lastPathComponent)  \(size) B  \(date)")
        }
        return lines.isEmpty ? "(无日志文件)\n" : lines.joined(separator: "\n") + "\n"
    }

    private static func directoryListing(_ dir: URL, prefix: String, depth: Int, limit: Int) -> String {
        guard depth <= 4, fm.fileExists(atPath: dir.path) else {
            return depth == 0 ? "(备份目录不存在)\n" : ""
        }
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]) else {
            return "(无法读取)\n"
        }
        var lines: [String] = []
        for url in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            if lines.count >= limit { lines.append("  …(列表过长已截断)\n"); break }
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
            let isDir = values?.isDirectory ?? false
            if isDir {
                lines.append("  \(prefix)\(url.lastPathComponent)/\n")
                let sub = directoryListing(url, prefix: prefix + url.lastPathComponent + "/", depth: depth + 1, limit: limit - lines.count)
                if !sub.isEmpty { lines.append(sub) }
            } else {
                let size = values?.fileSize ?? 0
                let date = values?.contentModificationDate.map { formatted($0) } ?? "?"
                lines.append("  \(prefix)\(url.lastPathComponent)  \(size) B  \(date)\n")
            }
        }
        return lines.joined()
    }

    private static func tailText(url: URL, maxChars: Int) -> String {
        guard let data = try? Data(contentsOf: url) else { return "(文件不存在)\n" }
        let text = String(decoding: data, as: UTF8.self)
        if text.count <= maxChars { return text.isEmpty ? "(空文件)\n" : text }
        return "…(前 \(text.count - maxChars) 字符已省略)\n" + String(text.suffix(maxChars))
    }

    static func deviceModelIdentifier() -> String {
        var uts = utsname()
        uname(&uts)
        return withUnsafeBytes(of: &uts.machine) { buf in
            let bytes = buf.prefix(while: { $0 != 0 })
            return String(decoding: Array(bytes), as: UTF8.self)
        }
    }
}

// MARK: - 导出错误报告按钮

/// 「关于」「沙盒设置」「常见问题」共用的错误报告导出按钮。
struct ExportLogRow: View {
    @EnvironmentObject private var state: AppState
    @State private var exporting = false
    @State private var shareItem: ShareItem?
    @State private var exportError: String?

    var body: some View {
        Button {
            exportLogs()
        } label: {
            Label(exporting ? "正在整理报告…" : "导出错误报告", systemImage: "square.and.arrow.up")
        }
        .disabled(exporting)
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.url])
        }
        .alert("导出失败", isPresented: Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
    }

    private func exportLogs() {
        guard !exporting else { return }
        exporting = true
        let snapshot = DiagnosticsCenter.snapshot(from: state)
        DiagnosticsCenter.exportReport(snapshot: snapshot) { url in
            exporting = false
            if let url {
                shareItem = ShareItem(url: url)
            } else {
                exportError = "无法生成错误报告文件，请检查设备存储空间后重试。"
            }
        }
    }
}
