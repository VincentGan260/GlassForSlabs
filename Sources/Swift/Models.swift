import SwiftUI

// MARK: - 模块定义

enum ModuleKind: String, Hashable {
    case qq, wechat, wecom, x, jd, weibo, taobao, bili, dp, xhs, tiktok, facebook, messenger, instagram, youtube, tencentvideo, spotify
}

enum ModuleAction {
    case inspect
    case enable
    case disable
    case restore

    var title: String {
        switch self {
        case .inspect: return "检查状态"
        case .enable: return "开启"
        case .disable: return "关闭"
        case .restore: return "还原"
        }
    }
}

extension ModuleAction {
    /// 映射到 IoSBosed 的分发动作（ISBModuleRegistry.perform）。
    var isbAction: ISBAction {
        switch self {
        case .inspect: return .inspect
        case .enable:  return .enable
        case .disable: return .disable
        case .restore: return .restore
        }
    }
}

struct AppModule: Identifiable, Hashable {
    let id: String
    let kind: ModuleKind
    let title: String
    let subtitle: String
    let tag: String
    let detail: String
    let symbol: String
    let colors: [Color]
    let notes: [String]
    /// 固定的目标 App 包名（同一 App 的国内 / 国际版拆成两个模块时使用）；为空则按 option 选择。
    var bundleID: String? = nil

