import SwiftUI

/// 更新到新版本后只展示一次的「新功能」卡片弹窗（仿 iOS 打开更新后应用的 What's New 卡片）。
struct WhatsNewView: View {
    @EnvironmentObject private var state: AppState

    private var version: String { UpdateVersion.current() }

    private struct Feature: Identifiable {
        let id: String
        let icon: String
        let title: String
        let detail: String
    }

    /// 本版本新增内容（v2.2，下次发版时同步更新）。
    /// 顺序：新增应用 → 问题修复 → 新增功能。
    private let features: [Feature] = [
        Feature(id: "tiktok", icon: "music.note",
                title: "TikTok 恢复写入",
                detail: "支持 TikTok 48.3.0，同步底栏配置与启动快照，检查、开启和还原都可以使用。"),
        Feature(id: "facebook", icon: "person.2.fill",
                title: "新增 Facebook",
                detail: "开启系统原生玻璃底栏，作用于当前安装的全部账号。"),
        Feature(id: "instagram", icon: "camera.fill",
                title: "新增 Instagram",
                detail: "按账号设置玻璃底栏，可选系统原生样式或 Instagram 样式。"),
        Feature(id: "youtube", icon: "play.rectangle.fill",
                title: "新增 YouTube",
                detail: "开启播放器控制栏、迷你播放器等毛玻璃效果；首页底部导航暂不支持。"),
        Feature(id: "faq", icon: "checklist",
                title: "问题自查更好懂",
                detail: "去掉专业术语，直接告诉你每一步怎么做；共享证书无法访问时会提示把 Bundle ID 改成证书对应的包名。"),
        Feature(id: "report", icon: "doc.text",
                title: "错误报告更完整",
                detail: "自查页只保留关键步骤，详细检测结果和操作日志统一写进导出的错误报告。")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    AppLogoMark(size: 92)
                        .shadow(color: .black.opacity(0.14), radius: 16, y: 6)
                        .accessibilityHidden(true)
                    Text("直板也要玻璃")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("版本 \(version) 新功能")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text("感谢更新！本次 \(version) 带来以下改进。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 12)

                resaleWarning

                VStack(alignment: .leading, spacing: 22) {
                    ForEach(features) { feature in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: feature.icon)
                                .font(.title2)
                                .foregroundStyle(.tint)
                                .frame(width: 34)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(feature.title)
                                    .font(.headline)
                                Text(feature.detail)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: 520)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        .safeAreaBar(edge: .bottom) {
            Button {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                state.dismissWhatsNew()
            } label: {
                Text("继续").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .frame(maxWidth: 520)
            .padding()
        }
    }

    /// 精简的严禁倒卖警告：位于图标与标题下方、更新日志上方。
    private var resaleWarning: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("严禁倒卖")
                    .font(.headline)
            } icon: {
                Image(systemName: "exclamationmark.octagon.fill")
                    .font(.headline)
            }
            .foregroundStyle(.red)
            .accessibilityAddTraits(.isHeader)
            Text("本工具以 GPL-3.0 免费开源，严禁倒卖、售卖安装包或付费代装；请仅从作者 GitHub 仓库或本人渠道获取。")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.red.opacity(0.28), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}
