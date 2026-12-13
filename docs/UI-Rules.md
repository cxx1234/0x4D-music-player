# UI Rules — 界面设计约束

> 跨领域 / 环境的坑（构建、macOS 原生层、Flutter 框架层）见 `Pitfalls.md`；
> 本文件只留界面约束。提交风格见 `Commit-Conventions.md`。

本文件记录与 macOS 原生红绿灯/顶部区域、页面工具栏相关的设计约束，
供后续 UI 调整时遵循，避免破坏红绿灯定位与各页视觉一致性。

## 1. 布局配置（lib/core/constants/layout.dart）

- 结构：`PlatformLayoutConfig` 类（字段 `sidebarTopInset` / `sidebarWidth` /
  `pageToolbarTopInset` / `pageToolbarContentHeight`），通过全局 getter
  `layoutConfig` 按 `defaultTargetPlatform` 选择（macOS → `_macOS`，其余 → `_default`）。
  ⚠️ **没有** `pageToolbarHeight` 字段：总高 = `pageToolbarTopInset` + `pageToolbarContentHeight`
  （2026-12-05 删掉那个未被读取、且与两者之和对不上的旧字段，避免两处真值）。

| 字段 | macOS | 其他(Windows/Linux…) | 含义 |
|---|---|---|---|
| `sidebarTopInset` | 52 | 0 | 左侧边栏顶部预留（红绿灯区域；macOS 专属） |
| `sidebarWidth` | 90 | 90 | 左侧边栏（NavigationRail）宽度（macOS 靠它让红绿灯组落在侧栏中线附近） |
| `pageToolbarTopInset` | 40 | 32 | 工具栏顶部填充（替代被移除的全局顶栏高度）；macOS 比其他平台多 8，标题行离红绿灯更远 |
| `pageToolbarContentHeight` | 80 | 80 | 工具栏内容块高度（内容垂直居中）；总高：macOS **120** = 40 + 80，其他平台 **112** = 32 + 80 |
| `detailTopBarHeight` | 52 | 52 | 详情页顶栏总高（macOS 与 unified 工具栏红绿灯中心对齐；Windows 待调试时可调） |
| `detailTopBarLeftInset` | 95 | 0 | 详情页左侧预留（macOS 让过红绿灯；Windows 不生效） |
| `playerTopBarTopReserve` | 40 | 0 | 播放页顶部红绿灯预留区（顶栏总高 = 56 控件区 + 本值） |

- **左缘基准（2026-12-06 第四次调整，当前值）**：页面级、内容级、行列表容器同为 **16**；
  行组件**自己还带 16 的行首内边距**，于是行内容落在 **32**。

  | 层级 | 值 | 用在哪 |
  | --- | --- | --- |
  | 页面级 `kPageInset` | **16** | `PageToolbar`、页面横幅（扫描进度/结果）、设置卡外边距、播放列表空态 |
  | 内容级 `kContentInset` | **16** | 网格卡片、`GridSkeleton`、收藏卡 |
  | 详情页歌曲列表 `kDetailSongListPadding` | **左 24 / 其余 16** | 24 + 行首 16 = **40**，与 `DetailHeader.kHorizontalPadding` 同一条竖线 |
  | 行列表容器 左 `kListInset` | **16** | 音乐库 / 歌手的 `ListView`（+ 行内 16 = 行内容 32） |
  | 行列表容器 右 `kListEndInset` | **14** | 同上；= `IndexScrollbar._hitWidth`，滑块整条落在高亮带外 |
  | 文件夹横条 | **16 / 14** | 音乐库文件夹 `ListView` 与歌曲列表共用同一对容器内边距 |
  | 详情块内缩 | **40** | `DetailHeader`（刻意特例：大块内缩，与内容不同级） |
  | hero 专用 | **26** | `ArtistHero` 名字左边（由封面羽化带宽度推导） |

  **行首的 16 由行自己给**：M3 的 `list-item.leading-space` 指的是「高亮带边缘 →
  leading」，量的是**带内**，所以它属于行组件的 `contentPadding`（`start: 16`），不是
  容器。容器那 16 是「高亮带离内容区边缘多远」，两笔是不同层的钱。合起来行内容左缘
  32，高亮带与容器同缘（左 16、右 宽 − 14）。

  ⚠️ 想让封面落到 16（和页面标题、网格卡片同一条竖线）**不能**删行首的 16：那样封面
  会贴住高亮带边缘，选中行看着挤。正确做法是把**容器**左内边距降到 0，让高亮带通栏
  （0 → 宽 − 14），行首 16 保留 —— 内容仍在 16，带内也还有呼吸。

  右侧单独用 14（`kListEndInset`，与 `IndexScrollbar._hitWidth` 同值）：滑块整条落在
  选中行的高亮带之外且不多占宽度。行内容右缘 = 14 + 16（行尾 padding）= 30，比左缘
  （32）少 2 —— 不是严格对称，这 2px 是付给滚动条的。⚠️ 14 与
  `IndexScrollbar._hitWidth` 是同一个数字，改一处要改两处。

  音乐库的文件夹横条**与行共享同一条外缘**（16 / 14）：它是列表列里的一块，
  卡内 ListTile 与歌曲行同一套（行首 / 行尾都 16）。

  **歌手详情自己一套分层**（2026-12-06）：区块标题 16（贴页面边线）/ hero 名字 26
  （压在模糊底片上的展示标题）/ 专辑卡与歌曲行内容 **40**（封面列）。卡片与曲目对齐
  到 40 是为了和专辑、播放列表详情的曲目内容同一条竖线；标题和 hero 不跟着走，是
  这一页刻意的三层。

  **详情页单独一档**（2026-12-06）：`kDetailSongListPadding` 左 24 → 曲目内容 40，和
  `DetailHeader.kHorizontalPadding`（40）齐平。对齐的不止头部封面：滚动折叠后统计信息
  （`_buildFlyingMeta`）的落点就是 `kHorizontalPadding`，所以它、头部封面、行封面三者
  在同一条竖线上。**别**改 `kContentInset` 来凑（那个值同时管网格和设置卡）。

  演变：最初「页面 24 / 内容 16」→ 2026-12-05 统一到 16（标题与内容同缘）→ 实机看下来
  16 贴着 90 宽的图标轨太紧 → 调到 **24** → 2026-12-06 用户手工回调到 **16**（列表容器
  同时由 8 提到 16）。试过「左 32 / 右 24」的单侧留白，实机偏宽（左右失衡）已回退。
  **40 与 26 不是错误**，不要在统一时拉齐。

- 旧的**全局顶栏（TopBar）已于 2026-08-04 移除**，改为「页面避让」方案：
  - 左侧 NavigationRail 顶部预留 `layoutConfig.sidebarTopInset`（macOS=52）给红绿灯；
  - 右侧内容区各页使用统一高度的 `PageToolbar`（`lib/widgets/page_toolbar.dart`）。
- **不再传原生**：`setTopBarHeight` 桥接已于 **2026-09-17 移除**（Dart 调用 + Swift no-op handler），
  红绿灯完全由 unified 工具栏原生定位，Dart 侧无需知道该高度。
  同通道（`com.jerryc.txvziwm/window`）的 `setTopBarGuard` / `setActionsWidth` 仍保留，用于顶栏双击拦截。
- **数值微调**：Windows 版调试时改 `_default`（或新增 Windows 专属配置）即可，无需动 UI 代码。

## 2. 红绿灯定位规则（macOS 原生层）

- **方案（2026-08-10 起）：unified 工具栏（macOS 11+）。**
  文件：`macos/Runner/MainFlutterWindow.swift` → 空 `NSToolbar` + `.unifiedTitleAndToolbar`，
  `toolbarStyle = .unified`。
- **红绿灯由 AppKit 原生垂直居中于工具栏行**（中心 ≈26，顶栏高 ≈52）：
  - 从启动起位置即稳定，**不再用 `setFrameOrigin` 与 AppKit 布局争夺**；
  - 之前 `setFrameOrigin` 方案因 AppKit 会在启动各布局时点反复覆盖按钮位置而不可靠。
- Flutter 侧按此对齐：`sidebarTopInset = detailTopBarHeight = 52`（= 2×26）。
- 部署目标为 **12.0**（`toolbarStyle` 需 11+；Xcode 工程当前设为 12.0）。

### 2.1 红绿灯绿钮：最大化而非全屏（2026-08-10）

- **行为**：绿钮点击 = **最大化窗口（zoom）**，不再进入全屏。
- **实现**（`MainFlutterWindow.swift`）：`collectionBehavior` 显式移除
  `.fullScreenPrimary` / `.fullScreenAuxiliary` 并插入 `.fullScreenNone`（三者互斥）。
  窗口不支持全屏 → AppKit 自动把绿钮降级为缩放按钮（`performZoom:`/`_setNeedsZoom:`）。
- **验证**：诊断输出 `zoom.action=_setNeedsZoom:`、`collection=512`（= `.fullScreenNone`）。
- ⚠️ 副作用：窗口从此**无法通过任何入口进入全屏**（含菜单/手势），如需全屏需改回
  `.fullScreenPrimary` 或改用「绿钮菜单选全屏」。

### 2.2 窗口几何由原生层自持（2026-11-06）

- **唯一 owner**：`MainFlutterWindow` 自己把 `[x, y, w, h]` 存进 `UserDefaults`
  （`mainWindowFrame`），并 `isRestorable = false` 关掉 AppKit 的窗口状态恢复 ——
  **两套机制不许并存**，否则出现 `Pitfalls.md` B10 的两个症状（偶发被钳成最小尺寸 /
  关窗退出后尺寸丢失）。
- 因此 `contentMinSize`（640×520）只用于限制用户手动缩放下限；从存档恢复时若小于它，
  **回落居中 800×600**，不要依赖 AppKit 去钳。
- 改动这块时跑 B10「验证」里的三条手工用例（含 ⌘W→Dock 退出、`kill -9` 两条退出路径）。

### 2.3 冷启动必须显式激活（2026-11-07）

- 所有「把主窗口带到前台」的路径都走 `AppDelegate.showMainWindow()`
  （`makeKeyAndOrderFront` + `NSRunningApplication.activate`）：
  已运行时点 Dock 图标走 `applicationShouldHandleReopen`，**冷启动在
  `applicationDidFinishLaunching` 里排进主队列后调用**（不要写在
  `super.applicationDidFinishLaunching` 之后，那条路会进嵌套 runloop，见 `Pitfalls.md` B11）。
- 不要依赖系统自动激活：上次「无可见窗口时退出」后，系统重新拉起 App 时不会带到前台，
  表现为「窗口在、焦点不在」（见 `Pitfalls.md` B11）。

## 3. 左侧边栏（NavigationRail）对齐参考

- NavigationRail 宽度：`layoutConfig.sidebarWidth`（90），顶部外包 `Padding(top: layoutConfig.sidebarTopInset)`。
- 红绿灯由 unified 工具栏原生定位（中心 ≈26）；侧栏预留 `sidebarTopInset = 52` 使红绿灯在其中垂直居中。
- **入口 tooltip（2026-10-26）**：侧栏是 `NavigationRailLabelType.selected`，只有选中项
  显示文字，其余入口只有图标 —— 给**未选中**项在 `icon` 槽位包
  `Tooltip(message: label, excludeFromSemantics: true)`。
  - `NavigationRail` **没有**内置 tooltip，必须自己包；
  - 选中项不包：文字已在图标下方，再弹一次是噪音；
  - `excludeFromSemantics`：destination 的 `label` 已经交给无障碍层，避免读屏重复播报。
  - 回归测试：`test/shell_rail_tooltip_test.dart`（未选中 4 项有 tooltip、
    选中项无、切 tab 后翻转）。

## 4. 页面工具栏（PageToolbar）

- 组件：`lib/widgets/page_toolbar.dart`，参数 `{title, subtitle?, actions?}`。
- 结构：总高 = 顶部填充 `layoutConfig.pageToolbarTopInset`（macOS 40 / 其他 32）
  + 内容块 `layoutConfig.pageToolbarContentHeight`（80，内容垂直居中）。
- 已覆盖：音乐库 / 专辑 / 歌手 / 播放列表 / 设置。
- **新页面接入规范**：顶部标题区一律用 `PageToolbar`，不要自行写 padding/Row，
  以保证各页工具栏高度与视觉完全一致。

### 4.3 页面内嵌搜索（PageToolbar actions）

- **入口**：各功能页（音乐库/专辑/歌手/播放列表）标题栏 `PageToolbar.actions` 放搜索图标按钮（`Icons.search`，tooltip「搜索」）。设置页不做搜索。
- **actions 顺序**（2026-12-05 调整）：专辑页 = `网格 → 搜索`；播放列表页 = `新增 → 网格 → 搜索 → 更多`；音乐库 / 歌手仍是搜索在最前。网格尺寸入口固定排在搜索之前（用户指定）。
- **进入**：点击后其余 actions 清空，仅保留 `ToolbarSearchField`（`lib/widgets/toolbar_search_field.dart`）——内部放大镜 + 有输入时清空按钮 + 外部关闭按钮；搜索框宽度弹性：最小 `minWidth`（默认 240），最大 = 窗口宽 × `maxWidthFactor`（默认 0.4，最大化窗口时变宽）。
- **过滤**：内存过滤，统一用 `lib/core/utils/search_util.dart` 的 `normalizeQuery`/`containsIgnoreCase`（纯函数，可单测）；查询为空显示全部内容。
- **匹配数**：搜索中 `PageToolbar.subtitle` 显示「匹配 N 首/张/位/个」。
- **无结果**：`Expanded(child: SearchEmptyState(query: …))`（`lib/widgets/search_empty_state.dart`）。
- **关闭**：清空输入回到全部内容（仍在搜索模式）；点关闭按钮退出搜索模式并恢复原 actions。
- **特例**：音乐库搜索时隐藏文件夹/扫描/沙箱横幅，仅显示歌曲结果；播放列表搜索时隐藏「我的收藏」卡片。
- **播放**：音乐库搜索结果的播放走 `LibraryViewModel.playSongsFromList(filtered, index)`，保证"下一首"限定在搜索结果内。

### 4.1 详情页顶部栏（DetailTopBar）

- 组件：`lib/widgets/detail_top_bar.dart`，实现 `PreferredSizeWidget`，走 Scaffold `appBar:` 槽位（body 无需改动）。
- 结构：总高 `layoutConfig.detailTopBarHeight`（目前两平台都是 52，macOS 与红绿灯中心对齐；Windows 待调试时可调）；左侧 `layoutConfig.detailTopBarLeftInset`（macOS=95 让过红绿灯，其余=0）；返回键与右侧功能按钮用 `IconButtonTheme` 统一（icon 22 / 命中区 36）；标题 `titleMedium` 左对齐，距左侧按钮约一个按钮宽度（32）。
- 已覆盖：专辑/歌手/播放列表详情、我的收藏。
- **规范**：二级详情页一律用 `DetailTopBar`；「播放全部」等大操作不放此栏（由页面内容区放置）。

### 4.2 详情页「播放全部」按钮（PlayAllButton）

