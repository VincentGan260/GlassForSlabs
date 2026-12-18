import SwiftUI
import UIKit

// MARK: - 更新模型

struct UpdateAsset: Equatable {
    let name: String
    let url: URL
    let size: Int64
}

struct UpdateRelease: Identifiable, Equatable {
    let id: String
    let version: String
    let title: String
    let notes: String
    let pageURL: URL
    let publishedAt: Date?
    let ipa: UpdateAsset?
}

enum UpdateDownloadState: Equatable {
    case idle
    case downloading(received: Int64, expected: Int64)
    case finished(URL)
    case failed(String)
}

// MARK: - 版本号工具

enum UpdateVersion {
    /// 当前 App 版本（CFBundleShortVersionString）
    static func current() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static func currentBuild() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
    }

    /// 当前版本 + 构建号（如 "2.1.1#22"），用作「已展示新功能卡片」的键，同版本重打 build 也会再弹一次。
    static func currentStamp() -> String {
        "\(current())#\(currentBuild())"
    }

    /// 解析版本号为数字段，例如 "v2.2" → [2, 2]。找不到时返回 nil。
    static func parse(_ raw: String) -> [Int]? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        // 优先匹配带点的版本号（避免把年份等长数字当成版本），其次退化为任意整数。
        for pattern in ["\\d+(?:\\.\\d+)+", "\\d+"] {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
                  let range = Range(match.range, in: trimmed) else { continue }
            let parts = trimmed[range].split(separator: ".").compactMap { Int($0) }
            if !parts.isEmpty { return parts }
        }
        return nil
    }

    /// 依次从 tag、name 中解析版本号；tag 形如 "Release" 时自动回退到 name（如 "v2.0"）。
    static func parseRelease(tag: String, name: String?) -> [Int]? {
        if let parts = parse(tag) { return parts }
        if let name, let parts = parse(name) { return parts }
        return nil
    }

    static func compare(_ a: [Int], _ b: [Int]) -> Int {
        let count = max(a.count, b.count)
        for i in 0..<count {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x < y ? -1 : 1 }
        }
        return 0
    }

    static func string(_ parts: [Int]) -> String {
        parts.map(String.init).joined(separator: ".")
    }
}

// MARK: - GitHub API 响应

private struct GitHubRelease: Decodable {
    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: URL
    let publishedAt: Date?
    let draft: Bool
    let prerelease: Bool
    let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name, body
        case htmlURL = "html_url"
        case publishedAt = "published_at"
        case draft, prerelease, assets
    }
}

private struct GitHubAsset: Decodable {
    let name: String
    let browserDownloadURL: URL
    let size: Int64

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadURL = "browser_download_url"
        case size
    }
}

enum UpdateCheckError: LocalizedError {
    case http(Int)
    case decode
    case noRelease
    case unknownVersion

    var errorDescription: String? {
        switch self {
        case .http(let code):
            if code == 403 || code == 429 {
                return "GitHub API 返回 HTTP \(code)：请求过于频繁，请稍后再试。"
            }
            return "GitHub API 返回 HTTP \(code)，请稍后重试。"
        case .decode:
            return "无法解析 GitHub Release 数据。"
        case .noRelease:
            return "GitHub 仓库暂无可用的正式 Release。"
        case .unknownVersion:
            return "Release 中没有可识别的版本号。"
        }
    }
}

// MARK: - 检查更新

final class UpdateChecker: ObservableObject {
    static let repoURL = URL(string: "https://github.com/VincentGan260/GlassForSlabs")!
    static let coolapkURL = URL(string: "https://www.coolapk.com/u/2247624")!
    static let releasesAPI = URL(string: "https://api.github.com/repos/VincentGan260/GlassForSlabs/releases?per_page=30")!

    let currentVersion = UpdateVersion.current()

    @Published private(set) var checking = false
    @Published private(set) var statusText = "点按检查"
    /// 发现的新版本（非 nil 时驱动弹窗展示）。
    @Published var availableRelease: UpdateRelease?
    @Published private(set) var latestFound: UpdateRelease?
    @Published private(set) var downloadState: UpdateDownloadState = .idle
    @Published var errorMessage: String?

    private var downloader: IPAFileDownloader?
    private var downloadReleaseID: String?

    var hasUpdateAvailable: Bool { latestFound != nil }

    // MARK: 检查

