# 性能与待优化项清单

> `~~删除线~~` = 已完成或已评估不做；其余为待办。⛔ = 已失效。
> 定位一律用「文件 + 符号」，不写行号；测试取舍见 `docs/Testing.md`。

## 0. 推荐修复顺序

改动量：**S** = 单文件、半天内；**M** = 多文件或要补测试；**L** = 架构级、需专门时间窗。
排序依据：用户可见程度 > 收益可测性 > 改动风险。

### 0.1 已完成（归档）

- ~~2026-09-17 数据 / 状态风险、发布清单（R1–R4、R6、R9、R11、R12）~~
- ~~2026-09-23 键盘焦点与原生菜单（空格归属、`⌘.` 监控器、`as!` 强转）~~
- ~~2026-09-29 审查第一批（睡眠定时 / 通知 / HUD 七项、媒体键兜底、菜单推送去抖）~~
- ~~2026-12-03 播放页底片 `RepaintBoundary`、歌词 / 队列切 tab 保活、`MenuMorphRoute` dispose、ARB key 护栏、测试审计~~
- ~~2026-12-03 第 1 批：`_RevealGate` 超时兜底、带高兜底、预览 Ticker、歌词缓存（内嵌 + 外部）、`resetInitialization` 释放、扫描中强制刷新提示、`DetailTopBar` 通道兜底~~

### 0.2 下一批 — 高频路径的订阅面（M）

1. **2.13** 实时查询 active 门控 + `trackStream` 100–200ms 合并窗口（先测一次扫描的发射次数）。
2. **1.5** `_PlaybackFill` 改订只带百分比的 notifier。
3. **4.8** `MenuService` 改订 `_player.uiListenable`。
4. 可选：**5.3** 位置与队列拆开落盘（先测写放大）。

### 0.3 第 3 批 — 原生层（M，需 `rm -rf build/macos` 重建）

1. **9.1** Now Playing 封面：`boundsSize` 固定 600×600 + 后台串行解码 + `NSCache`。

### 0.4 第 4 批 — 架构与待决策（L / 待定）

1. **1.7.1 B** 歌词布局懒量化（需 fork `flutter_lyric`；一次覆盖重开 / 切歌 / 切翻译 / resize）。
2. **2.1 + 2.2 + 3.5 + 3.6 + 3.11** 启动 + 扫描链路一次改完。
3. **2.3** DB 移后台 isolate（需真实库验证）。
4. **2.4 / 2.7 / 2.8 / 3.7 / 3.8** 投影与索引（随上面顺手做）。
5. **9.6** UI 语言与原生菜单语言（需产品决策）。
6. **9.4** 单曲循环时原生「播放模式」勾选（暂缓）。

### 0.5 已评估、不做

**5.5**（200ms 唤醒整 service 订户）· **10.3**（弹层空格归属）·
**1.6 ①②**（睡眠定时每秒重建 / 菜单打开期间不刷新）·
**播放态三源**（`playingNotifier` / `playIntentNotifier` / `isPlaying`，见 §5）·
**M3U 匹配复杂度**（见 §3）。理由见各章。

未排期（收益低，遇到相关改动时顺手做）：**1.11** 右键菜单锚点去重、**1.12** 详情头折叠动画护栏（先测）、**2.5**、**4.2**、**4.3**、**5.7b**、**6.3**。

## 1. 渲染 / UI

