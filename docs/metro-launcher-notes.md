# Metro Launcher 调研笔记（qinleilxl/metro-launcher）

仓库：https://github.com/qinleilxl/metro-launcher · 读到 0.3.40 · Kotlin + Android 原生 View/Canvas · Android 8.0+。
许可：源码公开、非商业可用、商用需授权（LICENSE），我们没有抄代码，只对照设计。

## 它的桌面是怎么组织的

- **Board.kt**：一个纵向滚动的磁贴网格（`ScrollView`），外层 `Pages` 负责横向翻到应用列表。
- **TileGrid.kt**：`COLUMNS = 6`，`Tile(id, size, x, y, members, title)`。size 除了 `s`(1×1)/`m`(2×2)/`w`(4×2)，
  还支持任意 `NxM`（1..6）；`TileGrid.normalize()` 按 (y,x) 排序、用占位矩阵把非法位置重新排空位。
- **Tile.folder / stack**：`id` 以 `folder:` 或 `stack:` 开头。`members` 最多 6 个 app（`FACE_COUNT = 6`）。
  - **文件夹**：把一个 app 拖到另一个 app 中央松手 → 创建。
  - **聚合磁贴（stack）**：把应用集中在一个最多 6 面的磁贴里；**按住 ~150ms 磁贴下沉**，然后手指沿方向连续滑：
    横滑 / 竖滑都能翻到对应那一面（不松手可以连续转向）；正常直接滑还是滚动桌面。
  - 长按聚合磁贴 →「设置应用与位置」：六面拼图可拖拽换位，单面齿轮进独立设置（图标、名称、背景、通知预览）。
- **Board 编辑态**：长按进入编辑；拖动移动位置；**拖右下角改大小**；有撤销/重做（`previous`/`future` 两个栈）；
  有悬停预览和自动滚动；编辑完 onSave 回调提交新 tile 列表。
- **Pages.kt**：不是多桌面页，而是「Board ↔ 应用列表（AppsPane）」两个 Pane 的横向滑动；
  用 MotionEvent 自己判定 axis、slop 与动画。返回键 → 开始屏幕滚回顶部（保存/恢复 scroll offset）。

## 磁贴动画（TileWave / LiveTransition）

`liveStyles`（引用 METROV 的 liveTileAnimationType 命名）：
`flip` 翻转、`flipHorizontal` 水平翻转、`peekUp/Down/Left/Right` 四向探出、`fade` 淡变、`zoom` 缩放、
`cardSlide` 卡片滑动、`none` 无动画。

- `LiveTransition.draw`：按 fraction 画旧面/新面，翻转用 cos/sin 做投影矩阵（文字到边时换面不镜像）。
- 启动/返回整屏动画（TileWave）：`Style.{WAVE, FLIP, ZOOM, FADE}`，按列/行错峰出场（`TileWave.Cell`）。
- `TileMotion.kt` 用一个全局时钟驱动所有可见磁贴（含 live face 与壁纸挖洞）；
  有「减少动态效果」、时长系数（与系统动画速度同步）等。

## 桌面外观（MetroPalette / AccentColors / BackgroundMode）

- 46 个主题色预设 + HSV 色板 + HEX 输入 + 最近 6 个自定义色。
- 背景：跟随系统 / 纯白 / 纯黑（`BackgroundMode`），壁纸 + 「透景」透明度（磁贴能透出壁纸）。
- 每块磁贴可以单独配色（`TileEditor` 的「背景颜色 → 自选颜色」，或「跟随全局」）。
- 每块磁贴还可以：通知预览开关、单块 liveStyle、人脉网格密度（标准/密集/圆形/稀疏）等。
- App 可单独选「应用原图标」或 Metro 图标。

## 内置 live 磁贴

天气（和风天气 host+key；WeatherFace.kt）、日历、时钟、音乐（MusicControls/MusicRow 控制）、
照片（Album 自动相册/手选，按原比例自动平移）、人脉头像（PeopleGrid 3×3 标准等）、电池、便签。

## 我们对桌面补上的（对照移植）

- **磁贴动画设置**：Settings → 磁贴动画：翻转 / 水平翻转 / 淡变 / 缩放 / 卡片滑动 / 无动画（全局，`start.motion`）。
- **单块磁贴配色**：长按进入编辑 → 12 色 Metro 调色板或「跟随全局」（`start.tint`）。
- **时钟 / 天气 磁贴变成 live 磁贴**：从应用列表固定后，翻到背面显示当前时间；天气背面显示缓存的温度与天气。
- **主题色**从 5 个扩到 17 个（原来的 5 个 + Metro 的 12 个预设）。
- 已有的（之前实现）：小/中/宽 三档 + 贪心重排、编辑态拖动换位、取消固定、应用列表长按固定、
  磁贴透明度、开始屏幕背景图、状态栏点击进操作中心等。

## 还没照搬的（Android 专有或代价大）

- 聚合磁贴的连续四向翻面（6 面，150ms 下沉 + 方向判定）
- 拖到磁贴中央建文件夹 / 拖右下角自由改 N×M 尺寸 / 撤销重做
- 应用启动的错峰 Wave/Flip/Zoom 动画、壁纸透景（FrostBlur）、人脉网格、Android 小组件、通知使用权
- 应用列表字母索引 / 分类 / 批量选择

## 2026-12-21 第一批全做（对照移植）

- 尺寸改成 N×M（`start.sizes2`，字符串 `3x2`），支持 1..4 列 × 1..6 行；旧 `start.sizes`(0/1/2) 自动迁移。
- 编辑模式：选中磁贴右下角出现**拖拽手柄**，拖动实时改 N×M。
- 编辑面板：**撤销 / 重做**、拖动 8px 以上开始、放大 1.05 预览。
- **文件夹**：编辑模式把一个 app 拖到另一个 app 中央（30% 中心区）→ 合并成文件夹；点开面板看成员、解散、改「聚合格」。
- **聚合磁贴**：长按文件夹面板「改为聚合磁贴」；按住 150ms 下沉后用滑动方向换面，点脸打开当前 app。
- **启动 Wave**：点磁贴 → 磁贴依次 22ms/块 缩小淡出 → 240ms 后 push 页面。
- **壁纸透景**：设置 → 壁纸透景 20/35/50/70%。
- **人脉**：新页 People（3×3 网格，12 个示例联系人），应用列表 + 磁贴 kind=people。
- **小组件**：新页 Widgets，3 个内置小组件磁贴（时钟/天气/电池），可固定到开始并翻到背面看实时值。
- **字母索引**：应用列表按拼音首字母排序，右侧 # B D G J R S T W X Y Z 竖排，点了滚到对应项。
