# WPLite Toolbox 交接文档

> 更新时间：2026-12-21（Asia/Shanghai）· 给接手的工具 / 人看

## 0. 一句话

HarmonyOS 26 (API 26) 的纯 ArkTS 工具箱 App，包名 `com.rootrd.mscalc`，把 Windows Phone 10 的界面语言（磁贴桌面、计算器、小娜等）搬过来。
仓库：https://github.com/rootrd/WPLite-Toolbox （public，main，commit `d8666f0`）。本地工程：`O:\projects\WPLite-Toolbox`。

## 1. 关键路径

| 东西 | 路径 |
|---|---|
| 工程根目录 | `O:\projects\WPLite-Toolbox` |
| 构建脚本 | `O:\agent-tmp\mcalc-work\build2.ps1` |
| 手机上安装+截图脚本 | `O:\agent-tmp\mcalc-work\deploy.ps1` |
| 构建产物 HAP | `O:\projects\WPLite-Toolbox\entry\build\default\outputs\default\entry-default-signed.hap`（约 14.6 MB） |
| 本地签名配置备份（含加密密码，勿公开） | `O:\agent-tmp\wplite-publish\build-profile.local.json5` |
| 截图（旧） | `O:\agent-tmp\mcalc-work\shots\`（经常清空） |
| 文档截图（入库） | `O:\projects\WPLite-Toolbox\docs\screenshots\`（40 张） |
| 调研笔记 | `O:\projects\WPLite-Toolbox\docs\metro-launcher-notes.md` |
| WPLite VM 源码 | `O:\projects\AEmulator-Harmony\upstream\wplite\wpui` |
| 上游 WPLite 仓库 | https://github.com/rootrd/wplite （**private**，200 文件，最后推送 2026-12-02） |
| hdc | `C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\26.0.0\toolchains\hdc.exe` |
| DevEco | `C:\Program Files\Huawei\DevEco Studio`（JBR：`...\jbr`，SDK：`...\sdk`） |

## 2. 设备

| 设备 | 地址 | 备注 |
|---|---|---|
| 手机 LMR-AL10 | `192.168.100.125:12345` | 主测试机，屏 1276×2848 |
| Pad HUAWEI MatePad Air (LRT-W20) | `192.168.100.102:36135` | API 26，屏 1840×2800；已装过一版 WPLite-Toolbox |

连接：`hdc tconn 192.168.100.125:12345`（或 pad 地址），然后 `hdc list targets`。

## 3. 构建

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File O:\agent-tmp\mcalc-work\build2.ps1
# 等 BUILD SUCCESSFUL；产物：entry\build\default\outputs\default\entry-default-signed.hap
```

`build2.ps1` 干的事：设 `JAVA_HOME=C:\Program Files\Huawei\DevEco Studio\jbr`、`DEVECO_SDK_HOME=C:\Program Files\Huawei\DevEco Studio\sdk`、
把 node/toolchains 加 PATH，然后 `hvigorw.bat --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon`。

## 4. 签名（务必看）

- 仓库里的 `build-profile.json5` 是**脱敏版**：`app.signingConfigs: []`，product 里没有 `signingConfig`。GitHub 上不要放证书/密码。
- 本机 `O:\projects\WPLite-Toolbox\build-profile.json5` 已**恢复成带签名**的版本（和备份 `build-profile.local.json5` 相同），并打了
  `git update-index --skip-worktree build-profile.json5`，所以 `git status` 看着干净——**千万别 `git add -f build-profile.json5`**。