已完成：
- ~~P1 高频重建削减（播放页局部化、`uiListenable`、进度条自订阅、`PlayQueue.songs` 缓存视图）~~
- ~~P2 封面降采样解码（`cacheWidth` + `gaplessPlayback`）~~
- ~~搜索过滤结果缓存（`QueryFilterCache`，四页过滤 getter 接入）~~
- ~~关键区域加 `RepaintBoundary`（歌词区 / 播放页封面信息卡 / `CoverCard` 网格；不含长列表逐行）~~
- ~~歌手详情定向查专辑（`getAlbumsByIds` 空集合短路，替代全表拉取）~~
- ~~`NowPlayingBar` 订阅收窄 + 底栏背景进度填充（设置 › 外观 可开关）~~
- ~~收藏跨视图不一致（当前曲改走 `toggleFavoriteForCurrent`，队列快照同步）~~
- ~~进度条拖动每 tick seek（拖动预览 + `onChangeEnd` 提交一次）~~
- ~~音乐库播放态整页 setState（VM 暴露 `playerUiListenable`，列表局部重建）~~
- ~~`SongTile` build 内真构建菜单（改判 `menuBuilder != null`，菜单仍在 `itemBuilder` 内按需构建）~~
- ~~菜单动作后无条件整表重查（四个动作都不改变列表内容）~~
- ~~非选中页动画空转（`shell_page` 给 IndexedStack 子项包 `TickerMode(enabled: active)`）~~
- ~~await 后未复查 mounted（`queue_view` 批量删除、`library_page` 导入 / 移除 / 重授权）~~
- ~~设置页缓存大小保活不刷新（`active` + `didUpdateWidget` 重读）~~
- ~~播放页模糊底片缺 `RepaintBoundary`（`BlurredCoverBackdrop` 根节点加一层）~~ · 2026-12-03
- ~~`_RevealGate` 缺超时兜底（500ms 到点无条件放行，避免歌词加载不收敛时右半屏永久空白）~~ · 2026-12-03
- ~~歌词面板「升完才出现」（门控从 `progress == 1` 改为 ≥ 0.55，跟着页面上浮一起出现；排版成本落在位移中段）~~ · 2026-12-03
- ~~`BottomBarReveal` 带高兜底偏大（140 → 64，且量不到时多试几帧）~~ · 2026-12-03
- ~~歌词设置预览 Ticker 常驻（按视口可见性置 `Ticker.muted`，滚回来续播）~~ · 2026-12-03
- ~~`MenuMorphRoute._curved` 未 dispose~~ · 2026-12-03
- ~~l10n 缺 ARB key 对齐护栏（`test/l10n_test.dart` 断言两份 ARB 的 key 集合相等）~~ · 2026-12-03

设计决策（不要再改回去）：
- **歌手页 hero**：模糊底片与清晰封面各解一次，解码宽按显示宽 × DPR 钳到 64~2048（1440 窗口约 600 / 470），两张共用磁盘缓存；模糊层是**静态** `ImageFiltered`（σ=48），不跟滚动 / 尺寸动画变化，避免 Impeller 层的重复光栅化。平均色另解一张 16×16 小图并按封面路径缓存。
- **播放页整页底片**：整窗铺当前封面的模糊（σ=48），解码宽上限 720 物理像素（`BlurredCoverBackdrop.maxDecodeWidth`，模糊后看不出分辨率）；外层 `RepaintBoundary` 自成一合成层，只订 `currentSongNotifier`，切歌才算一次。

### 1.5 底栏进度填充层每 ~200ms 重建一次 widget 子树
- 位置：`_PlaybackFill.build()`（`lib/features/shell/now_playing_bar.dart`，订整个 `PlayerService`）。
- 现状：绘制已由 `RepaintBoundary` 隔离，但每次 position tick 仍走一遍 build（`FractionallySizedBox` + `ColoredBox`）。
- 改法：另暴露一个只带百分比的 `ValueNotifier<double>`，让填充层只订它。

### 1.6 睡眠定时按钮的刷新粒度
- 位置：`sleep_timer_button.dart`（`ValueListenableBuilder` 订 `state`）。
- 现状：每秒重建一次（开销可忽略）；变形菜单是一次性构建，打开期间剩余时间不刷新（与「打开前算高」冲突，设计限制）。预设项的勾选态已由 `MorphMenuEntry.checkable` 提供。
- 改法（收益低，可不做）：只在剩余时间的显示文本变化时更新。

### 1.7 播放页展开动画：实测、修法与残留

**症状**：冷启动后第一次点迷你底栏进「正在播放」会明显顿一下，之后同样动效明显更顺。

