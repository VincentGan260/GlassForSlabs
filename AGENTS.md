# AGENTS.md · 直板也要玻璃（GlassForSlabs）AI 项目指南

> 本文档写给后续接手本项目的 AI / 开发者。它记录项目结构、构建方式、模块契约、数据落盘位置、
> 真机部署经验和已知技术债。**当前功能已由用户确认可用；除明确要求外，不要为了“整洁”顺手重构模块行为。**
>
> - 对应代码版本：v2.3（build 26），Bundle ID：`com.vct.glassforslabs`
> - 最低系统：iOS 26.0（arm64，仅 iPhone）
> - 许可证：GPL-3.0-or-later
> - 代码规模：Sources 约 1.3 万行（SwiftUI + Objective-C）

---

## 1. 项目定位

「直板也要玻璃」是面向直板 iPhone 的液态玻璃设置工具。它不注入 dylib、不越狱，而是：

1. 通过沙盒逃逸利用链（优先 hotd0g，回退 worse_query）取得目标 App 数据容器的访问权；
2. 改写目标 App 本地配置（plist / JSON / MMKV / NSKeyedArchiver / 自定义二进制）；
3. 启用目标 App 自身已有的液态玻璃界面样式。

代码包含 18 个模块入口（17 个 `ModuleKind`，B 站拆成国内/国际两个），当前界面与批量操作显示其中 16 个；`messenger`（Messenger）与 `spotify`（Spotify）暂未产生效果，自 v2.3 起通过 `AppModule.hiddenIDs` 隐藏，源码、注册、图标与备份逻辑全部保留，后续恢复时从隐藏名单移除即可：

| moduleID | App | Bundle ID |
| --- | --- | --- |
| `qq` | QQ | `com.tencent.mqq` |
| `wechat` | 微信 | `com.tencent.xin` |
| `wecom` | 企业微信 | `com.tencent.ww` |
| `x` | X | `com.atebits.Tweetie2` |
| `jd` | 京东 | `com.360buy.jdmobile` |
| `weibo` | 微博 | `com.sina.weibo` |
| `taobao` | 淘宝 | `com.taobao.taobao4iphone` |
| `bili` | 哔哩哔哩（国内版） | `tv.danmaku.bilianime` |
| `biliIntl` | bilibili（国际版） | `com.bilibili.inter` |
| `dp` | 大众点评 | `com.dianping.dpscope` |
| `xhs` | 小红书 | `com.xingin.discover` |
| `tiktok` | TikTok（全球版 / 亚太版） | `com.zhiliaoapp.musically`、`com.ss.iphone.ugc.Ame` |
| `facebook` | Facebook | `com.facebook.Facebook` |
| `messenger` | Messenger | `com.facebook.Messenger` |
| `instagram` | Instagram | `com.burbn.instagram` |
| `youtube` | YouTube | `com.google.ios.youtube` |
| `tencentvideo` | 腾讯视频 | `com.tencent.live4iphone` |
| `spotify` | Spotify | `com.spotify.client` |

按用户要求，拼多多、美团未纳入（`ZBStores.h` 有注明）。`messenger` 与 `spotify` 的模块定义仍在 `allModules` 中，但不在 `AppModule.all` 中。

### 使用侧硬约束（会直接影响用户）

- 操作前必须**完全退出目标 App**，否则旧配置可能被写回。
- 备份默认保存在**本 App 容器**的 `Documents/Backups/`；卸载本工具、换签名或换 Bundle ID 会导致容器内备份丢失。可在「关于 → 备份与恢复」开启 iCloud 云盘镜像（需用户手动开启，默认关闭）或导出 `.zbbackup` 备份包；镜像会把备份复制到 `iCloud 云盘/直板也要玻璃备份/Backups`，首次连上云端时若本地为空会自动回填。
- 重签安装时：默认保持原 Bundle ID `com.vct.glassforslabs`、保持官方 IPA 结构；v2.1 起默认 entitlements 为空（不含 App Groups），重签时保持留空即可。若使用共享证书导致 hotd0g 无法使用（检测未连接/失败），可改为证书对应的 Bundle ID 重新签名安装；改 Bundle ID 会更换 App 容器，旧备份不可见。
- 开启后很多模块会冻结目标文件或缓存以防目标 App 写回；关闭/还原时解冻。

---

## 2. 构建、CI 与产物

### 环境

- macOS + 含 iOS 26 SDK 的 Xcode（本机默认 `/Applications/Xcode.app`，Xcode 27.3 / iOS SDK 27.3）。
- 命令行工具默认可能是 CommandLineTools，`scripts/build.sh` 内会 `export DEVELOPER_DIR`；手动调用 `xcrun` 前也需：
  ```sh
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
  ```
- 目标：`arm64-apple-ios26.0`，最低版本 26.0。仅支持 iOS 26+。

### 构建命令

```sh
cd /Users/Vincent/Desktop/LiquidGlassApp/GlassForSlabs
zsh scripts/build.sh
```

`build.sh` 的 5 个阶段：

1. 编译 `Sources/ObjC/*.m` 与 `Sources/ObjC/IoSBosed/*.m` 到 `build/obj/`（每次先 `rm -f build/obj/*.o` 防止陈旧目标文件被链接）；参数含
   `-fobjc-arc -fmodules -O2`，并关闭 `-Wno-deprecated-declarations -Wno-arc-performSelector-leaks -Wno-format`。另单独编译 `Sources/ObjC/Vendor/Zstd/zstd.c`（facebook/zstd 1.5.7，BSD）为 `build/obj/zstd.o`，供 TikTok ttzip 归档编解码使用。
2. 用 `swiftc` 编译 `Sources/Swift/*.swift`（`-parse-as-library -O -import-objc-header Sources/ZhiBanGlass-Bridging-Header.h`，`build/swiftobj` 每次清空）。
3. 链接生成 `build/Payload/ZhiBanGlass.app/ZhiBanGlass`，链接 UIKit / SwiftUI / Foundation / Security / FileProvider / CoreGraphics / Combine / `-lz` / `-lsqlite3` / `-lobjc`。
4. 组装 app：`Resources/Info.plist`、`OpenSourceNotice.txt`、`LICENSE`、`AppLogo.png`；把 `Resources/AppIcons/*.png` 复制为 `ModuleIcon_<文件名>.png`；用 `actool` 编译 `Resources/AppIcon.icon`（要求生成 `Assets.car`）；复制 XHS profile、`AnimationManifest.json`、`NativeIconManifest.json`、`TabbarAnimation/`；合并图标信息到 Info.plist。
5. ad-hoc 签名：默认用空的 `Resources/ZhiBanGlass.entitlements`（不含 App Groups；可用 `ZB_ENTITLEMENTS=/path/to/plist` 覆盖），然后打包。

产物位置：仓库**上一级目录** `../直板也要玻璃_<CFBundleShortVersionString>.ipa`（当前即 `/Users/Vincent/Desktop/LiquidGlassApp/直板也要玻璃_2.3.ipa`）；CI 用环境变量 `ZB_OUT` 改写输出到 `artifacts/GlassForSlabs.ipa`。

### 版本号

手动改 `Resources/Info.plist`：

- `CFBundleShortVersionString`：当前 `2.3`
- `CFBundleVersion`：当前 `26`

升级版本时两处一起改（脚本用前者命名 IPA，不自动递增）。

### 更新日志（GitHub Release）写作规范

- **面向普通用户**：简短、直接说明变化和好处，不写内部实现、配置键名、类名、接口名或技术流程（如 VoiceShortcuts、inode、MMKV、Entitlements、Bundle ID、App Groups、键名等）；必须提到的概念用日常说法带过。
- **不使用 Markdown**：App 内 `UpdateSheet` 用 `Text(release.notes)` 原样展示 Release body，不解析 Markdown。禁止 `#` 标题、`**` 加粗、反引号、`>` 引用、Markdown 链接与 `-` 列表等语法；用普通短句和 `·` 开头的列表，段间空行分隔。
- **长度与结构**：首行 `vX.Y.Z 更新日志`，按模块名 / 问题修复 / 温馨提示分组，总共 6–8 条短句以内，结尾附一句安装与严禁倒卖提示。参考 v2.1.1 的发布说明（v2.1 正文曾使用 Markdown，仅参考分组与长度，不要沿用语法）。
- 修改已发布说明时用 GitHub API PATCH 对应 Release 的 `body`，不要改动 tag 与已上传资产。

### CI（.github/workflows/ci.yml）

macOS runner，选择 latest-stable Xcode；先做 IoSBosed 头文件语法门禁（单独编译 `#import "IoSBosed.h"`），再跑 `./scripts/build.sh` 并上传 IPA artifact。没有单元测试。

### 本地调试入口（现存调试代码）

`Models.swift` 的 `AppState.init` 支持启动参数：

- `-zb-selftest <模块序号>`：启动 1 秒后自动对第 N 个模块执行 inspect
- `-zb-off <模块序号>`：启动 1 秒后自动 restore 并清掉开关偏好

仅用于排障，输出走 `print`。属于技术债，见第 9 节。

---

## 3. 代码地图

