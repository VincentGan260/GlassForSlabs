import Foundation

/// 备份镜像状态（供「备份与恢复」页面展示）。
struct BackupMirrorStatus: Equatable {
    var enabled: Bool = false
    var cloudReady: Bool = false
    var cloudPath: String = ""
    var localFiles: Int = 0
    var cloudFiles: Int = 0
    var lastSync: String = ""
    var message: String = ""
}

/// 备份持久化：
/// 1) 可选把本机 Documents/Backups 镜像到 iCloud 云盘（需 iCloud 云盘开启，默认关闭，可在「备份与恢复」中开启）；
/// 2) 提供备份包的导出 / 导入（文件 App / 分享面板），不依赖 iCloud 云盘或沙盒逃逸；
/// 3) 启动时若本地没有备份且云端有镜像，则自动从 iCloud 云盘恢复。
enum BackupStore {
    static let enabledKey = "ZBBackupMirrorEnabled"
    private static let bootstrappedKey = "ZBBackupMirrorBootstrapped"

    /// iCloud 云盘根目录（与本 App 的 hotd0g 书签载体一致）。
    static let cloudRoot = "/private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs"
    static let mirrorFolder = "直板也要玻璃备份"

    private static let queue = DispatchQueue(label: "com.vct.glassforslabs.backup")
    private static var cloudChecked = false
    private static var cloudReady = false
    private static var lastMessage = ""
    private static var lastSync = ""

    static var documentsRoot: String {
        (NSHomeDirectory() as NSString).appendingPathComponent("Documents")
    }
    static var localRoot: String {
        (documentsRoot as NSString).appendingPathComponent("Backups")
    }
    static var cloudFolder: String {
        cloudRoot + "/" + mirrorFolder
    }
    static var cloudBackupRoot: String {
        cloudFolder + "/Backups"
    }
    static var isEnabled: Bool {
        if UserDefaults.standard.object(forKey: enabledKey) == nil { return false }
        return UserDefaults.standard.bool(forKey: enabledKey)
    }

    // MARK: - 启动与自动同步

    /// App 启动时调用（需在后台队列）：开启镜像时检查 iCloud 云盘、首次从云端恢复并同步一次。
    static func startupIfEnabled() {
        guard isEnabled else { return }
        queue.async {
            guard ensureCloudAccessLocked(force: true) else { return }
            _ = syncLocked()
        }
    }

    /// 每次模块操作完成后调用（非阻塞，内部排队）。
    static func syncAfterOperation() {
        guard isEnabled else { return }
        queue.async {
            if !cloudChecked {
                guard ensureCloudAccessLocked(force: false) else { return }
            }
            guard cloudReady else { return }
            _ = syncLocked()
        }
    }

    // MARK: - 状态与控制

    /// 异步读取缓存状态（不阻塞调用线程，也不触发新的网络/授权请求）。
    /// 使用 queue.async 而非 queue.sync：即使启动时的云盘授权仍在等待，也不会让界面等待锁。
    static func fetchStatus(_ completion: @escaping (BackupMirrorStatus) -> Void) {
        queue.async {
            let localCount = regularFiles(under: localRoot).count
            let cloudCount = cloudReady ? regularFiles(under: cloudBackupRoot).count : 0
            let snapshot = BackupMirrorStatus(enabled: isEnabled, cloudReady: cloudReady,
                                              cloudPath: cloudFolder, localFiles: localCount,
                                              cloudFiles: cloudCount, lastSync: lastSync, message: lastMessage)
            DispatchQueue.main.async { completion(snapshot) }
        }
    }

    /// 强制重新检测 iCloud 云盘访问并同步（同步返回，请在后台线程调用）。
    static func syncNow() -> (ok: Bool, message: String) {
        queue.sync {
            guard ensureCloudAccessLocked(force: true) else { return (false, lastMessage) }
            let ok = syncLocked()
            return (ok, lastMessage)
        }
    }

    /// 强制重新检测 iCloud 云盘访问，不执行同步（同步返回，请在后台线程调用）。
    static func checkCloudAccess() -> (ok: Bool, message: String) {
        queue.sync {
            let ok = ensureCloudAccessLocked(force: true)
            return (ok, ok ? "iCloud 云盘可写" : lastMessage)
        }
    }