**测量方法**（很轻，值得复发时照抄）：`SchedulerBinding.addTimingsCallback` 把
`build+raster ≥ 16ms` 的帧写进应用日志（Release 下也能看，DevTools 连不上 AOT），
交互入口用临时 `MARK` 打点；再用 `--dart-define=AUTO_OPEN_PLAYER_SECONDS=6` 自动
触发播放页展开，保证多轮可比。**测完把探针删掉**，它不是常驻设施。

本机基线（2018 15" Intel MBP，UHD 630 + Radeon 560X，Retina 2x，Skia）：

| 指标 | 修前 | 修后 |
| --- | --- | --- |
| 进播放页首帧 ui | 78–88ms | **22–23ms** |
| 展开动画期间 ≥16ms 帧数 | 14–16 | **0** |
| 展开动画期间 raster 中位 | 20ms | 全部 <16ms |
| 挂载歌词栏那一帧 | ui 73–75 + raster 34 | ui 62–65 + raster 40–44（一次性） |

**根因（三条，互不相同）**

1. `TransitionRoute.didPush` 在同一帧 `forward()`，而 `AnimationController` 按真实
   时间推进 —— 页面 build+layout 花 80ms，等这帧画完进度已经跳到 ~20%，**前半段
   动画被整段吞掉**，观感是「卡一下再从中间开始」。
2. 页面子树没有合成层：`BottomBarReveal` 每帧 `Transform.scale` + 圆角裁剪，整页
   每帧重新光栅化（Retina 全窗 ≈ 520 万像素）。
3. 右栏（歌词/队列）建一次 70ms 上下，且**每次打开都重做**：`LyricViewSession` 是
   State 级的，`LyricLayout.compute` 会把整篇每一行都 `TextPainter.layout()` 一次
   （主行 + 翻译行各一个）。

**修法（已落地）**

- `AppRouter.bottomUpRoute` 换 `_DeferredStartRoute`：`didPush` 里先 `stop(canceled: false)`
  控制器，`addPostFrameCallback` 里再 `forward()`，进度从 0 连续走；同时暴露
  `ValueNotifier<bool> revealed`（`AnimationStatus.completed` 时置 true）。
- `BottomBarReveal` 的 `Transform.scale` 下、`_lift` 的 `Transform.translate` 下各加
  一层 `RepaintBoundary`（**两层都要**：位移每帧变，只加外层会被内层 `markNeedsPaint`
  重新标脏）。raster 中位 28.6 → 19.9ms。
- `_RevealGate`（`player_page.dart`）：条件 = **progress ≥ 0.55** 且 歌词就绪，只拦
  **第一次**挂载（之后常驻，否则收起时右半边会空）。就绪判定还要处理**前奏期**：
  `activeLineIndex` 为 null 且位置早于第一行时间戳时，顶部本就正确，不能因此不挂。

**被否掉的（都实测过，别再回头试）**

- 挂载时加 120ms `FadeTransition` 淡入：`Opacity` 在 <1 时是 `saveLayer`，面板
  ~1400×1200 每帧重合成 20–25ms，实测挂载后多掉 8–13 帧，且掩盖不了前置的冻结
  （冻结发生在 opacity 还是 0 的时候）。已回退并在代码注释里写明。
- 切独显：同一二进制、同一 harness，raster 只从 41.4 降到 36.5ms（≈12%，还在轮间
  噪声内），`ui` 完全不变。**raster 的大头在 Skia 的 raster 线程 CPU（命令回放 /
  文字 / saveLayer / 裁剪），不是 GPU 填充率**；这条也顺便否掉了"换 Impeller 能治
  这 40ms"的期待（Impeller 主要治着色器编译尖峰）。

**残留（未修，需上游改动）**

- 挂载歌词栏仍是一帧约 105ms：ui 62–65（全量文字排版）+ raster 40–44（首绘）。
  消它只有两条路，见 §1.7.1。
- 稳态：歌词可见且跟唱时每帧 raster 18–30ms（整块歌词区重绘）。

#### 1.7.1 下一步：歌词布局的懒 / 缓存化（A 部分完成，B / C 未做）