- 组件：`lib/widgets/play_all_button.dart` —— 统一的**椭圆形文本按钮**（`FilledButton.icon` + `StadiumBorder`，▶ 播放全部）。
- 位置：放在**详情块信息文本下方**（封面右侧那一列，文本之下）；详情块（`DetailHeader`）底部用**底边线**（`Border(bottom: outlineVariant)`，`elevation: 0`）分隔列表区（2026-08-25 起弃用 elevation 阴影，见 4.3）。
- 已用：专辑详情、播放列表详情、我的收藏（爱心占位详情块）—— 都在详情块内；歌手详情是**唯一例外**，按钮仍在「歌曲」区块标题右侧（2026-11-29）。
- 空态禁用：播放列表详情 / 我的收藏在歌曲为空时传 `enabled: false`（`FilledButton` 原生禁用态），专辑/歌手因列表恒非空保持默认启用（2026-09-08）。
- 歌手详情头部（2026-11-29，同日改为 hero）：**整页滚动**（`CustomScrollView`），第一个 sliver 是 `ArtistHero`：
  - **高度三档**（`resolveArtistHeroLayout()`，唯一出处）：窗口高 `< 820` → 带高 **240**、`< 1080` → **260**、其余 **280**；**总高还要加上顶栏高度**（52），因为 body 延伸到了顶栏后面（`extendBodyBehindAppBar`）。窗口窄于 **720** 时名字字号从 45 降到 **36**，否则两行名字在左区会折成四行。
  - **底片**：最新专辑封面模糊（`ImageFiltered` σ=48，先放大 1.2 倍再模糊，边缘才不透底色）+ 一层 `surface` scrim。模糊层**只覆盖 hero**（含顶栏那段），静态不随滚动变化；顶部 16px 再压一层轻渐变，让 macOS 红绿灯压在深色封面上仍看得见。
  - **清晰封面**：贴右缘、`BoxFit.cover` **裁上下**；宽度 = `min(0.70w, 带高 × 1.5)`（不加这个上限，方形封面在 1440 窗口会被裁成中间 26% 的一条）。左缘用 `ShaderMask`（`BlendMode.dstIn`）羽化进底片，羽化带宽 = `min(0.10w, 封面宽/4)`。
  - **名字**：`displayMedium`(45，窄窗口 36) + `w100` + `letterSpacing: -1`、最多 2 行、左缘 **26**、距底边 **24**（那条 1px 线），最大宽度止于羽化带之前。**长名字自动降档**：`resolveArtistHeroNameSize()` 按 `45 → 36 → 32 → 28 → 24 → 20` 逐档用 `TextPainter` 试排，第一个「两行放得下（宽度与可用高度都够）」的胜出；阶梯到底仍放不下才回到 `maxLines: 2` + 省略号。和详情块标题的规则一致：能缩字号就不靠省略号。
  - **前景色自适应**（`resolveArtistHeroTint()`）：底片亮度定字色，候选只有主题 `onSurface` 与白色，取对比度高的那个；两者都不足 **4.5:1** 就按 `0.30 → 0.45 → 0.60 → 0.74` 加重 scrim 再试 —— 浅色界面 + 深色封面不会再出现"深字压深图"。封面平均色走 `averageCoverColor()`（16×16 小图解码 + 按路径缓存），没算完/没封面时用 `primaryContainer` 当基调。
  - **无封面回退**：`Icons.album_rounded` 的 CD 图标，直径 = 带高 × 1.15，**圆心落在底边线上**（下半被裁），压在底片渐变（`scrim → primaryContainer`）上。
  - **底部 1px 线**：`outlineVariant`，画在 CD/封面之上（CD 的半个圆就是被它截断的），与详情块底边线同一套语言。
  - **顶栏**：一开始**透明**叠在 hero 上（`DetailTopBar.overlayForegroundColor` + `titleOpacity` 驱动），图标用 hero 的前景色；出标题时背景从透明淡到 `surface`、图标渐变回 `onSurface`。
  - **顶栏标题阈值**：名字**开始被顶栏裁掉**时出现 —— `阈值 = hero 总高 − 实测名字高 − 24`；滚回 `阈值 − 8` 再撤掉，判定用 `shouldShowTopBarTitle()`（`threshold` / `hysteresis`），220ms 吸附淡入，动画期间不响应滚动。阈值来自 `GlobalKey` 实测，名字换成两行或系统字号变大时自动跟着变。
  - 内容不足一屏时名字永远滚不出去 → 顶栏标题永不出现，也不存在折叠页那种来回切换。
  - 专辑横向轨道两端各有一层 **32px 淡出**（`surface` → 透明、200ms `easeOut`、`IgnorePointer`），**只在那一侧真的还能滑时出现**（到端/不溢出就消失）。
  - **「歌曲」标题吸顶**（2026-11-29）：滚到贴住顶栏后由 `Stack` 里的副本接住，歌曲行从它后面滑过 —— 副本 = 同一份 `_SectionHeader` + 同一套内边距（`_kSongsHeaderPadding` 16/8/16/8），切换瞬间与原行位置重合，看不出跳动；副本用 `surface` 铺底并在底部加一条 `outlineVariant` hairline（未吸附时不画线），按钮仍在副本里可点。粘住判定 = 原行相对滚动区顶边的位移 ≤ **顶栏高度**（body 延伸到顶栏后面，视口顶边就是窗口顶边），`GlobalKey` 实测、布局后补一帧再判。吸附瞬间副本从顶栏下方**滑入 8px / 150ms `easeOutCubic`**（`TweenAnimationBuilder`，被外层 `Material` 裁掉上半截），快速滚动时看不出硬切换；取消吸附不做反向动画（原行位置本来就是连续的）。为了吸附时能贴住顶栏，标题上内边距从 20 收到 8，差额（12）补在专辑轨道下方的间距里（16 → 28），展开态总间距仍是 36。
- 副标题与信息行（2026-11-29）：副标题显示 `歌手 · 年份`（年份取 `albums.year`，为空则只显示歌手）；信息行显示 `N 首歌曲 · 总时长`。总时长由 `detailInfoLabel()` 统一汇总：求和 `songs.durationMs`、跳过空值、全空时只显示数量、不足 1 分钟按 1 分钟计；单位文案走 ARB（`durationMinutes` / `durationHours` / `durationHoursMinutes`）。专辑详情 / 播放列表详情 / 我的收藏三处一致。回归测试 `test/duration_format_test.dart`。
- **详情块模糊底片**（2026-11-29）：`DetailHeader` / `CollapsibleDetailHeader` 新增 `backdropArt` —— 非空时展开态铺一层封面模糊底片（`BlurredCoverBackdrop`：σ=48 + `surface` @ **0.70** scrim，与歌手页 hero 共用同一组件）。**已启用：专辑详情**；播放列表 / 收藏 / 歌手传 null 即保持原样。底片放在展开层里（尺寸恒定，折叠时只被外层 `ClipRect` 切掉），模糊只栅格化一次，透明度随折叠进度收回，折叠行仍是干净的 `surface`。scrim 压到 0.70 是为了小字号（`bodyMedium` 信息行）在深浅封面上都够对比度。
  - **专辑详情的顶栏也是透明的**（2026-11-29）：`extendBodyBehindAppBar: true` + `CollapsibleDetailHeader.topInset = 52`（展开高变成 **236 + 52**，折叠 **56 + 52**，折叠行仍然正好贴在顶栏下沿）。底片挂在 Material 的 `Stack` 里、高度固定为 `topInset + 展开高`（模糊只栅格化一次），折叠时由这个 `Stack` 裁掉下半、透明度随进度收回。顶栏背景用 `DetailTopBar.backgroundOpacity`（传折叠进度）从透明淡到 `surface`；这里不传 `overlayForegroundColor`，图标保持主题色 —— 底片已压过 scrim，不需要跟着封面换色。
  - ⚠️ **飞行块的位置必须相对「内容盒」量**（`_boxKey` 那个 `SizedBox`），不能相对整块 Material：开了 `topInset` 后两者差一个顶栏高度，用 Material 当基准会把文本整体画低一截，直接压到「播放全部」上（2026-11-29 踩过）。
- 详情块尺寸（2026-11-29）：**随窗口高度分三档**，唯一出处是 `resolveDetailHeaderLayout()` —— 窗口 `< 820` 封面 **170** / 垂直内边距 **22**（头高 214）、`< 1080` 封面 **180** / **28**（236）、`>= 1080` 封面 **210** / **32**（274）。水平内边距恒 **40**，封面↔文本列 **36**，文本列相对封面**垂直居中**。最小封面 170 高于一行 36px 标题的右列（~164）；两行时靠标题降档（26px）仍留在封面高度内。标题 `displaySmall` + `w100`（36px 极轻，最多 2 行；**要换行时自动降到 26px** —— 一行放得下才用 36，判定是一次 `TextPainter` 试排，不是猜字数），副标题 / 信息 `bodyMedium`。标题档位由 `DetailHeader.titleStyle` 决定：默认 `DetailHeaderTitleStyle.hero`（上面这套细体大标题，专辑详情用）；**播放列表详情 / 我的收藏传 `DetailHeaderTitleStyle.bold`** —— 字号取主题 `headlineLarge`（32px）+ `w700`，换行降到 24px，比专辑小一号、用粗体把页面名压住（2026-11-30）。展开高度取 `max(分档高度, 实测内容高度)`，异常字号下只变高不裁切。封面走 `coverBuilder(size, radius)`，边长只在组件内解析，调用方不再手写数字。**封面叠 0.5px 淡描边**（`outlineVariant` @ 60%，画在 `foregroundDecoration` 上层）：亮色封面压在亮背景上时仍能看出边界；三个详情页共用，所以播放列表 2×2 拼图与收藏页占位块也有这条边。回归测试 `test/detail_header_layout_test.dart`。

### 4.3 卡片表面（CardSurface）— 弃用 Card elevation 阴影

- 组件：`lib/widgets/card_surface.dart` —— `Container`（底色**按亮度分档** + 圆角 12 + `boxShadow`）+ `Material(transparency)` + `InkWell`（水波保留）。
  - **深浅两档的底色不同**（2026-12-06）：
    - **深色** → `surfaceContainerHigh`：M3 的深色容器是**往上抬**的（`#353535` vs 页面 `#141414`，Δ33），卡片自然浮起来，实机确认观感没问题。
    - **浅色** → `surfaceContainerLowest`：M3 的浅色容器是**往下压**的（`surfaceContainerHigh` = n-90，还带种子色相），实机看就是一块灰紫的板子。改用最亮的一档，卡面干净不发灰，边界交给 1px 描边 + 3 条实线投影。
  - 为什么不再用 `surfaceContainerLow`：`surface` 与它只隔两个色阶（Δ≈7/255），且底栏 / 播放条 / 文件夹条全是这个色 —— 卡片、chrome、页面三者同色，怎么调都分不出层。
  - **底栏 / 播放条 / 播放页条仍是 `surfaceContainerLow`**：卡片要浮在 chrome 之上，两层不能再同色。
- **阴影**：`bottomDropShadow()` 3 条 `blurRadius: 0` 实线（偏移 (0,1)/(0,2)/(0,3)、alpha .10/.07/.04、颜色 `scheme.shadow`）。`blurRadius: 0` = 纯色填充，**不触发 Impeller 的 SDF blur** —— 弱 GPU / Intel 上近零 raster 开销（perf 验证：关 elevation 阴影从 ~20ms 尖峰回到 60fps）。
- **规范**：卡片一律用 `CardSurface`；**勿用 `Card(elevation:)`**（Material elevation 阴影在 Impeller macOS SDF 路径上开销高）。
- **1px 描边**（2026-12-05，2026-12-06 降到 0.4）：`CardSurface` 恒定 1px 描边，颜色
  `outlineVariant @ 0.4`（`kCardBorderAlpha`）。底色抬到 `surfaceContainerHigh` 之后，
  描边只做「边缘锐化」，不再是唯一的分层手段。
  - ⚠️ **必须画在 `foregroundDecoration`**，不能放进 `decoration`：`Border.all` 以边线为中心，
    child（不透明封面）的裁剪路径却是外侧圆角 —— 放在 decoration 上会被盖掉内侧一半，
    圆角处还会因为两条路径错开露出暗角（2026-12-05 实测截图）。
  - 颜色与 `DetailHeader` 底边线、详情块 hairline 同源；透明度调 `kCardBorderAlpha` 一处。
  - ⚠️ 不要再给 `CoverCard` 的封面单独加描边 —— 卡片这一圈已经画了，叠起来会出现双线。
- 已覆盖：专辑/播放列表网格（`CoverCard`）、播放列表「我的收藏」卡、音乐库文件夹行；`DetailHeader` 用 `elevation: 0` + 底边线分隔。
- 调参：改 `card_surface.dart` 一处即可（alpha / 偏移 / 底色）。
- **网格顶部内边距与左右一致（16）**（2026-12-05）：网格卡片是封面贴边、没有行内留白，
  顶部写 8 会显得比左右空得少一半；列表行有 `ListTile` 的行内居中（视觉 ≈18），
  所以列表的 4 不需要改。
- **网格间距 24、卡片内边距 12**（2026-12-05，用户反馈 16/8 太挤）：两个方向统一 24
  （列/行沟槽一致，滚动时不会读成错位），卡片内边距 12 让「封面 → 标题」也松一点；
  文字块高随之 56 → **64**（12 + 20 + 4 + 16 + 12）。
- **网格格子的高度 = 格宽 + 文字块高**（2026-12-05）：`CoverCard` 是「弹性封面 + 固定高文字块」，
  所以网格用 `childAspectRatio: 1` + `mainAxisExtentExtra: CoverCard.kCaptionHeight`（64），
  封面区域严格 1:1。以前写 `childAspectRatio: 0.76` 时格子高 = 宽 ÷ 0.76，封面框比正方形高，
  方图按高度缩放后左右被裁 2–5%（格越宽越明显）。
  - 别退回固定比例：文字块高度是常数、封面高度是 `宽 ÷ 比例`，一个比例不可能在所有列宽下都刚好方形。
  - 系统字号放大时文字块自己变高、封面（`Expanded`）缩小，不会溢出。
  - 回归测试：`test/grid_layout_test.dart`「`mainAxisExtentExtra` 把固定文字块加在格子高度上」。
