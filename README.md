# 工具箱 WPLite（HarmonyOS 26 移植版）

把 Windows Phone / Windows 10 Mobile 的那套界面语言搬到 HarmonyOS 26（API 26）：
一个纯 ArkTS 的小工具箱，里面是计算器、日历、文件管理器、视频、Cortana、114 查号等
WP 风格小应用，界面按 WP10 真机截图逐项对齐。

- 包名：`com.rootrd.mscalc`（应用名「工具箱」）
- 版本：0.2.0（versionCode 2000000）
- 兼容 / 目标 SDK：26.0.0（HarmonyOS 26）
- 设备：phone（1276×2848 真机验证）
- 纯 ArkTS，无 C++/NDK，无三方依赖；唯一权限 `ohos.permission.INTERNET`

## 开始屏幕（WP10 动态磁贴 + 状态栏）

按 WP10 真机参考图量的布局：4 列网格，磁贴几乎贴边（左右边距、列间距取屏幕宽度的 0.85%），
没有「开始」大标题 —— 状态栏下面直接就是磁贴；小磁贴只有居中图标、不显示文字（WP10 同款）。
磁贴全部使用主题强调色（「设置 → 外观」可换 5 种，写本地 preferences，重启仍生效）。
布局：宽磁贴 计算器（4×2）+ 中磁贴 邮箱（2×2）+ 小磁贴 设置 / 关于 / 日历 / 应用 / 文件 /
视频 / 114 / 小娜；向左滑或点「应用」磁贴进入全部应用列表，返回键回到开始屏幕。

**动态磁贴（Live Tile）**：带数据的磁贴会沿 X 轴做 3D 翻转（透视 700，0.36s 一次），正面 ↔ 背面：

| 磁贴 | 背面内容 | 数据来源 |
|---|---|---|
| 计算器（宽） | 上次结果 `622,521` / `sqr(789) =` | 每次算出结果即写 `calc.last.val` / `calc.last.expr` |
| 邮箱（中） | 未读数「N 封未读」 | 邮箱登录同步后的真实未读数（未配置时不翻） |
| 日历（小） | 今天的日期「20 周日 12月」 | 系统日期，回到开始屏幕时重算 |
| 小娜（小） | 按时段问候（上午好 / 下午好…） | 本机时间 |
| 视频（小） | 「N 最近视频」 | `video.recent` 列表长度（没有视频时不翻） |
| 关于（小） | 当前版本 0.2.0 | 版本号 |

翻转节拍：开始屏幕可见时每 2.5s 一跳，周期 12 跳（30s），6 个动态磁贴相位错开
（2.5 / 7.5 / 10 / 17.5 / 22.5 / 30s…）；离开开始屏幕（进其它页面或切后台）立刻停表，
回来重新计。按下磁贴有 0.97 的缩放反馈，松手/取消恢复。

**WP10 状态栏**（从 WPLite 的 WpStatusBar 搬来并改成 WP10 排列）：**所有页面**都隐藏系统状态栏，
顶部统一由 `WpStatusBar` 自绘 27vp 状态栏 —— 左侧信号格 + 5G，右侧电池（按
`batteryInfo.batterySOC` 真实填充）+ 时间（右上角，和 WP10 一致）；时间、电量每 10 秒刷新。
EntryAbility 在窗口级 `setWindowSystemBarEnable(['navigation'])` 隐藏系统状态栏并把
`topInsetPx` 归 0；每个页面（开始屏幕、全部应用列表、计算器 / 日历 / 文件 / 视频 / 114 /
Cortana / 邮箱 / 设置 / 关于）最顶上都是同一条 WpStatusBar。计算器的菜单侧栏、历史面板也
从状态栏下方开始（不遮住状态栏）。页面底部仍留 botInset 避开导航条。

## 计算器（与 WP10 一比一）

行为参考开源的 microsoft/calculator（MIT），计算内核是自研的 ArkTS 十进制引擎，
不依赖 bigint / 系统计算器。5 种模式：

**标准**（16 位有效数字，从左到右即时计算）
`% CE C ⌫ | 1/x x² √x ÷ | 7 8 9 × | 4 5 6 − | 1 2 3 + | ± 0 . =`

