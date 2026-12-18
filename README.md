# 直板也要玻璃 · GlassForSlabs

「直板也要玻璃」是一款面向直板 iPhone 的液态玻璃设置工具。你可以单独调整微信、QQ、小红书等应用的界面，也可以一次选中多个应用，批量开启或关闭效果。

工具通过修改目标应用的本地配置，启用应用自身已有的界面样式。不同应用的变化范围不同，有些只改变底部导航栏。实际效果取决于系统、机型、应用版本和当前账号。

> [!IMPORTANT]
> 项目最低部署目标为 iOS 26.0。工具需要访问其他应用的本地数据，普通签名安装后可能无法使用。部分模块会锁定配置文件，可能影响目标应用后续更新设置。请先备份重要数据，并在每次操作前**完全退出目标应用**。

## 应用截图

<p align="center">
  <img src="docs/home-v2.png" width="320" alt="直板也要玻璃 v2.1.1 深色模式首页，列出各应用及其液态玻璃开关状态">
</p>

## 应用与功能

| 应用 | 可调整的界面与使用限制 |
| --- | --- |
| 微信 | 为当前账号开启液态玻璃界面和 Duo 搜索样式。开启时会锁定实验缓存，还原时解锁。 |
| 企业微信 | 追加 WeAppCoreSDK MemoryMappedKV 的 WWKLegacyUIKitAppearanceForceEnabled 关闭旧外观回退，开启原生 Solarium 玻璃底栏。首次写入前备份原始配置；关闭/还原时追加关闭值并保留后续追加的配置条目。 |
| QQ | 按 QQ 号分别设置。QQ 9.3.95 需要 iOS 27 或更高版本，且不支持 iPhone SE。 |
| 小红书 | 可选「直板优化版」或「全局版」。推荐先用直板优化版，避免笔记、搜索和视频页面切换到折叠屏布局。开启前需断网（飞行模式或关闭 Wi‑Fi 与蜂窝数据）并彻底退出小红书，写入后先断网启动确认玻璃出现再恢复网络。配置文件保持可读写，确保小红书能正常加载；若后续被写回，重新开启一次即可。 |
| 哔哩哔哩 / bilibili | 国内版和国际版分别提供自适应布局底栏。请选择与已安装版本对应的入口。 |
| 大众点评 | 开启首页液态玻璃底栏。开启时锁定配置文件，还原时解锁。 |
| 淘宝 | 切换到系统液态玻璃底栏，设置对所有账号生效。 |
| 京东 | 调整主题和导航栏样式，开启时会锁定灰度配置文件。 |
| 微博 | 调整底部标签栏样式，优先使用当前登录账号的配置。 |
| X | 按账号设置液态玻璃界面，切换账号后需重新检查。 |
| TikTok | **当前版本仅只读检查、暂不写入**，保留检查入口。 |

## 使用方法

### 先试一个应用

1. 打开目标应用，确认已进入要设置的账号，然后从多任务界面上划退出该应用。
2. 打开「直板也要玻璃」。首次使用时点「开始使用」，在首页选择目标应用。
3. 点「检查当前状态」。如果是小红书，先在「开启模式」中选择想要的样式。
4. 打开「液态玻璃」开关，等待操作完成，再重新打开目标应用查看效果。

小红书已开启时，更改「下次开启模式」只会影响下一次开启。选好模式后，关闭再打开「液态玻璃」即可应用新设置。

### 批量设置

先完全退出所有要调整的应用，在首页选择「批量操作」，勾选应用后点「批量启用」或「批量关闭」。工具会按列表顺序逐个处理。完成后点「完成」退出选择模式。

### 恢复原来的界面

完全退出目标应用，回到对应的设置页，关闭「液态玻璃」，再重新打开目标应用。工具会优先恢复首次操作时保存的原始设置。如果找不到备份，则尝试写入关闭值，无法保证与修改前完全一致。

建议在卸载本工具前先恢复设置；如需卸载或更换签名，可在应用内「关于 → 备份与恢复」开启 iCloud 云盘镜像或导出备份包，重装后恢复备份。


### 检查更新

打开「关于」页点「检查更新」，工具会读取 GitHub Release 的最新版本。发现新版本后可以复制下载链接，或直接下载 IPA（显示实时进度，保存在「文件」App → 我的 iPhone → 直板也要玻璃 → Updates）。IPA 无法直接安装，请发送到 SideStore 等工具重签后安装。同一页也提供 GitHub 仓库链接（`VincentGan260/GlassForSlabs`）与作者的酷安主页（`www.coolapk.com/u/2247624`）。

> [!WARNING]
> 本工具以 GPL-3.0-or-later 免费开源发布，**严禁倒卖**、售卖安装包或付费代装。请只从作者的 GitHub 仓库或作者本人发布的渠道获取。

## 常见问题与自查

应用内右上角 **关于 → 常见问题与自查** 提供本机自动检测（系统与签名、VoiceShortcuts 服务、iCloud 云盘书签载体、当前利用链）和完整自查表、报错处理。安装后遇到「找不到沙盒 / 没有权限 / 未连接」时，先按下面逐项核对：

### 安装后自查表