- **网格尺寸档位**（2026-12-05，设置 › 外观 › 网格大小）：`lib/core/constants/grid_size.dart`
  的 `GridSize` 是唯一出处，两个网格都从它取参数（不要再写死 260/8）：

  | 档位 | `maxCrossAxisExtent` | `maxCrossAxisCount` | 1440 窗口 | 640 窗口（最小） |
  | --- | --- | --- | --- | --- |
  | `small` | 200 | 12 | 7 列 / ~174 | 3 列 / ~162 |
  | `medium`（默认 = 旧值） | 260 | 8 | 6 列 / ~206 | 2 列 / ~250 |
  | `large` | 340 | 6 | 4 列 / ~317 | 2 列 / ~250 |
  | `extraLarge` | 460 | 5 | 3 列 / ~428 | 2 列 / ~250 |

  - 歌手详情的专辑卡（2026-12-06 重做）：宽 **200**（`_kAlbumCardWidth`）、封面**贴卡边**、
    圆角 **12**（与 `CardSurface` 一致，以前是卡内 2px padding + 圆角 8，两个半径错开）、
    卡间距 **8**（= 网格的 `crossAxisSpacing`）；**复用 `CardSurface` 的默认外观**——
    `surfaceContainerLow` 底（与网格卡 / 底栏 / 文件夹横条同色，页面背景是 `surface`，
    卡片必须有底，只画描边会和背景糊在一起）+ 极轻的底部投影 + 1px
    `outlineVariant @ 60%` 描边（浅色下≈#ddd，深色自动适配；描边画在 foreground，
    否则被封面盖掉内侧一半）；文本区
    `_kAlbumCaptionPadding` = 左右 8 / 底 8（**底部这 8 不能省**：圆角 12 会把贴着底边的
    年份行切掉一角）；标题 `bodyMedium` 14/w500、年份 `bodySmall` 12/**w500**/
    `onSurfaceVariant` 且**不写括号**，**紧跟标题**（不沉底：标题折两行时年份自然下移）。
    **缺年份时显示 em dash `—`**，颜色降到安静档（`quietMetaText`）—— 整块隐藏会让
    卡底比邻居多出 ~30px 的白（文本区高度是固定算式）。
    轨道高度由 `_kAlbumCardWidth + _kAlbumCardGap + _kAlbumCaptionHeight +
    _kAlbumShadowRoom` 推出，**不要**再写死魔数（以前 240 是手算的，字号一动就裁字）。
    `_kAlbumShadowRoom` = 3px 是必需的：横向 `ListView` 会把条目**拉满视口高度**
    （实测卡片底边正好等于视口底边），不留这 3px，卡片底部那 3 条 blur 0 的实线投影
    会被裁掉一截（2026-12-06 截图确认）。
  - 只作用于专辑页与播放列表页；歌手详情的专辑轨道固定 **200**（`_kAlbumCardWidth`，
    hero 版式，见上文），列表读 `ListDensity`，互不影响。
  - ⚠️ 最小窗口下 `medium` 及以上都是 2 列（列数下限 2），差别要更宽的窗口才看得出来。
  - **必须走 `GridSizeBuilder`** 订阅，不能让页面自己读设置：保活页是缓存实例
    （`Pitfalls.md` C21），父级重建传不进来。
  - 封面解码：网格把档位宽作为 `CachedAlbumArt.decodeSizeHint`（拼图 `PlaylistCover`
    内部除以 2）；不传时仍回落 256，大档会发虚。
- **三个入口，一份设置**（2026-12-05）：设置 › 外观、专辑/播放列表工具栏的
  `GridSizeButton`（`lib/widgets/grid_size_button.dart`，`PopupMenuButton` + 勾选）、
  macOS「显示 › 网格大小」子菜单。三处都读写 `gridSizeNotifier`，改哪边都即时生效；
  **不要**在别处再存一份档位。
  - 工具栏按钮只在有网格的两页出现（音乐库工具栏已满，且那里管的是列表密度）。
  - 搜索模式下工具栏只保留搜索框，按钮随其他 actions 一起收起（与现有约定一致）。
  - 「显示」菜单另含「列表密度」子菜单；`MenuService` 的状态推送里带
    `listDensity` / `gridSize` 两个字段，供原生打勾。

### 4.5 加载态（LoadingState / 骨架屏，2026-12-05）

- **统一组件**：`lib/widgets/loading_state.dart`（`LoadingState`）—— 24×24、
  `strokeWidth 2`、`onSurfaceVariant @ 0.6`，与歌词面板的细环同一套观感。
  - **延迟 120ms 才淡入**（`LoadingState.delay`）：本地 DB 查询通常几十毫秒，直接显示
    会让每次切页都闪一下。
  - 用在：详情页 / 我的收藏 / 日志页 / 添加歌曲面板等「局部加载」。
  - 例外：歌词面板保留自己的 22px 版本（尺寸由歌词区布局决定）。
- **骨架屏**：`lib/widgets/skeletons.dart` —— 首次加载的四个浏览页（音乐库 / 专辑 /
  歌手 / 播放列表）**保留标题栏**、内容区换成骨架：
  - `SongListSkeleton`：行高与封面尺寸跟 `ListDensity` 走；歌手列表传 `circle: true`。
  - `GridSkeleton`：与真实网格共用 `GridSize` 参数与 `CoverCard.kCaptionHeight`，
    加载完成后不会跳版式。
  - 脉冲只有一个 1.2s 的透明度呼吸（`SkeletonPulse`），**不做 shimmer 渐变**（离屏层太贵）；
    非选中 tab 由 `TickerMode` 自动停表。
  - ⚠️ 骨架里会用到 `ListDensityBuilder` / `GridSizeBuilder`：两者在
    `ServiceLocator.isReady == false` 时回落默认档（音乐库首帧就可能走这条路）。
- 回归测试：`test/loading_state_test.dart`（延迟 / 文案 / `fill: false`）、
  `test/skeletons_test.dart`（骨架与真实网格同参数、列表不可滚动）。

### 4.4 可折叠详情块（CollapsibleDetailHeader）

- 组件：`lib/widgets/detail_header.dart` 的 `CollapsibleDetailHeader`。
- **两态吸附**：展开 = `resolveDetailHeaderLayout().height`（214 / 236 / 274，标题两行也不变，封面恒为最高元素）；折叠 = **56**。只在两端之间做 220ms 动画（进 `Curves.easeOutCubic`、出 `Curves.easeInCubic`），**不跟随滚动** —— 跟随滚动会停在半折的中间态，观感差。
- **触发**：下方列表与头部共用同一个 `ScrollController`；`pixels > 12` 折叠，回到 `<= 0` 展开；动画进行中忽略滚动（否则头部高度变化引起的布局抖动会反复触发阈值）。
  - ⚠️ **折叠还要求 `maxScrollExtent > 展开高 − 折叠高`**：折叠会让出 delta 的高度给列表，可滚动距离同步减少 delta。剩余距离不够时折叠会把列表变成"滚不动"，`pixels` 被夹回 0 → 立刻满足展开条件 → 表现为**吸上去又弹回来**。短列表因此保持展开（内容本来就没多少可滚，不值得折叠）。
  - 回弹途中（`pixels > maxScrollExtent`）也不折叠。
- **折叠行 = 一个飞行块 + 一个飞行按钮**，两者都从展开位置移到折叠位置，不是"在原地淡入"：
  - 文本块（`歌手 · 年份` / `12 首歌曲 · 43 分钟`，两行都用 `bodyMedium`）从封面右侧（`40 + 封面 + 36`）飞到左缘 `40`，垂直居中于 56px；右缘止于 `宽 − kCollapsedRightPadding − 按钮宽 − 12`（`_kMetaButtonGap`），超长省略。
  - 「播放全部」全程只有一个实例，从信息文本下方飞到右缘（`宽 − kCollapsedRightPadding(20) − 按钮宽`）；展开态用的是 `kHorizontalPadding`(40)，折叠行故意更靠外。
  - 两端位置都靠**实测**：展开层保留同款文本/按钮作为不可见占位（`_metaKey` / `_buttonKey`，post-frame 测量一次），量到后由飞行块绘制。不手写位置常量，标题 1/2 行、字体缩放、按钮文案变宽都不会错位。
  - 文本块**左对齐**（`Align`/`Positioned.left`），不要用 `Center` —— 那会把整块水平居中，折叠态看起来"飘在中间"。
- **顶栏标题**：`DetailTopBar.titleOpacity`（`ValueListenable<double>`，默认 null = 恒显示）接折叠进度 —— 展开态顶栏不显示标题（大标题在下方），折叠后淡入；`ValueListenableBuilder` 只重建那一个 `Text`，整条栏不动。
- **顶栏透明**：`backgroundOpacity`（背景淡入）+ `overlayForegroundColor`（透明态图标色，可空 = 主题默认）。两个都不传 = 现在的不透明行为；播放列表 / 收藏仍是不透明顶栏。
- 已用：**专辑详情、播放列表详情、我的收藏**。歌手详情暂未接入（那边的头部方案另有安排）。
- 播放列表 / 收藏没有歌手副标题，折叠行只剩 `N 首歌曲 · 总时长` 一行，同样垂直居中。
- 回归测试：`test/detail_header_layout_test.dart`（展开 236 / 折叠 56 / 按钮贴右缘 / 中途不溢出 / 标题透明度）。

## 5. 二级页面待办

- 已用 `DetailTopBar` 完成避让（2026-08-04）：专辑/歌手/播放列表详情、我的收藏、播放列表（队列）全屏页。
- 播放页：保留其 `AppBar`，结构改为「顶部红绿灯预留 `playerTopBarTopReserve`（macOS 45）+ 下方 56 控件区」，控件固定在下方；标题字号与 `DetailTopBar` 一致（2026-08-05）。
  - **右侧「歌词 / 播放列表」胶囊**（2026-11-30）：底栏是透明 + 播放页铺了封面底片。**不描边**；选中态填充 `primaryContainer` 并叠 `bottomDropShadow(scheme)`（与卡片/封面同一套 3 条实线、`blurRadius: 0`），未选中不填充、不投影（只留图标 + hover 水波）。`DecoratedBox` 画底/影，内部 `Material(type: transparency) + InkWell` 保留水波。
- 仍待处理：歌词全屏页（`LyricsPage`，M3 `AppBar`≈56 会与红绿灯重叠）；其窄窗歌词展示方案后续另行讨论。(页面已完全重做，没有这个问题了)
- 详情页按钮回归（2026-08-05）：专辑/播放列表/我的收藏 详情的「播放全部」统一用 `PlayAllButton` 椭圆形文本按钮（▶ 播放全部），置于**详情块信息文本下方**；详情块底部**底边线**分隔列表（2026-08-25 起，弃用 Material 阴影，见 4.3）；播放列表详情的「添加歌曲/更多」放回 `DetailTopBar` actions；歌手详情用「歌曲」区块标题右侧的同一 `PlayAllButton`。收藏页 `_playAll` unused 告警已清零。

## 6. 列表行高与垂直居中（SongTile / ListItemTile）

- 组件：`lib/widgets/song_tile.dart`（歌曲行）、`lib/widgets/list_item_tile.dart`（歌手等实体行）。
- **固定行高 64**（舒适档；队列 / 专辑详情固定紧凑 48）：各页列表用
  `ListView(itemExtent: density.rowHeight)`，`IndexScrollbar` 的 `itemExtent` 也读同一个值
  —— 三者必须与 `SongTile.kRowHeight`（= `ListDensity.comfortable.rowHeight`，64）一致。
- ⚠️ **必须在 `ListTile` 上显式写 `minTileHeight: SongTile.kRowHeight`**：
  两个组件都把「副标题」放进 `title` 的 `Column` 里，`ListTile.subtitle` 恒为 null，
  于是 ListTile 始终按**单行**模式（默认行高 56）计算 `titleY`/`leadingY` 并居中。
  外层 `itemExtent` 把行高紧约束成 64 后，内容整体偏上 `(64-48)/2 = 8px`
  —— 表现为**没有 ID3（无歌手/专辑）的歌曲行内容与封面整体偏上**（2026-09-17 修复）。
- **回归测试**：`test/song_tile_layout_test.dart`（真实 `itemExtent: density.rowHeight` 列表里断言
  标题/行首槽位/封面相对行中心居中，宽度 0.5px 内）。
- 注意：`itemExtent` 是硬约束，超大字号（系统文字缩放）下行内容高于行高时仍会被挤，
  属固定行高列表的固有取舍。
- **副标题按页面收窄**（2026-12-04）：`SongTile.subtitleMode` 三档 —— `artistAndAlbum`
  （默认）、`artistOnly`、`albumOnly`。专辑详情传 `artistOnly`（页头已写专辑名，合辑里
  歌手逐行不同），歌手详情传 `albumOnly`（页头已写歌手名，专辑逐行不同）；音乐库 / 我的
  收藏 / 播放列表详情 / 播放队列保持默认。收窄后首选字段为空会回落到另一项，副标题不会
  整行消失，行高与垂直居中不受影响（`hasSubtitle` 与渲染共用同一份解析）。
  回归测试：`test/song_tile_subtitle_test.dart`。