- **A. 布局常驻（部分完成 2026-12-03）**：歌词 / 队列切换已从 `AnimatedSwitcher`
  （动画结束会销毁旧 child）改成常驻层 `_PanelLayer` —— `AnimatedOpacity` 驱动过渡，
  `TickerMode` 只包被保活的子树（**不能包住动画本身**，否则退场透明度到不了 0），
  队列层留到退场动画结束再卸载。切 tab 不再重排整篇歌词。
  **播放页 pop 仍会销毁**，重开那一次仍要重排 —— 要消它需要保活整个播放页
  （路由 / 返回键语义都要改）或走 B。
- **B. 上游/fork**：`LyricLayout` 只量可见行（其余按估算高度），并按
  `(documentRevision, resolvedStyle, viewSize)` 缓存 —— 每次几 ms，且同时覆盖重开、
  切歌、切翻译、resize。项目里 `audio_metadata_reader` 已有 fork 先例。
- **C. 稳态重绘**：把 `LyricViewport.paint` 拆成「静态行层 + 活动行层」，让卡拉OK
  填充只重绘活动行（约总面积 1/8）：20–30ms → 3–5ms。
- 建议**先做 B**（一次覆盖重开 / 切歌 / 切翻译 / resize），A 只解决重开。

### 1.11 右键菜单的锚点计算重复（低，代码质量）
- 位置：6 处 `_showXxxMenu`（`album_page.dart` / `artist_page.dart` / `queue_view.dart` / `playlist_page.dart` ×2 / `lyrics_view.dart`），各自算 `anchorRect` + `panelSize`。
- 建议：抽公共 `showRowMenu(anchorContext, entries)`；`docs/Pitfalls.md` 已记过「写死宽度导致溢出」的先例。

### 1.12 详情头折叠动画缺性能护栏（低）
- 现状：详情头相关布局测试全是不变量，没有帧时间断言。
- 建议：用 §1.7 的 `addTimingsCallback` 方法实测「展开 → 滚动折叠 → 回顶」，超 16ms 再决定拆层 / 缓存。

## 2. 启动 / 数据层

已完成：
- ~~DB schema v6（7 索引）+ WAL + 队列恢复批量查询~~
- ~~扫描根读取失败时整根被误标不可用（只用成功读取的根 `okRoots` 做 diff）~~
- ~~文件夹路径 `LIKE '$root/%'` 未转义（SQL 粗筛 + Dart 精确判定，`utils/path_under_root.dart`；`deleteFolderSongs` 分块 `isIn` 删除）~~
- ~~`resetInitialization()` 重试不释放旧实例（改为逆序 dispose 已建服务，再等队列落盘完关库）~~ · 2026-12-03
- ~~设置页「强制刷新」在扫描中被静默忽略（改为 `forceScan()` 返回是否启动，UI 弹 SnackBar）~~ · 2026-12-03

### 2.1 启动路径串行阻塞
- 位置：`ServiceLocator._doInitialize()`（版本号 `_loadAppVersion()` 在关键路径最前）。
- 改法：`Future.wait` 并行独立步骤（settings/DB 开库、backfill、restoreQueue、sandbox）；版本号读取移出关键路径。

### 2.2 每次启动全盘遍历阻塞首屏
- 位置：`LibraryViewModel.initialize()`（`_quickSync` 在 `_loadSongs` 之前；文件在 `lib/features/library/`）。
- 改法：先加载歌曲列表再后台 quickSync。

### 2.3 数据库跑主 isolate
- 位置：`AppDatabase.create()`（`NativeDatabase` 在主 isolate）。
- 前置：WAL 已开。风险：中（需全量测试 + 真实库验证）。
- 改法：`createInBackground`/`readPool`。

### 2.4 `getExistingFileStats` 拉全行
- 位置：`AppDatabase.getExistingFileStats()`。
- 改法：投影 `file_path/last_modified_ms/file_size` 三列。

### 2.5 `backfillSortKeys` 每次启动 3 次无索引全表扫（收益小）
- 位置：`SongRepository.backfillSortKeys()`（只查 `sort_key IS NULL` 的行，但仍未短路）。
- 改法：先 `COUNT(*) WHERE sort_key IS NULL` 短路。