    static let allModules: [AppModule] = [
        AppModule(
            id: "qq", kind: .qq, title: "QQ",
            subtitle: "按 QQ 号写入偏好 · 兼容旧版 MMKV",
            tag: "让日常交流多一点通透",
            detail: "按 QQ 号改写偏好 plist 的 qq_liquid_glass_enabled_<uin>（QQ 9.3.95 的 NSUserDefaults 开关），并兼容双写旧版 MMKV 键；首次操作保存原始状态，还原时按账号恢复。",
            symbol: "bubble.left.and.bubble.right.fill",
            colors: [Color(red: 0.20, green: 0.72, blue: 0.98), Color(red: 0.10, green: 0.45, blue: 0.95)],
            notes: ["偏好文件：Library/Preferences/com.tencent.mqq.plist",
                    "开关键：qq_liquid_glass_enabled_<uin>（NSUserDefaults 布尔值）",
                    "兼容键：Documents/mmkv/<uin>_mmkv.UnitedConfig.storage 的 qq_liquid_glass_enabled_key_switch",
                    "QQ 9.3.95 需 iOS 27 及以上、非 SE 机型；请先完全退出 QQ 再操作。"]
        ),
        AppModule(
            id: "wechat", kind: .wechat, title: "微信",
            subtitle: "按账号缓存开启 · Duo 搜索样式",
            tag: "熟悉的聊天，轻盈的新样式",
            detail: "整合 WCLab 的微信实验缓存引擎，写入 clicfg_ios26_redesign_enabled（液态玻璃界面）；首次操作保存原始状态快照，关闭时解锁并还原。",
            symbol: "message.fill",
            colors: [Color(red: 0.18, green: 0.82, blue: 0.38), Color(red: 0.05, green: 0.58, blue: 0.28)],
            notes: ["数据位置：Library/Caches/<账号哈希>/mmexpt（exptappkey.cache / exptappitem.cache）",
                    "实验键：clicfg_ios26_redesign_enabled（液态玻璃界面）",
                    "写入后锁定缓存防微信回写；关闭时解锁并还原原始值",
                    "请先完全退出微信（上滑结束进程）后再操作。"]
        ),
        AppModule(
            id: "wecom", kind: .wecom, title: "企业微信",
            subtitle: "关闭旧外观回退 · 原生 Solarium 玻璃",
            tag: "让工作沟通也通透起来",
            detail: "企业微信 5.0.16 以 SDK 27 编译，系统默认渲染 Liquid Glass，但内置的 WWKSolariumCompatibility 会在非折叠屏启动时把 UIKit 的 Solarium 标志改回 0、强制回退旧外观。本模块在 WeAppCoreSDK 的 MemoryMappedKV（Documents/MMappedKV/mmkv.default）末尾追加 WWKLegacyUIKitAppearanceForceEnabled = -1（关闭旧外观回退），并同步重算 .crc 的 CRC 与 actualSize；文件为 mmap 映射，写入不改变大小。首次写入前自动备份原始配置（state.plist，绑定当前容器）；关闭/还原时只在日志末尾追加关闭值，保留企业微信后来追加的其他条目。",
            symbol: "briefcase.fill",
            colors: [Color(red: 0.16, green: 0.50, blue: 0.96), Color(red: 0.06, green: 0.32, blue: 0.82)],
            notes: ["目标文件：Documents/MMappedKV/mmkv.default 与 mmkv.default.crc（各 16384 B）",
                    "开关键：WWKLegacyUIKitAppearanceForceEnabled（int32 varint：-1 开启 / 1 强制回退 / 缺失跟随设备）",
                    "原理：企业微信在非折叠屏启动时会把 UIKit 的 Solarium 标志改回 0；写入 -1 后跳过该回退，保留系统液态玻璃底栏",
                    "企业微信每次启动会继续向文件末尾追加自己的条目，属正常现象",
                    "备份位置：本 App Documents/Backups/WeCom/state.plist（单份基线，绑定当前容器）；请先完全退出企业微信再操作。"]
        ),
        AppModule(
            id: "x", kind: .x, title: "X",
            subtitle: "12.53 七项灰度 · 官方高光入口",
            tag: "让时间线多一点通透",
            detail: "按 X 12.53（Build 29）实现：按账号改写 Documents/com.twitter.TFSFeatureSwitches.config 中 app.featureswitches.4.<accountID> 归档的 overrideConfig.values，开启时写入七项液态玻璃布尔灰度（主开关 ios_liquid_glass_redesign_enabled、quick composer、post zoom、coverage scroll steps、jetfuel，以及官方高光入口条件 ios_liquid_glass_tab_bar_no_highlights_enabled 与 ios_liquid_glass_tab_bar_highlights_setting_enabled）和原兼容字符串 dummy_test1。当前登录账号同步 Library/Preferences/com.atebits.Tweetie2.plist 的 T1LiquidGlassRedesignPersistedGate 与 LiquidGlassTabBarHighlightsEnabled：官方高光入口默认开放，Highlight selected tab 默认关闭，可在 X「设置和隐私 → 外观」中开启，补齐配置时保留用户已记录的高光选择。关闭与恢复按字段还原，保留其他配置的后续变化。",
            symbol: "xmark",
            colors: [Color(red: 0.16, green: 0.17, blue: 0.20), Color(red: 0.02, green: 0.02, blue: 0.03)],
            notes: ["包名：com.atebits.Tweetie2（X 12.53 Build 29）",
                    "账号归档：Documents/com.twitter.TFSFeatureSwitches.config/app.featureswitches.4.<accountID>（NSKeyedArchiver）",
                    "七项灰度：ios_liquid_glass_redesign_enabled（主开关）、ios_liquid_glass_redesign_quick_composer_enabled、ios_liquid_glass_post_zoom_enabled、ios_liquid_glass_coverage_scroll_steps_enabled、ios_jetfuel_liquid_glass_enabled、ios_liquid_glass_tab_bar_no_highlights_enabled、ios_liquid_glass_tab_bar_highlights_setting_enabled；兼容字符串 dummy_test1",
                    "当前登录账号偏好：Library/Preferences/com.atebits.Tweetie2.plist 的 T1LiquidGlassRedesignPersistedGate 与 LiquidGlassTabBarHighlightsEnabled（官方高光入口开放、高光本身默认关闭）",
                    "备份：本 App Documents/Backups/X/OriginalSettings/ 按字段保存首次基线，每次操作另存 History；写后回读校验，失败自动回滚。",
                    "每个 X 账号独立设置；为其他账号预设后，切换到该账号需回本页补齐本地设置。操作前请先完全退出 X，写入后重新打开生效。"]
        ),
        AppModule(
            id: "jd", kind: .jd, title: "京东",
            subtitle: "主题 + 灰度 + 偏好导航 · 锁定灰度文件",
            tag: "让熟悉的底栏轻盈悬浮",
            detail: "按京东 16.2.50 的玻璃判定与玻璃助手 1.5.6 的写入模型，同时写入三处配置：主题缓存 result 导航字段、灰度文件 GlassEffectAdapter.Switch.enable 与 JDTabBar.AINavStartVersion.value、偏好中的 JDTabBar_theme_nextNavType 导航字典。开启时只对灰度文件及其目录标记不可变，避免京东下次启动写回。作用于当前京东安装，不区分登录账号。",
            symbol: "cart.fill",
            colors: [Color(red: 0.95, green: 0.24, blue: 0.24), Color(red: 0.78, green: 0.08, blue: 0.10)],
            notes: ["主题文件：Library/Caches/JDUCTheme/JDThemeAssistant_currentCustomThemeInfo.plist（result.navType / navStyle / nextNavType / nextNavStyle）",
                    "灰度文件：Library/Caches/JDMobileConfig/JDMobileConfigFile.plist（GlassEffectAdapter.Switch.enable、JDTabBar.AINavStartVersion.value）",
                    "偏好文件：Library/Preferences/com.360buy.jdmobile.plist（JDTabBar_theme_nextNavType 字典）",
                    "版本号取自偏好 plist 的 com.jd.kll.appVersion 等键；开启时 JDTabBar.AINavStartVersion.value 写当前版本串，关闭写 0.0.0",
                    "关闭写入关闭值；还原恢复首次保存的原始字段，保留其他配置的后续变化",
                    "请先完全退出京东再操作，写入后重新打开生效。"]
        ),
        AppModule(
            id: "weibo", kind: .weibo, title: "微博",
            subtitle: "WBAB2 实验表 · 账号优先双字典",
            tag: "打开本地的液态玻璃实验",
            detail: "按微博 16.12.1（WBAB2 SDK）实际读取路径改写 Library/Preferences 下的实验配置：登录时只读 <uid>_WBAB2Configuration.plist（账号来自 com.sina.weibo.plist 的 WBLatestAccountUserID），未登录才读 WBAB2GlobalConfiguration.plist。把 server 字典（WBAB2ServerABDictionaryConfiguration）与 manual 字典（1612010_WBAB2DataManual，最高优先级）里的 p_current_liquidGlass_tab_enable 写成 \"true\"、feature_use_liquidGlass_tab_disable 写成 \"false\"，并从版本字典 WBAB2ServerValidVersionConfiguration 移除这两个键（值大于 \"GC1\" 会让实验读取失效）。当前账号配置不存在时会补建，首次操作保存逐文件快照，写入后冻结缓存文件。",
            symbol: "text.bubble.fill",
            colors: [Color(red: 1.00, green: 0.55, blue: 0.20), Color(red: 0.92, green: 0.26, blue: 0.16)],
            notes: ["主开关：p_current_liquidGlass_tab_enable（policy:2，写 \"true\" 开启）",
                    "禁用开关：feature_use_liquidGlass_tab_disable（policy:2，必须写 \"false\" 才启用玻璃）",
                    "生效配置：登录后只读 <uid>_WBAB2Configuration.plist；未登录读 WBAB2GlobalConfiguration.plist",
                    "合并优先级：server < push < rescue < manual；写入 WBAB2ServerABDictionaryConfiguration 与 1612010_WBAB2DataManual，并清理版本字典里的同键",
                    "适配微博 16.12.1（WBAB2 SDK）；旧版键 p_feed_detail_dyna_bottom_bar_glass_search_enable、p_enable_feed_detail_glass_height 仅在原文件已存在时更新",
                    "实验键与 AB 文件布局来自 WBDuoGlass（QQ1828848182，GPL-3.0）。"]
        ),
        AppModule(
            id: "taobao", kind: .taobao, title: "淘宝",
            subtitle: "改用系统的液态玻璃底栏",
            tag: "DeprecatedSystemTabV2 = false",
            detail: "改写 Documents/orange_storage 下的 TBUIKitConfig 与 launch 缓存：开启时把 DeprecatedSystemTabV2、enableIPadCustomTabBar、enableFoldableCustomTabBar 写成字符串 \"false\"，其余三个键写成 \"true\"；关闭时写入对应的默认值。不区分登录账号。",
            symbol: "bag.fill",
            colors: [Color(red: 1.00, green: 0.48, blue: 0.12), Color(red: 0.92, green: 0.20, blue: 0.06)],
            notes: ["配置位置：Documents/orange_storage/orange_config_<a>_<b>_TBUIKitConfig.json",
                    "启动缓存：orange_launch_configs_<a>_<b>.json（按配置文件名定位并替换对应对象）",
                    "开启值：DeprecatedSystemTabV2 / enableIPadCustomTabBar / enableFoldableCustomTabBar = \"false\"；enableLiquidGlassOverlayTouchPriority / enablePreserveSystemTabbarContainer / enableSystemTabBarStackedLayout = \"true\"",
                    "取值与改写流程参考玻璃助手 1.5.6；请先完全退出淘宝再操作。",
                    "首次写入前完整备份到 Documents/Backups/Taobao/manifest.plist。"]
        ),
        AppModule(
            id: "bili", kind: .bili, title: "哔哩哔哩",
            subtitle: "国内版 · 自适应布局底栏",
            tag: "让底栏更通透",
            detail: "改写 dd_core_data.plist 的 dd.adaptive_layout.enabled，并把当前机型（iPhone19,4 兼容项，999999）写入 adaptive_layout.ios_models；写入前校验结构，失败自动回滚。国内版与国际版各自独立，互不影响。",
            symbol: "play.tv.fill",
            colors: [Color(red: 0.10, green: 0.72, blue: 0.90), Color(red: 0.02, green: 0.48, blue: 0.78)],
            notes: ["包名：tv.danmaku.bilianime（国内版）",
                    "目标文件：Library/Preferences/dd_core_data.plist",
                    "备份文件：Library/Preferences/dd_core_data.glassbackup.plist",
                    "写入前校验结构，失败自动回滚；开启后请完全退出哔哩哔哩再重新打开。"],
            bundleID: "tv.danmaku.bilianime"
        ),
        AppModule(
            id: "biliIntl", kind: .bili, title: "bilibili",
            subtitle: "国际版 · 自适应布局底栏",
            tag: "海外版底栏也通透",
            detail: "改写 dd_core_data.plist 的 dd.adaptive_layout.enabled，并把当前机型（iPhone19,4 兼容项，999999）写入 adaptive_layout.ios_models；写入前校验结构，失败自动回滚。与国内版配置互相独立。",
            symbol: "globe.americas.fill",
            colors: [Color(red: 1.00, green: 0.47, blue: 0.66), Color(red: 0.95, green: 0.25, blue: 0.50)],
            notes: ["包名：com.bilibili.inter（国际版 6.10.1）",
                    "目标文件：Library/Preferences/dd_core_data.plist",
                    "备份文件：Library/Preferences/dd_core_data.glassbackup.plist",
                    "国际版 6.10.1 二进制已复核：dd.adaptive_layout.enabled、adaptive_layout.ios_models、dd_core_data 均存在。",
                    "写入前校验结构，失败自动回滚；开启后请完全退出 bilibili 再重新打开。"],
            bundleID: "com.bilibili.inter"
        ),
        AppModule(
            id: "dp", kind: .dp, title: "大众点评",
            subtitle: "Halo 配置补丁",
            tag: "为底栏打开液态玻璃",
            detail: "定位 dp_halo_config_storage 下的 Halo_cip_key_newparam，把 enable_home_liquid_tabbar 的布尔值从 false 改为 true；写入前备份原文件并冻结目标。",
            symbol: "fork.knife",
            colors: [Color(red: 1.00, green: 0.45, blue: 0.30), Color(red: 0.90, green: 0.16, blue: 0.16)],
            notes: ["目标文件：Documents/com.cipstorage.archiver/public/dp_halo_config_storage/com.tumblr.TMDiskCache./Halo_cip_key_newparam",
                    "备份位置：Documents/Backups/DP/Halo_backup_original.bplist",
                    "补丁后文件会被标记为不可改（UF_IMMUTABLE），还原时会自动解冻。",
                    "请先完全退出大众点评后再操作。"]
        ),
        AppModule(
            id: "xhs", kind: .xhs, title: "小红书",
            subtitle: "全局版 / 直板优化版",
            tag: "让浏览多一点轻盈",
            detail: "同时写入 representation JSON 与 MMKV v3：打开已识别的玻璃开关，并把家族通用前缀（iPhone / iPad / iPod）、当前具体机型名（如 iPhone 17 Pro）与设备标识写入折叠机型数组 ios_device_foldable_arr——9.59.1 里全局玻璃与原生底栏玻璃都要求 XYDevice.isFoldable 为真。全局版打开全部开关，直板优化版关闭笔记 / 搜索 / 视频等 Duo 布局开关。写入前会核验小红书最近运行版本与配置稳定性，写入后保持配置文件可读写；仅支持 iOS 27.1 及以上系统。建议开启前打开飞行模式或断网，写入后先断网启动小红书确认玻璃出现，再恢复网络；效果可能比较容易掉（被小红书写回），失效后重新开启一次即可。",
            symbol: "book.fill",
            colors: [Color(red: 1.00, green: 0.24, blue: 0.32), Color(red: 0.85, green: 0.08, blue: 0.20)],
            notes: ["配置 JSON：Documents/XYStorageCoreRoot/Infra/storage.infra.configCenter/Files/storage.infra.configCenter.representation",
                    "MMKV：.../KVPairs/specialCharacter/c79ecfc23ec6bfdefa17a0faa8d3e7aa（及 .crc）",
                    "折叠判定键：ios_device_foldable_arr（写入家族通用前缀如 iPhone、具体机型名如 iPhone 17 Pro 以及设备标识；representation JSON 写原生字符串数组，MMKV 写 NSKeyedArchiver 归档）+ ios_device_foldable_use_once = true（默认 true，进程内只算一次）",
                    "写入前核验最近运行版本（NowVersionHasLaunchedOnce / com.xycanvas.lastAppLaunchVersion 与安装版本一致）、JSON 与 MMKV 一致性、CRC 与序列号，并确认配置在写入前没有变化；失败自动回滚。",
                    "不锁定配置文件（锁定会导致小红书无法读写 MMKV、玻璃失效）。",
                    "仅支持 iOS 27.1 及以上系统；效果可能比较容易掉（可能被小红书写回或覆盖），失效后重新开启一次即可。",
                    "建议开启前先打开飞行模式或断开网络：写入后先断网启动小红书确认玻璃出现，再恢复网络，避免联机同步把配置覆盖回去；小红书升级后请先打开一次新版并完全退出再写入。",
                    "配置键与机型映射已按 9.59.1 / 9591806 二进制复核（88 项 identifierTransform）；请先完全退出小红书再写入，再重新打开。"]
        ),
        AppModule(
            id: "tiktok", kind: .tiktok, title: "TikTok",
            subtitle: "底栏与启动快照 · 归档事务写入",
            tag: "让短视频底栏轻盈悬浮",
            detail: "按 TikTok 48.3.0（com.zhiliaoapp.musically 全球版 / com.ss.iphone.ugc.Ame 亚太版）的 TTKTabBarLiquidGlassConfig 实现写入：在同一个 SQLite 事务内同步 Library/AWEStorage/UnifyStorage.sqlite 的 Libra groupData、abtest 启动快照与 settings 三条记录中的 ttk_tabbar_liquid_glass_enabled 和 ttk_tabbar_non_fullscreen_liquid_glass_enabled，并同步 Documents/infra-filestorage/ab_chunk/regular 下的 chunk 与 __metadata。归档支持 bplist00 与 ttzip 01 + Zstandard 两种封装，只改目标布尔键并保留其他实验与共享对象；首次操作保存基线，失败自动回滚。",
            symbol: "music.note",
            colors: [Color(red: 0.16, green: 0.94, blue: 0.88), Color(red: 0.98, green: 0.15, blue: 0.32)],
            notes: ["包名：com.zhiliaoapp.musically（全球版）/ com.ss.iphone.ugc.Ame（亚太版），自动识别已安装版本",
                    "数据库：Library/AWEStorage/UnifyStorage.sqlite（UNIFYTABLE 的 groupData、persistDataKey 与 settings 三条记录；零登记索引时保留 chunk 与元数据不变）",
                    "实验键：ttk_tabbar_liquid_glass_enabled、ttk_tabbar_non_fullscreen_liquid_glass_enabled",
                    "辅助缓存：Documents/infra-filestorage/ab_chunk/regular/com.aweme.TTKLibraCommonManager.groupData.chunk 与 __metadata",
                    "只在同一个事务内同步三条数据库记录与有效辅助文件；基线保存在本 App Documents/Backups/TikTok/<容器 UUID>/，写后回读校验，失败自动回滚。",
                    "请先从后台完全退出 TikTok 再操作，完成后重新打开；写入模型移植自 GlassAssistant（GPL-3.0-or-later）。"]
        ),
        AppModule(
            id: "facebook", kind: .facebook, title: "Facebook",
            subtitle: "共享配置 · 系统原生玻璃底栏",
            tag: "开启系统原生玻璃底栏",
            detail: "按 Facebook 591.0.0 实现：自动识别 group.com.facebook.Facebook 共享 AppGroup 容器，校验 adminMc 参数映射后，只合并 mobileconfig/mc_overrides.json 中组 80843 的参数 0（enable_floating_tab_bar_infra）与 139（use_native_tab_bar），开启写 true、关闭写 false；恢复时只还原首次操作前的这两项覆盖，保留其他灰度和同组其他参数的当前值。带 Home 键设备仍受 Facebook 自身设备判断限制。",
            symbol: "person.2.fill",
            colors: [Color(red: 0.10, green: 0.45, blue: 0.98), Color(red: 0.03, green: 0.30, blue: 0.82)],
            notes: ["包名：com.facebook.Facebook（591.0.0）",
                    "目标文件：共享容器 mobileconfig/mc_overrides.json",
                    "实验组：80843:fbios_navigation_floating_tab_bar，参数 0、139",
                    "首次修改前保存本地覆盖基线到 Documents/Backups/Facebook/OriginalOverrides/，每次操作另存历史备份。",
                    "作用于当前安装的全部账号；请先完全退出 Facebook 再操作，完成后重新打开。写入模型移植自 GlassAssistant（GPL-3.0-or-later）。"]
        ),
        AppModule(
            id: "messenger", kind: .messenger, title: "Messenger",
            subtitle: "悬浮底栏 · 主表与覆盖双写",
            tag: "开启 Messenger 悬浮底栏的系统视觉特效",
            detail: "自动识别 group.com.facebook.Messenger 共享 AppGroup 容器，读取 mobileconfig 下 adminMc 参数映射（params_map_kMobileConfigAdminId.txt 与 v4 槽位映射），管理 102680:mios_liquid_glass 的 176: floating_tab_bar_interactions，以及 125966:m4ios_floating_tab_bar 的 0 enabled=true、1 hide_tab_titles=true、14 disable_rasterization=false、15 disable_visual_effect_view=false：让悬浮底栏改用视觉特效视图并允许实时渲染。启用时同时合并根目录与各 <账号>.data 目录的 mc_overrides.json，并按 v4 映射直接改写当前主表（<rev>.mctable flatbuffer）的对应 bool 槽位，冻结主表与 latest.idx 防止服务端同步覆盖；关闭/恢复时解冻并还原首次基线（保存完整主表与槽位原字节）。",
            symbol: "bubble.left.and.bubble.right.fill",
            colors: [Color(red: 0.03, green: 0.40, blue: 0.95), Color(red: 0.02, green: 0.20, blue: 0.62)],
            notes: ["包名：com.facebook.Messenger",
                    "目标文件：共享容器 mobileconfig/mc_overrides.json（根目录与 <账号>.data）及 v4 主表 <rev>.mctable",
                    "实验组：102680:mios_liquid_glass（176: floating_tab_bar_interactions）；125966:m4ios_floating_tab_bar（0: enabled、1: hide_tab_titles、14: disable_rasterization、15: disable_visual_effect_view）",
                    "参数映射：mobileconfig/<账号>.data/params_map_kMobileConfigAdminId.txt 与 params_map_v4_u*.txt",
                    "写入后冻结主表与 latest.idx，避免服务端同步改回；关闭/恢复时解冻并还原基线。检查/操作会把映射与主表状态导出到本 App 的 Documents/MessengerDiag。",
                    "首次修改前保存本地覆盖与主表基线到 Documents/Backups/Messenger/OriginalOverrides/，每次操作另存历史备份。",
                    "作用于当前安装的全部账号；请先完全退出 Messenger 再操作，完成后重新打开。写入模型在 GlassAssistant（GPL-3.0-or-later）基础上扩展。"]
        ),
        AppModule(
            id: "instagram", kind: .instagram, title: "Instagram",
            subtitle: "按账号开启 · 系统原生 / 自制样式",
            tag: "为每个账号开启玻璃悬浮底栏",
            detail: "按 Instagram 459.1.0 实现：自动识别 group.com.burbn.instagram 共享 AppGroup 容器与 Documents/mobileconfig 下的数字账号配置，读取账号当前 mctable 与参数映射后，只合并 mc_overrides.json 中组 98398:ig_ios_igds_lucent_m1 的参数 1（tab_bar_style）：2 = 系统原生样式（默认），1 = Instagram 自制样式，0 = 关闭。每个账号单独设置，本地覆盖优先于服务端缓存；恢复时只还原该账号首次操作前的底栏覆盖，保留其他灰度的新值。",
            symbol: "camera.fill",
            colors: [Color(red: 0.86, green: 0.24, blue: 0.52), Color(red: 0.55, green: 0.16, blue: 0.72)],
            notes: ["包名：com.burbn.instagram（459.1.0）",
                    "目标文件：共享容器 Documents/mobileconfig/<账号>.data/mc_overrides.json",
                    "样式参数：98398:ig_ios_igds_lucent_m1 的参数 1（tab_bar_style），2 = 系统原生 / 1 = Instagram 自制 / 0 = 关闭",
                    "按账号生效；首次操作前保存该账号基线到 Documents/Backups/Instagram/OriginalOverrides/，每次操作另存历史备份。",
                    "默认使用系统原生样式 2，也可在详情页选择 Instagram 样式 1；请先完全退出 Instagram 再操作。写入模型移植自 GlassAssistant（GPL-3.0-or-later）。"]
        ),
        AppModule(
            id: "youtube", kind: .youtube, title: "YouTube",
            subtitle: "冷配置实验标志 · 播放器控制栏玻璃",
            tag: "让播放器控制栏通透起来",
            detail: "按 YouTube 21.51.1 实现：自动定位 Library/Application Support/com.youtube.AppScoped.BlobStore，解析 [coldConfigGroup]data 的 NSKeyedArchiver 归档与内部 YTColdConfig protobuf，只替换 experimentFlags 中的两个实验标志——enableLiquidGlassEffect（0x2ba0165，bool）写为 true、liquidGlassEffectStyle（0x2ba0166，int64）写为 2（clear 风格）。其余实验与缓存字段原样保留，不修改 hash 文件，也不冻结文件。该效果作用于 YTFrostedGlassView 等毛玻璃组件（播放器控制栏、迷你播放器、广告 CTA 等）；首页底部导航使用自绘 UIBlurEffect，不在本次修改范围。首次开启前保存原始标志与归档备份，写入后回读校验，失败自动回滚。",
            symbol: "play.rectangle.fill",
            colors: [Color(red: 1.00, green: 0.12, blue: 0.12), Color(red: 0.78, green: 0.02, blue: 0.04)],
            notes: ["包名：com.google.ios.youtube（21.51.1）",
                    "目标文件：Library/Application Support/com.youtube.AppScoped.BlobStore/[coldConfigGroup]data（NSKeyedArchiver 归档的 ColdConfig protobuf）",
                    "实验标志：enableLiquidGlassEffect = 0x2ba0165（bool）；liquidGlassEffectStyle = 0x2ba0166（int64，2 = clear；1 = regular 在本机未观察到变化）",
                    "生效范围：播放器控制栏、迷你播放器、广告 CTA 等毛玻璃组件；首页底部导航为自绘 UIBlurEffect，不会改变。",
                    "首次开启前保存原始标志与归档到 Documents/Backups/YouTube/；写入后回读校验，失败自动回滚。",
                    "请先完全退出 YouTube 再操作，完成后重新打开；若未生效，请先确认已安装并启动过一次当前版本 YouTube。"]
        ),
        AppModule(
            id: "tencentvideo", kind: .tencentvideo, title: "腾讯视频",
            subtitle: "原生玻璃底栏 · 界面适配问题较多",
            tag: "界面适配问题较多，请谨慎开启",
            detail: "按腾讯视频 9.05.10 适配：让腾讯视频把本机识别为折叠屏 iPhone，以启用系统原生液态玻璃底栏（需要 iOS 26 及以上）。注意：界面适配存在较多问题，多个页面可能出现布局错乱或功能异常，请谨慎开启；开启前请完全退出腾讯视频，写入后重新打开才会生效，出现异常时关闭开关即可还原。",
            symbol: "play.tv.fill",
            colors: [Color(red: 0.12, green: 0.56, blue: 0.96), Color(red: 0.04, green: 0.34, blue: 0.86)],
            notes: ["警告：界面适配存在较多问题，导航、首页、搜索、播放器等多个页面可能出现布局错乱或功能异常。",
                    "需要 iOS 26 及以上；开启后必须完全退出并重新打开腾讯视频才会生效，仅按 9.05.10 适配。",
                    "开启时会锁定偏好文件防止被写回，锁定期间腾讯视频其他设置可能无法保存；关闭/还原时自动解锁并恢复原始设置。"]
        ),
        AppModule(
            id: "spotify", kind: .spotify, title: "Spotify",
            subtitle: "RC 注入实验 · 底栏玻璃开关",
            tag: "定位并实验开启远程配置底栏玻璃",
            detail: "调研与实验模块：通过 hotd0g 访问 Spotify 9.2.10（com.spotify.client）的数据容器与 App Group 容器，递归列出文件并搜索 is_liquid_glass_tab_bar_enabled 等远程配置关键字，把命中文件样本、上下文与完整文件清单导出到本 App 的 Documents/SpotifyProbe/（report.txt、listing.tsv、samples/）。实验开启会先备份，再向 remote-config/auth 与 unauth 下 GranularConfiguration（protobuf）、PersistentCache/Users/<uid>/properties.bin、NSURLCache 中保存的 remote-config 响应体以及 com.spotify.client 偏好 plist 写入 ios-navigationui-tabbar-impl.is_liquid_glass_tab_bar_enabled=true；关闭开关按备份还原原文件。",
            symbol: "waveform",
            colors: [Color(red: 0.11, green: 0.73, blue: 0.33), Color(red: 0.05, green: 0.48, blue: 0.22)],
            notes: ["目标：com.spotify.client（Spotify 9.2.10，build 921003040）",
                    "读取方式：hotd0g（Data 容器 + group.com.spotify.client.* App Group 容器）；检查按钮为只读扫描",
                    "注入位置：Library/Application Support/remote-config/auth 与 unauth（GranularConfiguration）、PersistentCache/Users/<uid>/properties.bin、NSURLCache 缓存响应，以及 Library/Preferences/com.spotify.client.plist",
                    "实验开启：写入 ios-navigationui-tabbar-impl / is_liquid_glass_tab_bar_enabled = true；每处写入前保存原始文件并记录 SHA256，失败回读会回滚",
                    "备份与导出：本 App Documents/SpotifyProbe/（report.txt、listing.tsv、samples/、rc_backup/manifest.plist 与 .bak）",
                    "请先完全退出 Spotify 再操作，完成后重新打开验证；联网重新拉取 RC 可能覆盖本地注入。"]
        ),
    ]

