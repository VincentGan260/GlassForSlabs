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

    /// 本版本新增内容（v2.1.1，下次发版时同步更新）。
    /// 顺序：新增应用 → 问题修复 → 新增功能。
    private let features: [Feature] = [
        Feature(id: "xhs", icon: "book.fill",
                title: "小红书稳定性加强",
                detail: "写入前核验最近运行版本与配置是否仍在变化，折叠机型数组补充具体机型名；详情页新增断网提示与开启前确认，降低被服务端写回的概率。"),
        Feature(id: "fix", icon: "wrench.and.screwdriver",
                title: "问题修复",
                detail: "修复自查页「签名身份」误报：SideStore / LCSign 重签后不再显示异常，也无需修改 Bundle ID；诊断报告补充签名身份信息。"),
        Feature(id: "sandbox", icon: "bolt.horizontal",
                title: "沙盒检测优化",
                detail: "VoiceShortcuts 握手失败或连接中断时立即返回并短暂复用失败结果，无可用逃逸通道时跳过耗时扫描，减少界面长时间转圈。")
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