### 2.7 `getAllFilePaths` 拉全行
- 位置：`AppDatabase.getAllFilePaths()`（仍 `select(songs)` 物化全列）；调用点 `LibraryViewModel._syncQueueWithLibrary()`。
- 改法：改 `selectOnly(songs.filePath)`；多根合并为一次查询。（`getFolderFilePaths` 已是 `selectOnly` 投影 + Dart 精确过滤）

### 2.8 dateAdded / playCount / year 排序无复合索引
- 位置：`AppDatabase._createIndexes()` + 歌曲排序构造（schema 仍 v6、7 索引）。
- 改法：按需补 `(is_available,date_added)` / `(is_available,play_count)`。

### 2.13 实时查询：非活跃页仍在订阅并重查（中高）
- 位置：`PageViewModel.trackStream` 与四个列表页 VM（`album` / `artist` / `playlist` / `library`）。
- 现状：`AppDatabase` 有 11 处 `.watch()`，销毁时统一取消；但页面用 IndexedStack 保活，`TickerMode` 只停动画、**不停订阅**。
- 问题：一次扫描或收藏切换会让所有已打开页面各跑一次查询，其中 `watchArtistStats` / `watchPlaylistSongCounts` 还是 `GROUP BY`；drift 流在批量写入时会连续发射 → 每次全量重查 + setState。
- 改法：VM 加 `active` 门控（tab 切换 pause / resume）；`trackStream` 加 100–200ms 合并窗口；先用日志实测一次扫描的发射次数。

## 3. 扫描 / 元数据

已完成：
- ~~元数据解析并发 + Isolate（受限并发 worker 池 + 100ms 进度节流）~~
- ~~变化检测移后台 isolate（`detectChangedFiles` + `Isolate.run`；闭包勿捕获 UI 回调，防 unsendable）~~
- ~~扫描事务查询去重（artist / album 批量缓存 + dateAdded 批量）~~
- ~~文件夹并行遍历（`Future.wait`）~~
- ~~扫描单飞守卫（`_scanInProgress` 覆盖 startScan / forceScan / rescan / quickSync）~~
- ~~force 清幽灵误删仍在文件（`p.normalize` 归一化 + `File.existsSync()` 二次确认）~~
- ~~M3U 匹配复杂度（`matchM3uEntries` 已建 5 张哈希索引，O(n+m)，非双循环）~~ · 2026-12-03

### 3.5 扫描无条件拉 `existingStamps`
- 位置：`LibraryScannerService.scanFolders()` 的 Phase 3b（force 与非更新分支都白查全库映射）。
- 改法：移进变化检测分支并按根限定。

### 3.6 每次 quickSync 都跑孤儿清理
- 位置：`LibraryScannerService.scanFolders()` 的 Phase 3d（`_quickSync` 也走它）；每次启动 = 2 次全表扫 + `covers/` 全列（`AlbumArtCacheService`）。
- 改法：仅确有增删改 / 恢复才清；quick 跳过。

### 3.7 `cleanupOrphans` 3 段全表扫 + `isIn` 删除
- 位置：`AppDatabase.cleanupOrphans()`（现状：全表取 song id 到 Dart 再 `isIn` 删除）。
- 改法：改 `DELETE … WHERE NOT EXISTS`。

### 3.8 `restoreFiles` 逐文件 UPDATE
- 位置：`SongRepository.restoreFiles()` + `AppDatabase.markAsAvailable()`。
- 改法：仿 `markMissingFiles` 用 `isIn` 批量。

### 3.11 `restoredFiles` 在主 isolate 逐路径 `existsSync`
- 位置：`LibraryScannerService` 的 `restoredFiles` 计算（主 isolate 逐路径 `existsSync`），抵消 3.2 把 `statSync` 移入 isolate 的收益。
- 改法：并入 `_detectChangedInIsolate` 或复用目录收集结果。

---

## 4. 后台 / 服务