- **列表密度两档**（2026-12-04）：`ListDensity`（`lib/core/constants/list_density.dart`）
  是行高的**唯一出处** —— 舒适 = **64** / 封面 **48** / 两行；紧凑 = 48 / 封面 32 / 单行
  「标题 · 歌手」。`SongTile` / `ListItemTile` 读调用方传入的 `density`，音乐库 /
  歌手 / 专辑详情 / 我的收藏 / 播放列表详情五个列表同时用它算 `ListView.itemExtent`
  与 `IndexScrollbar.itemExtent`（三者必须同源，见上文 72 的教训）。
  - **行高 = 8 + leading + 8**：舒适档 `8 + 48 + 8 = 64`（Flutter `ListTile` 的
    **两行 dense** 档），紧凑档 `8 + 32 + 8 = 48`。M3 spec 的两行项是 `8 + 56 + 8 = 72`，
    桌面上明显偏大（56 的正方形封面 + 两行字，行高是 macOS 音乐 App 曲目行的两倍多），
    2026-12-07 收到 dense 档。改行高时 leading 要跟着 `rowHeight − 16` 走。
  - ⚠️ **`verticalPadding` 也是行高的下界**：`ListTile` 取
    `max(rowHeight, 内容高 + 2 × verticalPadding, leading 高 + 2 × verticalPadding)`。
    舒适档试过 16 配 64 —— 实测被撑成 **70**；现在是 8，改这两项要一起看。
  - **标题与副标题之间不再额外留白**（2026-12-07 改回 M3 字号后）：1.5 / 1.43 的行高
    自带半行距，两行墨迹之间约 8pt，够用；再塞 `SizedBox` 只会把文本块从 44 顶到 46，
    贴近 48 的封面。
    ⚠️ `ListTile` 的 `visualDensity` 必须显式 `VisualDensity.standard`：macOS 默认的
    compact 会把行首块钳到 48（56 的封面被压成 56×48）、并把 `horizontalTitleGap`
    缩掉 4（16 → 12）。详见 `Pitfalls.md` C23。
  - **leading 是图片还是头像，尺寸不同**（M3 list item）：图片 **56×56**
    （`ListDensity.coverSize`，歌曲行封面）；圆形文字头像 **40×40**
    （`ListDensity.avatarSize`，歌手列表）。别让头像跟着 `coverSize` 走 —— 56 的圆圈在
    64 的行里只剩 8 的留白，看着像块色块而不是头像。紧凑档头像 32（48 行里保 8 留白，
    40 只剩 4）。骨架的圆形占位也读 `avatarSize`。
  - 紧凑档单行用 `Text.rich` 拼「标题 · 首选字段」：用 `Row` + 两个 `Flexible`
    会两边都被截断。首选字段跟 `SongSubtitleMode` 走（歌手页仍是专辑）。
  - 「封面 → 标题」恒为 **16**，就取 `ListDensity.horizontalTitleGap`，行首块不再
    额外补白（2026-12-06：原来的 +8 是在 44 的封面上补的，封面到 48、文字收紧之后
    16 正好）。
    ⚠️ 这个值**同时**决定行尾那侧的间距：Flutter 的实现是 `titleStart = leading 宽 +
    gap`、`trailing` 前也留同一个 `gap`，想只改左侧不能用它。
  - **只有两处显示序号**（2026-12-06 定）：专辑详情（`SongTile.leadingText` 内置槽，
    配 `DISC N` 分碟，轨序是内容的一部分）和播放队列（位置就是语义）。
    **播放列表详情不再显示序号** —— 它和音乐库 / 收藏 / 歌手详情一样，行首直接是封面，
    封面左缘因此从 72 落到 32，五个列表的封面列终于在同一条竖线上。
  - 内置序号槽位宽度两档都取 `ListDensity.leadingSlotWidth`（24），数字居中；
    槽宽固定所以封面 / 标题位置与位数无关。24 装得下 3 位数（bodySmall 约 20px），
    位数更多会出省略号。高度随档位缩（32 / 28）。
  - **播放列表详情的排序模式**（2026-12-06）：
    - **整行**是拖拽命中区（`ReorderableDragStartListener` 包住整行），不再只限封面；
    - 封面位换成把手：同盒同位（`coverSize` × `coverSize`）、`Icons.drag_indicator` 20、
      无底色，纯视觉提示，所以进出模式行内容不跳动，也不用给把手另开一列；
    - 过渡动画由**页面持有的 `AnimationController`**（180ms，`easeOut`）驱动封面 ↔ 把手
      交叉淡入。⚠️ 不要换成 `AnimatedSwitcher` / `AnimatedOpacity`：切模式会整体换掉
      列表（`ListView` ↔ `ReorderableListView`），行是全新 element，隐式动画只会拿到
      目标值、根本不播；显式控制器在页面层，行的 element 新旧都不影响它按当前值渲染；
    - `onTap` 必须留**非空**回调（排序模式下给空实现）：`InkWell` 的 `enabled` 只看
      `onTap` 这类回调是否为空，传 null 会把 hover 高亮和光标一起弄丢。点击不会播放
      是因为指针一按下就被拖拽识别器接管，不是靠回调为空；
    - 三点按钮用 `SongTile.menuEnabled: false` **置灰保留**，不要让它消失（行内容会突然
      变宽）。实现上 `PopupMenuButton(enabled: false)` 还要显式给 `iconColor`
      （`onSurface` 38%）—— 不给的话 PopupMenuButton 会自己给 `Icon` 上色，禁用灰不生效；
      右键菜单关掉。
  - 封面圆角按 `coverSize × 9%` 等比缩放（56 → 5.0，32 → 2.9）—— 写死 6 会让
    56 的大封面看着是方角（相对圆角从 13.6% 掉到 10.7%）。
  - 播放列表详情的行首封面也走 `density.coverSize` / `coverRadius`（紧凑 32/4.5），
    不要留写死的 40 —— 那会让带把手的行明显比别的行"胖"。
  - 封面上的播放中等化器三根柱子的宽度/间距/高度按图标尺寸派生 —— 写死 `3+1`
    会在 14 的盒子里横向溢出 1px。
  - 改密度靠**局部订阅**：列表外层包 `ListDensityBuilder`
    （`lib/widgets/list_density_builder.dart`），它监听
    `SettingsService.listDensityNotifier` 只重建该子树。**不要**指望 `MaterialApp`
    整树重建把保活页带出来 —— 那些页是 `const ArtistsPage()` 之类的 const 实例，
    会被 identical-widget 短路（`Pitfalls.md` C21）。
  - **不跟随**：设置页 `OptionRow`（固定 72）、专辑/播放列表网格（另一条轴，未做）。
  - **歌手行按密度换排法**（2026-12-05）：舒适档是「名字 / 计数」两行（与歌曲行
    同一节奏，名字也能吃满整行）；紧凑档只有一行，计数挪到行尾箭头左侧。
    不要两档都用行尾计数 —— 舒适档下中间会空出一大片，行也变得不"厚"。
  - **播放队列固定紧凑档**（`ListDensity.queue`，2026-12-04）：队列是密集操作
    列表、且行内不显示封面。行高与行组件都读同一个 `_kQueueDensity`，
    `_kQueueTileExtent`／`locateCurrent` 的 `index * extent` 偏移因此自动跟随，
    不要在那里再写死 72。
  - **专辑详情的歌曲区固定紧凑档**（`ListDensity.albumDetail`，2026-12-04）：那里
    是按碟/轨序排的曲目表、行数少，一行一首更贴近曲目表；**不**随全局密度变化。
    要改哪页的适用范围，改的是这个作用域判断，不要再加新设置项。
- **多碟标头不画线**（2026-11-29）：`Disc N` 显示为全大写 `DISC N`，`labelLarge`
  + 主色 + w700 + `letterSpacing: 1.2`，内边距 `fromLTRB(4, 16, 0, 8)`（2026-12-06
  由 15/26/0/8 收到现在这档：字号升一级、上下间距减半，标头不再比一组曲目还占地方）。
  列表行本身无线，靠字体对比（大写字标）而不是线条分组；试过的「第 2 张碟起加上方
  hairline」观感偏表格，已弃用。

### 6.1 当前播放高亮（2026-09-18）

- 高亮契约（`SongTile`）：
  - `isCurrentSong` → 底色（`selectedTileColor` = `primary` 10%）+ 标题主色加粗 +
    副标题/时长主色；
  - `isPlaying` → 封面「播放中」遮罩（变暗 + 白色跳动均衡器）与行尾
    `volume_up_rounded` / `pause_rounded`。**仅在 `isCurrentSong` 为 true 时生效**，
    调用方误传不会点亮别的行。
- ⚠️ **凡反映播放态的列表都必须订阅 `player.uiListenable`**（切歌 + 播放态 + 队列，
  不含 ~200ms 的进度）。只订 `currentSongNotifier` 时播放/暂停翻转不触发重建，行内
  图标会停在旧状态（2026-09-18 修复：专辑/歌手/收藏/播放列表详情原为此种情况，
  且 `isPlaying` 只有音乐库传了）。
- 调用点共 6 处：音乐库 / 专辑详情 / 歌手详情 / 我的收藏 / 播放列表详情 / 播放队列。
  队列用 leading 的播放箭头指示当前项，并传 `showCurrentIndicator: false` 隐藏行尾图标。
- **行内容左右都是 16**（2026-12-06）：`SongTile` / `ListItemTile` 显式传
  `contentPadding: EdgeInsetsDirectional.only(start: 16, end: 16)`。行首的 16 就是 M3 的
  `list-item.leading-space`（高亮带边缘 → leading）；行尾覆盖 Flutter 的 M3 默认
  `end 24`（与 token 的 16/16 不符，属已知偏差 flutter/flutter#141919），否则时长 / 三点
  会比行首多缩 8px。
  回归测试：`test/song_tile_layout_test.dart`「行内容左右都是 16」。
- **列表排版用 M3 token，但刻意偏离 list 角色**（2026-12-07；唯一出处
  `lib/core/constants/list_density.dart`，静态方法，两档密度共用）：
  - `titleStyle` = `titleMedium`（16 / **w500** / 字距 +0.15 / 行高 1.5）+ `onSurface`
  - `subtitleStyle` = `bodySmall`（12 / w400 / +0.4 / 1.33）+ `onSurfaceVariant`
  - `metaStyle` = `labelSmall`（11 / w500 / +0.5 / 1.45）+ `onSurfaceVariant`
  - ⚠️ **不要"改回 M3 默认"**：`ListTile` 的 M3 默认是 `bodyLarge`（16 / w400）+
    `bodyMedium`（**14** / w400），body 阶梯只隔 2pt 且同字重，1x 桌面上 16/14 看起来是
    同一个字号（2026-12-07 实机试过，副标题明显偏大）。现在的 16 : 12 = 1.33 才是桌面上
    该有的两档差，w500 让标题再多一层重量。两行文本块 40（24 + 16），封面 48。
  - **序号 / 时长这类行首行尾文字走 `metaStyle`**（= M3 的 leadingAndTrailingTextStyle）：
    11pt 才装得下 24 宽的序号槽（`leadingSlotWidth`），14 写 3 位数会溢出、被省略号截断。
  - **设置页是同一套**：`OptionRowText` 的标题读 `ListDensity.titleStyle`，副标题读
    `optionRowSubtitleStyle` → `ListDensity.subtitleStyle`（原先是手改的 `bodySmall` 11，
    已取消）。新增"标题 + 副标题"的行一律取这三个方法，别在页面里写 `textTheme.xxx`。
  - **当前播放行加粗**是另一处刻意偏离（M3 只用 `primary` 上色）—— 保留是为了在没有
    底色块的列表里也能一眼找到；要改只动 `SongTile` 的 `FontWeight.bold` 两处。
- **播放队列行抽成 `QueueRow`**（`lib/features/player/queue_row.dart`，2026-12-06）：队列
  不显示封面，行首那 24×28 的槽位轮着承担四种角色 —— 勾选框（删除模式）/ 拖拽把手
  （排序模式）/ 播放图标（当前项）/ 序号。把手外观统一用 `RowDragHandle`
  （`lib/widgets/row_drag_handle.dart`，**不带手势**：队列把槽位包进
  `ReorderableDragStartListener`，播放列表详情是整行可拖）。⚠️ `ReorderableListView`
  要求 key 落在**条目本身**（`QueueRow` 这层），见 `Pitfalls.md` C24。
- **歌曲列表左右内边距统一 16**：否则当前播放行的高亮底色条宽度不一致（歌手详情原为 24/0/8/16）。队列也是左右 16（2026-12-06 由通栏改来：通栏时高亮带比右栏面板的其它内容宽出一整条）。详情页（专辑 / 播放列表 / 我的收藏）统一用 `kDetailSongListPadding`（左 24、其余 16；2026-11-30 顶部从 4 加到 16，正在播放的高亮行不再贴着详情块底边线），其余列表（音乐库 / 歌手详情）用 `fromLTRB(kListInset, 4, kListEndInset, 16)` = 16/4/14/16。
- **高亮 / 悬停是圆角块**（2026-12-06）：`SongTile` / `ListItemTile` 给 `ListTile.shape`
  传 `RoundedRectangleBorder` + `ListDensity.highlightRadius`（**8**，= M3 `shape.corner.small`，
  也是项目里用得最多的圆角）。`shape` 同时决定
  `Ink` 的背景形状和 InkWell 的 `customBorder`，所以选中底色与悬停水波一起裁圆。
  M3 的 token（`list-item.container.shape`）本身是方角，这里是为了跟卡片观感一致而
  刻意偏离；要调整只改 `highlightRadius`，别在页面里各写一个。
- 行尾间距：播放态图标 → 时长文本 `right: 12`（原 8，读起来像一体），时长 → 更多菜单 `6`。
- **索引滚动条的手势分工**（2026-12-07）：`IndexScrollbar` 接管右侧滚动条后，三种手势
  各管一件事 —— **单击轨道空白 = 翻一屏**（`0.8 × viewportDimension`、100ms
  `easeInOut`，与框架 `RawScrollbar.handleTrackTapDown` / `ScrollAction` 的 page 步长
  逐项对齐）、**单击滑块 = 不翻页**（只抓取）、**按住拖 = 绝对值跳转**（索引条的本职；
  按在空白处时先把滑块中心对准点击处，映射用 `trackHeight − thumbHeight` 而不是整条
  轨道）。
  ⚠️ 单击必须挂 `onTapUp` 而不是 `onTapDown`：tap 与 vertical drag 在同一 arena 里互斥，
  `onTapDown` 会在每次拖动开始时先翻一屏、再跳一次。⚠️ 本组件替换掉框架滚动条后，
  框架的轨道翻页也一起没了 —— 这是 2026-12-07 才补回来的（此前只有拖动，单击完全
  无反应），改这块别再把 `onTapUp` 删掉。
  回归测试：`test/index_scrollbar_test.dart`「单击轨道」组（5 例：上翻 / 下翻 / 点滑块
  不翻 / 到底 clamp / 拖动不被翻页抢先）。
- 回归测试：`test/song_tile_current_state_test.dart`（7 例，覆盖上述契约与两种 leading）。

## 7. 外部播放操作的反馈（HUD / 控件脉冲，2026-09-18）

- **入口**：macOS 原生菜单（`menu_service.dart`）与媒体键 / 系统「正在播放」面板
  （`media_control_service.dart`）。两者都**不直接调 `PlayerService`**，统一经
  `ServiceLocator.feedback`（`PlaybackFeedbackService`）转发 —— 文案与反馈只有一份。
- **范围**：仅 音量 / 切歌 / 播放暂停 / 停止。循环模式、随机不纳入（它们在界面上的图标本身
  就是状态，再叠提示只是噪音）；「停止」只有 HUD——应用里没有停止按钮可脉冲，
  原生菜单项会自己高亮。
- **两条反馈通道**：
  - **HUD**（`lib/widgets/hud_overlay.dart`）：底部居中，距窗口底
    `HudOverlay.kBottomInset = 124`（底栏 64 + SnackBar 单行 48 + 间隙 12），
    **必须整条让开 SnackBar**；挂根 Overlay 的**第二条 entry**（比 Scaffold 晚绘制，
    天然在最上层），并 `IgnorePointer` 不吃点击。
  - **控件脉冲**（`lib/widgets/control_pulse.dart`）：播放页 `PlayerControls` 与
    底栏 `NowPlayingBar` 的对应按钮亮 180ms。**播放页没有 HUD**，脉冲是那里的
    唯一反馈。
- **播放页禁用 HUD**：`app.dart` 用 `_showBar`（false = 播放页在最上层）作 `enabled`；
  禁用期间到达的消息**就地丢弃**，否则离开播放页时会延迟弹出。
- **文案**：结果态（播放中 / 已暂停）、`下一首 · 歌名`、`上一首 · 歌名`；
  队尾 `已是最后一首`、队首 `已是第一首`、无曲 `没有播放中的歌曲`。
  判定「是否真的切了」= 索引或歌曲 id 变化 **或** 列表循环（单曲队列绕回同一首也算）。
- ⚠️ **不要用 SnackBar 做这类反馈**：它是队列式的（连按 ⌘↑ 会攒一串）、底部锚定、
  带 action 语义，定位是「通知」（播放错误、导入导出结果）。HUD 是「操作回显」，
  连续操作必须原地更新。
- 回归测试：`test/hud_service_test.dart`（4）、`test/hud_overlay_test.dart`（5）、
  `test/playback_feedback_test.dart`（8）、`test/control_pulse_test.dart`（4）。

## 8. 睡眠定时入口（PlayerBar 左侧，2026-09-19；菜单动画 2026-10-01 改为容器变换）

- **位置**：播放页底部条 `PlayerBar` 的**左侧槽位**——那是原先为「让控制按钮严格居中」
  留的与音量块等宽的占位（`_kVolumeBlockWidth = 144`），现在放定时按钮，宽度不变，
  控制按钮仍然居中。
- **控件**：`SleepTimerButton`（`lib/widgets/sleep_timer_button.dart`）——计时器图标；
  激活时图标转主题色并显示剩余时间（`M:SS`，满 1 小时 `H:MM:SS`）。
  窄窗口（`compact`）只留图标，避免和音量块抢宽度。
- **悬停/水波高亮形状必须显式给**：`InkWell` 不传 `borderRadius` 时高亮会被裁成
  方块。这里是固定高 36 + `BorderRadius.all(Radius.circular(18))` → 图标态 36×36
  正圆，显示剩余时间时自然变成胶囊。