    /// 界面暂不展示的模块：文件、注册与图标全部保留，后续恢复时从隐藏名单移除即可。
    static let hiddenIDs: Set<String> = ["messenger", "spotify"]

    /// 当前界面启用的模块：哔哩哔哩（国内版）、bilibili（国际版）、大众点评、微信、企业微信、QQ、小红书、淘宝、TikTok、微博、京东、X、Facebook、Instagram、YouTube、腾讯视频。
    static let all: [AppModule] = allModules.filter { !hiddenIDs.contains($0.id) }
}

// MARK: - 结果与状态

struct OperationOutcome: Identifiable, Equatable {
    let id = UUID()
    let ok: Bool
    let message: String
    let date: Date
}

@MainActor
final class AppState: ObservableObject {
    /// 记录已展示过「新功能」卡片弹窗的版本号（跨版本保留，升级到新版本后重新弹出一次）。
    static let whatsNewSeenKey = "ZBWhatsNewSeenVersion"

    @Published var outcomes: [String: OperationOutcome] = [:]
    @Published var logs: [String: String] = [:]
    @Published var running: Set<String> = []
    @Published var enabledStates: [String: Bool] = [:]
    /// 最近一次检查返回的模块信息（Instagram 账号列表等使用）。
    @Published var moduleInfo: [String: [String: Any]] = [:]
    @Published var showStartupNotice: Bool = !UserDefaults.standard.bool(forKey: "ZBStartupNoticeAcknowledged")
    @Published var showWhatsNew: Bool = false