**科学**（32 位有效数字，运算符优先级 + 括号）
`DEG sin cos tan hyp | 2nd π e C ⌫ | x² 1/x |x| exp mod | √x ( ) n! ÷ | xʸ 7 8 9 × | 10ˣ 4 5 6 − | log 1 2 3 + | ln ± 0 . =`
（2nd 展开反三角 / 双曲，DEG→RAD→GRAD 循环）

**程序员**（64 位无符号 + 有符号解释，HEX / DEC / OCT / BIN 实时换算，QWORD/DWORD/WORD/BYTE 位宽）
`A ⌈ ⌉ CE C | B AND OR ⌫ ÷ | C 7 8 9 × | D 4 5 6 − | E 1 2 3 + | F ± 0 NOT =`
（点「位」弹出 64 位位图，可逐位取反）

**日期计算**（日期差值 / 日期加减，年 / 月 / 日各自 ± 步进）

**单位换算**（12 类：长度、面积、体积、质量、温度、时间、速度、数据、能量、功率、压力、角度，
每类按类别切换单位，双向换算，⇄ 一键交换）

**通用能力**

- 内存 MC / MR / M+ / M- / MS / M˰（M˰ 打开内存/历史列表）
- 历史记录面板：点击条目取回结果，可清空，本地持久化
- 千分位分组；自动科学计数法（阈值与微软计算器一致）
- 实体键盘：数字、`.` `+` `-` `*` `/` `=` `%`、回车、退格、Esc
- 绘图模式：y = f(x) 表达式输入、自动纵轴范围、± 缩放、↺ 复位

## 其它小应用（都是真功能，不是样子货）

| 应用 | 能力 | 数据落地 |
|---|---|---|
| 日历 | 月视图翻页、选日期、新建/编辑/删除日程（标题、日期、起止时间） | preferences `cal.events` |
| 文件管理器 | 浏览应用沙箱、新建文件夹、导入系统文件（DocumentViewPicker 复制进沙箱）、「编辑」模式下逐个删除、文本与图片预览 | 应用 `filesDir` |
| 视频 | 系统文件选择器导入本地视频、网络直链（http/https）播放、播放列表、循环、进度拖动 | 复制到应用目录 + `vid.recents` |
| Cortana | 照 Cortana-Electron 重做的经典首页：圆环动画、How can I help?、提示、Apps/Documents/Web 搜索范围、语音输入/朗读、Notebook（任务/笔记/我的一天/Collections）、小娜 Settings；本地规则报时/日程/算式/打开应用/查号码 | preferences + Core Speech Kit |
| 114 查号 | 25 条常用号码（紧急/公共服务/银行/运营商/快递/我的），搜索、分类、点击拨号（拉起系统电话） | 只读内置数据 |
| 设置 | 强调色、当前生效的固定行为说明、入口 | preferences `ui.accent` |
| 关于 | 版本、实现方式、字体与许可说明 | — |

## 桌面升级（对照 Metro Launcher）

