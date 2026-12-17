import SwiftUI
import UIKit

/// 发现新版本后的操作弹窗：更新说明 + 复制下载链接 / 带进度的 IPA 下载。
struct UpdateSheet: View {
    let release: UpdateRelease
    @ObservedObject var checker: UpdateChecker
    @Environment(\.dismiss) private var dismiss

    @State private var copied = false
    @State private var shareItem: ShareItem?

    private var downloadLink: URL? {
        release.ipa?.url ?? release.pageURL
    }

    private var copyLinkTitle: String {
        if copied { return "已复制下载链接" }
        return release.ipa == nil ? "复制 Release 页面链接" : "复制下载链接"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    notesCard
                    if let ipa = release.ipa {
                        assetRow(ipa)
                    } else {
                        Label("该 Release 未附带 IPA 文件，可复制链接后在浏览器中打开。", systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                    downloadSection
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.soft, for: .vertical)
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("检查更新")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .safeAreaBar(edge: .bottom) {
                actionBar
            }
        }
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.url])
        }
    }

    // MARK: 头部

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            AppLogoMark(size: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text("发现新版本")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("v\(release.version)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                Text("当前版本 \(checker.currentVersion)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 4)
    }

    // MARK: 更新说明

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("更新内容").font(.headline)
                if let date = release.publishedAt {
                    Spacer(minLength: 8)
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Text(release.notes.isEmpty ? "该版本暂无更新说明。" : release.notes)
                .font(.subheadline)
                .foregroundStyle(release.notes.isEmpty ? .secondary : .primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: 安装包信息

    private func assetRow(_ ipa: UpdateAsset) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "shippingbox.fill")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(ipa.name)
                    .font(.footnote.monospaced())
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("\(byteText(ipa.size)) · IPA")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: 下载进度

    @ViewBuilder
    private var downloadSection: some View {
        switch checker.downloadState {
        case .idle:
            EmptyView()
        case .downloading(let received, let expected):
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("正在下载 IPA…").font(.subheadline.weight(.medium))
                    Spacer(minLength: 8)
                    if expected > 0 {
                        Text("\(percentText(received, expected))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                if expected > 0 {
                    ProgressView(value: Double(min(received, expected)), total: Double(expected))
                } else {
                    ProgressView()
                }
                Text(expected > 0
                     ? "\(byteText(received)) / \(byteText(expected))"
                     : "已下载 \(byteText(received))")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text("下载期间请保持本应用在前台；完成后可在「文件」App → 我的 iPhone → 直板也要玻璃 → Updates 中找到 IPA。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        case .finished(let url):
            VStack(alignment: .leading, spacing: 8) {
                Label("下载完成：\(url.lastPathComponent)", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .lineLimit(2)
                Text("已保存到「文件」App → 我的 iPhone → 直板也要玻璃 → Updates。IPA 无法直接安装，请点「分享 / 存储到文件」发送到 SideStore 等工具重签后安装。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: 底部操作

    @ViewBuilder
    private var actionBar: some View {
        VStack(spacing: 10) {
            switch checker.downloadState {
            case .downloading:
                Button(role: .destructive) {
                    checker.cancelDownload()
                } label: {
                    Label("取消下载", systemImage: "xmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
                .controlSize(.large)

            case .finished(let url):
                Button {
                    shareItem = ShareItem(url: url)
                } label: {
                    Label("分享 / 存储到文件", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                copyLinkButton

            case .idle, .failed:
                if release.ipa != nil {
                    Button {
                        checker.startDownload(for: release)
                    } label: {
                        Label(downloadButtonTitle, systemImage: "arrow.down.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                }
                copyLinkButton
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .frame(maxWidth: 560)
    }

    private var downloadButtonTitle: String {
        if case .failed = checker.downloadState { return "重新下载 IPA" }
        if let ipa = release.ipa { return "下载 IPA（\(byteText(ipa.size))）" }
        return "下载 IPA"
    }

    private var copyLinkButton: some View {
        Button {
            guard let link = downloadLink else { return }
            UIPasteboard.general.string = link.absoluteString
            copied = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } label: {
            Label(copyLinkTitle, systemImage: copied ? "checkmark" : "doc.on.doc")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
        .disabled(downloadLink == nil)
    }

    // MARK: 格式化

    private func byteText(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func percentText(_ received: Int64, _ expected: Int64) -> String {
        guard expected > 0 else { return "" }
        let pct = max(0, min(100, Int((Double(received) / Double(expected) * 100).rounded())))
        return "\(pct)%"
    }
}