已完成：
- ~~每秒重读封面 + 整包 push（拆出 `updateElapsed` 轻量通道，Swift 侧只改 elapsed / rate）~~
- ~~媒体键 EventChannel `onError` 静默（改 `AppLogger.warning`）~~
- ~~folder watcher 无防抖 + 扫描期并发触发（500ms 去抖 + `suspend()` / `resumeAfterScan`）~~
- ~~watcher 残留问题（async suspend、按事件时间过滤、resume 补发汇总、remove 落库前校验）~~
- ~~媒体控制 `setup()` 失败升级成整屏启动失败页（只包 `setup()` 一步 try/catch）~~ · 2026-09-29
- ~~`MenuService._push()` 通道失败仍记快照（`catchError` 清 `_lastPushed`）~~ · 2026-09-29
- ~~`DetailTopBar` 窗口通道无兜底（改 `_invokeQuietly`：`catchError` 记 `AppLogger.warning`）~~ · 2026-12-03

### 4.2 日志每行 flush
- 位置：`AppLogger` 的写入路径（每条日志结束都 `await _sink.flush()`）。
- 改法：批量缓冲 + 周期 flush（保持崩溃前落盘语义）。

### 4.3 媒体键操作 fire-and-forget 未串行
- 位置：`MediaControlService._handleEvent()`。现并发载体是 `PlayerService._loadCurrent`（已加代际守卫），剩余风险为连击时的重复下发。
- 改法：给引擎操作加串行队列 / 统一入口。

### 4.8 `MenuService` 订整个 `PlayerService`
- 位置：`MenuService._init()` 的 `_player.addListener` → `_push()`。
- 后果：播放全程每 200ms（外加睡眠定时每秒一次）算一次推送状态；`primaryFocus.context` 落在已 defunct 的 element 上时，断言异常会从 ChangeNotifier 监听链抛出（debug 下变 fatal 日志）。
- 改法：改订 `_player.uiListenable`（已覆盖推送用到的全部字段）+ `_sleepTimer.state`。
- 说明：与 5.5 不冲突 —— 5.5 说的是 `position` 去重，本条是订阅面本身。

## 5. 播放引擎 / 播放器 / 持久化

已完成：
- ~~P4 写盘防抖（队列 debounce + 串行写链 + 生命周期 flush、音量拖动结束落盘）~~
- ~~封面缓存扩展名不一致~~
- ~~`settings.json` 写无串行化与非原子写（串行写链 + temp/rename 原子写）~~
- ~~`settings.json` 解析零容错（损坏备份 `.corrupt` 并用默认设置继续启动）~~
- ~~切歌加载无串行 / 代际（`_loadGeneration`，过期加载在 await 后丢弃）~~
- ~~引擎迁移沉淀问题（`_loadedIndex` 延后到加载成功、`isPlaying` / `togglePlay` 改用播放意图 `_shouldPlay`、释放模式去重）~~
- ~~加载窗口内按暂停被静默推翻（起播前复查 `_shouldPlay`）~~ · 2026-09-29
- ~~`playingNotifier` / `playIntentNotifier` / `isPlaying` 三源~~（分工已写进 `PlayerService` 字段注释，不再合并）
- ⛔ ~~大队列 `setAudioSources` 一次性构建~~（已换 audioplayers 单曲引擎，全库 0 命中；替代关注点见 5.7b）

### 5.3 位置每几秒整份重写 `play_queue.json`
- 位置：`PlayerService` 的位置落盘（1s tick → 5s 节流）；`PlayQueue.save()` 每次写全部 `filePaths`（千首歌可百 KB）。
- 改法：`positionMs/durationMs` 拆独立小文件/独立 key。

### 5.5 ~~`_positionSub` 每 200ms 唤醒整 service 订户~~ 已评估可接受
- 位置：`PlayerService._positionSub`。现存整 service 订阅者均有去重守卫（`PlayerBar` / `MenuService` / `MediaControlService` / `App` / `NowPlayingBar`）→ 可接受。

### 5.7b 引擎迁移剩余项
- `PlayerService` 的 `effectiveQueue`：shuffle 下每次访问 O(n) 重建 + `indexOf` → 缓存并按队列 / 顺序表失效。
- 文档约束：单曲引擎无预加载 → 结构性曲间空白；应在 `docs/AudioEngine-Migration.md` 写明「不得用位置提前量切歌」，避免后人「修」出截尾。