```
GlassForSlabs/
├── AGENTS.md                     # 本文档
├── README.md                     # 用户向说明（功能表、自查表、构建说明）
├── LICENSE                       # GPL-3.0
├── scripts/build.sh              # 唯一构建脚本（zsh）
├── .github/workflows/ci.yml      # 头文件检查 + 构建 + artifact
├── docs/home-v2.png              # README 截图
├── Resources/
│   ├── Info.plist                # 版本、Bundle ID、UIFileSharingEnabled、竖屏
│   ├── ZhiBanGlass.entitlements  # 默认空字典（不含 App Groups，防止重签白屏/黑屏）
│   ├── AppIcon.icon/             # Icon Composer 源文件
│   ├── Assets.xcassets/          # 图标 png 备份
│   ├── AppIcons/<id>.png         # 模块图标，打包成 ModuleIcon_<id>.png
│   ├── XHS-activation-profile.json / XHS-phone-profile.json  # 小红书全局版/直板优化配置基线
│   ├── AnimationManifest.json / NativeIconManifest.json / TabbarAnimation/
│   └── OpenSourceNotice.txt
└── Sources/
    ├── ZhiBanGlass-Bridging-Header.h   # Swift 桥接头，导入 IoSBosed.h 等
    ├── Swift/
    │   ├── ZhiBanGlassApp.swift        # @main，注入 AppState
    │   ├── Models.swift                # ModuleKind、ModuleAction、AppModule.all、AppState（统一分发/批量/偏好/调试参数）
    │   ├── RootView.swift              # 首页列表、批量选择模式、启动免责声明页、新功能卡片弹窗宿主
    │   ├── ModuleDetailView.swift      # 模块详情：开关、检查、模式/账号选择、日志
    │   ├── AboutView.swift             # 关于页（软件信息卡片 + GitHub 仓库链接 + 检查更新）、利用链切换、沙盒 Token 页、沙盒设置页、备份与恢复入口
    │   ├── FAQView.swift               # 常见问题与自查（简洁步骤、Bundle ID 按证书选择提示、错误报告入口，436 行）
    │   ├── Diagnostics.swift           # 日志落盘、错误报告导出（8 个章节）
    │   ├── BackupStore.swift           # 备份镜像/导出导入/启动回填逻辑（v2.1 新增）
    │   ├── BackupView.swift            # 备份与恢复页面（v2.1 新增）
    │   ├── UpdateChecker.swift         # GitHub Release 检查更新、版本比较、IPA 下载器（v2.1 build 21 新增）
    │   ├── UpdateSheet.swift           # 发现新版本弹窗：说明、复制链接、带进度下载（v2.1 build 21 新增）
    │   ├── WhatsNewView.swift          # 升级后「新功能」卡片弹窗，含严禁倒卖提示（v2.1 build 21 新增）
    │   └── SourcesView.swift           # 来源与致谢（软件信息卡片已移到 AboutView；保留 DisclosureGroup 卡片展开形式，开源声明异步读取、不启用 textSelection）。注意 v2.1 build 21 起内置检查更新/下载 IPA 会访问 GitHub，隐私文案统一为「不含第三方广告/统计/联网 SDK，仅手动更新时访问 GitHub，不上传配置或个人信息」，不要再写「不联网」
    └── ObjC/
        ├── IoSBosed/                   # 沙盒逃逸 + 模块分发框架（见第 4 节）
        ├── ZBStores.h                  # 所有 store 的对外接口与 ZBResult
        ├── ZBStoreCommon.m             # ZBRes/ZBErrText/MD5/SHA256/ZBEnumerate/ZBBackupDir/ZBWritePreserve/ZBMigrateLegacyBackups/ZBCloudDriveGrant
        ├── ZBBackend.h/.m              # 容器定位、授权委托、日志、文件工具、冻结
        ├── Hotd0gShim.h/.m             # hotd0g 逃逸实现（1349 行，私有 API / KVC 大量）
        ├── worse_query_legacy.h/.m     # worse_query 回退实现
        ├── PBWire.h/.m                 # protobuf 线格式编解码
        ├── WCSandbox.h/.m / WBSandbox.h/.m  # 微信/微博侧沙盒辅助（上游适配）
        ├── ExptStore.h/.m              # 微信实验缓存备份读写
        ├── WCLabExptEngine.h/.m        # 微信实验缓存引擎（WCLab 上游，1142 行）
        ├── WBABStore.h/.m              # 微博 WBAB2 实验表（WBDuoGlass 上游，737 行）
        ├── ZBQQStore.m / ZBWeChatStore.m / ZBWeComStore.m / ZBXStore.m / ZBXFeatureArchive.h/.m / ZBJDStore.m
        ├── ZBWeiboStore.m / ZBTaobaoStore.m / ZBBiliStore.m / ZBDPStore.m
        ├── ZBXHSStore.m / ZBTikTokStore.m / TikTokCodec.h/.m
        ├── ZBFacebookStore.m / ZBMessengerStore.m / ZBInstagramStore.m / ZBYouTubeStore.m
        ├── ZBTencentVideoStore.m      # 腾讯视频折叠屏身份覆盖（9.05.10）
        ├── ZBSpotifyStore.m           # Spotify 9.2.10 RC 调研与实验性底栏玻璃注入
        ├── Vendor/Zstd/                 # facebook/zstd 1.5.7 单文件静态库（BSD，含 LICENSE）
        └── ZBTikTokStore.m、ZBFacebookStore.m、ZBInstagramStore.m、ZBYouTubeStore.m 为 v2.2 新增/改动较大的模块
```

文件规模（当前）：`Hotd0gShim.m` 1349、`WCLabExptEngine.m` 1142、`ZBTikTokStore.m` 1125、`ZBInstagramStore.m` 1008、`ZBYouTubeStore.m` 854、`ZBXHSStore.m` 796、`ZBFacebookStore.m` 785、`WBABStore.m` 737、`ZBJDStore.m` 608、`ZBBackend.m` 556、`ZBQQStore.m` 547、`AboutView.swift` 510、`ZBWeComStore.m` 444、`ZBXStore.m` 443、`FAQView.swift` 436、`ZBTaobaoStore.m` 410、`TikTokCodec.m` 371、`BackupStore.swift` 366、`BackupView.swift` 224。

---

## 4. 架构总览

### 4.1 调用链

```
SwiftUI（RootView / ModuleDetailView）
  └─ AppState.run(module, action, option, account)   // Models.swift，主线程只做状态；实际任务在 global queue
       ├─ ISBContext(forModuleID:bundleID:variant:account:)
       ├─ ISBModuleRegistry.perform(action.isbAction, moduleID: module.id, context: ctx)
       │    └─ ISBBuiltinModules(+load 注册的 handler)
       │         └─ ZB*Store 类方法（统一传 NSMutableString *log）
       │              ├─ 容器定位（ZBBackend / 各沙盒辅助）
       │              ├─ 申请路径授权（ISBBridge.openPath → hotd0g / worse_query provider）
       │              └─ 读写目标 App 配置、备份、冻结/解冻
       └─ 返回 ISBResult（= ZBResult：ok / message / log / info["enabled"]）
            └─ DiagnosticsCenter.record(...) → Documents/Logs/last_<id>.log，失败追加 zb_failures.log
            └─ 主线程更新 outcomes/logs/moduleInfo/enabledStates，并写 UserDefaults "ZBEnabled_<id>"
```

**Swift 侧不按 `ModuleKind` 写 switch 分发**，新增模块只需在 ObjC 注册表登记，Swift 通过 `moduleID` 字符串统一调度。`ModuleAction.isbAction` 映射：inspect / enable / disable / restore → `ISBAction` 同值。

### 4.2 动作语义（`ISBAction`）

| 动作 | 语义 |
| --- | --- |
| `inspect` | 只读检查当前状态，`ZBResult.info["enabled"]` 表示是否已开启（约定，影响 UI 开关回显与 `ZBEnabled_<id>` 写入） |
| `enable` | 写入开启配置；有变体的模块使用 `ctx.variant`（小红书模式、Instagram 样式），账号模块使用 `ctx.account`（Instagram） |
| `disable` | 「关闭但不还原备份」；仅 `supportsDisable:YES` 的模块可用（目前注册为 YES：qq/wechat/x/jd/weibo/taobao/wecom/xhs/tiktok/facebook/instagram/youtube/tencentvideo；bili/biliIntl/dp 为 NO） |
| `restore` | 还原到首次操作前保存的原始状态；找不到备份时各 store 自行兜底或报错 |

关闭开关时的逻辑（`AppState.setToggle`）：先执行 `.restore`；失败后若 `ISBModuleRegistry.supportsDisable(moduleID)` 为真，再执行 `.disable`。

`ISBContext` 字段：

- `moduleID`：对应 `AppModule.id`
- `bundleID`：固定包名模块（bili/biliIntl）由 `AppModule.bundleID` 传入，其余为 nil，store 自行定位
- `variant`：xhs 0=全局版 / 1=直板优化版；instagram 0=系统原生样式 2 / 1=Instagram 样式 1；其余模块无变体。批量操作中 `batchOption` 对 xhs 取 1，其余 0。
- `account`：Instagram 选中的数字账号；其余模块为 nil。
- `log`：日志缓冲（`NSMutableString`）
- `backupDir` 与 `containerPath` 为懒求值属性；**目前各 store 没有使用 `ctx.backupDir` / `ctx.containerPath`**（见技术债：`backupDir` 会生成小写 `Backups/wecom`，与实际的 `Backups/WeCom` 不一致，不要误用）。

### 4.3 IoSBosed（自研“沙盒 + 模块”小框架，命名仿 LSPosed）

`Sources/ObjC/IoSBosed/`：

- `IoSBosed.h`：umbrella header，`typedef ZBResult ISBResult`，`ISBRes()` 构造；导入 Provider/Bridge/Context/Module。
- `ISBEscapeProvider.h/.m`：逃逸后端协议（`identifier`、`priority`、`canHandlePath:`、`grantPath:`）及三个内置 provider：
  1. `ISBHotd0gPhotosProvider`（priority 100）：hotd0g PhotosFileProvider 相对穿越，处理 `/private/var/mobile/Containers/` 子树；
  2. `ISBHotd0gFidProvider`（priority 90）：hotd0g LocalStorage `fid=<inode>` 路由，跳过 Containers 子树；
  3. `ISBWorseQueryProvider`（priority 10）：App Group 回退，iOS 27.3 beta2 起已被系统修补，仅兜底。
