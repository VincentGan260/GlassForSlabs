# 直板也要玻璃 · GlassForSlabs

「直板也要玻璃」是一款面向直板 iPhone 的液态玻璃设置工具。你可以单独调整微信、QQ、小红书等应用的界面，也可以一次选中多个应用，批量开启或关闭效果。

工具通过修改目标应用的本地配置，启用应用自身已有的界面样式。不同应用的变化范围不同，有些只改变底部导航栏。实际效果取决于系统、机型、应用版本和当前账号。

> [!IMPORTANT]
> 项目最低部署目标为 iOS 26.0。工具需要访问其他应用的本地数据，普通签名安装后可能无法使用。部分模块会锁定配置文件，可能影响目标应用后续更新设置。请先备份重要数据，并在每次操作前**完全退出目标应用**。

## 应用截图

<p align="center">
  <img src="docs/home-v2.png" width="320" alt="直板也要玻璃 深色模式首页，列出各应用及其液态玻璃开关状态">
</p>

## 应用与功能

| 应用 | 可调整的界面与使用限制 |
| --- | --- |
| 微信 | 为当前账号开启液态玻璃界面和 Duo 搜索样式。开启时会锁定实验缓存，还原时解锁。 |
| 企业微信 | 追加 WeAppCoreSDK MemoryMappedKV 的 WWKLegacyUIKitAppearanceForceEnabled 关闭旧外观回退，开启原生 Solarium 玻璃底栏。首次写入前备份原始配置；关闭/还原时追加关闭值并保留后续追加的配置条目。 |
| QQ | 按 QQ 号分别设置。QQ 9.3.95 需要 iOS 27 或更高版本，且不支持 iPhone SE。 |
| 小红书 | 仅支持 iOS 27.1 及以上系统。可选「直板优化版」或「全局版」，推荐先用直板优化版，避免笔记、搜索和视频页面切换到折叠屏布局。开启前需断网（飞行模式或关闭 Wi‑Fi 与蜂窝数据）并彻底退出小红书，写入后先断网启动确认玻璃出现再恢复网络。配置文件保持可读写，确保小红书能正常加载；效果可能比较容易掉，若失效或被写回，重新开启一次即可。 |
| 哔哩哔哩 / bilibili | 国内版和国际版分别提供自适应布局底栏。请选择与已安装版本对应的入口。 |
| 大众点评 | 开启首页液态玻璃底栏。开启时锁定配置文件，还原时解锁。 |
| 淘宝 | 切换到系统液态玻璃底栏，设置对所有账号生效。 |
| 京东 | 调整主题和导航栏样式，开启时会锁定灰度配置文件。 |
| 微博 | 调整底部标签栏样式，优先使用当前登录账号的配置。 |
| X | 按账号设置液态玻璃界面，切换账号后需重新检查。 |
| TikTok | 开启底栏液态玻璃；请先完全退出 TikTok 再操作，完成后重新打开。 |
| Facebook | 开启系统原生玻璃底栏；作用于当前安装的全部账号，带 Home 键设备仍受 Facebook 自身设备判断限制。 |
| Instagram | 按账号设置液态玻璃底栏，可选系统原生样式 2 或 Instagram 样式 1；更改样式后需关闭再开启生效。 |
| YouTube | 开启播放器控制栏、迷你播放器等毛玻璃组件的液态玻璃效果；首页底部导航不受影响。操作前需完全退出 YouTube。 |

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

应用内 **关于 → 常见问题与自查** 会自动检查系统版本、Bundle ID、安装权限和访问状态，并直接告诉你下一步怎么做。遇到问题先确认下面几件事：

### 先确认这几件事

- **Bundle ID 按证书选择**：默认保持 `com.vct.glassforslabs`；如果使用共享证书导致无法访问（显示未连接或操作失败），把 Bundle ID 改成证书对应的包名重新签名安装即可。改包名会更换容器，旧备份可能看不到。
- **不要添加额外权限**：重签时保持默认留空。
- **使用重签后的 IPA 安装**：用 SideStore、LiveContainer 或证书工具重新签名后再安装。仅支持 iPhone 和 iOS 26.0 以上系统。
- **打开 iCloud 云盘**：设置 → Apple 账户 → iCloud → iCloud 云盘，并打开一次「文件」App。
- **先打开一次目标应用**：打开并登录，进入首页后再完全退出。
- **操作前完全退出目标应用**：从多任务界面上滑关闭，设置完成后再重新打开。
- **还原前不要卸载本工具**：需要卸载或换签名时，先在 关于 → 备份与恢复 开启 iCloud 云盘镜像或导出备份包。

### 遇到这些情况

- 打开后白屏、黑屏或闪退：检查是否添加了额外权限，用官方 IPA、权限留空重新签名安装；使用共享证书打不开时，把 Bundle ID 改成证书对应的包名。
- 提示未找到数据目录或配置：先打开目标应用登录进首页，完全退出后再点「检查当前状态」。
- 显示未连接或一直转圈：确认已开启 iCloud 云盘并打开一次「文件」App，稍等几秒再点「重新检测」；仍不行就重启手机。使用共享证书时，把 Bundle ID 改成证书对应的包名重新安装。
- 开启成功但界面没变化：确认操作前已完全退出目标应用、账号和页面正确；小红书仅支持 iOS 27.1 及以上系统，先选直板优化版并断网开启，效果掉了重新开启即可。
- 还原失败或找不到备份：可在 关于 → 备份与恢复 开启 iCloud 云盘镜像或导出备份包。

还是无法解决时，在「关于 → 导出错误报告」导出文件发给作者；报告里有完整的检测结果和日志。

## 从源码构建

需要 macOS 和包含 iOS 26 SDK 的 Xcode。构建脚本默认使用 `/Applications/Xcode.app`，目标架构为 arm64。

```sh
git clone https://github.com/VincentGan260/GlassForSlabs.git
cd GlassForSlabs
zsh scripts/build.sh
```

构建中间文件位于 `build/`。脚本会在仓库的**上一级目录**生成 `直板也要玻璃_<版本号>.ipa`，并覆盖同名文件。产物使用 ad-hoc 签名，构建成功不代表可以直接在设备上安装或运行。

## 许可证与致谢

项目按 [GNU GPL v3 或更高版本](LICENSE) 发布。感谢 WCLab、WCDuoGlass、GlassAssistant（玻璃助手 2.0.0 / 2.1.0）、WBDuoGlass、RedGlassSwitch、Bilibili-GlassHelper、DP-GlassHelper、hotd0g、worse_query 与 facebook/zstd 的作者与贡献者。

各上游组件保留原有许可声明，应用名称、图标和动画资源归各自权利人所有。详见[开源与资源说明](Resources/OpenSourceNotice.txt)。

## Star History

<a href="https://www.star-history.com/#VincentGan260/GlassForSlabs&Date">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=VincentGan260/GlassForSlabs&type=date&theme=dark&legend=top-left" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=VincentGan260/GlassForSlabs&type=date&legend=top-left" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=VincentGan260/GlassForSlabs&type=date&legend=top-left" />
 </picture>
</a>