- **菜单用容器变换弹出**（`MenuMorphRoute`，`lib/widgets/menu_morph_route.dart`）：
  面板从按钮那个矩形连续长出来（位置与尺寸 `RectTween`、圆角 `ShapeBorderTween`、
  底色 `ColorTween`），内容按终点尺寸贴着"生长方向那一角"布局，靠裁剪逐步揭示 ——
  所以内容在屏幕上是不动的。
  - **为什么不用 `PopupMenuButton`**：它的定位每帧都用当帧尺寸重算
    （`_PopupMenuRouteLayout` + `_fitInsideScreen`），菜单比按钮下方空间高时会被
    "底边钉住"、整张菜单从窗口下沿滑上来；播放条就在窗口最底部，必然触发这条分支
    （见 `docs/Pitfalls.md` §C7）。
  - **为什么不用 `package:animations` 的 `OpenContainer`**：它的终点矩形写死是全屏
    （`_rectTween.end = Offset.zero & navSize`），只适合"小控件 → 整页"。
  - 面板高度是**算出来的**（行高 × 行数 + 分隔线 + 内边距），所以条目用固定行高；
    矮窗口下面板会被屏幕高度钳制，内容自己滚动。
  - 面板宽度**按最宽的一行实测**（`TextPainter` + `textScaler`，夹在 200–320）——
    终点矩形必须在打开前算出来，宽度写死会被「取消定时（1:30:00）」顶破；条目
    文字另有 `ellipsis` 兜底，极端字号下也不会出现溢出条纹。文案只有 `_entries`
    一份，渲染与实测共用，不会走样。
  - **勾选位是按行留的**，不是整面板留（见 §11）：可勾选行左边 24px，预设行与
    「取消定时」从内边距直接开始，不随“当前有没有勾选”左右漂移。
  - **预设只有 5 档（15/30/45/60/90）**：面板高 = 行数 × 48 + 分隔线 + 内边距，
    7 档加上激活态的「取消定时」是 512px，而最小窗口（520 高）扣掉红绿灯与播放
    条只剩 ≈450px —— 放不下就会被屏幕钳制、内部滚起来。原生菜单栏入口不受高度
    限制，仍保留 5/10。
- **其余弹出菜单的动画统一走 `kPopupMenuAnimationStyle`**
  （`lib/core/constants/motion.dart`，`curve: Curves.easeOutCubic`）：`PopupMenuThemeData`
  **没有** `popUpAnimationStyle` 字段，主题里设不了，只能每个入口自己传。默认
  `Curves.linear` 下"值 = 真实时间比例"，尾段那 1/3 时长只跑最后几个百分点的值、
  几乎看不见，观感是"框先淡实、内容再慢慢往外蹦"；换成 ease-out 后进度整体前移
  （最后一条约 267ms → 约 156ms），**总时长仍是框架默认的 300ms**。
  ⚠️ 不要再退回 `linear`（2026-09-19 曾因"想提速"把它改成 140ms，方向反了）。
- **菜单**：15/30/45/60/90 分钟（app 内 5 档，理由见上）→ 分隔线 →
  「播完当前曲目」「播完当前播放列表」（这两行可勾选，左边留勾选位）→ 激活时再
  加「取消定时（剩余 M:SS）」（普通行，不吃缩进）。勾选项是自绘行（未勾选时画
  透明 `check` 占位 + 文案），不再用 `CheckedPopupMenuItem`。
- **到点反馈走 SnackBar，不走 HUD**：`SleepTimerService.notice` →
  `app.dart` 的 `_PlayerNoticeConsumer`（与播放错误同一个消费器）。
  理由见 §7——播放页禁用 HUD，而睡眠定时最常见的到点场景恰恰是"用户已经睡了、
  任意页面都可能"，只在播放条上留下状态变化是不够的。
- 逻辑分层：`SleepTimerService` 不依赖 `ServiceLocator`（只依赖 `PlayerService`），
  入口按钮与提示都是它的视图；回归测试 `test/sleep_timer_test.dart`。
- **macOS 菜单栏入口**：播放 ›「睡眠定时」子菜单（`AppDelegate.swift`
  `sleepTimerSubmenuItem()`）——5/10/15/30/45/60/90 分钟（比 app 内那份多 5/10：
  菜单栏没有高度限制）+ 播完当前曲目 +
  播完当前播放列表 + 取消定时。⚠️ 预设列表与 `SleepTimerButton.presets` 是**两处
  各一份**（原生读不到 Dart 常量），改一处要记得改另一处。
  - 勾选/使能靠 `MenuService` 推送的 `sleepTimerMode`（off/duration/endOfTrack/
    endOfQueue）+ `sleepTimerMinutes`（**当初设定**的分钟数，来自
    `SleepTimerState.requested`）；倒计时每秒都在变但这两个字段不变，所以不会每秒
    推一次通道。「取消定时」只在有定时时可点。
  - 动作经 `PlaybackFeedbackService`（外部操作统一出口）执行 + 发 HUD 回显：
    非播放页没有那个定时按钮，HUD 是唯一反馈。
- **设置项**：设置 › 播放设置 ›「睡眠定时先播完当前曲」（`sleepTimerFinishCurrentTrack`，
  默认关）。它把**倒计时**到点的行为从"立即淡出暂停"改成"转入 `endOfTrack`、等这一首
  播完再停"；真值经回调注入（`SleepTimerService.waitForTrackEnd`）现读，改完立即生效。
  这两种到点各弹一条 SnackBar：切换等待时 `睡眠定时到点，播完当前曲目后停止`，
  真正停下时 `睡眠定时结束，已停止播放` / `睡眠定时结束，已暂停`（前一条也为了
  解释"倒计时为什么突然消失"）。

## 9. 列表行 leading 图标着色（2026-09-21）

- **`ListTile` 的 leading / trailing 图标不用手动上色**：M3 会把整行内容包进
  `IconTheme`（`iconColor = colorScheme.onSurfaceVariant`，见 `list_tile.dart` 的
  `_LisTileDefaultsM3`），裸 `Icon` 自动跟着主题走中性灰。
- ⚠️ **自拼 `Row` 里的裸 `Icon` 拿不到这层注入**，会退回 `ThemeData.iconTheme` 的
  默认值——那是 **M2 遗留的固定纯黑 / 纯白**（`kDefaultIconDarkColor` /
  `kDefaultIconLightColor`），既不跟随明暗也不跟随主题色，肉眼比邻行图标更黑 / 更白。
  **必须显式 `color: theme.colorScheme.onSurfaceVariant`**（同类写法：
  `library_page.dart` 排序菜单的 `PopupMenuButton.iconColor`、
  `playlist_page.dart` / `playlist_detail_page.dart`）。
- **「不染色」的含义是不跟随 accent 色，不是不设颜色**——`onSurfaceVariant` 本身就是
  中性灰。已按此法修：设置 › 外观的「主题模式」（太阳 / 月亮，仍随明暗切换图标）
  与「主题色」（`palette_outlined`）两行。2026-10-26 起这两行改用 `OptionRow`，
  着色由组件统一注入（见 §14），但在别处自拼 `Row` 时仍须照本条手写 `color`。
- 回归测试：`test/settings_leading_icon_color_test.dart`（2 例，明暗各一）——用
  `Icon.color ?? IconTheme.of(context).color` 取实际渲染色，与同页 `ListTile`
  leading 图标（`Icons.replay_rounded`）对比，日后新增自拼行忘上色会直接失败。

## 10. 键盘操作与焦点（2026-09-23）

- **Tab 可进入键盘导航，Esc 退出**。实现：`FocusManager.instance.addLateKeyEventHandler`
  注册 `handleKeyboardFocusKeyEvent`（`lib/core/utils/keyboard_focus.dart`），在 `app.dart`
  的 `_AppState` 里挂载 / 卸载。
  - ⚠️ **不要用根级 `Shortcuts` 做键盘兜底**：它会抢在 `WidgetsApp` 默认映射之前，导致
    对话框的 Esc 失效（见 `Pitfalls.md` C6）。late handler 只在「没人处理该键」时运行，
    对话框 / 弹层菜单 / `ToolbarSearchField` 的 Esc 全部优先。
  - 「是否处于键盘导航」一律用 `hasKeyboardFocus`（`primaryFocus` 非空**且不是**
    `FocusScopeNode`）——路由 Scope 常驻持焦点，不能用「非空」简化。
- **点空白处也退出**：`app.dart` 根 Scaffold body 外包
  `GestureDetector(behavior: HitTestBehavior.translucent, onTap: 取消焦点)`。行为含义：
  只有「真的没东西可点」时才触发（按钮 / 列表行 / 弹层菜单的手势在内层，赢下竞技场）。
  ⚠️ 已知局限：Flutter 点击**不转移焦点**（`InkWell` 点击不请求焦点），点另一个控件后
  旧焦点环仍会留着 —— 用 Esc 或点空白退出。
- **裸空格的归属**（仅 macOS 原生菜单参与）：无聚焦控件 = 播放 / 暂停（Apple Music 习惯）；
  有控件聚焦 = 激活该控件（与 `Enter` 一致）。实现：`MenuService` 把 `hasKeyboardFocus`
  与其它菜单状态一起推给原生，`AppDelegate.applyMenuItemState` 的 `playPause` 分支据此
  禁用裸空格键等价。新增「全局无修饰键快捷键」时必须一并考虑这条归属规则。
- 回归测试：`test/keyboard_focus_test.dart`（4 例）。

### 10.1 「返回」的输入（2026-10-22）

- **入口**：鼠标「后退」侧键（`PointerDownEvent.buttons` 的 `kBackMouseButton`，
  0x08）/ 硬件浏览器后退键 / ⌘`[` —— 统一走
  `lib/core/navigation/back_navigation.dart` 的 `BackNavigationHandler`
  （根 `Listener` + `addLateKeyEventHandler`，和 Esc 同一个理由：不抢输入控件）。
- **菜单入口**（2026-12-05）：macOS「前往 › 返回」⌘`[`，与 Finder 的 Go › Back
  同一位置与语义。**不可退时置灰** —— `CanGoBackObserver`（`route_observer.dart`）
  在每次 push / pop / 弹层变化时把 `navigator.canPop()` 推给 `MenuService`
  （`setCanGoBack` → 同一个 `updateMenuState` 通道）。有菜单项后 ⌘`[` 由原生先吃掉，
  `BackNavigationHandler` 自动降级为非 macOS / 通道缺失时的兜底。
- **行为**：`popTopRoute` —— 弹掉最上层路由。对话框 / 右键菜单 / BottomSheet 也在
  同一条 Navigator 上，所以它们同样算“一层”，会先被关掉。回到 Shell 时**什么都不做**
  （不切 tab、不退出应用）。
- **不做「前进」**：Navigator 没有前进历史（pop 掉的 route 实例不能复用），要做得
  自己维护页面工厂 + 状态快照。前进键直接忽略，不弹提示。
- **remap 工具的合成手势：不支持**。`SensibleSideButtons` 这类工具把侧键换成
  **合成的 swipe 手势**（不是按键、也不是滚轮），Flutter 引擎不会把它转成 Dart
  事件。要支持得在 Runner 里加原生 `NSEvent` 监听，成本与收益不成比例，**本轮
  不做**。需要侧键时：关掉这类工具（原始按钮那条路可用），或让工具改发 ⌘`[`。
  机制与探针见 `Pitfalls.md` B9。
- ⚠️ **不认 ⌘← / ⌘→**：macOS 菜单里它们是上一首 / 下一首。
- 回归测试：`test/back_navigation_test.dart`（5 例：三种按键判定、侧键弹一层、
  ⌘`[` 弹一层、主键点击不算、在主界面时无动作）。

### 10.2 ⌘F 聚焦当前 tab 的搜索（2026-12-05）

- **入口**：⌘F（macOS）/ Ctrl+F（其他平台），以及 macOS 菜单「编辑 › 查找…」。
  判定在 `lib/core/navigation/search_shortcut.dart`（`isSearchShortcut`），
  由 `app.dart` 注册为 **late** key handler —— 与 Esc / 返回同一套理由：页面级
  `Shortcuts` 在焦点停在路由 `FocusScopeNode` 上时收不到键。
- **只在 Shell 在栈顶时生效**：`shouldHandleSearchShortcut(nav)` 就是
  `!nav.canPop()`。详情页 / 播放页 / 对话框 / 弹出菜单 / BottomSheet 都算一层，
  一律静默忽略（那些页面没有搜索框）。
- **分发**：`ShellAction.focusSearch` 经 `ShellController.request` 广播。广播会到
  达**所有**保活页面，各页必须自己比对 `controller.tab.value` 后才响应，否则切到
  别的 tab 也会被点亮搜索。响应范围：音乐库 / 专辑 / 歌手 / 播放列表；设置页无搜索框。
- **已在搜索态再按 ⌘F**：聚焦并**全选**已有查询（macOS 惯例），不退出搜索。
  实现是 `ToolbarSearchFieldState.focusAndSelectAll()`，页面用
  `GlobalKey<ToolbarSearchFieldState>` 调用。折叠动画途中按 ⌘F 会复位 `_closing`，
  搜索框不会被撤掉。
- **原生菜单**：`AppDelegate.editMenuItem()` 的「查找…」项 `target = self` →
  `menuAction("find")` → `MenuService.find` → 同一个分发函数。有菜单项时它会先吃掉
  ⌘F，Dart late handler 自动成为非 macOS / 通道缺失时的兜底，两者不重复触发。
- ⚠️ 专辑 / 歌手页的 widget 在 `ShellPage` 里被**缓存成同一个实例**（`late final`），
  这样传 controller 不会破坏 `Pitfalls.md` C21 的 identical-widget 短路。音乐库页的
  `isInitialized` 会变，不能这样缓存。
- 回归测试：`test/search_shortcut_test.dart`（组合键判定、⌘F 只计数一次、栈顶守卫）、
  `test/toolbar_search_field_test.dart`（聚焦 + 全选、折叠途中复用不关闭）。

### 10.3 ⌘1…⌘5 切换 tab（2026-12-05）

- **入口**：⌘1…⌘5（macOS）/ Ctrl+1…5（其他平台），以及 macOS「前往」菜单的五个项。
  判定在 `lib/core/navigation/tab_shortcut.dart`（`tabIndexFromKeyEvent`），与 ⌘F
  同一个 late handler 机制。只认主键盘数字行、只认不带 Shift/Alt 的组合；⌘6…⌘9
  与小键盘数字不匹配（不吞键）。
- **菜单名为什么是「前往」**：`View` 的官方译名是「显示」，但本项目这些项是**位置
  跳转**（进某个分区 / 播放页），更接近 Finder 的「前往」；`goMenuItem()` 放在
  「编辑」之后、「窗口」之前。要改回 View 只需改 `menu.go` 的文案与函数名。
  菜单内容：返回（⌘`[`）→ 分隔线 → 正在播放（⌘0）→ 分隔线 → 音乐库…设置
  （⌘1…⌘5）。「显示」（View，列表密度 / 网格大小）与「前往」并列、位于其前 ——
  Finder 的 View + Go 组合：显示管「怎么看」，前往管「去哪」。