- `ISBBridge.h/.m`：门面 + 授权缓存。`openPath:` 归一化路径 → 查 `_grantCache` → 查已授权祖先目录复用 → 按 priority 遍历 provider（`@synchronized(_cacheToken)` 内）→ 缓存 handle。`resetGrantCache` 释放句柄并清空缓存（“关于 → 沙盒 Token”页也会调用）。`isWorseQueryOnly` 读 `NSUserDefaults ZBPreferWorseQuery`。`ISBScope` 封装 path/route/handle，不提供手动释放。
- `ISBContext.h/.m`：动作上下文。
- `ISBModule.h/.m`：`ISBModuleRegistry` 注册表（`moduleID → handler`、`bundleID → moduleID`、`supportsDisable`），`@synchronized(gLock)` 保护。
- `ISBBuiltinModules.m`：`+load` 中注册全部内置模块的 handler，统一转发到 `ZB*Store`；特殊分支：
  - bili/biliIntl：要求 `ctx.bundleID` 非空，inspect / enable / disable=restore / restore；
  - dp：disable 与 restore 都走 `restoreLog:`；
  - xhs：enable 走 `applyMode:ctx.variant`，disable 走 `disableLog:`（无备份时兜底关闭），restore 走 `restoreLog:`；
  - tiktok：标准四连，enable/disable 走 `setEnabled:bundle:log:`，restore 走 `restoreLog:bundle:`；按 `ctx.bundleID` 或当前已安装版本解析包名；
  - x：按 `ctx.account` 指定 X 账号（为空时由 store 选当前登录/首个可读账号），四连映射 `inspectLog:account:` / `setEnabled:account:log:` / `restoreLog:account:`；
  - facebook：标准四连；instagram：按 `ctx.variant` 选样式（0→2，1→1），按 `ctx.account` 指定账号；youtube：标准四连；tencentvideo：标准四连（disable 移除覆盖键）；
  - spotify：inspect 走 `probeLog:`（只读扫描导出报告并返回 `enabled` = 当前 RC 是否已注入）；enable 走 `setEnabled:YES`（实验性注入）；restore 与 disable 均走 `restoreLog:` / `setEnabled:NO`（按备份还原）；`supportsDisable:NO`。
  - wecom：标准四连，但关闭时 Swift 先走 restore，无备份才 disable 追加 1。

### 4.4 ZBBackend 与文件/权限原语

- 容器定位：`ZBBackend.containerForBundle:log:`（完整：容器列表直读 → LSApplicationProxy → container_query → inode 扫描）与 `fastContainerForBundle:log:`（不扫 inode）。
- `ZBBackend.grantAccess:` 目前委托 `ISBBridge` 的授权逻辑；`releaseAccess:` 是**空实现**（仍被 QQ / B站 / DP / WCSandbox / WBSandbox 调用）。
- 文件辅助：`ZBReadData`、`ZBWriteData`、`ZBWriteDataAtomic`（临时文件 + rename，失败回退直接覆盖）、`ZBFileExists`、`ZBIsDirectory`、`ZBSetFrozen` / `ZBIsFrozen`（`UF_IMMUTABLE` + chmod 0444 / 0 + 0644）、`ZBNormalizePath`、`ZBTimestamp`。
- `ZBDebugLog`：格式化后写入本 App `Documents/zb_debug.log`，并 NSLog；当前实现每行都做 O(文件大小) 读改写并持锁（性能/并发债）。
- 微信/微博的容器与文件访问另有 `WCSandbox` / `WBSandbox` / `ExptStore` / `WBABStore` 等上游适配层，部分与主路由平行。

---

## 5. 沙盒路由与签名前提

| 路线 | 条件 | 用途 |
| --- | --- | --- |
| hotd0g（PhotosFileProvider） | VoiceShortcuts XPC 可响应 + iCloud 云盘书签载体；「文件」App 可用相关路径 | 主路线，优先处理 `/var/mobile/Containers/` 下目标容器路径；无需 App Group |
| hotd0g（LocalStorage fid） | 「我的 iPhone」本地存储可用 | 处理 Containers 之外的路径（如 App Group/共享容器） |
| worse_query | 系统 ≤ iOS 27.3 beta 1，且当前签名含**真实可用** App Group；需在关于页把利用链切成 worse_query 或 hotd0g 失败时回退 | 老系统兜底；iOS 27.3 beta2+ 已修补 |

- 授权缓存按进程生命周期复用，子路径复用祖先授权；切换利用链或点「清空授权缓存」后重新申请。
- 常见失败诊断值：`no carrier` / `no carrier bookmark`（iCloud 云盘/书签载体失败）、`getVoiceShortcuts` / `resolveBookmarkData` 8 秒超时、`grant failed`、`当前签名不含 App Group`。
- 关于页「沙盒设置」可切换利用链（写 `ZBPreferWorseQuery`）；「沙盒 Token」页展示已缓存路径与 handle，并可清空。
- 启动时后台会依次执行 `ZBMigrateLegacyBackups()`（更换 Bundle ID 后把旧 App 容器 `Documents/Backups` 迁到新容器，只补缺不覆盖）与 `BackupStore.startupIfEnabled()`（开启了 iCloud 云盘镜像时检查云端、首次回填并同步）；均会触发容器发现/XPC/授权等待，放在后台队列以免阻塞首帧。
- `ZBCloudDriveGrant(path)`（`ZBStoreCommon.m`）：给备份镜像申请 iCloud 云盘目录访问权；非 worse_query-only 时优先 `hd_grant` 书签路由，失败回退 `ZBBackend.grantAccess:`。可能阻塞数秒，只能在后台线程调用。

---

## 6. 各模块实现与落盘细节

> 目标 App 版本/机型判断大量写死在 store 或 profile 里；修改前先用当前目标 App 二进制/配置复核。
> 所有模块操作前必须先完全退出目标 App。

### qq（`ZBQQStore.m`）
- 目标文件：`Library/Preferences/com.tencent.mqq.plist`，按账号写布尔键 `qq_liquid_glass_enabled_<uin>`（QQ 9.3.95 的 NSUserDefaults 开关）。
- 兼容双写旧版 MMKV：`Documents/mmkv/<uin>_mmkv.UnitedConfig.storage` 中的 `qq_liquid_glass_enabled_key_switch`（文件内有自实现 varint/MMKV 编码）。
- 备份：`Documents/Backups/QQ`；按账号保存原始状态并还原。
- 版本前提：QQ 9.3.95 需 iOS 27+、非 SE 机型。

### wechat（`ZBWeChatStore.m` + `ExptStore` + `WCLabExptEngine.m` + `WCSandbox.m`）
- 定位微信容器后读取 `Library/Caches/<账号哈希>/mmexpt`（`exptappkey.cache` / `exptappitem.cache`），复用 WCLab 实验缓存引擎。
- 关键实验键：`clicfg_ios26_redesign_enabled`（液态玻璃界面），同时处理 Duo 搜索样式相关键；按账号缓存。
- 开启后锁定当前账号缓存（防微信回写），还原时解锁。
- 备份：`Documents/Backups/WeChat`（首次操作保存原始状态快照）。

### wecom（`ZBWeComStore.m`）
- 目标：`Documents/MMappedKV/mmkv.default` 与 `mmkv.default.crc`（各 16384 B，mmap 映射，写入不改变文件大小）。
- 原理：企业微信 5.0.16（SDK 27）在非折叠屏启动时由 `WWKSolariumCompatibility` 把 UIKit Solarium 标志改回 0；在 WeAppCoreSDK MemoryMappedKV 末尾追加 `WWKLegacyUIKitAppearanceForceEnabled`（int32 varint：-1 关闭旧外观回退 / 1 强制回退 / 缺失跟随设备），并重算 `.crc`（128 B MMKVMetaInfo：crcDigest、version=4、sequence、actualSize 等）。
- 备份：单份基线 `Documents/Backups/WeCom/state.plist`，记录 container / data / meta 并**绑定当前容器**；首次写入或容器变化（旧基线归档为 `state-stale-*.plist`）时建立。
- 关闭/还原：不再整文件覆盖，只在日志末尾追加 `ForceEnabled=1`，保留企业微信后来追加的其他配置条目。
- 还原前校验容器；health 检查校验 CRC 与 actualSize。
- 已删除旧的 `ZB_WECOM_TEST` 调试入口、`runCommand:` 和探针代码。关闭时若 Swift 先走 restore 失败且 supportsDisable=YES 才走 disable（追加 1）。