- 本机签名材料在 `C:\Users\Administrator\.ohos\config\`：`hokit-com.rootrd.mscalc.cer / .p7b / .p12`，keyAlias `hokit`，
  `storePassword` / `keyPassword` 在 build-profile 里是加密串（原样在备份里）。
- 如果从 GitHub 全新 clone：得先自己配签名（DevEco Studio → File → Project Structure → Signing Configs），或者在 build-profile 里补回
  `app.signingConfigs` 和 product 的 `signingConfig`。

## 5. 安装 / 启动 / 截图 / 输入

```powershell
$hdc='C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\26.0.0\toolchains\hdc.exe'
$T='192.168.100.125:12345'   # pad 用 192.168.100.102:36135
& $hdc -t $T install -r O:\projects\WPLite-Toolbox\entry\build\default\outputs\default\entry-default-signed.hap
& $hdc -t $T shell aa force-stop com.rootrd.mscalc
& $hdc -t $T shell aa start -a EntryAbility -b com.rootrd.mscalc
& $hdc -t $T shell snapshot_display -f /data/local/tmp/s.jpeg
& $hdc -t $T file recv /data/local/tmp/s.jpeg O:\agent-tmp\mcalc-work\shots\s.jpeg
```

- `deploy.ps1 <name>` = 装 HAP → force-stop → start → 3 秒后 snapshot 到 shots（**写死手机地址**，pad 要自己改）。
- 交互（都是 hdc shell 里）：
  - 点击 `uinput -T -c x y`；**很多场景下 uinput 点击会“吞”，用 `uitest uiInput click x y` 更稳**。
  - 长按 `uitest uiInput longClick x y`；滑动必须用 `uitest uiInput swipe x1 y1 x2 y2 300`（uinput 的 -m/-g 试过不滚）。
  - 输入 ASCII：`uitest uiInput inputText x y "text"` 或先点输入框再 `uinput -K -t text`。中文走 IME，不可靠。
  - 返回键 `uinput -K -d 2 -u 2`（页面的 onBackPress 认）。
- 截图是 1276×2848（手机）/1840×2800（pad）；读图预览会缩成 834 宽/1049 宽，换算：设备坐标 = 预览坐标 × 原宽 / 预览宽。
- 拿状态可直接读 preferences：`hdc shell "cat /data/app/el2/100/base/com.rootrd.mscalc/haps/entry/preferences/wplite"`（XML，UTF-8）。

## 6. 代码地图

`entry/src/main/ets/`：
- `pages/`（19 个）：Start（磁贴+应用列表）、Calc、Mail、Calendar、Files、VideoPlayer、Cortana、PhoneBook（114 查号）、
  Settings、About、Clock、Weather、Photos、Music、Messages（短信，本地演示）、Dialer、People、Widgets、ActionCenter。
- `wp/components/`：WpTile（磁贴：翻转/淡变/缩放/卡片、聚合格滑动换面、按压、Wave 触发）、WpIcon（Segoe MDL2 字形 + Cortana 圆环）、
  WpHeader、WpStatusBar（点它 → ActionCenter）、AppList（搜索 + 长按固定 + 字母索引）。
- `wp/theme/Theme.ets`、`common/Fonts.ets`（注册 SegoeUI 系列 + SegoeMDL2）、`common/Cues.ets`（提示音）。
- `core/`：Dec/Functions/CalcEngine/Programmer/Units/DateCalc/Plotter/MailProto/OAuth/Store。
- `entry/src/main/resources/rawfile/`：fonts（segoeui/seguisb/seguisli/seguisym/segmdl2）、cortana（gif、wav、「生日快乐/小星星」合成 wav、cortana_icon.png）。
- 路由在 `entry/src/main/resources/base/profile/main_pages.json`。
- 引擎单测 `tools/enginetest/`（Node 跑 `run.ps1`，上次 pass 52 / 33）。

### 数据（preferences 名 `wplite`）里的常用 key

- 桌面：`start.order`（tile id 数组，`g<时间戳>`=文件夹/聚合磁贴，`w:clock/w:weather/w:battery`=小组件）、
  `start.sizes2`（与 order 对齐的尺寸码 "4x2" 等；旧 `start.sizes` 是 0/1/2 数值会迁移）、`start.tint`（[{id,color}]）、
  `start.motion`（flip/flipH/fade/zoom/card/none）、`start.tilealpha`（1/.8/.6/.4）、`start.bg`（背景图路径）、`start.bgopacity`（.2–.7）、
  `start.groups`（GroupTile[]：{id,name,members[],stack,face}）。
- 小娜：`cortana.*`（skin、ai、aiurl、aikey、aimodel、aisys、wxcity、wxunit、actions、sounds、voice、speak、letters、greet、suggest、engine、sideaccent）。
- 其它：`clock.alarms`、`weather.cache`/`weather.brief`（"城市|温度|天气"）、`sms.threads`、`dial.history`、`people.list`、`ac.*`（操作中心开关）、
  `mail.items`、`cal.events`、`ui.accent`。
- 临时 AppStorage：`wpAccent`、`startEpoch`、`startBg`、`startTileAlpha`、`tileMotion`、`startEditing`、`waveTime`、`botInsetPx`、`topInsetPx` 等。

## 7. GitHub

- 仓库 https://github.com/rootrd/WPLite-Toolbox ，`main`，当前 HEAD `d8666f0`（153 tracked files），`origin` 已配。
- 推代码的凭证在 Windows 凭据管理器里（`git credential fill`，host github.com，用户名 rootrd）——**别把 token 打出来**。`gh` CLI 没装。
- 给仓库设 topics 时 API 404（权限不够），要的话网页手动加 harmonyos / arkts / windows-phone / wp10 / launcher。
- 2026-12-21 已脱敏提交过一次（build-profile 的证书密码没进库），之后又加了 `HANDOVER.md` 这次提交。

## 8. 已完成功能（截至 2026-12-21）

1. WP10 开始屏幕：4 列磁贴，小/中/宽 + **N×M 自由尺寸**（`3x2` 等，1–4 列 × 1–6 行）；长按 → 编辑面板：
   小/中/宽、**拖右下角手柄改大小**、拖拽换位、**撤销/重做**、12 色磁贴自选色/跟随全局、取消固定、拖到另一个 app 中央 → **文件夹**，
   文件夹面板可「改为聚合磁贴」（150ms 下沉后滑动换面，最多 6 个成员）/解散。
2. 磁贴动画：翻转/水平翻转/淡变/缩放/卡片滑动/无动画；启动 **Wave 错峰**（22ms/块）；壁纸透景 20/35/50/70%。
3. 应用列表：搜索、长按固定到开始、字母索引（# B D G J R S T W X Y Z）。
4. 新 App：**时钟**（闹钟/世界时钟/计时器/秒表）、**天气**（Open-Meteo，当前+7 天）、**照片**（网格/预览/设为背景）、
   **音乐**（AVPlayer，内置生日快乐/小星星 + filesDir 音频）、**短信**（本地演示）、**拨号**（调系统电话应用）、**人脉**（3×3 示例联系人）、
   **小组件**页（固定 `w:clock/w:weather/w:battery` 内置磁贴）、**操作中心**（点状态栏 → 快捷开关 + 通知汇总 + 锁屏）。
5. 小娜：中文界面、语音（Core Speech Kit）、天气、OpenAI 兼容 AI、自定义动作、笑话/生日歌（合成旋律）/小星星、提示音、团团皮肤等。
6. 图标：Segoe MDL2 Assets 字形；小娜用 Cortana-Electron 的 cortana.png 改白圆环。
7. 版本号仍 **0.2.0 / versionCode 2000000**（未改；上架/发版前要改）。

## 9. 已知问题 / 待办（接手优先看这些）

- ⚠️ **没逐项真机回归**：折叠/聚合格滑动换面、拖右下角手柄、拖中央建文件夹、撤销重做、Wave、人脉、小组件、字母索引——
  编译+部署成功，但只肉眼确认过编辑面板的「撤销/重做 + 手柄」和应用列表字母索引（手机）；其余待实测，可能有 bug。
- ⚠️ **pad**（1840×2800）上：开始屏幕磁贴按宽度等比变得很大（4 列），应用列表右侧字母索引贴边被裁掉一点。还没做平板自适应。
- Pad 上现在已装 WPLite-Toolbox；手机 192.168.100.125 上也装过。
- 版本号、README 里的一些旧描述（比如“强调色 5 种”）已过时但没全改；截图也有旧的。
- 字体来自 Windows（Segoe UI / Segoe MDL2 Assets），商用授权要自己确认；THIRD_PARTY_NOTICES 里有写。
- `mail/`、短信是演示/本地数据；没有推送、没有后台。

## 10. WP 虚拟机（WPLite / ohwp）——不在本仓库里

WPLite：在 HarmonyOS 手机里用进程内 QEMU 跑 Windows RT 8.1 / W10M 的实验项目（README 说 2026-12-02 暂停）。
本地源码在 `O:\projects\AEmulator-Harmony\upstream\wplite\wpui`（24 文件 0.1MB；**没有 resources/rawfile、没有 libqemu-system-*.so、没有 HAP**），
远端私有仓库 `rootrd/wplite`（200 文件）。VM 镜像还在：

| 文件 | 大小 |
|---|---|
| `F:\ohwp_rt\rt_phone.qcow2` | 23.8 GB（Windows RT 8.1） |
| `F:\ohwp_rt\rt2020.qcow2` / `espdisk.vhd` / `esp_*.img` | 小文件（ESP 覆盖层等） |
| `F:\ohwp_winrt\15254.img` | 32.0 GB（W10M 15254） |
| `F:\ohwp_winrt\efiesp15254.img` | 32 MB |
| `H:\ohwp\w10m\win10pro.vhd` / `win10pro.qcow2` / `win10pro_dyn.vhd` / `w10m.img` | 29.1 GB / 4.4 GB / 4.7 GB / 4.0 GB |
| `H:\ohwp\w10m\rngo\1.vhd` | 4.5 GB（RinGO 15254 x86） |
| `F:\ohwp_x86\1.vhd` / `w10m_x86.qcow2` | 4.5 GB / 4.4 GB |
| `F:\ohwp_sd\w10m_sd.img` | 4.0 GB |
| `F:\ohwp_w10m\fake\flash_sd.qcow2` | 1.8 GB |

WPLite 的 patch / 构建脚本在 `O:\projects\AEmulator-Harmony\upstream\wplite\tools`、`winrt`；
`O:\projects\AEmulator-Harmony\out\wplite-reference\harness` 是 WPLite 相关 harness（只有 Makefile），**没找到预编译 .so / WPLite HAP**。
要在手机/pad 上跑 WP 虚拟机：需要补回 rawfile 资源和 libqemu-system-*.so 再重建；当前不能直接装。

## 11. 马上能做的检查

```powershell
# 确认签名配置还在本地（不要在公开仓库里打开）
Get-Content O:\projects\WPLite-Toolbox\build-profile.json5 | Select-String storePassword
# 编译
powershell -NoProfile -ExecutionPolicy Bypass -File O:\agent-tmp\mcalc-work\build2.ps1
# 手机部署+截图
powershell -NoProfile -ExecutionPolicy Bypass -File O:\agent-tmp\mcalc-work\deploy.ps1 test1
# 列设备
& 'C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\26.0.0\toolchains\hdc.exe' list targets
```

## 12. 备注（踩过的坑）

- **tools.read 有 ~100KB 截断**：Cortana.ets 曾两次被截断尾部。改大文件用 Node `fs.readFile`/`writeFile`（或本会话 run_code 的 fs），
  别把 read 结果整体写回。
- 磁盘红线：不在 C 盘放大文件/构建产物。构建缓存会落在 `.hvigor`（已 gitignore）；临时文件放 `O:\agent-tmp\`。
- 改完别忘记 `git add` 时 `build-profile.json5` 被 skip-worktree 隐藏（见 4.）。
- 点 `snapshot_display` 之后要 `file recv` 回本地才能 `read_image` 看；设备上 `/data/local/tmp/*.jpeg` 可 rm。

## 13. 许可

GPL-3.0（LICENSE）。计算器语义参考 Microsoft Calculator（MIT）；小娜界面与素材来自 Cortana-Electron（GPL-3.0）；
Metro Launcher 只调研了设计没有抄代码（其 LICENSE 非商业）。详见 THIRD_PARTY_NOTICES.md。