- **顺序**：序号 = `NavigationItem.values` 的下标（音乐库/专辑/歌手/播放列表/设置）。
  Dart 侧自动跟随枚举；**原生「前往」菜单的项与 `AppDelegate.tabOrder` 要手动同步**，
  与睡眠定时预设同样的「两处各一份」问题。
- **三条跳转路径**（`app.dart` 的 `_switchTab`）：
  0. **先**写 `tab.value`（再处理路由）—— 播放页收回 / 详情页退回时露出来的就是
     目标 tab；
  1. 播放页开着（`!_showBar.value`）→ 走 `_retractPlayer()`（从 `_openFromPlayer`
     提取的收回段，反向动画 + 超时兜底），不瞬移；
  2. 详情页 / 对话框 / 弹层菜单（`nav.canPop()`）→ `popUntil(isFirst)` 退回 Shell；
  3. 已在 Shell → 什么都不用做（第 0 步已切完）。
- **菜单打勾**：`MenuService.setActiveTab(NavigationItem.name)` 随 `ShellController.tab`
  变化推送，`applyMenuItemState` 按 `tag` 对 `tabOrder` 比对打勾。它在同一个去重快照里
  （`activeTab` 字段），不会让播放进度 tick 多推通道。
- ⚠️ 与原生的双路径：有菜单项时原生先吃掉按键（菜单会闪），Dart late handler 只是
  非 macOS / 通道缺失时的兜底，不会双触发。
- 回归测试：`test/tab_shortcut_test.dart`（数字映射、修饰键过滤、⌘6…⌘9/小键盘不吞、
  ⌘0 与切 tab 互不干扰、枚举顺序与原生菜单一致）。

### 10.4 ⌘0 打开「正在播放」（2026-12-05）

- **入口**：⌘0（macOS）/ Ctrl+0（其他平台），以及「前往」菜单第一项「正在播放」
  （分隔线之上，与 ⌘1…⌘5 同一族 —— 「0 号页面」；「播放」菜单只留播放控制）。
  判定是 `tab_shortcut.dart` 的 `isNowPlayingShortcut`（与 ⌘1…⌘5 共用同一套
  「平台修饰键 + 数字行、拒绝 Shift/Alt」规则）。
- **行为**：直接调 `_openPlayer()` —— 与点迷你底栏完全同一条路（含展开动画、底栏
  先淡出、播放页已开时自动 no-op）。从详情页按也正常打开；对话框/弹层开着时会
  盖在上面，收回后弹层还在。
- **为什么选 ⌘0**：与 ⌘1…⌘5 同一族（「0 号页面 = 正在播放」），无系统/文本编辑冲突；
  ⌘P 会与通用的「打印」约定打架。
- 回归测试：`test/tab_shortcut_test.dart`（⌘0 命中、⇧⌘0 不命中、与切 tab 互不干扰）。

## 11. 容器变换菜单（2026-10-01）

「浮层菜单从触发它的控件里长出来」这一套现在有两处用：播放条左侧的**睡眠定时**
入口、播放列表卡片的**三点 / 长按**菜单。都走 `lib/widgets/menu_morph_route.dart`
（自写的 `MenuMorphRoute`，Material Motion 的 container transform）。

- **不要再退回 `PopupMenuButton` / `showMenu`**：
  `_PopupMenuRouteLayout` 每帧用*当前*面板尺寸重算位置，菜单比按钮下方空间高时
  会被「底边钉住」、整张菜单从窗口下沿滑上来（播放条就在窗口最底部，必然命中
  这条分支）。机理见 `Pitfalls.md` C7。
- **面板的行样式与尺寸只此一份**：`lib/widgets/morph_menu.dart` 的
  `MorphMenuPanel` + `MorphMenuEntry` + `heightFor` / `widthFor` /
  `widthForAnchor`。新增菜单时复用，不要另写一份行布局。
- **宽高必须在打开之前算准**（终点矩形是算的，不能先布局再定位）：
  - 高度 = 行数 × `kMorphMenuRowHeight` + 分隔线数 × `kMorphMenuDividerHeight`
    + 上下内边距 —— 用 `heightFor`。
  - 宽度二选一：
    - **锚点自己有宽度**（网格里的卡片）→ `widthForAnchor`：面板与锚点严丝合缝，
      看着就是那个控件自己翻开的；下限是实测内容宽度，免得行里出现省略号。
    - **锚点很小**（播放条上 36px 的按钮）→ `widthFor`：按**最宽一行实测**
      （`TextPainter` + `textScaler`）+ 两侧内边距，夹进 200–320。
  - ⚠️ **不要写死宽度**：硬编码 228px 曾被「取消定时（1:30:00）」顶出 21px 的
    溢出条纹；行内 `Text` 的 `ellipsis` 只是兜底，不是解法。
- **勾选位是按行留的，不是整面板留**：`MorphMenuEntry.checkable(...)` 的行左边
  留「勾选框 + 间距」24px（未勾选时画透明图标占位，文字不跳），`MorphMenuEntry(...)`
  的普通行从内边距开始 —— 好处有两处：预设行与「取消定时」不随“当前有没有勾选”
  左右漂移；播放列表卡片（没有可勾选行）完全不吃缩进。
  ⚠️ 宽度要**按两组分别量、取大**：只按“最宽一行 + 24”算，会在“勾选行文案更长”
  的菜单里把文字挤成省略号。
- **条目顺序按误操作风险排**：面板从卡片长出来、光标常压在最下面一行（三点按钮
  在卡片右下角），所以「删除」放最远的一行、最常用的「播放」放最下面。
- **锚点取触发控件自己的 `RenderBox`**：
  - `anchorRect = overlayBox.globalToLocal(box.localToGlobal(Offset.zero)) & box.size`。
  - 播放列表卡片的**三点按钮与长按共用同一个菜单**，两者都锚定**整张卡片**
    （不是那 20×20 的图标），所以两处动画完全一样；`trailing` 内的点击不会触发
    卡片的 `onTap`（内层手势赢下竞技场）。
  - 起点形状 / 底色传 `anchorShape` / `anchorColor`：卡片用 `surfaceContainerLow`
    + r12（与 `CardSurface` 的默认一致），面板一律 `kMorphMenuRadius`（r12）。
- **生长方向可以指定**（`MenuMorphRoute.grow`）：`auto`（默认，下方装不下才向上）、
  `up`（底边钉在锚点底边、高度往上填开）、`down`。首选方向装不下、另一个方向装
  得下时会翻过去，避免“勉强挤进去 + 内部滚动”。
  - ⚠️ **向上生长必须扣顶部安全区**（`layoutConfig.menuTopInset`，macOS 52 =
    红绿灯那一栏）：不扣的话面板装不下时顶边会被钳到 y=8，正好钻进原生红绿灯
    底下（macOS 标题栏透明、Flutter 视图铺满整窗）。护栏：
    `test/menu_morph_route_test.dart`。
- **锚点可以不是控件本身，而是“收窄后的动画起点”**：播放列表卡片（≈229 高）与
  面板（208 高）几乎一样大，直接拿整张卡片当起点，整段动画只剩底边往上收 +
  淡入，看着像“卡片塌下来”。现在传的是**贴在卡片底边的一条 12px 窄边** +
  `grow: up`，读出来是“从卡片底部向上填充”，卡片上半截（封面）还露着。
- 回归测试：`test/morph_menu_test.dart`（8 例：尺寸自洽、分隔线、回传值、勾选位
  按行、宽度两组取大、长文案不溢出、宽度夹取、锚点宽度）、
  `test/menu_morph_route_test.dart`（4 例：向上/向下/翻转/顶部安全区）与
  `test/sleep_timer_test.dart`（15 例）。

## 12. 鼠标右键（次级点击）菜单（2026-10-01）

桌面端的右键菜单走 `lib/widgets/context_menu.dart`。**走哪套看控件形态，不看
「右键」这个手势 —— 目标是「右键弹出来的东西和左键点那个按钮弹出来的长得一样」**：

| 控件 | 右键菜单 | 位置 |
|---|---|---|
| 歌曲行（有行内三点按钮） | 直接调那个 `PopupMenuButton` 的 `showButtonMenu()` | 标题三点按钮处 |
| 行状条目（队列行 / 歌手行 / 「我的收藏」条） | `showRowMenu` → **标准弹出菜单** `showMenu` | `rowMenuSlot`：行右内缘往左一个按钮位（16+40）、垂直居中 |
| 网格卡片（专辑 / 播放列表） | `showCardMenu` → 容器变换（§11 那套） | 贴卡片底边的 12px 窄条 + `grow: up` |

容器变换那一套的进场 / 退场从 `MenuMorphRoute` 的默认 320 / 220 调到了
**240 / 180**（只在 [showCardMenu] 里，睡眠定时入口仍用默认值）：卡片长成面板
不需要那么久，320ms 读起来是「慢」。

- **为什么行状条目不用容器变换**：那里没有「按钮那个小矩形要长成面板」的叙事，
  容器变换的进场（默认 320ms + 内容延后淡入）看起来比标准菜单慢一大截；而且
  同一条队列行的左键弹菜单（如果有）也应该与右键一致。`showRowMenu` 的锚点算法
  与 `PopupMenuButton` 内部完全相同（`Rect.fromRect(按钮矩形, overlay)`），
  所以同一个位置用右键与用鼠标点三点，弹出来的一模一样。
- **条目类型跟着走**：行状条目用 `PopupMenuEntry`（与 `SongTile.menuBuilder`
  同类型，可以直接复用 `song_actions.dart` 那套菜单项工厂）；
  容器变换菜单用 `MorphMenuEntry`。
- **条目内容不为了右键另立一份**：有现成菜单的（播放列表卡片、歌曲行）原样复用；
  新写的（专辑卡片、歌手行、队列行、我的收藏条）按「点击行/卡片本身已经做过的
  事不重复列」裁 —— 点行就是播放/进详情，所以右键里不再放「播放」「打开详情」。
- **排序 / 删除模式下关掉右键**：那些模式里行上的手势已经是拖拽 / 勾选。
  `SongTile.contextMenuEnabled: false`（播放列表详情 `!_reorderMode`）、队列行
  传 `!_deleteMode && !_reorderMode`。
- 网格卡片的三点在桌面悬停时才出现（封面右下角），显隐规则见 §20；专辑卡片
  因此补了长按入口，触屏仍能开菜单。
- 锚点由组件自己的 `onSecondaryTap` 回调交给调用方（`CardSurface` / `CoverCard` /
  `SongTile` / `ListItemTile` 都带），**必须现取** —— 网格/列表滚过之后控件位置
  就变了。`overlayRectOf` 对拿不到 `RenderBox` 的 context（Sliver 的 `itemBuilder`）
  **安静返回 null**，调用方不弹菜单即可 —— 别再写 `as RenderBox?` 强转，那个会
  抛类型错。
- 回归测试：`test/context_menu_test.dart`（5 例：槽位几何、锚点换算、Sliver
  返回 null、行菜单是标准弹出菜单、卡片菜单是容器变换，两者都回传值）、
  `test/song_tile_context_menu_test.dart`（3 例：有菜单→打开同一个、无菜单→回调
  给行 context、都没有→无事发生）。

## 13. 歌词显示设置页预览（2026-10-22）

- 入口：设置 › 外观 › 歌词显示（`lib/features/settings/lyrics_settings_page.dart`），
  以及播放页歌词工具栏的 `tune_rounded` 按钮；从播放页进入后返回，播放页必须重新同步设置并立即应用。
- 设置 › 外观的卡片顺序固定为：主题模式 → 主题色 → **网格大小** → **列表密度** →
  歌词显示 → 底栏播放进度填充（2026-12-05 把网格大小提到列表密度之前，用户指定）。
- 切歌时歌词区必须先清空旧文档并进入 loading；等 `PlayerService.loadedSongNotifier`
  指向当前曲后，再重新挂上 progress source 并 `loadDocument`。不能把
  `currentSongNotifier` 当成“新曲已加载”信号，否则旧歌词会挂在新歌下面，且
  `loadDocument` 可能沿用上一首的最后位置。
- App 从后台恢复时 `LyricsViewModel` 必须对账当前曲与 document 所属曲目；`LyricsView`
  用 document 作为 `LyricView` 的 key，并在 resume 时重建一次，避免后台漏帧后
  沿用旧的 view session。
- **宽屏（≥ 780）**：左侧实时循环预览，右侧独立滚动的设置列表；
  **窄屏不显示预览**，只保留设置项（`LayoutBuilder` 断点见页面内 `_kPreviewBreakpoint`）。
- 预览用独立 `LyricController` + 页面 `Ticker` 驱动的假进度源，循环内置示例歌词，
  不碰真实播放器；设置变化只重建 preset 或 `loadDocument`（保留播放位置）。
- 播放页与预览共用 `lib/core/utils/lyric_preset.dart` 的 `buildLyricPreset`，
  新增歌词样式/动效参数只改这一处，避免两边观感走样。
- ⚠️ 预览会持续排帧，**相关 widget 测试不能用 `pumpAndSettle()`**，改用固定
  `pump(Duration)`；`LyricView` 是 Canvas 渲染，断言走 `controller.document` / `preset`，
  不要用 `find.text` 找歌词内容。

## 14. 设置行组件（OptionRow，2026-10-26）

- 组件：`lib/features/settings/widgets/option_row.dart`
  - `OptionRow`：「leading 图标 + 标题/副标题 + 右槽」的三段式行；
  - `OptionRowText`：标题 + 副标题文本块（ListTile 行的 `title` 也用它）；
  - `ShrinkableTrailing`：右槽「宽度上限 + 等比缩小」（分段按钮用）；
  - `optionRowSubtitleStyle`：副标题样式，直接转调 `ListDensity.subtitleStyle`
    （`bodySmall` 12 + `onSurfaceVariant`），**不要再手写字号**。
- **何时用 `OptionRow`**：右槽是分段按钮、横向色板等「要占剩余宽度」的控件时。
  `ListTile.trailing` 只按内容固有宽度摆放，装不下这类弹性控件。
  **其余设置行继续用 `ListTile`**（M3 默认的内边距、icon 注入、水波 / hover / 焦点
  白送），但：
  - `title` 传 `OptionRowText`，不要在页面里再抄一份标题/副标题排版；
  - 必须写 `minTileHeight: OptionRow.kHeight`（72），否则 ListTile 自然高度是 71，
    与 `OptionRow` 差 1px。
- **`OptionRow` 固化的三条默认值**（每条都对应一次踩过的坑）：
  1. 内边距 `start: 16, end: 24` —— M3 `ListTile` 就是**非对称**的
     （`_LisTileDefaultsM3` = `EdgeInsetsDirectional.only(start: 16, end: 24)`）；
     自拼行写成 `symmetric(horizontal: 16)` 会让右缘比所有 ListTile 行凸出 8px。
  2. leading 图标自动 `onSurfaceVariant` —— 自拼 `Row` 里的裸 `Icon` 拿不到
     ListTile 注入的 `IconTheme`，会退回 M2 的固定纯黑 / 纯白（见 §9）。
  3. 行高固定 72（与列表行 `SongTile.kRowHeight` 一致）。