### x（`ZBXStore.m` + `ZBXFeatureArchive.h/.m`，移植自 GlassAssistant 2.1.0 build 36）
- 目标：`Documents/com.twitter.TFSFeatureSwitches.config` 下的 NSKeyedArchiver 归档 `app.featureswitches.4.<accountID>`。按账号改写 `overrideConfig.values`：开启时写入七项布尔灰度——主开关 `ios_liquid_glass_redesign_enabled`、`ios_liquid_glass_redesign_quick_composer_enabled`、`ios_liquid_glass_post_zoom_enabled`、`ios_liquid_glass_coverage_scroll_steps_enabled`、`ios_jetfuel_liquid_glass_enabled`、官方高光入口条件 `ios_liquid_glass_tab_bar_no_highlights_enabled` 与 `ios_liquid_glass_tab_bar_highlights_setting_enabled`——以及兼容字符串 `dummy_test1`，保留其他覆盖项与服务端配置；关闭时主开关写 false 并把其余管理字段恢复到原始值。
- 当前登录账号（`prefs.currentAccountID`）额外同步 `Library/Preferences/com.atebits.Tweetie2.plist` 的 `T1LiquidGlassRedesignPersistedGate` 与 `LiquidGlassTabBarHighlightsEnabled`：首次为当前账号操作、从关闭开启或偏好缺失时，`LiquidGlassTabBarHighlightsEnabled` 初始化为布尔 **false**（只开放官方高光入口，Highlight selected tab 默认关闭，用户可在 X「设置和隐私 → 外观」开启；补齐已开启配置时保留用户选择）。为其他账号预设时只改归档，不改偏好文件。
- 检查结果：`enabled` = 主开关与兼容字符串；`configurationReady` 另外要求七项覆盖与字符串全部就绪；`highlightsEnabled` 仅对当前账号报告本机高光偏好；`localSettingsReady` 要求当前账号的偏好布尔与 gate 均已就绪。详情页支持账号选择，并在启用但配置/本地设置未就绪时显示「补齐液态玻璃配置 / 同步启动设置」按钮（重新执行 enable）。
- 备份：`Documents/Backups/X/OriginalSettings/<sha256(container/account)>.plist` 按字段保存首次基线（`archive` / `highlightsArchive` / `extensionsArchive` + gate 与高亮偏好快照），每次操作另存 `History/<UUID>/OriginalFiles.plist`；兼容迁移本项目旧版 `Backups/X/<account>/OriginalFiles.plist`。写前并发校验、写后回读，第二文件失败回滚两文件。
- 关闭/恢复按字段还原并保留其他配置的后续变化（本模块 `supportsDisable:YES`，开关关闭先走 restore，无备份再走 disable）。

### jd（`ZBJDStore.m`）
- 同时写三处（适配京东 16.2.50 / 玻璃助手 1.5.6 模型）：
  1. 主题缓存 `Library/Caches/JDUCTheme/JDThemeAssistant_currentCustomThemeInfo.plist`（`result` 的 navType / navStyle / nextNavType / nextNavStyle）；
  2. 灰度 `Library/Caches/JDMobileConfig/JDMobileConfigFile.plist`（`GlassEffectAdapter.Switch.enable`、`JDTabBar.AINavStartVersion.value`）；
  3. 偏好 `Library/Preferences/com.360buy.jdmobile.plist`（`JDTabBar_theme_nextNavType` 导航字典）。
- 版本号从偏好 plist 的 `com.jd.kll.appVersion` 等键读取；开启时启动版本写当前版本串，关闭写 `0.0.0`。读不到有效版本则报错（要求先打开京东一次并退出）。
- 开启时只对灰度文件及其目录标记不可变；备份：`Documents/Backups/JD/OriginalSettings-<md5(identity)>.plist`；还原只恢复首次保存的字段。
- 作用于当前京东安装，不区分账号。

### weibo（`ZBWeiboStore.m` + `WBABStore.m`，WBDuoGlass 上游）
- 适配微博 16.12.1（WBAB2 SDK）：登录时只读 `Library/Preferences/<uid>_WBAB2Configuration.plist`（uid 来自 `com.sina.weibo.plist` 的 `WBLatestAccountUserID`），未登录读 `WBAB2GlobalConfiguration.plist`；当前账号配置缺失时补建。
- 写两字典：`WBAB2ServerABDictionaryConfiguration` 与最高优先级的 `1612010_WBAB2DataManual`：`p_current_liquidGlass_tab_enable` 写字符串 `"true"`，`feature_use_liquidGlass_tab_disable` 写 `"false"`；并从版本字典 `WBAB2ServerValidVersionConfiguration` 移除这两个键（值大于 `"GC1"` 会使实验失效）。旧版键 `p_feed_detail_dyna_bottom_bar_glass_search_enable`、`p_enable_feed_detail_glass_height` 仅在原文件已存在时更新。
- 写入后冻结缓存文件；首次操作保存逐文件快照（`WBABStore` 备份目录 `Documents/Backups/WBDuoGlass/<时间戳>`，另用 UserDefaults 保存路径键快照）。该路径名为上游遗留，不要改成 `Backups/Weibo`，否则旧备份失效。

### taobao（`ZBTaobaoStore.m`）
- 改 `Documents/orange_storage/orange_config_<a>_<b>_TBUIKitConfig.json` 与 `orange_launch_configs_<a>_<b>.json`（按配置文件名定位并替换对应对象）。
- 开启值：`DeprecatedSystemTabV2`、`enableIPadCustomTabBar`、`enableFoldableCustomTabBar` = 字符串 `"false"`；`enableLiquidGlassOverlayTouchPriority`、`enablePreserveSystemTabbarContainer`、`enableSystemTabBarStackedLayout` = 字符串 `"true"`；关闭写默认值。
- 首次写入前完整备份到 `Documents/Backups/Taobao/manifest.plist`；不区分账号。

### bili / biliIntl（`ZBBiliStore.m`，移植自 Bilibili-GlassHelper）
- 包名由 `ctx.bundleID` 显式传入（国内版 `tv.danmaku.bilianime`，国际版 `com.bilibili.inter`）；模块配置缺包名直接报错。
- 改目标 App `Library/Preferences/dd_core_data.plist`：`dd.adaptive_layout.enabled` 写 true；把 `iPhone19,4`（兼容项）与 `999999` 写入 `adaptive_layout.ios_models`；同时 pin `prod_version` 与 JSON `v` = 999999。
- 备份保存在**目标 App 内**：`Library/Preferences/dd_core_data.glassbackup.plist`；写入前校验结构、回读校验，失败自动回滚。
- `supportsDisable:NO`，disable 与 restore 都走 `performBundle:restore:YES`。

### dp（`ZBDPStore.m`，移植自 DP-GlassHelper）
- 定位并补丁 `Documents/com.cipstorage.archiver/public/dp_halo_config_storage/com.tumblr.TMDiskCache./Halo_cip_key_newparam`：把 `enable_home_liquid_tabbar` 从 false 改为 true（仅首页底栏）。
- 备份：`Documents/Backups/DP/Halo_backup_original.bplist`（+ `backup_meta.plist` 记录 target / base / backupDate）。
- 补丁后 `ZBSetFrozen` 标记目标文件不可改（`UF_IMMUTABLE`），还原时自动解冻；`supportsDisable:NO`。
- 注意：`ZBDPStore.m:33` 有未使用的全局 `static NSMutableString *ZBDPCurrentLog = nil;`（技术债）。

### xhs（`ZBXHSStore.m`，719 行，配置基线来自 Resources 下两份 JSON profile）
- 目标：`Documents/XYStorageCoreRoot/Infra/storage.infra.configCenter/Files/storage.infra.configCenter.representation`（JSON）与
  `.../KVPairs/specialCharacter/c79ecfc23ec6bfdefa17a0faa8d3e7aa`（+ `.crc`，MMKV v3）。
- 同时写 representation JSON 与 MMKV：打开玻璃开关，并把家族通用前缀（`iPhone` / `iPad` / `iPod`，由 `XHSFamilyPrefix` 生成）、profile 映射出的具体机型名（如 `iPhone 17 Pro`，对齐 Red Glass 的精确匹配兼容）以及设备标识（如 `iPhone18,1`）合并写入折叠机型数组 `ios_device_foldable_arr`（JSON 为原生字符串数组，MMKV 为 NSKeyedArchiver 归档），`ios_device_foldable_use_once = true`——9.59.1 中全局玻璃与原生底栏玻璃都要求 `XYDevice.isFoldable` 为真。
- 模式：`variant=0` 全局版（`XHS-activation-profile.json`，打开全部已识别开关）；`variant=1` 直板优化版（`XHS-phone-profile.json`，关闭笔记/搜索/视频等 Duo 布局开关；**界面默认与批量默认都是 1**）。
- 写入前校验 JSON 与 MMKV 一致性、CRC、序列号；失败回滚。
- 新增（对齐 Red Glass 1.1.4 的防回写前置校验）：
  - `XHSVerifyRecentLaunchVersion`：读取 `Library/Preferences/com.xingin.discover.plist` 的 `NowVersionHasLaunchedOnce` 与 `com.xycanvas.lastAppLaunchVersion`，要求两条都是有效版本串、彼此相等，且等于小红书安装包 `CFBundleShortVersionString`（经 LSApplicationProxy 读取）；不一致则拒绝写入，提示先启动一次当前版本并完全退出。
  - `XHSConfigStillMatches`：三份配置读入后、写入前重新读取并逐字节比较，若已被改动（小红书未退干净/仍在回写）则中止写入。
  - `applyMode:` 的机型数组合并 JSON 与 MMKV 已有条目，并追加家族前缀、profile 映射的具体机型名 `matchName` 与设备标识；`disableLog:` 仍按 `matchName` 前缀移除命中项。