## 6. 歌词

已完成：
- ~~两遍匹配误判（片头多行共用同一时间戳时误判切点，整首歌词被归入翻译段；已加「切点前至少两个不同时间戳」守卫 + `lyrics_split_test` 回归用例）~~
- ~~外部 `.lrc` 无缓存（改为内嵌 / 外部共用一套缓存：文本按源 mtime 失效，解析结果按翻译开关分档，切歌回头与切翻译开关都不再重读重解析；`test/lyrics_view_model_test.dart` 覆盖改写后必须重读、内嵌不重读标签）~~ · 2026-12-03

### 6.3 `LyricsViewModel` 启动期即读当前歌歌词（低）
- 位置：`LyricsViewModel` 构造期间即 `_onSongChanged()` → 立刻读盘（`resolveLrcPath` 用 `existsSync`）。
- 改法：延迟到播放页首次可见 / 首次播放。

## 7. 平台 / 发布检查

已完成：
- ~~R1 版本与 CHANGELOG——13 个重复 `[0.1.0]` 头合并为 `[0.1.0]` / `[0.0.1]`，按实际版本号重排到 `0.2.3`~~
- ~~R2 设置页「清理缓存」占位假功能——复用 `SongRepository.cleanupOrphanCovers()` 真实清理~~
- ~~R3 `audio_metadata_reader` 固定到 commit `4a6f2454…`，不再跟随分支~~
- ~~R4 菜单通道改 `com.jerryc.txvziwm/menu`（Dart + Swift 同步）~~
- ~~R6 移除 `setTopBarHeight` 的 no-op 与 Dart 侧死调用（`setTopBarGuard` / `setActionsWidth` 保留）~~
- ~~R9 macOS 权限方案与 README（媒体与 Apple Music 手动添加；补 fork 链接与固定 commit）~~
- ~~R11 `docs/TODO.md` 过时描述（菜单栏标为已完成、Phase 2/3 关闭、`Runner.rc` 已是 `0x4D`）~~
- ~~R12 文档与测试样本（部署目标改 12.0、README 补 `rm -rf build/macos` 警告、`log_page_test` 去 `MetadataGod`）~~

待决策 / 待环境：
- **R5** `FLTEnableImpeller=false` → 决策**保留现状**（Intel macOS 上 Impeller 闪烁 / 阴影栅格未解），记入 `docs/TODO.md` §2，待上游修复后按机型重评。
- **R7** Windows `WM_GETMINMAXINFO`：移出本轮范围（需 Windows 环境验证），见 `docs/TODO.md` §3 Phase 4。
- **R8** Windows / Linux SMTC：同上，Phase 5。
- **R10** `assets/fonts/BoutiqueBitmap9x9_Circle_Dot.ttf`（5.8MB，未在 `pubspec.yaml` 声明、无引用）：暂留，已登记 `docs/TODO.md` §2 待删。

## 8. 睡眠定时 / 通知 / HUD

均已处理，留作回归清单：
- ~~淡出 5 秒期间无法取消，且「按播放」会被再次暂停（新增 `SleepTimerState.fading`；`play()` 主动中止淡出）~~ · 2026-09-29
- ~~倒计时按 tick 递减而非按 deadline（改记 `_deadline`，每 tick 用 `DateTime.now()` 差值算剩余）~~ · 2026-09-29
- ~~`notif_attachments/` 只增不减、同曲反复拷（比对大小 / mtime 复用 + 7 天 TTL + 每小时节流清理）~~ · 2026-09-29
- ~~淡出刚开始就提示「已暂停」（改到淡出真正结束后、且确实停下时才提示）~~ · 2026-09-29
- ~~`PlaybackFeedbackService.stop()` 注释 / 文案与行为不符（改「已停止 · 保留队列」，测试桩同步）~~ · 2026-09-29
- ~~通知点击唤回窗口的异常被静默吞掉（补 `AppLogger.warning`）~~ · 2026-09-29
- ~~通知「仅后台弹」与设置项文案落差（副标题写明「只应用在后台 / 关窗时」）~~