    func check() {
        guard !checking else { return }
        checking = true
        statusText = "正在检查…"
#if ZB_MOCK_UPDATE
        // 模拟更新测试包：不访问网络，固定返回比当前版本新的假 Release，用于验证弹窗、复制链接与下载进度。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self else { return }
            self.checking = false
            let mock = Self.mockRelease()
            self.latestFound = mock
            self.statusText = "发现新版本 v\(mock.version)（模拟）"
            self.resetDownloadIfNeeded(for: mock)
            self.availableRelease = mock
        }
        return
#endif
        var request = URLRequest(url: Self.releasesAPI, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("ZhiBanGlass/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            let result: Result<(latest: UpdateRelease, newer: UpdateRelease?), Error> = {
                if let error {
                    return .failure(NSError(domain: "UpdateChecker", code: -1,
                                            userInfo: [NSLocalizedDescriptionKey: "网络请求失败：\(error.localizedDescription)"]))
                }
                guard let http = response as? HTTPURLResponse else {
                    return .failure(NSError(domain: "UpdateChecker", code: -2,
                                            userInfo: [NSLocalizedDescriptionKey: "未收到有效的服务器响应。"]))
                }
                guard http.statusCode == 200 else { return .failure(UpdateCheckError.http(http.statusCode)) }
                guard let data else { return .failure(UpdateCheckError.decode) }
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                do {
                    let releases = try decoder.decode([GitHubRelease].self, from: data)
                    return .success(try Self.pickLatest(from: releases, currentVersion: Self.currentVersionString()))
                } catch let err as UpdateCheckError {
                    return .failure(err)
                } catch {
                    return .failure(UpdateCheckError.decode)
                }
            }()

            DispatchQueue.main.async {
                guard let self else { return }
                self.checking = false
                switch result {
                case .failure(let err):
                    let message = (err as? LocalizedError)?.errorDescription ?? err.localizedDescription
                    self.statusText = "检查失败，点按重试"
                    self.errorMessage = message
                case .success(let payload):
                    self.latestFound = payload.newer
                    if let newer = payload.newer {
                        self.statusText = "发现新版本 v\(newer.version)"
                        self.resetDownloadIfNeeded(for: newer)
                        self.availableRelease = newer
                    } else {
                        self.statusText = "已是最新版本"
                        self.resetDownloadIfNeeded(for: nil)
                    }
                }
            }
        }.resume()
    }

    /// 点击「检查更新」行：已有结果时重新打开弹窗，否则重新请求。
    func handleRowTap() {
        if let found = latestFound {
            availableRelease = found
        } else {
            check()
        }
    }

    private static func currentVersionString() -> String {
        // 避免在后台线程访问实例状态，直接读 Bundle。
        UpdateVersion.current()
    }

#if ZB_MOCK_UPDATE
    /// 模拟更新测试包专用的假 Release：版本固定 9.9.9；下载地址指向真实 v2.1 IPA，用来验证进度与保存。
    private static func mockRelease() -> UpdateRelease {
        let ipaURL = URL(string: "https://github.com/VincentGan260/GlassForSlabs/releases/download/v2.1/GlassForSlabs_2.1.ipa")!
        let asset = UpdateAsset(name: "GlassForSlabs_2.1.ipa", url: ipaURL, size: 7_713_603)
        let notes = """
        这是「模拟更新」测试包的假版本，仅用于验证检查更新流程。
        • 版本号固定为 9.9.9，代表比当前版本更新。
        • 点「下载 IPA」会真实下载 v2.1 安装包，可查看实时进度与保存结果。
        • 复制下载链接同样可用；正式发布包不会包含这段逻辑。
        """
        return UpdateRelease(
            id: "mock-9.9.9",
            version: "9.9.9",
            title: "v9.9.9 模拟更新",
            notes: notes,
            pageURL: URL(string: "https://github.com/VincentGan260/GlassForSlabs/releases")!,
            publishedAt: Date(),
            ipa: asset
        )
    }
#endif

    /// 从 Release 列表挑选版本最高的正式版，并判断是否比当前版本新。
    private static func pickLatest(from releases: [GitHubRelease], currentVersion: String) throws -> (latest: UpdateRelease, newer: UpdateRelease?) {
        let stable = releases.filter { !$0.draft && !$0.prerelease }
        let pool = stable.isEmpty ? releases.filter { !$0.draft } : stable
        guard !pool.isEmpty else { throw UpdateCheckError.noRelease }

        var best: (release: GitHubRelease, parts: [Int])?
        for release in pool {
            guard let parts = UpdateVersion.parseRelease(tag: release.tagName, name: release.name) else { continue }
            guard let current = best else {
                best = (release, parts)
                continue
            }
            let order = UpdateVersion.compare(parts, current.parts)
            if order > 0 {
                best = (release, parts)
            } else if order == 0 {
                let lhsDate = release.publishedAt ?? .distantPast
                let rhsDate = current.release.publishedAt ?? .distantPast
                if lhsDate > rhsDate { best = (release, parts) }
            }
        }
        guard let chosen = best else { throw UpdateCheckError.unknownVersion }

        let version = UpdateVersion.string(chosen.parts)
        let ipaAssets = chosen.release.assets
            .filter { $0.name.lowercased().hasSuffix(".ipa") }
            .sorted { lhs, rhs in
                let lHit = lhs.name.contains(version)
                let rHit = rhs.name.contains(version)
                if lHit != rHit { return lHit }
                return lhs.size > rhs.size
            }
        let ipa = ipaAssets.first.map { UpdateAsset(name: $0.name, url: $0.browserDownloadURL, size: $0.size) }
        let title = (chosen.release.name?.isEmpty == false ? chosen.release.name! : "v\(version)")
        let notes = (chosen.release.body ?? "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let latest = UpdateRelease(id: "\(chosen.release.tagName)#\(version)#\(chosen.release.htmlURL.absoluteString)",
                                   version: version,
                                   title: title,
                                   notes: notes,
                                   pageURL: chosen.release.htmlURL,
                                   publishedAt: chosen.release.publishedAt,
                                   ipa: ipa)

        let currentParts = UpdateVersion.parse(currentVersion) ?? [0]
        let newer = UpdateVersion.compare(chosen.parts, currentParts) > 0 ? latest : nil
        return (latest, newer)
    }

    // MARK: 下载

    private func resetDownloadIfNeeded(for release: UpdateRelease?) {
        let newID = release?.id
        guard newID != downloadReleaseID else { return }
        downloader?.cancel()
        downloader = nil
        downloadReleaseID = newID
        downloadState = .idle
    }

    func startDownload(for release: UpdateRelease) {
        guard let asset = release.ipa else {
            downloadState = .failed("该 Release 没有附带 IPA 文件，请复制下载链接后在浏览器中打开。")
            return
        }
        if case .finished(let url) = downloadState, FileManager.default.fileExists(atPath: url.path) {
            return
        }
        downloader?.cancel()
        downloadReleaseID = release.id
        downloadState = .downloading(received: 0, expected: asset.size)

        let task = IPAFileDownloader(asset: asset) { [weak self] state in
            guard let self, self.downloadReleaseID == release.id else { return }
            self.downloadState = state
            switch state {
            case .finished, .failed:
                self.downloader = nil
            default:
                break
            }
        }
        downloader = task
        task.start()
    }

    func cancelDownload() {
        downloader?.cancel()
        downloader = nil
        downloadState = .idle
    }
}