- 备份：`Documents/Backups/XHS/state.plist`（绑定容器，容器变化时旧基线归档为 `state-stale-*`）；`disableLog:` 为无备份时的兜底关闭（写关闭值并移除当前机型折叠匹配项）。
- 防回写：早期实现曾对 representation JSON、MMKV 与 `.crc` 调用 `ZBSetFrozen` 锁定（`UF_IMMUTABLE` + 去写位），但小红书启动时需要以 `O_RDWR` 打开并 mmap MMKV；文件不可写会导致加载失败、玻璃效果反而消失（写入校验通过但界面不生效）。当前实现已移除重新锁定：`applyMode:`、`restoreLog:`、`disableLog:` 与 `inspectWithLog:` 都会解除旧版本遗留锁，写后保持三份文件可读写；启动时 `AppState.init` 无条件调用 `ZBXHSStore.unlockLegacyLocks`（仅用 `fastContainerForBundle` 快速通道，不触发 inode 扫描）自动解除旧锁。
- 使用侧提示：界面文案已要求开启前打开飞行模式/断网，写入后先断网启动小红书确认效果再恢复网络（Red Glass 原文要求），避免小红书联网同步覆盖本地配置；并已告知用户**仅支持 iOS 27.1 及以上系统**、**效果可能比较容易掉（被小红书写回/覆盖），失效后重新开启即可**；联网后是否仍会被服务端写回仍需真机长期观察。
- 机型识别与写入：`XHSDeviceIdentifier` 用 `sysctl hw.machine`（真机返回 `iPhone18,1`），不再用返回主板代号（`V53AP`）的 `hw.model`。`deviceModelNames` 用于映射 `matchName`（如 `iPhone 17 Pro`），用于写入、本地语义校验与关闭时移除命中项；同时保留家族通用前缀以覆盖未映射机型。`XHSCommitConfig` 语义校验仍同时支持开启（期望生效）与关闭（期望不生效）。
- 已知问题：profile/配置键仍按小红书 9.59.1 写死。

### tiktok（`ZBTikTokStore.m`，1125 行；`TikTokCodec.h/.m`）
- **v2.2 恢复写入**（移植自 GlassAssistant 2.0.0 / 2.1.0）：在同一个 SQLite `BEGIN IMMEDIATE` 事务内同步 `Library/AWEStorage/UnifyStorage.sqlite` 的 `Libra groupData`、`abtest 启动快照`（`persistDataKey`）与 `aweme.snssdk.com.v1.settings` 三条记录中的 `ttk_tabbar_liquid_glass_enabled`、`ttk_tabbar_non_fullscreen_liquid_glass_enabled`，并同步 `Documents/infra-filestorage/ab_chunk/regular` 下的 chunk 与 `__metadata`。
- 归档兼容 `bplist00` 与 `ttzip 01 + Zstandard` 两种封装（`TikTokCodec` + 内置 zstd 1.5.7 单文件库）；只改目标布尔键并保留其他实验与共享对象。
- 零登记索引（`__metadata` 登记长度为 0 且 keys 为空）按 `.cleared` 处理，保持 chunk / `__metadata` 原样，不要求 groupPlaceholder；检查同时比较 startup/settings/groupData 的 `main` 与 `nonFullscreen`。
- 备份：`Documents/Backups/TikTok/<容器 UUID>/`（含 `settingsBlob` 基线；旧备份缺该字段时自动补建）；兼容旧版遗留 `Backups/TikTok/*.orig` 清理。写入前核对、写后回读校验、失败回滚覆盖 settings。
- 包名：`com.zhiliaoapp.musically`（全球版）与 `com.ss.iphone.ugc.Ame`（亚太版）同逻辑；store 按传入包名或当前已安装版本自动解析，基线、事务记录与旧版恢复均使用当前包名。同时安装两个版本时优先全球版并在日志提示。
- 48.3.0 真机（iPhone 17 Pro / iOS 27.3.1）已验证检查→开启→退出重开生效→关闭→还原（全球版）；亚太版包名待真机验证；旧探针代码与 `Resources/TikTokAB/*.bin` 已在 2.1 删除，`AppState.init` 启动时仍会清理旧 `Documents/TTProbe` 残留。

### facebook（`ZBFacebookStore.m`，785 行）
- 移植自 GlassAssistant 2.0.0 / 2.1.0（`FacebookGlassStore` / `FacebookOverrides`）；自动识别 `group.com.facebook.Facebook` 共享 AppGroup 容器与 adminMc 映射，只合并 `mobileconfig/mc_overrides.json` 中组 `80843:fbios_navigation_floating_tab_bar` 的参数 0（`enable_floating_tab_bar_infra`）与 139（`use_native_tab_bar`），开启写 true、关闭写 false。
- 备份：`Documents/Backups/Facebook/OriginalOverrides/`（首次基线）+ `History/`（每次操作）；写前并发校验、写后回读回滚。带 Home 键设备仍受 Facebook 自身设备判断限制。

### messenger（`ZBMessengerStore.m`）
- 移植自 GlassAssistant 2.1.0（`MessengerGlassStore` / `MessengerOverrides`）并扩展：自动识别 `group.com.facebook.Messenger` 共享 AppGroup 容器（优先目录属性/系统元数据，读不到时按配置结构兜底，唯一未知容器按排除法）。管理两组参数：`102680:mios_liquid_glass` 的 `176: floating_tab_bar_interactions`，以及 `125966:m4ios_floating_tab_bar` 的 `0: enabled=true`、`1: hide_tab_titles=true`、`14: disable_rasterization=false`、`15: disable_visual_effect_view=false`（覆盖模型支持按参数目标值 targets，缺省 true，状态与幂等判断按目标值比较）。
- 双通道写入：(1) `mobileconfig/mc_overrides.json` 根目录与每个 `<数字ID>.data/mc_overrides.json`（Messenger 592 实测会读取覆盖文件）；(2) Messenger 592 的 mobileconfig 为 v4 主表：`<数字ID>.data/latest.idx` 指向 `<rev>.mctable`（flatbuffer，容器头 `3cf10108` + 小端总长，body 内 field 1 为 bool 向量、bit7 为值），`params_map_v4_u*.txt` 记录 `(configID, paramID, type, slot)`，按映射定位目标 bool 槽位后只改位值；写前并发校验、写后回读，失败回滚覆盖与主表。写入成功后对当前主表与 `latest.idx` 设 `chmod 0444 + UF_IMMUTABLE` 冻结，防止服务端同步覆盖；关闭/恢复时解冻。
- 备份：`Documents/Backups/Messenger/OriginalOverrides/<容器UUID>.plist`（format 3：`targets` 按覆盖文件路径记录首次基线 existed/data，`tables` 按主表相对路径保存完整原表与槽位原字节；兼容旧 format 1/2 并自动升级）+ `History/<UUID>/`（覆盖文件原数据、主表原文件与操作记录）。作用于当前安装的全部账号。
- 真机验证（Messenger 592.0.0）：关闭状态下悬浮底栏为实心深灰胶囊；开启后冷启动，`125966` 的视觉特效视图与光栅化开关使底栏变为可透视、带模糊的玻璃胶囊。覆盖文件里 `hide_tab_titles=false` 的探针可使底栏显示文字标题（据此确认客户端读取本地覆盖；验证后已移除探针，默认保持仅图标）。须先完全退出 Messenger 再操作，完成后重新打开。
- 检查/操作时会把映射、当前覆盖、主表状态（符合目标槽位数）、Messenger 偏好与数据容器浅层目录导出到本 App `Documents/MessengerDiag/` 便于排查；应用包 Info.plist/二进制受 hotd0g 路径限制无法读取（只支持 `/private/var/mobile` 下路径）。

### instagram（`ZBInstagramStore.m`，976 行）
- 移植自 GlassAssistant 2.0.0 / 2.1.0（`InstagramGlassStore` / `InstagramConfiguration` / `InstagramOverrides`）；识别 `group.com.burbn.instagram` 共享容器与 `Documents/mobileconfig/<账号>.data/mc_overrides.json`，按账号合并组 `98398:ig_ios_igds_lucent_m1` 的参数 1（`tab_bar_style`）：2=系统原生（默认，variant 0）、1=Instagram 自制（variant 1）、0=关闭。
- 配置校验按新版 Instagram 做了泛化：`params_map.txt` 表头的 schema 哈希与分组数动态读取，按实验号 `1805e`（98398）定位唯一的 `.,,8,<hex 参数序号>` 行；配置表 identity 与表头 schema 比对，参数表长度不再写死 7567，参数序号从映射行解析（旧版 459.1.0 同样兼容）。
- 恢复只还原该账号首次操作前的底栏覆盖，保留其他灰度新值。备份：`Documents/Backups/Instagram/OriginalOverrides/`（按账号）+ `History/`。

### youtube（`ZBYouTubeStore.m`，854 行）
- 按 YouTube 21.51.1 实现：定位 `Library/Application Support/com.youtube.AppScoped.BlobStore/[coldConfigGroup]data`（NSKeyedArchiver 归档的 YTColdConfig protobuf），仅替换 `experimentFlags` 字段中的 `enableLiquidGlassEffect`（0x2ba0165，写 true）与 `liquidGlassEffectStyle`（0x2ba0166，写 2=clear）；其余字段与 hash 文件不动、不冻结。
- 生效范围：YTFrostedGlassView 等毛玻璃组件（播放器控制栏、迷你播放器、广告 CTA 等）；首页底栏 `YTPivotBarView` 为自绘 `UIBlurEffect`，不读取这两个标志，本次不生效（底栏逆向结论见会话记录，后续适配再继续）。
- 备份：`Documents/Backups/YouTube/state.plist` + `original_data.archive`；写入后回读校验、失败回滚。