    init() {
        DiagnosticsCenter.recordLifecycle("App 启动")
        // 更新到新版本后展示一次新功能卡片；首次安装若还有免责声明，等用户确认后再展示。
        if showStartupNotice == false,
           UserDefaults.standard.string(forKey: Self.whatsNewSeenKey) != UpdateVersion.currentStamp() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.showWhatsNew = true
            }
        }
        // 旧备份迁移会触发容器发现（含 XPC 同步等待），放到后台执行，不阻塞首帧。
        DispatchQueue.global(qos: .utility).async {
            // 清理旧版本 TikTok 探针遗留的样本目录（不再生成，仅清理旧残留）。
            let legacyTTProbe = (NSHomeDirectory() as NSString).appendingPathComponent("Documents/TTProbe")
            if FileManager.default.fileExists(atPath: legacyTTProbe) {
                try? FileManager.default.removeItem(atPath: legacyTTProbe)
            }
            ZBMigrateLegacyBackups()
            // 旧版本曾锁定小红书配置，需解除旧锁定，否则小红书无法读写 MMKV、玻璃不生效。
            // 只用快速容器通道，未安装小红书时不会触发 inode 扫描。
            ZBXHSStore.unlockLegacyLocks()
            BackupStore.startupIfEnabled()
        }
        // 调试自检：`-zb-selftest <模块序号>` 启动后自动检查该模块（仅用于排障）。
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-zb-selftest") {
            let idx = (i + 1 < args.count) ? (Int(args[i + 1]) ?? 0) : 0
            let module = AppModule.all[min(max(idx, 0), AppModule.all.count - 1)]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.run(module, action: .inspect)
            }
        }
        // 调试：Spotify 模块自动执行（供排障脚本免点击驱动）。
        if let sp = AppModule.allModules.first(where: { $0.kind == .spotify }) {
            if args.contains("-zb-spotify-probe") || args.contains("-zb-spotify-inject") || args.contains("-zb-spotify-restore") {
                let action: ModuleAction = args.contains("-zb-spotify-inject") ? .enable
                    : (args.contains("-zb-spotify-restore") ? .restore : .inspect)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                    self?.run(sp, action: action) { ok in
                        print("spotify-debug \(action.title) ok=\(ok)")
                    }
                }
            }
        }
        // 调试：`-zb-on <模块序号>` 启动后自动开启该模块（供排障脚本免点击驱动）。
        if let i = args.firstIndex(of: "-zb-on") {
            let idx = (i + 1 < args.count) ? (Int(args[i + 1]) ?? 0) : 0
            let module = AppModule.all[min(max(idx, 0), AppModule.all.count - 1)]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                guard let self else { return }
                self.run(module, action: .enable) { [weak self] ok in
                    print("selftest-on \(module.id) ok=\(ok)")
                    if ok {
                        self?.enabledStates[module.id] = true
                        UserDefaults.standard.set(true, forKey: "ZBEnabled_\(module.id)")
                    }
                }
            }
        }
        if let i = args.firstIndex(of: "-zb-off") {
            let idx = (i + 1 < args.count) ? (Int(args[i + 1]) ?? 0) : 0
            let module = AppModule.all[min(max(idx, 0), AppModule.all.count - 1)]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                guard let self else { return }
                self.run(module, action: .restore) { [weak self] ok in
                    print("selftest-off \(module.id) ok=\(ok)")
                    if ok {
                        self?.enabledStates[module.id] = false
                        UserDefaults.standard.set(false, forKey: "ZBEnabled_\(module.id)")
                    }
                }
            }
        }
    }

    func acknowledgeNotice() {
        UserDefaults.standard.set(true, forKey: "ZBStartupNoticeAcknowledged")
        showStartupNotice = false
        // 首次使用先确认免责声明，再展示本版本的新功能卡片。
        if UserDefaults.standard.string(forKey: Self.whatsNewSeenKey) != UpdateVersion.currentStamp() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.showWhatsNew = true
            }
        }
    }

    /// 关闭新功能卡片并记录当前版本，之后不再重复弹出（下次升级版本后重新弹出）。
    func dismissWhatsNew() {
        UserDefaults.standard.set(UpdateVersion.currentStamp(), forKey: Self.whatsNewSeenKey)
        showWhatsNew = false
    }

    func isRunning(_ module: AppModule) -> Bool { running.contains(module.id) }

    func run(_ module: AppModule, action: ModuleAction, option: Int = 0, account: String? = nil, completion: ((Bool) -> Void)? = nil) {
        guard !running.contains(module.id) else { completion?(false); return }
        running.insert(module.id)
        DispatchQueue.global(qos: .userInitiated).async {
            // 统一分发：各 App 模块已在 IoSBosed/ISBBuiltinModules 自注册，这里按 moduleID 调度，
            // 取代原先按 module.kind 展开的大 switch。变体（小红书/TikTok 的 option）走 ctx.variant。
            let ctx = ISBContext(forModuleID: module.id, bundleID: module.bundleID, variant: option, account: account)
            let result = ISBModuleRegistry.perform(action.isbAction, moduleID: module.id, context: ctx)
            let outcome = OperationOutcome(ok: result.ok, message: result.message, date: Date())
            let logText = result.log
            let enabledInfo = (result.info["enabled"] as? NSNumber)?.boolValue
            // 无论成功失败都落盘记录；失败额外写入历史失败日志，便于用户导出排查。
            DiagnosticsCenter.record(moduleID: module.id, title: module.title,
                                     action: action.title, ok: result.ok,
                                     message: result.message, log: logText)
            // 操作可能新增/删除备份文件；开启了 iCloud 云盘镜像时异步同步一次。
            BackupStore.syncAfterOperation()
            DispatchQueue.main.async {
                self.outcomes[module.id] = outcome
                self.logs[module.id] = logText
                self.moduleInfo[module.id] = result.info as? [String: Any] ?? [:]
                if let enabledInfo, result.ok {
                    self.enabledStates[module.id] = enabledInfo
                    UserDefaults.standard.set(enabledInfo, forKey: "ZBEnabled_\(module.id)")
                }
                self.running.remove(module.id)
                UINotificationFeedbackGenerator().notificationOccurred(result.ok ? .success : .error)
                completion?(result.ok)
            }
        }
    }

    /// 开关：打开 → 开启液态玻璃；关闭 → 恢复旧版（优先还原原始备份，无备份时退回关闭灰度写入）。
    func setToggle(_ module: AppModule, on: Bool, option: Int, account: String? = nil, completion: @escaping (Bool) -> Void) {
        guard !running.contains(module.id) else { completion(false); return }
        if on {
            run(module, action: .enable, option: option, account: account) { [weak self] ok in
                if ok {
                    self?.enabledStates[module.id] = true
                    UserDefaults.standard.set(true, forKey: "ZBEnabled_\(module.id)")
                }
                completion(ok)
            }
            return
        }
        run(module, action: .restore, option: option, account: account) { [weak self] ok in
            guard let self else { completion(ok); return }
            if ok {
                self.enabledStates[module.id] = on
                UserDefaults.standard.set(on, forKey: "ZBEnabled_\(module.id)")
                completion(true)
                return
            }
            let canDisable = ISBModuleRegistry.supportsDisable(module.id)
            if canDisable {
                self.run(module, action: .disable, option: option, account: account) { [weak self] ok2 in
                    if ok2 {
                        self?.enabledStates[module.id] = on
                        UserDefaults.standard.set(on, forKey: "ZBEnabled_\(module.id)")
                    }
                    completion(ok2)
                }
            } else {
                completion(false)
            }
        }
    }

    // MARK: - 批量操作

    /// 批量开关进行中，避免重复触发。
    private var batchRunning = false

    /// 批量操作使用的模式参数，与各应用详情页的默认值保持一致。
    private func batchOption(for module: AppModule) -> Int {
        switch module.kind {
        case .xhs: return 1   // 1 = 直板优化版
        default: return 0
        }
    }

    /// 批量开关：按列表顺序对选中的应用依次调用现有的开关逻辑（setToggle），单个失败不中断后续。
    func setToggleBatch(_ modules: [AppModule], on: Bool) {
        guard !batchRunning else { return }
        let queue = modules.filter { !running.contains($0.id) }
        guard !queue.isEmpty else { return }
        batchRunning = true
        runBatchStep(queue, index: 0, on: on)
    }

    private func runBatchStep(_ queue: [AppModule], index: Int, on: Bool) {
        guard index < queue.count else {
            batchRunning = false
            return
        }
        let module = queue[index]
        guard !running.contains(module.id) else {
            // 该应用正在操作中，本次批量直接跳过，避免与现有操作冲突。
            runBatchStep(queue, index: index + 1, on: on)
            return
        }
        setToggle(module, on: on, option: batchOption(for: module)) { [weak self] ok in
            guard let self else { return }
            self.recordBatchResult(module, ok: ok, on: on)
            self.runBatchStep(queue, index: index + 1, on: on)
        }
    }

    /// 批量结果记录：与详情页开关保持一致，成功后同步「ZBEnabled_<id>」偏好。
    private func recordBatchResult(_ module: AppModule, ok: Bool, on: Bool) {
        guard ok else { return }
        enabledStates[module.id] = on
        UserDefaults.standard.set(on, forKey: "ZBEnabled_\(module.id)")
    }


}