- **右槽契约**：`trailing` 右对齐，**优先拿自己的固有宽度**，剩下的留给文字区；
  右槽可用上限 = `行内宽度 - 48（图标 24 + 间距 24）- kMinTextWidth（160）`。
  - 需要「放不下时等比缩小」→ 套 `ShrinkableTrailing`（**默认不设宽度上限**；
    别再硬写 360 —— 英文三按钮固有宽度就有 ~450，写死会让整个按钮连同字号
    缩到 ~0.8，2026-10-26 修的就是这个）；
  - 需要按可用宽度自适应（主题色圆点大小）→ 直接在 `trailing` 里用 `LayoutBuilder`
    读 `constraints.maxWidth`（拿到的是「分给右槽的宽度」；注意
    `ShrinkableTrailing` 内部的 `FittedBox` 会给子级无界约束，这类自适应控件
    **不能**套它）。
- ⚠️ 不要把右槽改成 `Flexible`/`Expanded`：那是按「剩余宽度的份额」平分，
  中英文标签宽度差很多，宽窗口下英文也会被缩一号（曾用 1:1 平分 + 360 上限，
  英文胶囊按钮文字只有 ~11px）。
- ⚠️ 也不要把右槽塞进裸 `Flexible` 或自己再拼一层 `Row`：`Flexible` 只给「剩余
  宽度的份额」且默认左对齐，控件会贴份额左缘、右侧留一大块空白。
- **整行可点**：凡是能点出结果的行（进二级页 / 开关 / 弹菜单），点击区必须是整行：
  `ListTile.onTap`，或把 `PopupMenuButton` 包在 `ListTile` 外层
  （`PopupMenuButton(child: ListTile(...))`，同歌词页「行间过渡」行）。
  ⚠️ 把 `PopupMenuButton` 塞进 `trailing` 会让行体变成死的，只剩右侧一点点可点
  （「语言」行 2026-10-26 已改成整行）。写盘类动作在 setter 里
  `if (!ServiceLocator.isReady) return;` 守卫，不要用 `enabled` 把控件关掉。
- 回归测试：`test/option_row_test.dart`（行高 / 内边距 / 右缘 / 右槽优先 /
  文字区保底 / 文案样式）、`test/settings_theme_segment_size_test.dart`（英文宽窗口下
  分段按钮不被缩小）、`test/settings_appearance_alignment_test.dart` 与
  `test/lyrics_settings_alignment_test.dart`（分段按钮与 ListTile 行 trailing 同处
  一条内缘，0.5px 内）。

## 15. 播放页信息卡封面尺寸（2026-10-26）

- **唯一出处**：`lib/widgets/song_info_card.dart` 的
  `resolveSongInfoCardLayout(contentWidth, contentHeight)`。卡片与
  `player_page.dart` 都调它；**禁止**在页面里再单独估算封面或文本区高度
  （旧页面里的 `0.8` / `156` 估算已删，页面注释也不再写“与内部一致”）。
- 输入是**扣除页面内边距后**的内容区：宽版 `(卡宽 − 80, 高 − 48)`，
  窄版 `(窗宽 − 64, 高 − 48)`。
- **纵排**：宽度主导尺寸 = `min(内容宽, max(内容宽 × 0.8, 380))`；高度不足时
  从该值向下收缩到**纵排下限**，再低才切横排。下限分两套：
  **宽版 240**（`kWideInfoMinVerticalCover`，信息卡在左栏）、
  **窄版 380**（`kNarrowInfoMinVerticalCover`，信息卡占满窗口）。
  172 = 间距 32 + 标题 2 行 64 + 4 + 操作行 48 + 4 + 信息行 20（编码胶囊比纯文字
  高 4；改文本区结构时要同步这个常量）。
- **“宽度基准”和“纵排下限”是不同概念**（2026-11-30 拆开）：`kSongInfoMinCover`(380)
  只决定**宽裕时封面别比它小**；能不能保持竖排看的是各自的纵排下限。以前三者共用
  一个 380，导致「500 宽信息列 + 矮窗口」明明放得下竖排（只是封面小一点），却掉进
  168 小封面的横排。
- **为什么宽窄不同**：宽版信息列宽度固定（`max(500, 窗口 × 0.4)`），矮窗口下按 380
  直接切换太激进；窄版卡片是整窗居中的，封面低于 380 会显得很迷你，沿用原值。
- **上限撤掉、380 保留**：不设上限（1920 窗 → 550，2560 窗 → 755）。2026-10-26
  曾把宽度基准降到 260、上限压到 640，视觉上比原来小了一号，已撤回 —— 那次改的是
  **宽度基准**，和纵排下限不是一回事。
- **横排**：`min(内容宽 × 0.4, max(内容高, 120))`；下限 120，极矮窗交给外层滚动。
- **迷你条**：固定 48。
- 尺寸一律 `floor` 取整，避免半像素导致封面/文字边缘发虚。
- **纵/横切换阈值（内容高）**：宽版 **412**（240 + 172）、窄版 **552**（380 + 172）。
  窄窗/矮窗宁可切横排，也不要挤成「小封面 + 文字贴着播放条」的纵排（906 × 451
  这类窗口的实际内容高只有 200 出头，仍是横排；2026-10-26 的反馈场景不变）。
- 封面可点：有 `albumId` 或专辑名时点击封面打开专辑；无专辑信息时保持不可点
  （避免点了没反应）。悬停时封面轻微放大 3%（160ms）；叠色在亮色封面上不够
  明显，且封面是不透明图片、`InkWell` 水波会被盖住。
- **封面底部投影**（2026-11-30）：`DecoratedBox` 套 `bottomDropShadow(scheme)` ——
  与卡片/底栏同一套 3 条 `blurRadius: 0` 实线，圆角跟随封面，悬停放大时一起走。
- **文件信息行**（2026-11-30）：编码（`M4A (ALAC)` 这类）包成**浅填充胶囊**靠左
  （`onSurface` @0.07 的薄底、圆角 999、无描边、水平 8 / 垂直 2；**不要用
  `surfaceContainer*` 填充**，浅色主题下和底片几乎同色；字色 `onSurfaceVariant`
  @0.7，比正文淡）；采样率 / 位深以 ` | ` 连接、靠右、超长省略。
  任一侧为空时自动退化，两侧都空则整行不占高度。
- **歌手 · 专辑**（2026-11-30）：歌手最多占一半宽，剩余**全部**给专辑 —— 专辑能一路
  延伸到 like / more 之前；平分时短歌手会白留半行（专辑被提前截断）。链接用
  `Align` 只按文字宽度绘制，悬停底色不会铺满整段。
- 回归测试：`test/song_info_card_layout_test.dart`（形态 / 大窗不封顶 / 高度收缩 /
  横排钳制 / 取整 / 点封面打开专辑 / 悬停放大 / 编码胶囊与右侧规格）。

## 16. 歌词滚动条（2026-10-26）

- **只在鼠标位于歌词卡片上（含工具栏）时显示**。播放跟唱每次换行都会程序化
  滚动，默认 `Scrollbar` 会跟着淡入淡出，表现为“每换一行闪一下”。
- 实现：`lib/widgets/hover_scrollbar_area.dart` 的 `HoverScrollbarArea`
  （`ScrollConfiguration` + `MaterialScrollBehavior` 子类，只替换 `buildScrollbar`）。
  播放页歌词与设置页歌词预览都套它。
- **不悬停时不能只关 `thumbVisibility`**：程序化滚动仍会触发淡入。要把
  `ScrollbarThemeData.thumbColor` 设为透明，才能彻底不闪。
- 悬停时恢复主题颜色并 `thumbVisibility: true`，保留滑块拖拽；移动端不显示滚动条。
- **歌词工具条也走悬停显隐**（2026-11-30）：桌面平台默认隐藏，鼠标进入歌词卡片时
  160ms 淡入，离开淡出；隐藏态 `IgnorePointer` + `ExcludeFocus`（不留幽灵点击/Tab
  焦点），透明度不改变布局（歌词不会上下跳）。字号菜单打开期间钉住工具条（菜单在
  卡片之外，鼠标移进去会触发 onExit）。触屏平台保持常显。工具条不铺背景色。
- 回归测试：`test/lyrics_view_test.dart`「歌词滚动条只在鼠标位于歌词卡片上时显示」。

## 17. 「正在播放」展开 / 收起过渡（2026-10-27）

播放页仍是**一条普通路由**（`AppRouter.bottomUpRoute` → `PlayerPage`），展开/收起由
`lib/widgets/bottom_bar_reveal.dart` 的 `BottomBarReveal` 单独驱动，进度 = 路由动画。

**几何**

- 页面按**全屏高度**固定布局（`OverflowBox` 底部对齐），可见区是一个自底向上的
  裁剪窗口 —— 每帧只有裁剪面在动，页面**不重排**（重排会让 `resolveSongInfoCardLayout`
  在拖动/动画中换形态、歌词重排，抖）。
- 高度**只用一条 `easeInOutCubic`**：起点 64（迷你底栏高度，第一帧用它页面的带子盖住
  底栏原位置）→ 终点全屏。带子那 ~80px 由它在距离上的占比自然摊成前 ~30% 时间。
  ⚠️ 不要拆成「带子一段 + 正文一段」：两段交界处速度归零 = 明显的"顿一下"。
- **带高要实测**（`bandKey` 指向播放页的 `PlayerBar`）：宽/窄版控制按钮 64/44、字号、
  睡眠定时入口都会改变带高；量不到才用兜底 140。

**卡片质感**（三样都只在过渡中存在，终点自动移出视野/归零，静止态与改动前逐像素一致）

| 元素 | 规则 |
|---|---|
| 顶角圆角 | `maxCornerRadius = 16`，前 40% 进度吃满；收起态必须是 0（要和底栏直边一致） |
| 上沿投影 | 3 条 `blurRadius: 0` 实线，偏移 `(0,-1/-2/-3)`，alpha `0.10/0.07/0.04 × p`（与 `card_surface.dart` 的 `bottomDropShadow` 同一套，只是朝上） |
| 顶边细线 | `outlineVariant`，alpha `0.6 × p`，1px，在 `ClipRRect` 内（两端被圆角裁断）。让裁切线读成"边"而不是"被切开" |
| 整体微缩放 | `0.97 → 1`，锚点 `bottomCenter`（底边固定 → 带子仍严格贴底）；缩放让出的边角由两层同色垫底（`surface` / `surfaceContainerLow`）补上 |

**内容**

- **正文整体上浮**：`appBar` + `body` 从 `+240`（`contentLift`）浮到 0；**底部控制带不参与**
  （必须贴底）。用 `Transform.translate` + `ValueListenableBuilder(child:)` 透传，
  否则歌词/信息卡会被每帧重建。
- **带内内容不透明度**只在进度 `0 → 0.04` 变化，中间恒为 1。窗口一长就变成
  "控制按钮先淡掉、卡片还没收完"，看起来像底栏先消失了一半。底栏底色要单独兜一层
  不参与淡出的 `ColoredBox`，否则淡出时会透出后面的列表。
- **收起箭头**只在 `0.8 → 1` 转半圈（`collapseArrowTurns`）：顶栏是最后才被揭开的，
  全程线性转头会在没人看得见的时段里转完。

**与迷你底栏的交接**

- 打开前：底栏内容先淡出 70ms（`_barFadeOut`），然后底栏**必须卸载**再 push ——
  根 Scaffold 的 `bottomNavigationBar` 会改变 body 高度，而播放页就在 body 里
  （见 `docs/Pitfalls.md` C11）。保留占位会让页面少 64px，动画收尾时整体往下跳。
- 收起结束：底栏重新挂上时淡入 120ms（`TweenAnimationBuilder`），避免整块突然出现。

**从播放页跳别的页面 = 两段式**

`_openFromPlayer`：① 先切 Shell 的 tab（被播放页盖着）② `pop` 播放页（用它的反向动画
收回卡片）③ 等它真的销毁，再 `push` 目标页；栈顶不是 shell 时用 `pushReplacement`
顶掉旧页（否则「详情 → 播放页 → 详情」会一层层堆起来）。两段之间用 `AbsorbPointer`
挡住点击（底栏已挂回，点到会在目标页推入后被 replace 顶掉）。
为什么不能一步完成：路由"后压的盖前面的"，要让卡片收回时露出新页，新页必须在播放页
**下面**（见 `docs/Pitfalls.md` C12）。

**旋钮**（都在 `BottomBarReveal` / `AppRouter`）

| 常量 | 值 | 作用 |
|---|---|---|
| `AppRouter.transitionDuration` | 380ms | 单程时长 |
| `bandPhase` / `bandFadePhase` | 0.32 / 0.04 | 带内内容淡入完成点、淡入淡出窗口 |
| `contentLift` | 240 | 正文上浮幅度 |
| `maxCornerRadius` / `hairlineAlpha` | 16 / 0.6 | 卡片顶角与顶边线 |
| `pageScaleFor` | 0.97 → 1 | 整体微缩放 |

逐帧检查：`flutter run -d macos --dart-define=PLAYER_REVEAL_SLOW=true`（时长 ×4）。

**别踩过的坑**：上沿做过"向底色渐隐"（`ShaderMask` + `dstIn`）—— 下层列表会从页面里
双重曝光出来，且每帧一个全屏 `saveLayer`，已改成叠一层渐变/细线。

## 18. 歌曲信息面板（2026-11-19）

### 入口

- 所有歌曲菜单的**最后一项**「歌曲信息」：音乐库 / 专辑详情 / 歌手详情 / 我的收藏 /
  播放列表详情、队列右键菜单、正在播放信息卡的「更多」。
- 入口签名一律 `showSongInfoDialog(context, songId)`：**只传 id**，不传 `Song` 实体。

### 形态

- 模态对话框，宽度上限 560，高度上限为屏幕高度的 80%，内容区独立滚动。
- `Dialog(elevation: 0)` + `outlineVariant` 边线 + `surfaceContainerLow` 底色：
  不引入 Material 阴影（与 §4.3 同一条 Impeller 约束）。
- 头部：封面 72 + 标题（最多 2 行）+ 歌手 · 专辑；`isAvailable = 0` 时在头部
  下方加一条 `errorContainer` 警告条。
- 三段：文件 / 标签 / 播放。**值为空的行整行隐藏**，不显示 "—" 或空占位。
- 文件路径可选中（`SelectableText`），右侧复制按钮；复制后 1.5s 内图标变勾。
  不用 HUD 做回显：HUD 是全局 overlay，会被对话框盖住。

### 架构约束（为将来迁移独立窗口留路）

- `SongInfoView` 是**纯展示层**：只吃 `SongInfoData`（扁平 DTO）+ `onClose`，
  不 import `ServiceLocator`、不查数据库、不从 `BuildContext` 取业务数据。
- 数据一律由 `loadSongInfo(songId)`（`lib/features/song_info/song_info_loader.dart`）
  现取；专辑艺术家来自 `albums.album_artist`（歌曲行没有该字段）。
- 码率口径：一律 `averageBitrateBps()`（`fileSize × 8 ÷ 时长`），不要直接展示
  `songs.bitrate`（VBR MP3 只是单帧值，见 `docs/Pitfalls.md` C17）。单位一律
  `kbps`（`formatBitrate()`），**不切 `Mbps`** —— 同一列单位统一，无损文件才
  不会在 `1.04 Mbps` 与 `863 kbps` 之间跳档。