    /// 从 iCloud 云盘补充本地缺失的备份文件（不覆盖本地已有文件，不删除云端文件）。
    static func restoreMissingFromCloud() -> (ok: Bool, message: String) {
        queue.sync {
            guard ensureCloudAccessLocked(force: true) else { return (false, lastMessage) }
            let fm = FileManager.default
            let cloud = regularFiles(under: cloudBackupRoot)
            var copied = 0, failed = 0
            for rel in cloud.keys.sorted() {
                let dst = localRoot + "/" + rel
                if fm.fileExists(atPath: dst) { continue }
                do {
                    try fm.createDirectory(atPath: (dst as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
                    try fm.copyItem(atPath: cloudBackupRoot + "/" + rel, toPath: dst)
                    copied += 1
                } catch {
                    failed += 1
                    lastMessage = "恢复 \(rel) 失败：\(error.localizedDescription)"
                }
            }
            UserDefaults.standard.set(true, forKey: bootstrappedKey)
            if failed == 0 {
                lastMessage = copied > 0 ? "已从 iCloud 云盘补充 \(copied) 个备份文件" : "本地备份已完整，无需补充"
            }
            return (failed == 0, lastMessage)
        }
    }

    /// 停止镜像时调用：重置会话内的云端状态，避免下次开启沿用旧结果。
    static func resetSession() {
        queue.async {
            cloudChecked = false
            cloudReady = false
        }
    }

    // MARK: - 导出 / 导入

    /// 把本地 Documents/Backups 打包为二进制 plist 备份包。
    static func exportArchive() throws -> Data {
        let meta = regularFiles(under: localRoot)
        var files: [String: Data] = [:]
        for rel in meta.keys.sorted() {
            if let d = try? Data(contentsOf: URL(fileURLWithPath: localRoot + "/" + rel)) {
                files[rel] = d
            }
        }
        let payload: [String: Any] = ["format": 1, "created": Date(), "files": files]
        return try PropertyListSerialization.data(fromPropertyList: payload, format: .binary, options: 0)
    }

    /// 生成临时备份包文件路径（用于分享面板导出）。
    static func makeExportFile() throws -> URL {
        let data = try exportArchive()
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyyMMdd-HHmmss"
        let name = "直板也要玻璃备份-\(df.string(from: Date())).zbbackup"
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(name)
        try data.write(to: url, options: .atomic)
        return url
    }

    /// 导入备份包：只补充本地缺失文件，不覆盖已有备份；逐条校验相对路径，防止越界写入。
    static func importArchive(_ data: Data) throws -> (imported: Int, skipped: Int) {
        let obj = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard let dict = obj as? [String: Any],
              let format = dict["format"] as? Int, format >= 1,
              let rawFiles = dict["files"] as? [String: Any] else {
            throw NSError(domain: "BackupStore", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "不是有效的备份包文件"])
        }
        let fm = FileManager.default
        let rootStd = (localRoot as NSString).standardizingPath
        let rootPrefix = rootStd.hasSuffix("/") ? rootStd : rootStd + "/"
        var imported = 0, skipped = 0
        for (rel, value) in rawFiles {
            guard let data = value as? Data else { skipped += 1; continue }
            if rel.isEmpty || rel.hasPrefix("/") || rel.contains("\0") { skipped += 1; continue }
            let comps = rel.split(separator: "/", omittingEmptySubsequences: false)
            if comps.contains(where: { $0 == ".." || $0 == "." || $0.isEmpty }) { skipped += 1; continue }
            let dst = rootStd + "/" + rel
            let std = (dst as NSString).standardizingPath
            guard std.hasPrefix(rootPrefix) else { skipped += 1; continue }
            if fm.fileExists(atPath: std) { skipped += 1; continue }
            do {
                try fm.createDirectory(atPath: (std as NSString).deletingLastPathComponent,
                                       withIntermediateDirectories: true)
                try data.write(to: URL(fileURLWithPath: std), options: .atomic)
                imported += 1
            } catch {
                skipped += 1
            }
        }
        return (imported, skipped)
    }

    // MARK: - 内部实现

    private static func timestamp() -> String {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df.string(from: Date())
    }

    private static func regularFiles(under root: String) -> [String: (size: Int64, mtime: Date)] {
        var result: [String: (size: Int64, mtime: Date)] = [:]
        let fm = FileManager.default
        guard let en = fm.enumerator(atPath: root) else { return result }
        for case let rel as String in en {
            let name = (rel as NSString).lastPathComponent
            if name.hasPrefix(".") { continue }
            let full = root + "/" + rel
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue {
                if let attrs = try? fm.attributesOfItem(atPath: full) {
                    let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
                    let mtime = (attrs[.modificationDate] as? Date) ?? Date.distantPast
                    result[rel] = (size, mtime)
                }
            }
        }
        return result
    }

    /// 申请并验证 iCloud 云盘目录可写。仅在 queue 内调用。
    private static func ensureCloudAccessLocked(force: Bool) -> Bool {
        if cloudChecked && !force { return cloudReady }
        cloudChecked = true
        cloudReady = false
        let fm = FileManager.default
        if !fm.fileExists(atPath: documentsRoot) {
            try? fm.createDirectory(atPath: documentsRoot, withIntermediateDirectories: true)
        }
        let h = ZBCloudDriveGrant(cloudRoot)
        if h < 0 {
            lastMessage = "无法访问 iCloud 云盘（请确认已开启 iCloud 云盘并登录 Apple ID）"
            cloudReady = false
            return false
        }
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: cloudRoot, isDirectory: &isDir), isDir.boolValue else {
            lastMessage = "未找到 iCloud 云盘目录（请先在设置中开启 iCloud 云盘）"
            cloudReady = false
            return false
        }
        do {
            if !fm.fileExists(atPath: cloudBackupRoot) {
                try fm.createDirectory(atPath: cloudBackupRoot, withIntermediateDirectories: true)
            }
            let probe = cloudFolder + "/.zb_write_probe"
            try Data([0x5a, 0x42]).write(to: URL(fileURLWithPath: probe), options: .atomic)
            try? fm.removeItem(atPath: probe)
        } catch {
            lastMessage = "iCloud 云盘目录不可写：\(error.localizedDescription)"
            cloudReady = false
            return false
        }
        cloudReady = true
        return true
    }