## 9. macOS 原生层

已完成 / 已决策：
- ~~原生「空格」键等价吞掉一切空格（新增 `hasKeyboardFocus`：`primaryFocus` 非空且非 `FocusScopeNode`；有控件聚焦时让出空格）~~ · 2026-09-23
- ~~`⌘.` 监控器不区分额外修饰键、fallback 绕过菜单项使能（要求恰好 `.command`，fallback 前查 `menuState.hasTrack`）~~ · 2026-09-23
- ~~`as!` 强转改 `guard let`（取不到 `FlutterViewController` 就 NSLog 并跳过注册通道）~~ · 2026-09-23
- 待实机复验：`NSMenu.performKeyEquivalent` 对 disabled 项的确切匹配行为（见 `docs/Pitfalls.md` B2/B6）。

### 9.1 原生在主线程同步解码整张封面（中）
- 位置：`MediaControlsPlugin` 的全量 Now Playing 推送（`NSImage(contentsOfFile:)` + `MPMediaItemArtwork(boundsSize: image.size)`，位于方法通道回调 = 主线程）。
- 现状：`_pushCurrent` 在切歌、播放态翻转、时长刚解析出来时全量推送（每秒的 `updateElapsed` 已拆开）。
- 后果：Hi-Res 封面 2000~3000px 每次解码数十 ms，切歌 / 暂停瞬间掉帧、窗口与菜单迟滞；`boundsSize` 传的是原图点尺寸，任何请求都返回全分辨率图。
- 改法：`boundsSize` 固定 600×600；解码挪到串行后台队列 + 按路径 `NSCache`，`MPMediaItemArtwork` 闭包只返回缓存图。
- 注意：Swift 改动要 `rm -rf build/macos` 重建（不要 `flutter clean`）。

### 9.4 单曲循环开启时，「播放模式」子菜单三项全不勾选（暂缓）
- 位置：`AppDelegate.applyMenuItemState` 的「播放模式」三项只比 `off` / `all` / `shuffled`，而通道推的是 `_player.repeatMode.name`（单曲循环下为 `"one"`）。
- 后果：勾选与实际状态不同步；也看不出退出单曲循环后会回到哪种模式（队列底部状态行用的是 `baseRepeatMode`）。
- 改法：推 `baseRepeatMode.name` 供「播放模式」三项使用，`repeatMode` 只给「单曲循环」项。

### 9.6 UI 语言与原生菜单语言不联动（中，产品一致性）
- 位置：`app.dart` 的 `_onLocaleChanged` 只刷新歌词与通知动作；`AppDelegate.swift` 的菜单 / 对话框文案全部走 `NSLocalizedString`（跟随**系统**语言）。
- 现象：界面设成 English、系统是中文时，界面英文而菜单栏 / `NSAlert` 仍是中文。
- 取舍：接受的话写进 `docs/I18n.md`（「原生菜单跟随系统语言」）；要一致则新增通道把 `locale` 推给原生并重建菜单标题（M）。

## 10. 键盘操作与焦点

已完成：
- ~~Tab 进入键盘导航后没有退出口（Esc 走 `addLateKeyEventHandler` 取消焦点 + 根级 `GestureDetector` 点击取消焦点；护栏 `test/keyboard_focus_test.dart`）~~
- ~~有控件聚焦时空格被原生吞掉（与 §9.1 前的空格修法同一个 `hasKeyboardFocus`）~~

### 10.3 弹层在最上层且无控件聚焦时，空格仍是播放 / 暂停（低，暂不做）
- 现状：`showDialog` / 底部弹层打开时焦点在弹层自身的 `FocusScope` 上 ⇒ `hasKeyboardFocus` 为 false ⇒ 原生裸空格仍生效。
- 改法：推一个「最上层路由是 `PopupRoute`」的信号（`lib/core/navigation/route_observer.dart` 旁加个小 observer，或扩展现有 `routeObserver`），原生据此一并让出空格。
- 取舍：空格 = 播放/暂停是全局约定，现状不算错。