- 技术字段：`采样率` / `位深` 各占一行，值为空整行隐藏；位深只有无损文件有值。
  编解码器不单独占行，与容器合并成 `格式`：`M4A (ALAC)` / `M4A (AAC-LC)` /
  `MP3 (FLAC)`（改名文件）/ `WAV (PCM)`。**只在编码名与扩展名不同时才拼**，
  所以 `MP3`、`FLAC` 不会变成 `MP3 (MP3)`。规则与用例都在
  `display_format.dart` 的 `formatFileType()`；卡片技术行走同一个函数。
- Flutter 目前没有官方桌面多窗口 API；将来若换独立窗口（多 engine），把 DTO
  序列化传过去、复用 `SongInfoView` 即可，入口不用改。

### i18n 与格式化

- 文案全部走 `songInfo*` 键；格式化函数在 `lib/core/utils/display_format.dart`
  （单位保留拉丁字母；日期用 `MaterialLocalizations.formatMediumDate`）。

## 19. 播放页空态（2026-11-30）

- **触发**：`clearQueue()` 会清空队列并 `release` 引擎（当前曲目一起没了），播放页进入空态；
  库被剪空（`pruneQueue`）时也会到这里。
- **控制带不隐藏**（2026-11-30 起）：音量、睡眠定时在空态下仍然可用。上一首/下一首按
  `currentSong == null` 置空 `onPressed`（原生禁用态）；进度条 `PlayerProgressBar.enabled: false`
  （滑块禁用、显示 `00:00 / 00:00`）；播放键复用 `PlayerBar.onEmptyPlay`。
- **播放键 = 从音乐库随机开始**：`PlayerBar.onEmptyPlay` 与空态里的
  `FilledButton`（"从音乐库随机播放"）走同一个 `_playRandomFromLibrary()` ——
  `SongRepository.getAllSongs()` 作为队列、`Random().nextInt` 选起点。**只随机起点，
  不改随机播放开关**，下一首仍按库里顺序走；库为空时弹 `libraryEmptyHint` 的 SnackBar。
- **文案**：`playerPickSongToStart` 改为"按播放键从音乐库开始播放"；新增
  `playerPlayRandomLibrary`（空态按钮 + 播放键 tooltip 共用）。
- **全局迷你底栏不在此列**：无曲目时它的播放键仍禁用（入口只在播放页，避免在所有
  页面都能“突然放歌”）。要统一时把兜底提到共用层，两处都调。

## 20. 封面卡悬停动作（2026-12-04）

专辑 / 播放列表网格的 `CoverCard` 把播放与菜单入口放在封面上，只在桌面出现。

- **只在桌面构建**：`switch (defaultTargetPlatform)` 判定 macOS / Windows / Linux。
  触屏没有 hover，两个动作**直接不构建**（跟随 Apple Music：长按出菜单、点卡片进
  详情页播放），所以不留任何常显按钮或占位。
- **布局**：播放按钮**居中**，直径随封面缩放 —— 取封面短边 ×0.28、钳在 **40–64**
  （格子宽 140–260 → 实际约 40–64）；图标 0.54×、Tooltip 间距 0.7×，都按直径取
  比例。三点固定**封面右下角**，直径取短边 ×0.1、钳在 **16–26**，图标 0.7×、
  贴边 0.4×（20 的三点仍贴 8）。
  两者都叠在 `Stack` 上（`Center` / `Positioned`），不参与布局 —— 显隐不会让
  标题/副标题重排，文本区也不再为三点永久预留宽度。
- **配色**：不用实心主题色 —— 亮色封面上会刺眼。播放按钮是**低饱和度、略透明的
  主题色圆底**（HSL 饱和度 ×0.5、亮度 ≤0.34、alpha 0.82）+ **实心白图标**。
  30% 白圆试过，浅色封面上会和封面融成一片、只剩白箭头浮着；压暗的主题色才能
  让白箭头在亮底/暗底上都立得住。悬停遮罩保持 `black @36%`。三点用半透明黑圆
  （`black @45%`）+ 白图标：小图标需要更实的底。
- **显隐触发 = 悬停或焦点**：`hovering || focusWithin`。
  `Focus(canRequestFocus: false, skipTraversal: true)` 只用来观察子树焦点
  （`FocusNode.hasFocus` 已包含后代），自己不占 Tab 站点：Tab 到卡片 → 动作
  显形 → 再 Tab 就到播放/三点，空格激活。
- **隐藏态必须 `IgnorePointer` + `ExcludeFocus`**：`IgnorePointer` 只重写
  `hitTest`，挡不住焦点；隐形但可聚焦会让空格激活看不见的按钮（与
  `test/keyboard_focus_test.dart` 同一类回归）。
- **遮罩永不接点击**：悬停时封面压 `black @28%`（与 `song_tile` 的播放遮罩同源），
  白图标在亮封面上才有对比度。这层的 `IgnorePointer` 恒为真，否则点封面进不了详情。
- **播放按钮只吃自己的命中区**：点封面其他位置仍是 `onTap`（打开详情）。
- **按钮自身悬停：放大 8% + 变实心**（160ms）：卡片显形只是整体淡入，看不出
  「这个圆可点」。实心 = 圆底 alpha 0.82 → 1.0，只用 `AnimatedContainer` 过渡颜色。
  **不加投影**：3 条 0 blur 实线往下偏移，在圆形上会糊成一条竖向拖影，看起来像
  圆被拉长了（卡片是矩形，同一套阴影没这个问题）。
- **文案复用现成 key**：播放按钮 tooltip 用专辑的 `playerPlayAll`、歌单的
  `playerPlay`；三点 `commonMore`。没有新增 ARB key。播放按钮的
  `verticalOffset` 给到 32（默认 24 贴在 56 的圆边上太挤，按钮悬停还会放大）。
- **触屏的菜单入口**：三点不构建，所以专辑卡片补了 `onLongPress`（歌单卡片本来
  就有）。长按 / 鼠标右键 / 三点三处共用同一个菜单函数，锚点都是整张卡片。
- 回归测试：`test/cover_card_test.dart`（隐藏态点击穿透、悬停显形并各自触发、
  移出后隐藏、键盘 Tab 显形并激活、触屏不构建且长按可用）。

## 21. Tooltip 统一策略（2026-12-04）

- **只在一处定义**：`AppTheme._build` 的 `tooltipTheme` —— `waitDuration: 400ms`
  （Flutter 默认是 0，鼠标掠过一排按钮会连环弹）、`showDuration: 3s`
  （默认 1.5s，本应用中英混排的提示读不完）。
  全仓 10 处显式 `Tooltip` + 47 处 `tooltip:`（`IconButton` 等）都走主题，不需要
  逐个包。
- **组件不再各自传** `waitDuration` / `showDuration`。需要偏离时只覆盖
  `verticalOffset`：默认 24 对 56 的播放圆太挤，`CoverCard` 给 40。
- **文案**照旧走 ARB；`Tooltip` 同时承担语义标签，所以只有「控件旁边已经有字」
  的地方才加 `excludeFromSemantics`（例：侧栏选中项），避免读屏重复播报。

## 22. 歌手行首头像悬停播放（2026-12-04）

- **落点**：歌手列表（`ArtistsPage._buildList`）的首字圆圈换成了
  `HoverPlayAvatar`（`lib/widgets/hover_play_avatar.dart`），`ListItemTile` 本身
  不感知播放语义。直径仍是 44，颜色仍取 `primaryContainer` / `onPrimaryContainer`。
- **形态 = ▶ + Tooltip，不是文字**：44 直径放不下「播放全部」，悬停/聚焦时圆圈
  淡出换成实心 `primary` 圆底 + 白色播放图标，tooltip 复用 `playerPlayAll`。
  淡入 160ms + 从 0.9 缩放，与封面卡同一节奏。
- **只在桌面构建播放态**（macOS / Windows / Linux）：触屏没有 hover，点行仍是
  进详情页再播放，不占位、不留常显按钮。
- **手势隔离**：播放钮只吃自己的命中区，未显形时 `IgnorePointer` 让点击穿透到
  行，点头像 = 进详情；显形后点头像 = 播放全部，不跳页。
- **键盘**：头像用 `Focus.maybeOf` 盯住所在行的 InkWell 焦点节点，行获得焦点即
  显形，再 Tab 进入播放键；隐藏态 `IgnorePointer` + `ExcludeFocus`，不给看不
  见的按钮留 Tab 站点。
- **没有可播歌曲**（`songCount == 0`）时不构建播放态，悬停仍是普通头像；右键
  菜单的「播放全部」与头像共用 `_playAllSongs`，空列表回落 `artistNoPlayable`。
- 回归测试：`test/hover_play_avatar_test.dart`（隐藏态点击穿透、悬停显形并触
  发播放、移出后隐藏、键盘 Tab 显形并激活、触屏与空歌手不构建）。

## 23. 空态一律居中（2026-12-07）

- 空态（图标 + 标题 + 灰色提示 + 操作按钮）一律**水平、垂直都居中**在它可用的
  区域里：音乐库 / 收藏 / 播放列表详情用 `Expanded(Center(Column(mainAxisAlignment:
  center)))`，搜索无结果用 `SearchEmptyState`。
- **播放列表页是唯一带前置内容的空态**：「我的收藏」卡片常驻，所以空态放在卡片
  之后的 `SliverFillRemaining(hasScrollBody: false)` 里，用一个 `Center` 在**剩余
  空间**中居中。用 `SliverToBoxAdapter` 会让提示贴着卡片、下面空一大片（2026-12-07
  修正）。加内容时留好 `hasScrollBody: false` 的高度预算：最小窗口（640×520）下
  卡片下方约 287px，空态自然高度约 241px。
- 水平居中的前提是整块拿到列表的**满宽约束**：原先 `Container(width: double.infinity)`
  只做这件事，改成 `Padding` + `Center` 后由 sliver 的 tight width 保证。

## 24. 危险确认按钮要成对覆盖前景色（2026-12-07）

- 破坏性操作的确认按钮是 `FilledButton` + `error` 底色。**只传 `backgroundColor`
  不够**：`FilledButton` 的前景色默认取 `colorScheme.onPrimary`（主题色），不会
  跟着背景变成 `onError`，深色主题下就是一块主题色的字压在粉色 error 底上。
- 必须成对写：

  ```dart
  FilledButton.styleFrom(
    backgroundColor: scheme.error,
    foregroundColor: scheme.onError,
  )
  ```

- 落点：播放列表卡片与详情页的「删除播放列表」确认框（`playlist_page.dart` /
  `playlist_detail_page.dart`）。`styleFrom` 同时会用 `foregroundColor` 派生
  pressed / hovered / focused 的 overlay，水波也不会再偏主题色。

## 25. 播放页右栏切换：接缝推入，不是交叉淡入（2026-12-13）

- 歌词 ↔ 队列（宽版右栏、窄版 tab 两条路径共用 `_PanelLayer`）由**父级同一个
  `AnimationController`** 驱动（0 = 歌词，1 = 队列），两层各自按**同一条接缝**裁剪
  （`SeamRevealClipper`，`lib/widgets/seam_reveal.dart`）：队列从右侧推入、歌词被同一
  刀切掉。任何一帧每片像素只属于一块面板。
- ⚠️ **分工是固定的，不跟着 `visible` 走**：底层（歌词）永远拿接缝左侧、覆盖层
  （队列）永远拿右侧。若按"谁在前台"算（例如「进场的拿右侧」），0 → 1 与 1 → 0
  会变成两套几何 —— 初始那一帧歌词会被裁成零宽、整页空掉。
- ⚠️ **不能用交叉淡入**。两块面板都不铺底色（页面底片透上来），两层同时半透明时
  两套歌词会叠在一起 —— 这正是 2026-12-13 修掉的问题。旧实现还各自反向滑 12%，
  重叠窗口约 120ms，看起来是"两张字叠着朝相反方向动"。
- 新面板额外跟接缝一起漂 16px（`_PanelLayer.drift`）；**旧面板不位移** —— 位移会让
  它被裁掉的那侧先露出底片，闪一下。
- 静止态要给两条捷径：**完全藏起来的层走 `Opacity(0)`**（`RenderOpacity` 在 alpha 0
  时直接返回），而不是让它留在空 `ClipRect` 里 —— `RenderClipRect` 对空裁剪区**不会
  短路**，子树每帧仍会被绘制一遍再裁掉，等于把歌词每帧画两次。铺满的那层则干脆不挂
  `ClipRect`。
- 顶栏那两个胶囊（歌词 / 队列）用 180ms、面板接缝 250ms：控件先就位，内容随后推过来。
  胶囊的底色、投影、图标色、文字宽度由**同一个 0→1** 驱动（文字靠
  `Align(widthFactor:)` + `Opacity` 收放）；只给文字加动画、底色瞬变会出现
  "文字跑到胶囊外面"。**不要换成 `AnimatedSize`** —— 它会连 3px 投影一起裁掉。
- 回归测试：`test/seam_reveal_test.dart`（4 例：两端状态 + 中段严格互补 + 接缝单调推进）。

## 26. 播放页的时间读数走 onSurfaceVariant（2026-12-13）

- 进度条两端的当前时间 / 总时长（`player_progress_bar.dart`）用 `bodySmall` +
  `onSurfaceVariant`，与歌手名同档。
- 原先是 `bodySmall` 的默认色 `onSurface`（16:1）—— 比歌手名还重，层级反过来：
  时间读数只是辅助信息，不该是整页最深的小字。
- 只在播放页底部控制带有这个组件（迷你底栏没有进度条），改动不影响其它页面。

## 27. 多碟专辑的碟标题（2026-12-13）

- 文字走 ARB `albumDiscLabel`：en **`DISC {n}`**（保留全大写，Flutter 没有
  text-transform，大写只能写进文案），zh **`光盘 {n}`**。
- 「碟」与编号之间是 **EN SPACE（U+2002，≈0.5em）**，不是普通空格：14pt 上普通空格
  只有约 4px，编号会贴住前面的字；宽字距标题要的是「标签 + 值」的呼吸感。改文案时
  别把那个不可见字符删了。
- 缺年份时年份行用 **em dash `—`** 占位（语言无关、不进 ARB、天然读作「没有这项
  数据」），颜色走 `quietMetaText(scheme)`（安静档）。不能整行隐藏：卡片文本区是
  固定高度（两行标题 + 年份），空着会比邻居多出一块 30px 的白。
- 颜色用 `sectionAccent(scheme)`（`lib/app/theme.dart`）= `primary` 的 HSL 饱和度
  降到 85%（色相、明度不动）—— 它比正文标题低一级，直接用 `primary` 太抢。
- ⚠️ **不能再压低饱和度**：M3 的 `primary` 在浅色主题下对 `surface` 只有
  4.77–4.92，压到 78% 时最差的 indigo 是 4.50，正好踩 WCAG AA 的线。
  `test/theme_section_accent_test.dart` 遍历每个主题色守住 ≥ 4.5。
- 字号仍是 `labelLarge` + w700 + 字距 1.2：全站唯一「大写 + 宽字距」的区块标题，
  刻意与歌手页的中性 `titleMedium` 区分（那一个不是「碟」，而是「专辑 / 歌曲」分区）。