### tencentvideo（`ZBTencentVideoStore.m`）
- 按腾讯视频 9.05.10 / build 25345 静态分析实现：`QLTabBarWrapperView kmmTabBarView` 与 `KMMTabBarManager getTabbarView` 以 `isIPhoneDuo` 为门控，为真时挂载系统 `UITabBarController.tabBar`（iOS 26+ 自动呈现液态玻璃）；`UIDevice isFoldableIPhone` 会读取 NSUserDefaults 键 `iOS_folable_iphone_platform_str`（原文拼写如此）并与当前设备 `hw.machine`（`ql_platform`）比较，匹配即判定为折叠屏 iPhone。
- 写入目标：`Library/Preferences/com.tencent.live4iphone.plist`，键值写成当前设备 `hw.machine`；结果在目标进程内用 `dispatch_once` 缓存，必须完全退出并重启腾讯视频。`disable` 移除覆盖键，`restore` 按首次基线恢复（原值或移除）。开启时用 `ZBSetFrozen` 冻结偏好文件防腾讯视频写回覆盖，关闭/还原时解冻；inspect 报告 `locked` 状态。锁定期间腾讯视频其他偏好的保存可能失败。
- 备份：`Documents/Backups/TencentVideo/state.plist`（绑定容器，容器变化归档到 `stale-<时间戳>/`）+ `OriginalPreferences.plist`；写前复核、写后回读、失败回滚。
- 副作用：整机伪装为 iPhone Duo，会触发 133+ 处折叠屏适配并显式禁用 `QLHomeChannel2025TabManager` 实验（`exp disable: iPhoneDuo`）；App 更新可能改动该判断键。

### spotify（`ZBSpotifyStore.m`，约 1350 行）
- 按 Spotify 9.2.10（`com.spotify.client`，build 921003040）实现，定位容器 + `group.com.spotify.client.*` App Group 容器。
- `inspect` / `probeLog:`：只读扫描容器文件，搜索 `is_liquid_glass_tab_bar_enabled`、`ios-navigationui-tabbar-impl`、`GranularConfiguration` 等标记词，把报告 `report.txt`、清单 `listing.tsv`、命中样本 `samples/` 导出到本 App `Documents/SpotifyProbe/`，并输出当前 RC 注入状态（`info["enabled"]`）与各 RC/缓存/偏好文件的目标条目状态。
- `enable` / `injectLog:`：实验性写入，先为每个将被修改的文件保存原始字节到 `Documents/SpotifyProbe/rc_backup/` 并在 `manifest.plist` 记录 `relPath / backupName / originalSHA256 / originalSize`，再写 `ios-navigationui-tabbar-impl.is_liquid_glass_tab_bar_enabled = true`：
  1. `Library/Application Support/remote-config/auth` 与 `unauth` 下的 GranularConfiguration 文本/二进制文件（按 GranularConfiguration 解析，追加或替换 bool 条目，保留其他条目与顶层字段）；
  2. `Library/Application Support/PersistentCache/Users/<uid>/properties.bin`（同为 GranularConfiguration 时同样注入）；
  3. `Library/Caches/com.spotify.client/nsurlcache/fsCachedData` 中保存的 remote-config `ResolveResponse` 响应体（覆盖启动时从 NSURLCache 构建配置的读取路径）；
  4. `Library/Preferences/com.spotify.client.plist` 追加同名偏好键（实验性验证 UserDefaults 属性提供者路径）。
  每处写入后回读校验，失败用该文件备份回滚；manifest 绑定当前容器，容器变化时重置基线。至少一个 RC 文件或缓存响应被修改才返回成功。
- `restoreLog:`：按 manifest 逐文件回写备份并核对 SHA256；容器变化时拒绝还原但保留备份；关闭开关时 Swift 先走 restore，失败不再 disable（`supportsDisable:NO`）。
- 注意：注入结果可能被 Spotify 联网后重新拉取的 RC 覆盖；备份位于 `Documents/SpotifyProbe/rc_backup/`（不在 `Documents/Backups/`，不参与 BackupStore 云盘镜像）。

---

## 7. 数据、备份、日志与偏好键

### 7.1 备份目录（均在本 App 容器 `Documents/Backups/` 下，大小写敏感！）

| 路径 | 所属模块 | 备注 |
| --- | --- | --- |
| `Backups/QQ` | QQ | 按账号状态 |
| `Backups/WeChat` | 微信 | 首次操作快照 |
| `Backups/WeCom/state.plist` | 企业微信 | 单份基线，绑定容器；归档为 `state-stale-*.plist` |
| `Backups/X/OriginalSettings/` + `History/` | X | 按账号与字段保存基线（兼容旧版 `Backups/X/<账号>/OriginalFiles.plist`） |
| `Backups/Messenger/OriginalOverrides/` + `History/` | Messenger | 按共享容器保存底栏覆盖基线与历史 |
| `Backups/JD/OriginalSettings-<md5>.plist` | 京东 | 恢复首次保存字段 |
| `Backups/WBDuoGlass/<时间戳>` | 微博 | 上游命名，另有 UserDefaults 快照 |
| `Backups/Taobao/manifest.plist` | 淘宝 | 完整备份 |
| `Backups/DP/Halo_backup_original.bplist` + `backup_meta.plist` | 大众点评 | 目标文件路径元数据 |
| `Backups/XHS/state.plist` | 小红书 | 绑定容器，归档 stale |
| `Backups/TikTok/<容器 UUID>/` | TikTok | v2.2 基线（含 settingsBlob）；另兼容旧版遗留 `manifest.plist` / `*.orig` |
| `Backups/Facebook/OriginalOverrides/` + `History/` | Facebook | 首次基线按账号/文件保存，每次操作另存历史 |
| `Backups/Instagram/OriginalOverrides/` + `History/` | Instagram | 按账号保存底栏覆盖基线与历史 |
| `Backups/YouTube/state.plist` + `original_data.archive` | YouTube | 首次操作基线 |
| `Backups/TencentVideo/state.plist` + `OriginalPreferences.plist` | 腾讯视频 | 首次操作基线，绑定容器；容器变化归档到 `stale-<时间戳>/` |
| `SpotifyProbe/rc_backup/manifest.plist` + `.bak` | Spotify | 不在 `Backups/` 下；按容器记录被注入文件原始字节与 SHA256，供还原 |
| 目标 App 内 `Library/Preferences/dd_core_data.glassbackup.plist` | B 站 | 存在目标 App 容器而非本 App |

注意：`ISBContext.backupDir` 会生成小写 `Backups/<moduleID>`（如 `Backups/wecom`），与实际 `WeCom` 不一致；新增代码请继续使用各 store 现有的 `ZBBackupDir(@"…")` 常量，不要混用。

### 7.1.1 备份持久化（`BackupStore.swift` / `BackupView.swift`）

- 备份仍以本机 `Documents/Backups` 为唯一写入源（各 store 不变）；iOS 卸载/改 Bundle ID 会删除本机容器，因此新增补救：
  1. **iCloud 云盘镜像（可选、默认关闭）**：用户开启 `ZBBackupMirrorEnabled` 后，`BackupStore` 用 `ZBCloudDriveGrant(cloudRoot)` 获取 iCloud 云盘访问，并精确镜像到 `iCloud 云盘/直板也要玻璃备份/Backups`（新增/变化文件复制，删除云端多余文件）。每次模块操作完成后 `AppState.run` 调 `BackupStore.syncAfterOperation()` 异步同步。首次连上云端时 `ZBBackupMirrorBootstrapped` 为假且本地无备份 → 自动从云端回填，然后写引导标记。
  2. **导出/导入备份包（不依赖云盘/逃逸）**：备份根目录打包为二进制 plist `.zbbackup`，经分享面板导出；导入使用 `.fileImporter`，只补充本地缺失文件（不覆盖已有），校验相对路径防越界，导入后触发一次同步。
- 镜像写入依赖 hotd0g 对 `com~apple~CloudDocs` 的写权限（`hd_grant` 书签路由优先，失败回退 `grantAccess`）；真机若不可写，页面会显示原因并提示使用导出/导入。默认关闭避免未经同意把目标应用配置上传到 iCloud（首页文案仍写“配置数据不会上传给开发者”）。
- 页面入口：关于 → 备份 → 备份与恢复（`BackupView`），显示本机/云端文件数、最近同步、立即同步、从 iCloud 补充缺失备份、导出/导入。

### 7.2 日志

- `Documents/zb_debug.log`：`ZBDebugLog` 追加的后端/模块调试日志（当前无大小上限）。
- `Documents/zb_failures.log`：失败操作历史（`DiagnosticsCenter.append`，超过 512 KB 裁掉前半）。
- `Documents/zb_app.log`：App 生命周期事件（启动、确认提示等，用于排查闪退/白屏）。
- `Documents/Logs/last_<moduleID>.log`：每个模块最近一次操作日志（成功与失败都覆盖写）。
- 部分上游引擎会在目标 App 的 `Documents/Logs` 留日志（诊断报告会列出）。
- 关于 → 诊断 → 导出报告包含 8 个章节：设备/系统/版本与签名、沙盒链路、本次各模块结果与日志、历史失败记录、各 App 最近日志、备份目录清单、App 生命周期记录、zb_debug.log 末尾。

### 7.3 UserDefaults 键

| 键 | 含义 |
| --- | --- |
| `ZBEnabled_<moduleID>` | UI 开关缓存（仅成功操作且返回 `info["enabled"]` 时更新） |
| `ZBPreferWorseQuery` | YES 时跳过 hotd0g，仅走 worse_query；切换后调用 `resetGrantCache` |
| `ZBBackupMirrorEnabled` | YES 时启用 iCloud 云盘备份镜像（默认关闭） |
| `ZBBackupMirrorBootstrapped` | 首次成功连接云端并完成回填/检查后置 YES，避免重复回填已还原的旧备份 |
| `ZBStartupNoticeAcknowledged` | 首次使用免责声明是否已确认 |
| `ZBWhatsNewSeenVersion` | 已展示过「新版本新功能」卡片弹窗的版本号（v2.1 build 21 新增，升级版本后重新弹出一次） |

### 7.4 诊断导出与页面入口