// MARK: - IPA 下载器

/// 使用 URLSessionDownloadTask 下载 IPA 到本 App 沙盒 `Documents/Updates/`。
/// 回调统一切到主线程；不依赖第三方库，下载期间需要保持 App 在前台。
final class IPAFileDownloader: NSObject, URLSessionDownloadDelegate {
    private let asset: UpdateAsset
    private let onUpdate: (UpdateDownloadState) -> Void
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var expected: Int64
    private var lastReported: Int64 = -1
    private var lastReportTime: TimeInterval = 0
    private var savedURL: URL?
    private var failure: String?
    private var completed = false

    init(asset: UpdateAsset, onUpdate: @escaping (UpdateDownloadState) -> Void) {
        self.asset = asset
        self.expected = asset.size
        self.onUpdate = onUpdate
        super.init()
    }

    func start() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 1800
        let queue = OperationQueue.main
        queue.maxConcurrentOperationCount = 1
        let session = URLSession(configuration: config, delegate: self, delegateQueue: queue)
        self.session = session
        var request = URLRequest(url: asset.url)
        request.setValue("ZhiBanGlass", forHTTPHeaderField: "User-Agent")
        let task = session.downloadTask(with: request)
        self.task = task
        task.resume()
    }

    func cancel() {
        guard !completed else { return }
        completed = true
        task?.cancel()
        session?.invalidateAndCancel()
        task = nil
        session = nil
    }

    private static func safeFileName(_ raw: String) -> String {
        var name = (raw as NSString).lastPathComponent
        let bad = CharacterSet(charactersIn: "/\\:*?\"<>|\0")
        name = name.components(separatedBy: bad).joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty || name == "." || name == ".." { name = "GlassForSlabs.ipa" }
        if !name.lowercased().hasSuffix(".ipa") { name += ".ipa" }
        return name
    }

    // MARK: URLSessionDownloadDelegate

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard !completed else { return }
        if totalBytesExpectedToWrite > 0 { expected = totalBytesExpectedToWrite }
        let now = ProcessInfo.processInfo.systemUptime
        let step = max(expected / 200, 64 * 1024)
        if lastReported >= 0, totalBytesWritten - lastReported < step, now - lastReportTime < 0.15 { return }
        lastReported = totalBytesWritten
        lastReportTime = now
        onUpdate(.downloading(received: totalBytesWritten, expected: expected))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard !completed else { return }
        if let http = downloadTask.response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            failure = "下载链接返回 HTTP \(http.statusCode)"
            return
        }
        do {
            let fm = FileManager.default
            let dir = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Updates", isDirectory: true)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let destination = dir.appendingPathComponent(Self.safeFileName(asset.name))
            if fm.fileExists(atPath: destination.path) {
                try fm.removeItem(at: destination)
            }
            try fm.moveItem(at: location, to: destination)
            savedURL = destination
        } catch {
            failure = "保存 IPA 失败：\(error.localizedDescription)"
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard !completed else { return }
        completed = true
        session.invalidateAndCancel()
        self.session = nil
        self.task = nil

        if let error {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
            onUpdate(.failed("下载失败：\(error.localizedDescription)"))
            return
        }
        if let failure {
            onUpdate(.failed(failure))
            return
        }
        if let savedURL {
            onUpdate(.finished(savedURL))
        } else {
            onUpdate(.failed("下载完成但未生成文件，请重试。"))
        }
    }
}