    /// 首次成功连接云端时：本地没有任何备份而云端有镜像，则先回填本地；完成后写引导标记。
    /// 仅在 queue 内调用；调用前需 cloudReady。
    private static func restoreIfBootstrappingLocked() -> Bool {
        if UserDefaults.standard.bool(forKey: bootstrappedKey) { return true }
        let fm = FileManager.default
        let localCount = regularFiles(under: localRoot).count
        let cloud = regularFiles(under: cloudBackupRoot)
        var restored = 0, failed = 0
        if localCount == 0 && !cloud.isEmpty {
            for rel in cloud.keys.sorted() {
                let src = cloudBackupRoot + "/" + rel
                let dst = localRoot + "/" + rel
                do {
                    try fm.createDirectory(atPath: (dst as NSString).deletingLastPathComponent,
                                           withIntermediateDirectories: true)
                    if fm.fileExists(atPath: dst) { continue }
                    try fm.copyItem(atPath: src, toPath: dst)
                    restored += 1
                } catch {
                    failed += 1
                    lastMessage = "从 iCloud 云盘恢复 \(rel) 失败：\(error.localizedDescription)"
                }
            }
            if failed == 0 && restored > 0 {
                lastMessage = "已从 iCloud 云盘恢复 \(restored) 个备份文件"
            }
        }
        if failed == 0 {
            UserDefaults.standard.set(true, forKey: bootstrappedKey)
            return true
        }
        return false
    }

    /// 把本地备份精确镜像到云端：复制新增/变化文件，删除云端多余文件。仅在 queue 内调用。
    private static func syncLocked() -> Bool {
        guard cloudReady else { return false }
        guard restoreIfBootstrappingLocked() else { return false }
        let fm = FileManager.default
        let local = regularFiles(under: localRoot)
        let cloud = regularFiles(under: cloudBackupRoot)
        var copied = 0, removed = 0, failed = 0

        for (rel, info) in local {
            let src = localRoot + "/" + rel
            let dst = cloudBackupRoot + "/" + rel
            if let ci = cloud[rel], ci.size == info.size,
               abs(ci.mtime.timeIntervalSince(info.mtime)) < 1.0 {
                continue
            }
            do {
                let dir = (dst as NSString).deletingLastPathComponent
                if !fm.fileExists(atPath: dir) {
                    try fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
                }
                if fm.fileExists(atPath: dst) { try fm.removeItem(atPath: dst) }
                try fm.copyItem(atPath: src, toPath: dst)
                try? fm.setAttributes([.modificationDate: info.mtime], ofItemAtPath: dst)
                copied += 1
            } catch {
                failed += 1
                lastMessage = "同步 \(rel) 失败：\(error.localizedDescription)"
            }
        }

        for rel in cloud.keys where local[rel] == nil {
            let dst = cloudBackupRoot + "/" + rel
            do {
                try fm.removeItem(atPath: dst)
                removed += 1
            } catch {
                failed += 1
            }
        }

        removeEmptyDirs(under: cloudBackupRoot, fm: fm)
        lastSync = timestamp()
        if failed == 0 {
            if copied == 0 && removed == 0 {
                lastMessage = "备份已是最新"
            } else {
                lastMessage = "已同步到 iCloud 云盘：更新 \(copied) 个，移除 \(removed) 个"
            }
        }
        return failed == 0
    }

    private static func removeEmptyDirs(under root: String, fm: FileManager) {
        guard let en = fm.enumerator(atPath: root) else { return }
        var dirs: [String] = []
        for case let rel as String in en {
            let full = root + "/" + rel
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue {
                dirs.append(full)
            }
        }
        for d in dirs.sorted(by: { $0.count > $1.count }) {
            if let items = try? fm.contentsOfDirectory(atPath: d), items.isEmpty {
                try? fm.removeItem(atPath: d)
            }
        }
    }
}
