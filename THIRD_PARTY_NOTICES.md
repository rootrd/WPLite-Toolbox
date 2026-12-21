# 第三方声明

本项目的界面语言参考 Windows Phone / Windows 10 Mobile 的公开截图；
计算器的算法与交互语义参考微软开源项目 microsoft/calculator；
「小娜」页的首页界面与圆环动画来自 Cortana-Electron（GPL-3.0，见下）。
本项目整体以 GNU GPL v3.0 发布（见 LICENSE）。以下为涉及的第三方内容与授权说明。

## Cortana-Electron

- 仓库：https://github.com/SoftBluey/Cortana-Electron
- 许可：GNU General Public License v3.0（LICENSE 已替换为同一份 GPL-3.0 全文）
- 版权：Copyright (C) 2025 SoftBluey 及贡献者（详见上游仓库 git 历史）

移植/改编的部分：

- `entry/src/main/resources/rawfile/cortana/circle_idle_start.gif`、`circle_idle_mid.gif`、
  `circle_idle_end.gif`、`circle_spin.gif`、`circle_error.gif`、`circle_listening.gif`、
  `circle_speaking.gif`：来自上游 `assets/` 的 Cortana 圆环动画，用与其同样的
  “亮度 → 主题色” 染色算法重新着成 `#0078D7`。
- `entry/src/main/resources/rawfile/cortana/` 里的提示音 `request.wav`、`on.wav`、`off.wav`、
  `error.wav`、`drumroll.mp3`、`notify.wav` 以及生日蛋糕 / 团团 / 说话等 gif 素材，来自上游的 `assets/`。
- `entry/src/main/ets/pages/Cortana.ets` 的经典首页布局（圆环 → How can I help? →
  What can you do? / See all tips → Search for: Apps / Documents / Web → 搜索框）、
  三段 idle 动画状态机、左侧抽屉的交互，参考上游 `index.html` / `style.css` /
  `renderer.js` 的 Home 界面重写为 ArkTS。

没有移植的部分（上游相关代码未拷贝）：语音识别/TTS（它依赖 Windows 语音栈与
sherpa-onnx）、Notebook / Collections / 提醒、设置项、Hey Cortana 唤醒等。

因为使用了 GPL-3.0 的素材及其衍生素材，本仓库整体按 GPL-3.0 发布。

## Microsoft Calculator

本项目的计算模型（精度常量、舍入与显示规则、标准 / 科学模式的运算符结合方式、
百分比与重复等号语义）移植自微软开源项目：

- 仓库：https://github.com/microsoft/calculator
- 版权：Copyright (c) Microsoft Corporation
- 许可：MIT License

上游 LICENSE 全文：

```
MIT License

Copyright (c) Microsoft Corporation.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

本移植版未使用上游的 C++ / WinUI 源码，仅按相同算法用 ArkTS 重写；
计算引擎（`core/Dec.ets`、`core/Functions.ets`、`core/CalcEngine.ets`、
`core/Programmer.ets`、`core/Units.ets`、`core/DateCalc.ets`、`core/Plotter.ets`）
全部为自研代码，不依赖 bigint 或任何三方数值库。

## 字体

`entry/src/main/resources/rawfile/fonts/` 下的 Segoe UI 系列字体版权归 Microsoft
Corporation 所有，随 Windows 一起授权使用，**不可单独再分发**。

- 本仓库内的字体仅用于本机调试与界面还原对照，未在应用商店或其他渠道分发。
- 若你要二次分发或上架本应用，请先删除这四个字体文件，改用开源替代
  （例如 `Noto Sans` / `Source Han Sans` / `Inter`），并在 `common/Fonts.ets`
  里改注册的族名。此时字形与 Windows 不再完全一致，其余布局不受影响。

## 商标

「Windows」「Windows Phone」「Microsoft」「Cortana」等名称与图标的商标权归
Microsoft Corporation 所有。本项目为非官方个人移植，与微软无关联，也未使用
微软的图标资源：应用内所有图标（计算器、邮件、齿轮、日历、信息、四宫格、文件夹、
播放、电话、小娜等）都由 `wp/components/WpIcon.ets` 用 ArkUI 的图形与路径绘制，
不含任何位图或字体图标。

若对公开分发时的命名有顾虑，建议把应用名与磁贴文案改为中性名称
（如「工具箱」「语音助手」），改文案时看 `pages/Start.ets` 的磁贴定义、
`pages/Calc.ets` 里的 `mkMenu(...)` 菜单项和 `wp/components/WpIcon.ets` 的图标即可。

## 网络与数据

- 应用请求 `ohos.permission.INTERNET`（邮箱 IMAP/SMTP、视频网络直链、小娜的网页搜索）与
  `ohos.permission.MICROPHONE`（小娜语音输入，只在点麦克风后请求）。
- 邮箱账号、密码 / 授权码、令牌明文保存在应用沙箱 preferences 里，不上传任何服务器；
  删除应用即清除。
- 无统计 SDK、无广告 SDK、无三方依赖包。

## HarmonyOS Core Speech Kit

「小娜」的语音识别（speechRecognizer）与朗读（textToSpeech）调用 HarmonyOS / HMS 自带的
Core Speech Kit，不随本项目分发其代码；运行时需要 `ohos.permission.MICROPHONE` 与设备上的
语音服务（离线中文语音包由系统提供）。

## 自己生成的内容

`entry/src/main/resources/rawfile/cortana/happy_birthday.wav`、`twinkle.wav` 是本项目用脚本
合成的两段铃声旋律（正弦波 + 包络），没有使用第三方录音素材。

天气数据：Open-Meteo（https://open-meteo.com，CC BY 4.0）；AI 回答由用户自己配置的
OpenAI 兼容服务提供，本项目不附带任何密钥或模型。

## Windows 字体

`entry/src/main/resources/rawfile/fonts/` 下的 `segoeui.ttf`、`seguisb.ttf`、`seguisli.ttf`、
`seguisym.ttf`、`segmdl2.ttf` 分别来自 Windows 的 Segoe UI 家族与 Segoe MDL2 Assets（Microsoft），
仅用于还原 WP10 界面风格。这些是微软的系统字体，不是开源字体；如果要公开发布，请自行确认
字体授权（或换成有授权的替代字体）。