- 首页右上角「关于」→ 软件信息卡片（GitHub 仓库链接、酷安主页链接（https://www.coolapk.com/u/2247624，图标 Resources/CoolapkIcon.png））、常见问题与自查、兼容性、安装指南、检查更新（GitHub Release，可复制下载链接/带进度下载 IPA 到 `Documents/Updates/`）、利用链切换、沙盒 Token、沙盒设置、备份与恢复、导出日志、来源与致谢。
- 升级到新版本后首次启动弹出 `WhatsNewView`（每个版本一次，确认后写入 `ZBWhatsNewSeenVersion`），强调严禁倒卖；首次安装先过免责声明再弹出。
- `ModuleDetailView`：进入页面即 inspect；模式切换会重新 inspect；运行中会禁用相关按钮/开关；日志默认显示末尾 1800 字，可展开全部。

---

## 8. 新增或修改模块的步骤清单

1. **Swift 模型**（`Models.swift`）：在 `ModuleKind` 加 case；在 `AppModule.allModules` 加条目（id 必须与注册的 moduleID 一致；固定包名的填 `bundleID`；变体模块在 `ModuleDetailView` 加选择器；`batchOption` 如需非 0 默认值要加分支；更新 footer 文案/说明）。
2. **图标**：放 `Resources/AppIcons/<id>.png`，构建时自动复制成 `ModuleIcon_<id>.png`。
3. **ObjC store**：在 `Sources/ObjC` 新写 `ZB<Name>Store`，并在 `ZBStores.h` 声明；类方法统一接收 `NSMutableString *log` 并返回 `ZBResult`（`ZBRes(...)`），inspect/enable 成功时尽量在 `info` 提供 `@{@"enabled": @YES/@NO}`。
4. **注册分发**：在 `ISBBuiltinModules.m` 的 `+load` 里用 `ISBModuleRegistry registerModuleID:bundleIDs:supportsDisable:handler:` 注册；标准四连可直接复用 `ISB_REGISTER_STD` 宏。特殊动作语义（如 disable 走 restore、变体）写 handler。
5. **数据安全**：写入前先备份（`ZBBackupDir(@"Name")`，建议基线绑定容器）；写入后回读校验，失败回滚；目标 App 会写回的文件需冻结并在还原时解冻；保留现有日志/中文文案风格。
6. **文案**：同步 `Models.swift` 的 `subtitle/detail/notes`、`ModuleDetailView` footer、`README.md` 功能表；如有 FAQ 相关描述一并更新。
7. **版本**：改 `Resources/Info.plist` 的 `CFBundleShortVersionString` 与 `CFBundleVersion`。
8. **验证**：`zsh scripts/build.sh` 通过；真机需 SideStore 重签安装验证（见第 10 节）。

如果新增源文件目录，需同步改 `scripts/build.sh` 的 glob 与头文件搜索路径。

---

## 9. 已知技术债 / “屎山”清单（全量扫描结果）

> 用户已确认当前功能“没问题”。以下条目用于后续接手时**知情避坑**，不要在没有验证的情况下批量重构。

### 9.1 正确性 / 安全 / 并发（优先关注）

1. **TikTok 恢复写入（48.3.0 已验证）与新增模块**
   - v2.2 已由只读占位恢复为完整写入（SQLite 三记录事务 + chunk/元数据同步 + settings 缓存同步），48.3.0 真机检查→开启→关闭→还原已由用户确认通过；旧探针与 `Resources/TikTokAB/*.bin` 仍保持删除，`AppState.init` 启动时仍清理旧 `Documents/TTProbe`。
   - Facebook / Instagram / YouTube / Messenger 写入模型与 X 12.53 七项灰度/官方高光入口移植自 GlassAssistant 2.0.0 / 2.1.0（build 36）；YouTube 仅影响播放器控制栏等毛玻璃组件，首页底栏因自绘 UIBlurEffect 暂不生效。
   - 备份持久化依赖 hotd0g 对 iCloud 云盘的写权限（`ZBCloudDriveGrant`），尚未真机实测；失败时页面会显示原因，导出/导入备份包不依赖该权限。
2. **小红书防回写 / 机型识别（已加强，仍需真机长期验证）**
   - 早期版本的锁定（`ZBSetFrozen`）会阻塞小红书以 `O_RDWR` 打开 MMKV，导致配置加载失败、开启后反而不生效；当前已改为写入后保持可读写，并在启动/检查/写入前解除旧版本锁定。
   - 已对齐 Red Glass 1.1.4 的防回写流程：写入前核验最近运行版本（两条偏好记录 + 安装版本）、检测配置写入前是否仍在变化、写入含具体机型名（`iPhone 17 Pro`）的折叠数组，并在界面提示断网/飞行模式首启。
   - profile/兼容机型仍按 9.59.1 写死，App 升级后键位可能变化。
   - 联网后小红书服务端同步是否仍会写回配置尚未真机长期实测；如复现，优先确认是否按提示断网首启，再考虑更细粒度的保护方案。
3. **ZBBackend 并发与校验问题**
   - `_containerCache` 读写无锁（约 `:89`、`:411-423`）；`directContainerForBundle` 的 `static BOOL containersTreeGranted`（约 `:356-364`）无锁。
   - `container:belongsToBundle:` 在约 `:294` 无条件 `return YES;`，容器归属校验形同虚设，容器错配时可能写错目录。
   - `releaseAccess:`（约 `:164`）为空实现，但 QQ / B站 / DP / WCSandbox / WBSandbox 仍在调用；“释放”语义实际不生效（授权句柄依赖进程生命周期）。
   - `ZBDebugLog`（约 `:38-83`）每写一行都读改写整个 `zb_debug.log` 并持锁，且日志无上限；`ISBBridge.openPath:` 在 `@synchronized(_cacheToken)` 内调用 provider 和日志，高延迟下会阻塞并发访问。
4. **签名 / Entitlements（已修复）**
   - `Resources/ZhiBanGlass.entitlements` 已改为空 `<dict/>`，构建脚本默认不再向 IPA 注入 App Groups；这是免费重签后启动白屏/黑屏/闪退的主因修复。
   - 需要 worse_query 的付费证书签名者可用 `ZB_ENTITLEMENTS=/path/to/plist` 提供自己的 App Group entitlements；默认安装只走 hotd0g。旧版 IPA 仍需重签时手动清空 App Groups（见 FAQ）。
5. **App Groups / worse_query 平台前提**
   - worse_query 仅在系统 ≤ iOS 27.3 beta 1 且签名含真实可用 App Group 时可用；iOS 27.3 beta2+ 已修补。多数用户应使用 hotd0g + iCloud 云盘 + VoiceShortcuts。
6. **WeCom 路径大小写分裂隐患**
   - 实际备份用 `ZBBackupDir(@"WeCom")` → `Backups/WeCom/state.plist`；`ISBContext.backupDir`（`ISBContext.m:32-34`）用 `_moduleID`（`wecom`）生成 `Backups/wecom`。两者不一致，未来若有人改用 `ctx.backupDir` 会导致找不到基线。
7. **微博备份路径遗留**
   - `WBABStore.m:649` 写死 `Documents/Backups/WBDuoGlass`，不属于统一的 `<moduleID>` 命名；保留是为了兼容旧备份，改动会破坏还原。

### 9.2 重复实现 / 死 API / 冗余状态

8. **进程检测四处重复**：`ZBWeComStore.m:50 WCHasProcess`、`WCSandbox.m:178 WCProcessIsRunning`、`WBSandbox.m:94 WBProcessIsRunning`（原飞书 `ZBFeishuStore` 已删除）。
9. **varint / MMKV / protobuf 重复实现**：MMKV/varint 编码在 `ZBQQStore.m`（约 30-163）、`ZBXHSStore.m`（约 46-190）、`ZBWeComStore.m` 各一份；protobuf varint 在 `PBWire.m:206` 与 `WCLabExptEngine.m:35` 重复。
10. **IoSBosed 中零调用的死/误导 API**（扫描仅发现声明与实现，无调用方）：
    - `ISBContext.backupDir`、`ISBContext.containerPath`（各 store 仍自行定位容器与约定备份路径）；
    - `ISBBridge.canAccessPath:`（`ISBBridge.h:38` / `.m:151`）；
    - `ISBModuleRegistry.moduleIDForBundle:`、`registeredModuleIDs`；
    - `ISBBridge.h:8-10` 仍是“从 ZBBackend 迁移中”的旧注释，和“已唯一归属”的实现不一致。
11. **无使用全局/静态状态**：`ZBDPStore.m:33 static NSMutableString *ZBDPCurrentLog = nil;` 全文件仅此定义；`WBSandbox.m:12 static NSString *gWBGroupOverride = nil;` 无锁读写（`:19/22/25`）。

### 9.3 文案 / 版本 / 调试残留

12. **版本号和文案硬编码**
    - AboutView 页脚已改为从 `Bundle.main` 读取版本；但 FAQ/README/Models 中静态文案仍需要手工与 README、Info.plist 同步。当前版本 2.3（build 26）。v2.3 起 Messenger 与 Spotify 从界面隐藏（`AppModule.hiddenIDs`），保留源码与注册。v2.2 起 FAQ 自查页改为面向普通用户的简短步骤，突出「Bundle ID 按证书选择」提示（共享证书导致无法访问时改成证书对应的包名），详细诊断只写入导出的错误报告。
    - 目标 App 版本/机型假设写死在各 store：QQ 9.3.95（需 iOS 27+ 非 SE）、X 12.52、京东 16.2.50、微博 16.12.1、小红书 9.59.1、TikTok 48.3.0、Facebook 591.0.0、Instagram 459.1.0、YouTube 21.51.1、腾讯视频 9.05.10、B站机型兼容项 `iPhone19,4` / `999999` 等。目标 App 更新时需重新核对二进制与配置结构。