看了 [qinleilxl/metro-launcher](https://github.com/qinleilxl/metro-launcher)（Android 的 WP 风格桌面，Kotlin，0.3.40）
的做法，把能对上的先搬了：**磁贴动画**（翻转 / 水平翻转 / 淡变 / 缩放 / 卡片滑动 / 无动画）、
**单块磁贴自选配色**（长按 → 12 色 Metro 调色板 / 跟随全局）、**时钟与天气磁贴变 live**
（背面：当前时间 / 缓存的温度和天气）、**主题色扩到 17 个**；之后又照清单全做：**N×M 自由尺寸 + 右下角拖拽改尺寸**、**撤销/重做**、**拖动合并文件夹**、**聚合磁贴（150ms 下沉后滑动换面）**、**启动 Wave 错峰**、**壁纸透景 4 档**、**人脉网格页**、**小组件页（时钟/天气/电池磁贴）**、**应用列表字母索引**。调研笔记见
[`docs/metro-launcher-notes.md`](docs/metro-launcher-notes.md)。

## 开始屏幕磁贴 & 图标

- **图标**：工具箱里的图标换成 Windows 10 的 Segoe MDL2 Assets 图标字体（`rawfile/fonts/segmdl2.ttf`，
  开始磁贴、全部应用、文件、关于、应用列表搜索图标统一）；「小娜」用的是 Cortana-Electron 的
  `cortana.png` 改白的圆环。
- **磁贴大小**：开始屏幕**长按任意磁贴** → 弹出「调整磁贴大小」→ 小 / 中 / 宽（1×1 / 2×2 / 4×2）。
  4 列网格自动重排（贪心排布），带 260ms 动画；大小存 `start.sizes`，重启保留。
- **恢复默认**：设置 → 开始屏幕 → 「恢复默认磁贴布局」。
- **应用列表搜索**：原来只是摆设的「搜索应用」现在是真的 TextInput 过滤，实时筛应用；
  往下滚会自动收起键盘。

## 新补的 WP 工具箱 App

- **时钟**（闹钟 / 世界时钟 / 计时器 / 秒表）：
  添加闹钟（小时+分钟+标签，开关+删除）、世界时钟 8 个城市、计时器（分+秒输入，开始/暂停/重置，到时播 notify.wav）、
  秒表（开始/暂停/记次/重置）。闹钟只在 App 开着时检查（到点全屏提示 + 铃音）。
- **天气**：Open-Meteo 当前天气 + 未来 7 天（城市搜索、体感、湿度、风速；单位跟随设置里的摄氏/华氏）
- **照片**：扫描应用目录里的图片 → 3 列网格 → 点开大图 → 「设为开始背景」
- **音乐**：内置「生日快乐」「小星星」+ 应用目录的 .mp3/.wav/.m4a/.aac/.ogg；
  AVPlayer 播放、进度条、上一首/播放暂停/下一首（⏮▶⏭ 用 MDL2 字形）
- **短信**：会话列表（3 条种子：10086 / 小王 / 10010）、会话气泡、发短信、新短信；
  **本地演示**，存在 `sms.threads`，不真的走运营商短信
- **拨号**：WP 风格数字键盘（带字母）、拨号/退格、最近拨出（`dial.history`）；
  点「拨打」调 `ohos.want.action.dial` 打开系统电话应用（与 114 查号一致）
- **操作中心**：**点状态栏（顶部）**进入 → 8 个快捷磁贴（WLAN / 蓝牙 / 飞行模式 / 夜间模式 / 定位 / 亮度 / 手电筒 / 锁定）
  + 通知汇总（未读邮件、待办、今天日程、短信会话）。快捷开关只存界面状态（`ac.*`），不真的切硬件；点「锁定」→ 锁屏（大字时间/日期/通知数，上滑或点一下解锁）。
- **磁贴**：长按 → 小/中/宽 + **拖动换位置**（编辑模式下按住磁贴拖到别处，onTouch 跟踪 + 自动重排 + 存 `start.order`）
  + **取消固定**；应用列表长按任一 App → 「固定到开始屏幕」。
- **设置**：磁贴透明度 100% / 80% / 60% / 40%；开始屏幕背景（扫描 filesDir 里的图片选择 / 清除）；
  「恢复默认磁贴布局」会同时清 `start.order` 和 `start.sizes`。

## 小娜 Cortana（照 Cortana-Electron 重做）

界面和素材来自开源社区项目 [SoftBluey/Cortana-Electron](https://github.com/SoftBluey/Cortana-Electron)
（GPL-3.0），界面已全部中文化。

- **首页**：☰ Cortana → 蓝色圆环 → 「我能帮你什么？」→「你能做什么？」/「查看全部提示」
  （9 条可点提示）→「搜索范围」：应用 / 文档 / 网页 → 输入框 + 麦克风
- **圆环动态**：idle 三段循环（idle_start → idle_mid → idle_end，3.48s）→ 聆听 listening → 思考 spin →
  回复后回 idle；「唱生日歌」会播生日蛋糕特殊动画；设置 → 圆球皮肤 可切成「团团」
- **语音**：鸿蒙 Core Speech Kit 中文语音识别（`ohos.permission.MICROPHONE`，首次点麦克风弹权限）；
  点麦克风开始、再点结束；识别完自动提问。朗读用 textToSpeech（设置里可关）；
  朗读时圆环切「说话」动画，读完回 idle。打开「聆听时显示文字」后聆听时显示识别到的文字。
- **提示音**（照 Cortana-Electron 的 cues）：提交问题播 `request.wav`；开始/停止聆听播
  `on.wav` / `off.wav`（设置 → 语音 → 聆听声音，可关）；「敲鼓 / drumroll」播 `drumroll.mp3`
  并回「来，献丑了！」。用 AVPlayer 播 rawfile，不联网。
- **结果页**：你问的（蓝）在右、小娜答在左，自动滚到底，自动收起键盘
- **搜索范围**：应用搜 9 个应用名；文档搜应用 `filesDir` 文件名；网页用设置里的搜索引擎打开浏览器。
  不认识的输入默认**不再**自动跳浏览器 —— 说「搜索 关键词」才会打开浏览器搜索。
- **聊天 / 小娱乐**：讲个笑话（中文段子库，随机加开场白 + 换行停顿，连续再讲不重复）；
  **唱生日歌**会真的放旋律（本机合成的 Happy Birthday 铃声，约 11.5s）+ 原版生日蛋糕动画 + 歌词，
  「唱小星星」也有（`twinkle.wav`，约 15.8s）；你好 / 你是谁 / 你好吗 / 谢谢 / 再见 / 晚安 / 早安 /
  我爱你 / 累了 / 无聊 / marry me / hello world 等小对话；「你能做什么」列出全部能力
  （原项目本身没有唱歌，这段是我照你记忆加的：旋律是本地合成的 wav）
- **天气**：Open-Meteo 实时查询 —— 「北京天气」「上海明天天气」；设置 → 天气：城市、摄氏/华氏
- **AI（可选）**：设置 → AI 填 OpenAI 兼容服务地址（Ollama / LM Studio / 云端都行）、API 密钥、模型、
  系统提示词；只在本地规则答不上来时调用（没有配置/失败就回提示语）
- **自定义动作**：设置 → 自定义动作，填触发词 + 回复 —— 说到触发词就回你写的句子
- **Notebook**（抽屉 → 笔记本）：关于我（名字）、整理 / 管理技能 两个 tab，
  列表与任务（增删改、勾选、持久化）、笔记（TextArea 自动保存）、我的一天（今天日程 + 未完成待办）、
  收藏（新建收藏、加条目、持久化）；提醒 → 跳工具箱的「日历」
- **设置**（抽屉 → 设置，全部中文）：个性化（首页建议、搜索引擎、空闲问候语、侧栏强调色、圆球皮肤）、
  语音（语音输入 / 朗读回答 / 聆听时显示文字）、天气、AI、自定义动作、关于、恢复默认设置；
  全部写 preferences，重启保留
- **抽屉**：首页 / 笔记本 / 收藏 / 关于我 / 设置 / 关于工具箱；系统返回键逐级回退

**没有移植的**（Cortana-Electron 有、这里没有）：通知/闹钟（Windows Clock）、自定义动作的高级动作序列等。
「Hey Cortana」唤醒和耳机按键按用户要求不做。设置页里只放了 HarmonyOS 上真的能用的项。
天气数据来自 Open-Meteo（https://open-meteo.com，CC BY 4.0）。

## 邮箱（已实现，默认不启用）

完整 IMAP / SMTP 客户端（`core/MailProto.ets` 自实现协议，无三方库）：
预置 QQ / 163 / 126 / Outlook / 自定义，登录后同步收件箱、读信、写信、发信、删除，
未读数写回开始屏幕磁贴。

**限制（已知，非界面问题）**：QQ / 163 需要「授权码」而不是登录密码；
Outlook 个人账户已关闭 basic auth，必须走 OAuth 授权码流程，而该流程需要
Azure 应用注册（个人 MSA 目前拿不到可用租户）。所以对普通用户来说，
现在只有开了 IMAP/SMTP 授权码的邮箱能真正登录。代码保留、入口保留，
等有可用 OAuth 应用注册后再接。

## 字体（与 Windows 完全同字形）

包里直接内嵌系统同款字体，运行时用 `font.registerFont` 注册（`entry/src/main/resources/rawfile/fonts/`）：

| 用途 | 字体文件 | 族名 |
|---|---|---|
| 正文 / 按键 / 等号 | segoeui.ttf | `SegoeUI` |
| 标题（标准 / 科学…） | seguisb.ttf | `SegoeUI-Semibold` |
| 显示区大数字 | seguisli.ttf | `SegoeUI-Semilight` |
| ÷ × − √ π ± ⌫ 等符号 | seguisym.ttf | `SegoeUISymbol` |

字体仅本机打包用于界面还原，不再分发；实际发布的包请在产物里去掉或换成开源替代
（见 THIRD_PARTY_NOTICES.md）。

## 界面还原要点

- 计算器：☰ 菜单 + 粗体模式名，内存行纯文本按钮，右对齐大字号显示区 + 算式行，
  4/5 列按键、1.5vp 间隙露底色形成 Fluent 网格线、圆角 2vp，等号强调蓝
- WP 风格：`wp/theme/Theme.ets` 统一暗色（底 `#000000`、文字 `#FFFFFF`、次要 `#A6A6A6`、
  强调 `#0078D7`），`wp/components/*` 提供 WpTile / WpHeader / WpIcon / AppList / WpStatusBar；
  图标是纯 ArkUI 矢量绘制（`WpIcon`），不含位图
- 所有页面：入口隐藏系统状态栏、统一自绘 WP10 状态栏（时间在右、电池在时间左边）；
  开始屏幕是 4 列贴边磁贴网格 + 小磁贴无文字 + 全强调色；页面底部按 botInset 避开导航条
- 动态磁贴：`wp/components/WpTile.ets` 的 flipTick / flipPeriod / flipPhase 驱动翻转，
  数据在 `pages/Start.ets` 的 refreshFaces() 里汇总（日期、问候、视频数、上次计算结果）

## 截图（真机 LMR-AL10，1276×2848）

真机实拍，未做美化。完整列表在 `docs/screenshots/`。

| 开始屏幕 | 动态磁贴（翻到背面） |
|---|---|
| ![开始屏幕](docs/screenshots/07-start.jpeg) | ![动态磁贴](docs/screenshots/07-live.jpeg) |

| 全部应用 | 计算器 · 标准 |
|---|---|
| ![应用](docs/screenshots/16-apps.jpeg) | ![标准](docs/screenshots/08-standard.jpeg) |

| 日历 | 文件管理器 | 视频 |
|---|---|---|
| ![日历](docs/screenshots/09-calendar.jpeg) | ![文件](docs/screenshots/10-files.jpeg) | ![视频](docs/screenshots/11-video.jpeg) |

| 114 查号 | Cortana | 设置 |
|---|---|---|
| ![114](docs/screenshots/12-114.jpeg) | ![Cortana](docs/screenshots/13-cortana.jpeg) | ![设置](docs/screenshots/15-settings.jpeg) |

| 小娜 · 语音聆听 | 小娜 · Notebook | 小娜 · Settings |
|---|---|---|
| ![语音](docs/screenshots/13-cortana-voice.jpeg) | ![Notebook](docs/screenshots/13-cortana-notebook.jpeg) | ![小娜设置](docs/screenshots/13-cortana-settings.jpeg) |

| 小娜 · 结果 | 小娜 · Lists & tasks |
|---|---|
| ![结果](docs/screenshots/13-cortana-answer.jpeg) | ![任务](docs/screenshots/13-cortana-tasks.jpeg) |

## 构建

需要 DevEco Studio 26（自带 hvigor 与 SDK 26.0.0）。

> 仓库里的 `build-profile.json5` 已清空本地签名配置（证书 / 密码不入库）。在本机构建前，请用
> DevEco Studio 的「File → Project Structure → Signing Configs」配一套调试签名，或把
> `app.signingConfigs` 与 product 里的 `signingConfig` 补回来。

```powershell
$env:JAVA_HOME = 'C:\Program Files\Huawei\DevEco Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
$env:DEVECO_SDK_HOME = 'C:\Program Files\Huawei\DevEco Studio\sdk'

cd O:\projects\WPLite-Toolbox
& 'C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat' --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
```

产物：`entry/build/default/outputs/default/entry-default-signed.hap`（debug 签名，用于真机调试，
不要拿去上架）。

## 安装到真机

```powershell
$hdc = 'C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\26.0.0\toolchains\hdc.exe'
& $hdc list targets
& $hdc -t <设备序列号> install -r entry\build\default\outputs\default\entry-default-signed.hap
& $hdc -t <设备序列号> shell aa start -a EntryAbility -b com.rootrd.mscalc
```

## 目录结构

```
entry/src/main/ets/
  core/Dec.ets           任意精度十进制（limb 数组实现，不依赖 bigint）
  core/Functions.ets     ln / exp / 三角 / 开方 / 阶乘，全部走 Dec
  core/CalcEngine.ets    计算引擎：模式、输入状态机、优先级求值、内存、历史
  core/Programmer.ets    64 位整数与进制引擎（U64 自实现，不依赖 bigint）
  core/Units.ets         单位换算数据与换算逻辑
  core/DateCalc.ets      日期差值 / 日期加减
  core/Plotter.ets       表达式编译与求值（绘图）
  core/MailProto.ets     IMAP / SMTP / MIME 最小实现
  core/OAuth.ets         OAuth2 授权码流程（暂未接）
  core/Store.ets         preferences 封装
  pages/Start.ets        开始屏幕（磁贴 + 全部应用）
  pages/Calc.ets         计算器外壳：菜单、显示、内存行、键盘（标准 / 科学）
  pages/Mail.ets         邮箱：登录、列表、读信、写信
  pages/Calendar.ets     日历：月视图 + 日程
  pages/Files.ets        文件管理器
  pages/VideoPlayer.ets  视频播放器
  pages/Cortana.ets      小娜：经典首页（圆环动画 / 提示 / 搜索范围 / 抽屉）+ 本地规则
  pages/PhoneBook.ets    114 查号
  pages/Settings.ets     设置
  pages/About.ets        关于
  view/                  Programmer / Units / Date / Graph 四个模式视图
  wp/components/         WpTile / WpHeader / WpIcon / AppList / WpStatusBar
  wp/theme/Theme.ets     配色常量
  entryability/EntryAbility.ets  入口：全屏、安全区、主题
tools/enginetest/        引擎单元测试（Node 直接跑，不需要设备）
docs/screenshots/        真机截图
```

## 引擎单元测试

`core` 下模块不依赖 ArkUI，可直接在 Node（>= 22，原生类型擦除）里运行：

```powershell
cd tools\enginetest
.\run.ps1
```

当前结果：`Dec / Functions pass=52 fail=0`，`CalcEngine pass=33 fail=0`。
覆盖：定点四则 / 比较 / 格式化，ln / exp / 三角 / 开方 / 阶乘与 Math 对比，
标准与科学模式语义（10/3 = 3.333333333333333，2+3x4 左到右 = 20、优先级 = 14，
连按等号、百分比、CE / 退格、内存、错误状态），程序员模式 64 位运算与进制/位宽切换，
单位换算往返、日期差值 / 加减、绘图表达式解析。

## 差异说明

- 上游 UWP 计算器在 Windows 上使用 Acrylic 背景、亚克力模糊、XAML 动画；
  HarmonyOS 没有对应物，移植版用纯 ArkUI 的扁平色块 + 网格线复现同一视觉语言。
- 手机屏比 WP10 真机（16:9）更长，纵向几何按宽度单位等比换算，不是简单拉伸。
- WP10 的「绘图」模式在本移植里保留为计算器模式；菜单里的换算入口文案
  按 WP10 用「重量和质量」，实际打开的是单位换算列表。
- 「压力」作为换算类别保留在列表里（12 类全含）。
- 计算器界面固定深色（对齐 WP10 深色截图），不随系统浅色切换。
- 强调色目前只作用于开始屏幕磁贴，其它界面沿用 WP10 原生蓝。

## 许可

本项目以 **GNU GPL v3.0** 发布（见 LICENSE）。

- 计算器的算法与交互语义参考 Microsoft Calculator（MIT）。
- 「小娜」页的经典 Cortana 首页布局和圆环动画素材来自 Cortana-Electron（GPL-3.0），
  素材已重新染色为强调色 —— 这是本项目整体采用 GPL-3.0 的原因。
- Segoe UI 字体仅本机打包用于界面还原，不再分发。

详见 THIRD_PARTY_NOTICES.md。