| 序号 | 检查项 | 怎么查 | 不满足时 |
| --- | --- | --- | --- |
| 1 | iPhone，iOS 26.0 及以上 | 设置 → 通用 → 关于本机 | 无法安装或启动（hotd0g 本身覆盖 iOS 15.0–27.3 RC，但本工具需要 iOS 26.0+） |
| 2 | 使用重签后的 IPA | SideStore / LiveContainer / 证书工具重签安装 | 直接安装原始包会失败 |
| 3 | 不要额外注入 App Groups 权限 | 本工具默认已不含 App Groups；自行重签时保持 Entitlements 留空，不要手动添加 | 启动白屏 / 黑屏 / 立刻退出（hotd0g 不需要 App Group） |
| 4 | 保持原 Bundle ID，不注入插件 | 使用官方 IPA，不改包名 | 无法启动或容器定位异常 |
| 5 | 已登录 Apple ID 并开启「iCloud 云盘」 | 设置 → Apple 账户 → iCloud → iCloud 云盘；「文件」App 能看到 iCloud 云盘 | 状态未连接，日志 `no carrier` / `no carrier bookmark`，两条 hotd0g 路由都失败 |
| 6 | 「文件」App 的本地存储可用 | 文件 → 浏览 → 能看到「我的 iPhone」 | `fid`（LocalStorage）路由失败，影响 Containers 之外路径，多数应用不受影响 |
| 7 | VoiceShortcuts 服务可响应 | 关于页 / 常见问题页点「重新检测」 | 状态未连接，日志 `getVoiceShortcuts` / `resolveBookmarkData` 8 秒超时；稍候重试或重启 |
| 8 | 目标应用已安装并至少启动过一次 | 打开目标应用登录进首页，再完全退出 | 提示未找到 XX 数据目录 / 未找到配置 |
| 9 | 操作前完全退出目标应用，操作后再打开 | 多任务界面上滑关闭 | 旧配置被写回，开启无效或重启后恢复原样 |
| 10 | 目标应用版本 / 账号符合模块说明 | 对照应用内模块详情（B 站分国内/国际版，X、微博、QQ 按账号等） | 写入成功但界面无变化 |
| 11 | 不要连续重复点击 | 等上一次操作结束 | 新请求会被忽略，批量模式会跳过运行中的模块 |
| 12 | 仅降级 worse_query 时需要额外条件 | 系统 ≤ iOS 27.3 beta 1，且签名含真实可用的 App Group | `当前签名不含 App Group` / `ret=-n` / 已被系统修补；切回 hotd0g 即可 |
| 13 | 还原前不要卸载本工具 | 备份在工具内 Documents/Backups（可开启 iCloud 云盘镜像或导出备份包） | 找不到原始备份，只能尝试写入关闭值 |
| 14 | 失败时导出日志 | 关于 → 诊断 → 导出失败日志 | 缺少设备、系统、授权链路与模块日志，难以定位 |

本工具**不需要手动选择沙盒目录**；所谓「找不到沙盒」通常是上表第 5、7、8、9 项未满足。授权在进程内缓存，切换利用链或点「清空授权缓存」后会重新申请。

**提示找不到配置怎么办？**

先打开目标应用，完成登录并等待首页加载，再完全退出，返回工具点「检查当前状态」。如果仍然找不到配置，可能是当前安装环境无法访问该应用的数据（先跑一遍上面的自查表），或应用更新后配置发生了变化。

**开关显示已开启，为什么界面没变？**

先确认查看的是对应账号和页面。例如，大众点评的变化仅限首页底栏。状态检查反映本地配置，目标应用是否采用该配置还取决于版本和机型。请对照上表检查已知限制。

更多报错（`no carrier`、VoiceShortcuts 超时、未找到数据目录、`grant failed`、白屏/黑屏、小红书备份容器变化等）及处理方式见应用内「关于 → 常见问题与自查」。

## 从源码构建

需要 macOS 和包含 iOS 26 SDK 的 Xcode。构建脚本默认使用 `/Applications/Xcode.app`，目标架构为 arm64。

```sh
git clone https://github.com/VincentGan260/GlassForSlabs.git
cd GlassForSlabs
zsh scripts/build.sh
```

构建中间文件位于 `build/`。脚本会在仓库的**上一级目录**生成 `直板也要玻璃_<版本号>.ipa`，并覆盖同名文件。产物使用 ad-hoc 签名，构建成功不代表可以直接在设备上安装或运行。

## 许可证与致谢

项目按 [GNU GPL v3 或更高版本](LICENSE) 发布。感谢 WCLab、WCDuoGlass、WBDuoGlass、RedGlassSwitch、Bilibili-GlassHelper、DP-GlassHelper、hotd0g 和 worse_query 的作者与贡献者。

各上游组件保留原有许可声明，应用名称、图标和动画资源归各自权利人所有。详见[开源与资源说明](Resources/OpenSourceNotice.txt)。

## Star History

<a href="https://www.star-history.com/#VincentGan260/GlassForSlabs&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=VincentGan260/GlassForSlabs&type=date&theme=dark&legend=top-left" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=VincentGan260/GlassForSlabs&type=date&legend=top-left" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=VincentGan260/GlassForSlabs&type=date&legend=top-left" />
 </picture>
</a>