13. **调试入口残留**：`AppState.init` 的 `-zb-selftest`、`-zb-off` 启动参数仍在正式构建中（`Models.swift:236-258`）。历史上还曾有 `ZB_WECOM_TEST`、`runCommand:`、`ZBFeishuStore`，已在 2.7 删除；扫描时 `build/obj` 里出现过陈旧 `ExptInsert.o`，现已在 `build.sh` 中通过 `rm -f "$BUILD"/obj/*.o` 修复（当前 build/obj 仅剩 25 个正常 .o）。
14. **构建脚本抑制警告**：`scripts/build.sh:26` 使用 `-Wno-deprecated-declarations -Wno-arc-performSelector-leaks -Wno-format`，会掩盖格式串/ARC/废弃 API 问题；`Hotd0gShim.m` 大量使用 KVC（`valueForKey:@"scope"` 等）与 `performSelector:`，属于私有/脆弱用法，系统更新可能失效。
15. **大文件与硬编码**：`Hotd0gShim.m`（1349 行）、`WCLabExptEngine.m`（1142 行）、`ZBTikTokStore.m`（1125 行）、`ZBInstagramStore.m`（1008 行）、`ZBYouTubeStore.m`（854 行）、`ZBXHSStore.m`（796 行）、`ZBFacebookStore.m`（785 行）、`WBABStore.m`（737 行）、`ZBJDStore.m`（608 行）、`AboutView.swift`（510 行）是主要复杂度集中区；`ZBStores.h` 里还有“拼多多/美团不纳入”的注释约束。
16. **v2.2 模块 UI**：TikTok 已恢复开关与写入（无变体选择器）；Instagram 详情页含账号与样式选择器；Facebook、YouTube 为标准开关（YouTube 图标使用其应用包自带主图标 `logo_youtube_2024_q4_color60x60@2x.png`）；所有 `List` / `ScrollView` 页面统一使用 `.scrollEdgeEffectStyle(.soft, for: .vertical)`；自查页（`FAQView.swift`）已简化为“Bundle ID 选择提醒 + 本机自查 + 安装/使用步骤 + 短处理建议 + 导出错误报告”。

### 9.4 工程 / 交付状态

17. **没有自动化测试**：只有 CI 头文件语法检查 + 构建；验证依赖真机手工操作。改 store 写入逻辑时务必保留“备份 + 回读校验 + 失败回滚”模式。
18. **构建脚本特性**：输出到仓库上一级目录；`actool` 依赖 `Resources/AppIcon.icon` 且断言 `Assets.car` 非空；`Resources/AppIcons/*.png` 缺失时图标回退 SF Symbol。
19. **工作区状态**（截至 v2.2 / build 25）：v2.2 改动（TikTok 写入恢复、Facebook/Instagram/YouTube 模块、问题自查文案简化、Bundle ID 共享证书提示、软边缘样式统一、小红书系统要求提示、版本与文档更新）在发布时一并提交。接手时仍先 `git status`，不要丢弃任何未提交改动；除非用户要求，不要擅自 commit/push。

---

## 10. 部署与真机注意事项

- **ad-hoc 包不能直接装真机**：`xcrun devicectl device install app` 会报 `invalid signature`（错误 3002），本机开发者证书也可能失效/撤销；不要在这上面反复尝试。
- **实际安装路径**：用 SideStore（或 LiveContainer/证书工具）重签安装。用户本机使用 SideStore；重签时：
  - 默认保持 Bundle ID `com.vct.glassforslabs`；若使用共享证书导致 hotd0g 不可用，可改为证书对应的 Bundle ID（改包名会更换容器、旧备份不可见）；
  - 不要注入插件；
  - 当前版本 IPA 默认不含任何 entitlements；重签时保持 Entitlements 留空即可，不要额外添加 App Groups（旧版 IPA 需手动清空），否则易白屏/黑屏/闪退；
  - 保留当前 App 容器中的 `Documents/Backups` 才能还原；卸载或换签名前先还原，或到「关于 → 备份与恢复」开启 iCloud 云盘镜像 / 导出 .zbbackup 备份包。
- **向真机传 IPA（devicectl copy）的坑**：
  - 单文件必须写完整目标路径，如 `--destination 'Documents/直板也要玻璃_2.2.ipa'`；
  - **绝不能写 `--destination 'Documents/'`**：会覆盖目标 App 的 Documents 目录为文件（历史上发生过，导致原容器日志和微信备份丢失）；
  - 目录投送需要本地非空目录，destination 用 `Documents`（空目录投送会报 error 7000）。
- 真机测试前重启目标 App 并完全退出；按模块提供的自查步骤（iCloud 云盘、VoiceShortcuts、文件 App 本地存储）检查 `关于` 页状态。
- 真机排障可让用户「关于 → 诊断 → 导出日志」，或通过启动参数 `-zb-selftest N` / `-zb-off N`（注意是调试入口）。

---

## 11. 常见问题排查速查

| 现象 | 优先检查 |
| --- | --- |
| 启动白屏 / 黑屏 / 立刻退出 | 使用 v2.1 默认无 App Groups 的 IPA；旧版重签是否清空 App Groups Entitlements；系统是否 iOS 26+；使用共享证书无法访问时是否已改为证书对应的 Bundle ID（默认包名 `com.vct.glassforslabs`） |
| 状态未连接；日志 `no carrier` / `no carrier bookmark` | iCloud 云盘是否开启、文件 App 是否能看到 iCloud 云盘；两条 hotd0g 路由依赖它 |
| 日志 VoiceShortcuts 超时（8 秒） | `getVoiceShortcuts` / `resolveBookmarkData`；稍后重试或重启；检查 VoiceShortcuts 服务 |
| `fid` 路由失败 | 「文件」App 的“我的 iPhone”本地存储是否可用（只影响 Containers 之外路径，多数模块不受影响） |
| 提示未找到数据目录 / 配置 | 目标 App 是否安装并至少启动登录过一次；版本是否变化；先完全退出目标 App 再检查 |
| 开关显示已开启但界面没变 | 是否对应账号/页面/版本；小红书是否被写回；京东需版本号可读；X/微博按账号；XX 模块实际变化范围有限 |
| 修改后过段时间恢复原样 | 目标 App 写回（XHS 未冻结是已知问题）；操作前未完全退出；文件冻结是否被目标 App 更新覆盖 |
| `grant failed` / 当前签名不含 App Group | hotd0g 前置条件不满足；worse_query 需要 App Group 且系统 ≤ 27.3 beta1 |
| 还原失败 / 找不到备份 | 是否卸载过本工具或更换过 Bundle ID/容器；启动时 `ZBMigrateLegacyBackups` 只在旧容器仍存在时补缺迁移；可到 关于 → 备份与恢复 从 iCloud 补充或导入 .zbbackup |
| 备份镜像显示不可用 / 写入失败 | 是否开启 iCloud 云盘并登录 Apple ID；利用链是否为 hotd0g（worse_query-only 不会试书签路由）；查看 `zb_debug.log` 的 cloud grant 行；必要时用导出/导入备份包 |
| 导出诊断 | 关于 → 导出日志，包含设备/系统、沙盒链路、模块结果、失败记录、备份清单、生命周期与调试日志 |

---

## 12. 代码约定（修改时遵守）

- 保持中文用户可见文案与 `ZBResult.message/log` 中文风格；日志尽量保留诊断价值（容器、路径、长度、校验结果），但不要写入密钥/凭据。
- 所有写操作前先备份并绑定容器；写入后回读校验，失败回滚；涉及目标 App 回写的文件要冻结/解冻。
- 优先使用现有 `ZBResult` / `ISBRes` 与 `ISBModuleRegistry` 分发，不要把模块逻辑再写回 Swift 大 switch。
- 新增/修改备份路径时注意大小写与遗留路径（`WeCom`、`WBDuoGlass`、`XHS`），不要随意改名。
- 不要改 `CFBundleIdentifier`、不要删除 `Documents/Backups` 约定、不要改变 `ZBEnabled_<id>` / `ZBPreferWorseQuery` 键名（用户升级后依赖它们）。
- 已清理 TikTok 探针与 `TTProbe` 落盘；新增落盘（尤其备份）仍应通过 `ZBBackupDir`，以便 `BackupStore` 的 iCloud 镜像与导出导入自动覆盖。
- 修改 Objective-C 代码后至少跑 `zsh scripts/build.sh`；涉及 IoSBosed 头文件变动时也要保证 CI 的头文件语法检查通过。
- 不要擅自提交 git；用户要求提交时再 commit/push。

---

## 13. 许可与上游致谢

- 本项目整体按 GNU GPL v3 或更高版本发布（见 `LICENSE`）。
- 上游/参考实现：WCLab（微信实验缓存）、WCDuoGlass、GlassAssistant（玻璃助手 2.0.0 / 2.1.0，TikTok / Facebook / Instagram 写入模型与编解码）、WBDuoGlass（微博 WBAB2）、RedGlassSwitch、Bilibili-GlassHelper、DP-GlassHelper、hotd0g（Simon Münch，GPL-3.0-or-later）、worse_query（Taj C，GPL-3.0-or-later）；另内置 facebook/zstd 1.5.7（BSD，许可证见 `Sources/ObjC/Vendor/Zstd/LICENSE`）。
- 各上游组件保留原有许可声明；应用名、图标、动画资源归各自权利人所有，详见 `Resources/OpenSourceNotice.txt` 与 `SourcesView.swift`。
