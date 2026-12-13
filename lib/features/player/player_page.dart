import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_lyric/flutter_lyric.dart';

import '../../core/constants/layout.dart';
import '../../core/database/database.dart';
import '../../core/models/lyric_load_state.dart';
import '../../core/models/lyric_text_size.dart';
import '../../core/services/lyrics_view_model.dart';
import '../../core/services/service_locator.dart';
import '../../l10n/l10n.dart';
import '../../widgets/blurred_cover_backdrop.dart';
import '../../widgets/bottom_bar_reveal.dart';
import '../../widgets/seam_reveal.dart';
import '../../widgets/card_surface.dart';
import '../../widgets/player_bar.dart';
import '../../widgets/song_info_card.dart';
import '../album/album_page.dart';
import '../artist/artist_page.dart';
import '../playlist/song_actions.dart';
import '../settings/lyrics_settings_page.dart';
import '../shell/shell_page.dart';
import 'lyrics_view.dart';
import 'player_ui_state.dart';
import 'player_view_model.dart';
import 'queue_view.dart';

class PlayerPage extends StatefulWidget {
  /// 全屏播放页的路由名（用于全局底栏在播放页打开时隐藏）。
  static const String routeName = '/player';

  /// 跨会话保留的播放器界面状态（App 持有，pop 不销毁）。
  final PlayerUiState uiState;

  /// 从播放页进二级页：**替换**掉播放器路由，并让 Shell 切到对应 tab
  /// （返回时落在那个 tab 上，而不是播放页）。
  ///
  /// 播放页不能长期压在别的路由下面：它的展开进度由自身路由动画驱动，被遮住再
  /// 返回会留下错位的中间态。凡是从播放页进二级页，一律走这条。
  final void Function(Widget page, NavigationItem tab) onOpenDetail;

  /// 底部控制带的 key：交给展开动画量真实高度（宽窄/字号变化都能跟上）。
  final GlobalKey? bottomBarKey;

  /// 展开进度（0 = 收起）：底部控制带的内容随之淡入/淡出，避免带子还在长高时
  /// 里面的进度条与控制按钮被裁掉半截。
  final ValueListenable<double>? reveal;

  const PlayerPage({
    super.key,
    required this.uiState,
    required this.onOpenDetail,
    this.bottomBarKey,
    this.reveal,
  });

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

// 宽模式断点：窗口宽度低于此值时进入单栏窄模式。
// 500 ≤ 50% 窗口宽（即窗口 ≥ 1000）时转宽版（用户 2026-08-17 定，先实现看效果）。
const double _kWideBreakpoint = 1000;

// 宽模式下信息卡最小宽度（用户 2026-08-17：500~40%）。
const double _kMinInfoCardWidth = 500;

// 宽模式下信息卡最大宽度 = 窗口全宽的 40%。
const double _kInfoCardFactor = 0.40;

/// 宽模式信息卡外层内边距（内容区计算与 Padding 共用）。
const EdgeInsets _kWideInfoPadding = EdgeInsets.symmetric(
  horizontal: 40,
  vertical: 24,
);

/// 窄模式信息卡外层内边距。
const EdgeInsets _kNarrowInfoPadding = EdgeInsets.symmetric(
  horizontal: 32,
  vertical: 24,
);

/// 整页底片的解码宽度上限（物理像素）：σ=48 之后看不出差别，省内存。
const int _kPlayerBackdropDecodeWidth = 720;

/// 整页底片的 scrim：上浅下深 —— 顶部留色彩，歌词/队列区回落到接近中性，
/// 正文小字与歌词在任何封面上都有对比度。
const List<double> _kPlayerBackdropScrimStops = [0.0, 0.55, 1.0];
const List<double> _kPlayerBackdropScrimAlphas = [0.68, 0.82, 0.95];

/// macOS 红绿灯压在底片上的顶部压暗高度（与歌手页 hero 同一套做法）。
const double _kPlayerBackdropTopScrim = 16;

/// 宽模式下信息卡宽度：最窄 [_kMinInfoCardWidth]，最宽为窗口全宽的
/// [_kInfoCardFactor]。
double wideInfoCardWidth(double windowWidth) {
  return math.max(_kMinInfoCardWidth, windowWidth * _kInfoCardFactor);
}

class _PlayerPageState extends State<PlayerPage> {
  final _viewModel = PlayerViewModel();

  /// 歌词视图模型：ServiceLocator 注册的常驻服务（与 PlayerService 同生命周期，
  /// 播放页关闭再打开不重新读盘/解析；播放页外切歌也持续跟踪）。
  /// 页面只消费 controller / hasTranslationNotifier / 翻译开关，不负责销毁。
  LyricsViewModel get _lyrics => ServiceLocator.lyrics;

  /// [PlayerPage._deferUntilRevealed] 的额外就绪信号（文档 / 加载状态）。
  late final Listenable _panelReadiness = Listenable.merge([
    _lyrics.controller,
    _lyrics.loadStateNotifier,
  ]);

  // 宽模式下右栏显示队列(true)还是歌词(false)（外置于 uiState，重开保留）。
  bool get _showQueue => widget.uiState.showQueue;

  // 窄模式当前标签（默认播放器；外置于 uiState，重开保留）。
  NarrowTab get _narrowTab => widget.uiState.narrowTab;

  /// 点「播放列表/播放队列」按钮新打开队列时置 true：QueueView 挂载首帧若
  /// 当前播放项不在视口（定位按钮可见）则自动定位。页面级一次性意图，重开
  /// 播放页即复位（不影响重开页面恢复滚动位置的行为）。
  bool _locateOnQueueOpen = false;

  /// 把持久化的歌词显示设置同步进跨会话 [PlayerUiState]。
  void _syncLyricSettings() {
    final settings = ServiceLocator.settings;
    final ui = widget.uiState;
    ui.lyricTextSize = settings.lyricTextSize;
    ui.showTranslation = settings.showTranslation;
    ui.lyricWordHighlight = settings.lyricWordHighlight;
    ui.lyricWordLift = settings.lyricWordLift;
    ui.lyricEffectStrength = settings.lyricEffectStrength;
    ui.lyricLineTransition = settings.lyricLineTransition;
    ui.lyricSlideAlignment = settings.lyricSlideAlignment;
    ui.lyricLineWave = settings.lyricLineWave;
    ui.lyricDistanceBlur = settings.lyricDistanceBlur;
    ui.lyricCountdown = settings.lyricCountdown;
  }

  /// 歌词显示设置：与「歌手/专辑」同一套跳转 —— 替换播放器路由，并先把 Shell
  /// 切到「设置」tab，返回时落在设置页（可继续调外观/歌词）。
  ///
  /// 设置页改动会直接写常驻的 [LyricsViewModel]（见设置页内注释），所以不需要
  /// 这里再回写；播放页被替换掉后也不会留下"压在播放页上面"的状态。
  void _openLyricsSettings() {
    widget.onOpenDetail(const LyricsSettingsPage(), NavigationItem.settings);
  }

  @override
  void initState() {
    super.initState();
    // 设置页（外观 › 歌词显示）可能改过设置；进入播放页时从持久化设置对齐一次。
    _syncLyricSettings();
    // 常驻 VM 的翻译开关与跨会话 uiState 对齐（仅值不同才重载，幂等兜底）。
    _lyrics.setShowTranslation(widget.uiState.showTranslation);
    // 打开播放页即对账：把状态对齐到引擎真实值（兜住卡死/热重载失同步）。
    WidgetsBinding.instance.addPostFrameCallback((_) => _viewModel.resync());
  }

  /// 点击歌词行 → 跳转播放位置。
  /// 4.x 把 tap 回调从 controller 移到了 `LyricView.onLineTap`，传入的
  /// [LyricLineDetails.seekPosition] 已按 controller.timeOffset 修正。
  void _handleLyricLineTap(LyricLineDetails details) {
    ServiceLocator.player.seek(details.seekPosition);
  }

  @override
  void dispose() {
    // 注意：歌词 VM 是 ServiceLocator 常驻服务，不在此 dispose（否则关闭播放页
    // 又会销毁歌词内容，重开重新加载的问题会回来）。
    _viewModel.dispose();
    super.dispose();
  }

  /// 歌词翻译显示开关（LyricsView 已更新 uiState，这里触发重新加载 + 写盘）。
  void _toggleTranslation() {
    _lyrics.setShowTranslation(widget.uiState.showTranslation);
    // 写盘持久化：跨重启保留翻译开关状态。
    unawaited(
      ServiceLocator.settings.setShowTranslation(
        widget.uiState.showTranslation,
      ),
    );
  }

  /// 歌词字号档位变化（LyricsView 已更新 uiState，这里写盘持久化）。
  void _onTextSizeChanged(LyricTextSize size) {
    unawaited(ServiceLocator.settings.setLyricTextSize(size));
  }

  /// 顶部栏：红绿灯预留区 + 下方 56 控件区（播放器/歌词/播放列表切换）。
  PreferredSize _buildAppBar(ThemeData theme, bool narrow) {
    return PreferredSize(
      // 总高 = 顶部红绿灯预留（macOS 45）+ 下方 56 控件区；
      // 控件固定在下方区域内，不再随 AppBar 整体垂直居中。
      preferredSize: Size.fromHeight(
        kToolbarHeight + layoutConfig.playerTopBarTopReserve,
      ),
      child: _lift(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 顶部红绿灯预留区（macOS 45，其余 0）。
            SizedBox(height: layoutConfig.playerTopBarTopReserve),
            AppBar(
              toolbarHeight: kToolbarHeight,
              // 透明顶栏：底片从窗口顶铺下来，这里不盖实色。
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: IconButton(
                icon: _CollapseArrow(reveal: widget.reveal),
                tooltip: context.l10n.playerCollapse,
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.music_note_rounded),
                  const SizedBox(width: 8),
                  // 字号与 DetailTopBar 标题一致（titleMedium）。
                  Text(
                    context.l10n.playerNowPlaying,
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
              centerTitle: false,
              actions: [
                if (narrow) ...[
                  // 窄模式：切换歌词/播放队列（选中高亮 + 图标换关闭，再点退出）
                  _AppBarTab(
                    icon: Icons.lyrics_rounded,
                    label: context.l10n.playerLyricsTab,
                    selected: _narrowTab == NarrowTab.lyrics,
                    closeWhenSelected: true,
                    onTap: () => setState(() {
                      final cur = widget.uiState.narrowTab;
                      widget.uiState.narrowTab = cur == NarrowTab.lyrics
                          ? NarrowTab.player
                          : NarrowTab.lyrics;
                    }),
                  ),
                  _AppBarTab(
                    icon: Icons.queue_music_rounded,
                    label: context.l10n.playerQueueTab,
                    iconSize: 24,
                    selected: _narrowTab == NarrowTab.queue,
                    closeWhenSelected: true,
                    onTap: () => setState(() {
                      final cur = widget.uiState.narrowTab;
                      if (cur == NarrowTab.queue) {
                        widget.uiState.narrowTab = NarrowTab.player;
                      } else {
                        // 从播放器/歌词切到队列：让队列打开后若当前项不在视口则自动定位。
                        _locateOnQueueOpen = true;
                        widget.uiState.narrowTab = NarrowTab.queue;
                      }
                    }),
                  ),
                ] else ...[
                  // 宽模式：切换右栏内容（选中高亮 + 显示文字）
                  _AppBarTab(
                    icon: Icons.lyrics_rounded,
                    label: context.l10n.playerLyricsTab,
                    selected: !_showQueue,
                    onTap: () =>
                        setState(() => widget.uiState.showQueue = false),
                  ),
                  _AppBarTab(
                    icon: Icons.queue_music_rounded,
                    label: context.l10n.playerQueueTab,
                    iconSize: 24,
                    selected: _showQueue,
                    onTap: () => setState(() {
                      if (!widget.uiState.showQueue) {
                        // 从歌词切到队列：让队列打开后若当前项不在视口则自动定位。
                        _locateOnQueueOpen = true;
                      }
                      widget.uiState.showQueue = true;
                    }),
                  ),
                ],
                const SizedBox(width: 8),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < _kWideBreakpoint;

        // 底色 / 底片 / 透明 Scaffold 三层：底片常驻（含顶栏区域），
        // 正文与底部控制带的层级、内边距都不变。
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: theme.colorScheme.surface),
            const _PlayerBackdrop(),
            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: _buildAppBar(theme, narrow),
              body: ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  final song = _viewModel.currentSong;

                  // ── Empty state ────────────────────────────
                  if (song == null) {
                    return _lift(
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.music_note_rounded,
                              size: 120,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 24),
                            Text(
                              context.l10n.nowPlayingNotPlaying,
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.l10n.playerPickSongToStart,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 24),
                            // 空队列不是死胡同：一键从音乐库随机开始，
                            // 与底部控制带的播放键是同一个入口。
                            FilledButton.icon(
                              onPressed: _playRandomFromLibrary,
                              icon: const Icon(Icons.shuffle_rounded),
                              label: Text(context.l10n.playerPlayRandomLibrary),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  // ── 窄模式：播放器 / 歌词·队列（整体淡入淡出过渡）──
                  if (narrow) {
                    return _lift(
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: _narrowTab == NarrowTab.player
                            ? KeyedSubtree(
                                key: const ValueKey('player'),
                                child: _buildNarrowPlayer(context, theme, song),
                              )
                            : KeyedSubtree(
                                key: const ValueKey('lyricsqueue'),
                                child: _buildNarrowLyricsQueue(
                                  context,
                                  theme,
                                  song,
                                ),
                              ),
                      ),
                    );
                  }

                  // ── 宽模式：信息卡（纵排）| 队列/歌词。底部全宽播放条已抽到
                  //    Scaffold.bottomNavigationBar（SnackBar 会自动顶到其上方）。──
                  return _lift(
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: wideInfoCardWidth(constraints.maxWidth),
                          child: _buildWideInfo(context, theme, song),
                        ),
                        Expanded(
                          child: _deferUntilRevealed(
                            _RightPanel(
                              viewModel: _viewModel,
                              theme: theme,
                              showQueue: _showQueue,
                              uiState: widget.uiState,
                              locateOnOpen: _locateOnQueueOpen,
                              lyricsController: _lyrics.controller,
                              hasTranslation: _lyrics.hasTranslationNotifier,
                              lyricsLoadState: _lyrics.loadStateNotifier,
                              onToggleTranslation: _toggleTranslation,
                              onTextSizeChanged: _onTextSizeChanged,
                              onLineTap: _handleLyricLineTap,
                              onOpenSettings: _openLyricsSettings,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              // 底部全宽播放条挂在 Scaffold.bottomNavigationBar：SnackBar(fixed)
              // 会被自动顶到播放条上方，不再遮挡播放控制/进度/音量。
              bottomNavigationBar: ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  // 空态（无可播歌曲）也保留控制带：音量/睡眠定时仍然可用，
                  // 播放键退化为「从音乐库随机开始」，上一首/下一首禁用。
                  // 底色单独兜一层不参与淡出：`PlayerBar` 自己的 Material 也会被
                  // 一起淡掉，露出后面列表（收起时特别明显）。两层同色，视觉一致。
                  final surface = ColoredBox(
                    color: theme.colorScheme.surfaceContainerLow,
                    child: PlayerBar(
                      key: widget.bottomBarKey,
                      player: ServiceLocator.player,
                      theme: theme,
                      onSeek: _viewModel.seek,
                      compact: narrow,
                      // 快捷键/媒体键切歌、播放暂停时让对应按钮也亮一下。
                      pulses: ServiceLocator.feedback.pulses,
                      onEmptyPlay: _playRandomFromLibrary,
                    ),
                  );
                  final reveal = widget.reveal;
                  if (reveal == null) return surface;
                  return ValueListenableBuilder<double>(
                    valueListenable: reveal,
                    child: surface,
                    builder: (context, value, child) => Opacity(
                      opacity: BottomBarReveal.bandContentOpacity(value),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // ─── 信息模块构建 / 详情跳转 / 收藏 ─────────────────────

  /// 宽模式信息卡：形态与封面尺寸由 [resolveSongInfoCardLayout] 统一给出
  /// （高度不足时先收缩封面，低于下限才切横排）。
  Widget _buildWideInfo(BuildContext context, ThemeData theme, Song song) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = resolveSongInfoCardLayout(
          contentWidth: constraints.maxWidth - _kWideInfoPadding.horizontal,
          contentHeight: constraints.maxHeight - _kWideInfoPadding.vertical,
          // 宽版信息列窄而高，矮窗口下用更低的纵排下限（240 而不是 380）。
          isWideLayout: true,
        );

        final card = _buildSongInfoCard(
          context,
          theme,
          song,
          isNarrow: layout.form == SongInfoCardForm.horizontal,
          compact: false,
          coverSize: layout.coverSize,
        );

        // 两种形态都保留滚动兜底（极端矮窗 / 超长标题）。
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(padding: _kWideInfoPadding, child: card),
            ),
          ),
        );
      },
    );
  }

  /// 窄模式播放器：信息卡（高度够 → 竖版封面在上，不够 → 横版封面在左；
  /// 矮窗可滚动）。形态与尺寸由 [resolveSongInfoCardLayout] 统一给出。
  Widget _buildNarrowPlayer(BuildContext context, ThemeData theme, Song song) {
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = resolveSongInfoCardLayout(
                contentWidth:
                    constraints.maxWidth - _kNarrowInfoPadding.horizontal,
                contentHeight:
                    constraints.maxHeight - _kNarrowInfoPadding.vertical,
              );
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Padding(
                      padding: _kNarrowInfoPadding,
                      child: _InfoReveal(
                        child: _buildSongInfoCard(
                          context,
                          theme,
                          song,
                          isNarrow: layout.form == SongInfoCardForm.horizontal,
                          compact: false,
                          coverSize: layout.coverSize,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// 窄模式歌词/队列：内容块 + 迷你信息条。底部播放条由
  /// Scaffold.bottomNavigationBar 承载。
  Widget _buildNarrowLyricsQueue(
    BuildContext context,
    ThemeData theme,
    Song song,
  ) {
    return Column(
      children: [
        Expanded(
          child: _NarrowLyricsQueue(
            viewModel: _viewModel,
            theme: theme,
            tab: _narrowTab,
            uiState: widget.uiState,
            locateOnOpen: _locateOnQueueOpen,
            lyricsController: _lyrics.controller,
            hasTranslation: _lyrics.hasTranslationNotifier,
            lyricsLoadState: _lyrics.loadStateNotifier,
            onToggleTranslation: _toggleTranslation,
            onTextSizeChanged: _onTextSizeChanged,
            onLineTap: _handleLyricLineTap,
            onOpenSettings: _openLyricsSettings,
          ),
        ),
        _InfoReveal(
          child: _buildSongInfoCard(
            context,
            theme,
            song,
            isNarrow: true,
            compact: true,
          ),
        ),
      ],
    );
  }

  /// 共享 SongInfoCard 构建（like/more/详情回调由页面注入）。
  ///
  /// [coverSize] 来自 [resolveSongInfoCardLayout]；迷你条不传（固定 48）。
  Widget _buildSongInfoCard(
    BuildContext context,
    ThemeData theme,
    Song song, {
    required bool isNarrow,
    required bool compact,
    double? coverSize,
  }) {
    // 封面信息卡自成一合成层：封面绘制/涟漪等不波及播放页其它区域
    // （宽信息卡、窄竖/横版、迷你信息条共用此处）。
    return RepaintBoundary(
      child: SongInfoCard(
        song: song,
        theme: theme,
        isNarrow: isNarrow,
        compact: compact,
        coverSize: coverSize,
        onLike: _toggleLike,
        onOpenArtist: () => _openArtist(context, song),
        onOpenAlbum: () => _openAlbum(context, song),
        // 正在播放的信息卡显示的是当前曲（已在队列中）→ 用专用菜单，
        // 不含「播放下一首 / 添加到播放队列」等队列操作。
        menuBuilder: (song) => currentSongMenuItems(context.l10n, song),
        onMenuSelected: (s, v) => handleSongMenuAction(context, s, v),
      ),
    );
  }

  /// 收藏切换（引擎 + 队列刷新，UI 经 notify 自动更新）。
  void _toggleLike() {
    ServiceLocator.player.toggleFavoriteForCurrent();
  }

  /// 空队列时的兜底：整个音乐库作为队列，随机选一个起点开始播放。
  ///
  /// 随机只决定**起点**，不改「随机播放」开关 —— 下一首仍按库里的顺序走。
  Future<void> _playRandomFromLibrary() async {
    if (!ServiceLocator.isReady) return;
    final songs = await ServiceLocator.songRepo.getAllSongs();
    if (!mounted) return;
    if (songs.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.libraryEmptyHint)));
      return;
    }
    await ServiceLocator.player.playFromList(
      songs,
      startIndex: math.Random().nextInt(songs.length),
    );
  }

  // 跳歌手详情：优先按 FK 取，其次按名字回退（兜底老数据）。
  // 打开即关掉播放器（详情页替换其路由）并让 Shell 切到「歌手」tab。
  Future<void> _openArtist(BuildContext context, Song song) async {
    final db = ServiceLocator.database;
    final Artist? artist = song.artistId != null
        ? await db.getArtistById(song.artistId!)
        : null;
    final resolved =
        artist ??
        (song.artist != null ? await db.getArtistByName(song.artist!) : null);
    if (resolved == null || !context.mounted) return;
    widget.onOpenDetail(
      ArtistDetailPage(artist: resolved),
      NavigationItem.artists,
    );
  }

  // 跳专辑详情：优先按 FK 取，其次按名字回退（兜底老数据）。
  Future<void> _openAlbum(BuildContext context, Song song) async {
    final db = ServiceLocator.database;
    final Album? byId = song.albumId != null
        ? await db.getAlbumById(song.albumId!)
        : null;
    final resolved =
        byId ??
        (song.album != null
            ? song.artistId != null
                  ? await db.getAlbumByNameAndArtist(
                      song.album!,
                      song.artistId!,
                    )
                  : await db.getAlbumByName(song.album!)
            : null);
    if (resolved == null || !context.mounted) return;
    widget.onOpenDetail(
      AlbumDetailPage(album: resolved),
      NavigationItem.albums,
    );
  }

  /// 歌词就绪后才允许挂右栏。
  ///
  /// 除了「界面已就位」，还得等**文档到齐**：加载窗口里挂上去只会先显示一个
  /// 转圈，文档到达后 `LyricView` 又因 `ObjectKey(document)` 变化整体重建一次
  /// （又一次全量排版）。等 ready 再挂，只付一次成本。
  ///
  /// 前奏期（还没到第一行时间戳）没有「当前行」，此时顶部就是正确位置，不能
  /// 因此一直不挂。
  bool _panelCanShow() {
    if (_showQueue) return true;
    final lyrics = _lyrics;
    if (lyrics.loadStateNotifier.value == LyricLoadState.loading) return false;
    final document = lyrics.controller.document;
    if (document == null || document.lines.isEmpty) return true;
    if (lyrics.controller.activeLineIndex != null) return true;
    return lyrics.controller.position < document.lines.first.start;
  }

  /// 展开到该进度时才挂右栏（歌词/队列）。
  ///
  /// 不等到 progress == 1：那棵树建一次要几十 ms（歌词排版 + 列表），放在收尾
  /// 会让歌词"升完才出现"。改成过半就挂，歌词跟着页面上浮一起出现，而这一次
  /// 性排版成本落在位移中段，目视抖动比放在收尾弱得多。
  static const double _kPanelRevealProgress = 0.55;

  /// 展开到一定进度后才挂右侧面板（歌词/队列）。
  ///
  /// 面板只拦**第一次**挂载：一旦显示过就常驻，否则收起（progress 反向回到 0）
  /// 时面板会瞬间消失，收卡片的过程右半边变空白。
  Widget _deferUntilRevealed(Widget child) {
    final reveal = widget.reveal;
    if (reveal == null) return child;
    return _RevealGate(
      progress: reveal,
      threshold: _kPanelRevealProgress,
      pending: _panelReadiness,
      canShow: _panelCanShow,
      child: child,
    );
  }

  /// 正文（appBar + body）整体上浮；底部控制带不参与，始终贴底。
  ///
  /// 只改绘制不改布局：`child` 透传给 [ValueListenableBuilder]，逐帧只重建这层
  /// 包装，歌词/信息卡不会被每帧重建。
  Widget _lift(Widget child) {
    final reveal = widget.reveal;
    if (reveal == null) return child;
    return ValueListenableBuilder<double>(
      valueListenable: reveal,
      child: child,
      // 内层 RepaintBoundary 不能省：位移每帧变，若它直接挂着页面子树，
      // markNeedsPaint 会一路冒到外层边界，整页又要重录一次（外层边界就白加了）。
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, BottomBarReveal.contentLiftFor(value)),
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

// ─── 整页底片：当前曲目封面的静态模糊层 ──────────────────

/// 播放页整页底片：封面模糊 + 上浅下深的 surface scrim。
///
/// 只订低频的 `currentSongNotifier`（切歌 / 播放态），不扩大会重建的页面子树；
/// 底片本身静态，外层 [RepaintBoundary] 保证歌词动画重绘时不连带重算模糊。
class _PlayerBackdrop extends StatelessWidget {
  const _PlayerBackdrop();

  @override
  Widget build(BuildContext context) {
    if (!ServiceLocator.isReady) return const SizedBox.shrink();
    final player = ServiceLocator.player;
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: player.currentSongNotifier,
        builder: (context, _) {
          final artPath = player.currentSong?.albumArtFilePath;
          if (artPath == null) return const SizedBox.shrink();
          return _PlayerBackdropLayers(artPath: artPath);
        },
      ),
    );
  }
}

class _PlayerBackdropLayers extends StatelessWidget {
  const _PlayerBackdropLayers({required this.artPath});

  final String artPath;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        BlurredCoverBackdrop(
          artPath: artPath,
          // 透明度全交给下面这层渐变，组件自身不再单铺一层 scrim。
          scrim: Colors.transparent,
          maxDecodeWidth: _kPlayerBackdropDecodeWidth,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                for (final alpha in _kPlayerBackdropScrimAlphas)
                  scheme.surface.withValues(alpha: alpha),
              ],
              stops: _kPlayerBackdropScrimStops,
            ),
          ),
        ),
        // 顶栏压着的 16px 再压暗一点，让 macOS 红绿灯看得见。
        if (layoutConfig.playerTopBarTopReserve > 0)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: _kPlayerBackdropTopScrim,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(
                        alpha: theme.brightness == Brightness.dark
                            ? 0.18
                            : 0.10,
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ─── 共享切换过渡：歌词 ↔ 播放列表（淡入 + 朝标签方向轻滑）────

/// 收起箭头：随展开进度翻面 —— 但只在**收尾段**（0.8 → 1）转。
///
/// 顶栏是最后才被揭开的部分，全程线性转头会在没人看得见的时段转完；收进收尾段
/// 之后，箭头出现的同时正好转到位。用进度驱动而不是"点击时放一次动画"：不需要
/// 额外状态机，半路被打断（反向 pop）也不会错位。
class _CollapseArrow extends StatelessWidget {
  const _CollapseArrow({required this.reveal});

  /// 展开进度（0 = 收起）。为 null 时退化为静态图标（独立构建场景/测试）。
  final ValueListenable<double>? reveal;

  @override
  Widget build(BuildContext context) {
    final reveal = this.reveal;
    if (reveal == null) return const Icon(Icons.keyboard_arrow_down);
    return ValueListenableBuilder<double>(
      valueListenable: reveal,
      builder: (context, value, _) => Transform.rotate(
        angle: BottomBarReveal.collapseArrowTurns(value) * 2 * math.pi,
        child: const Icon(Icons.keyboard_arrow_down),
      ),
    );
  }
}

/// 歌词 / 队列面板的一层：**隐藏时不销毁子树**。
///
/// 为什么不用 `AnimatedSwitcher`：它在动画结束后会移除旧 child，State 一销毁，
/// `flutter_lyric` 的 `LyricViewSession`（连同整篇 `LyricLayout`）就没了 —— 下次
/// 切回歌词要重新 `TextPainter.layout()` 每一行（实测约 70ms）。
///
/// **两块面板共用父级的同一个进度**（见 `_RightPanelState._reveal`），各自按同一条
/// 接缝裁剪：一块被另一块"推走"，任何一帧都只有一块占着某片像素。不能用交叉淡入 ——
/// 面板本身不铺底色（页面底片透上来），两层同时半透明时两套歌词会叠在一起。
///
/// 隐藏时三层保护：
/// - 裁剪区为空：`ClipRect` 一个零面积矩形，`Canvas` 直接跳过；
/// - `TickerMode(false)`：停掉歌词的 float / transition ticker（包尊重它）；
/// - `IgnorePointer`：不接收鼠标。
class _PanelLayer extends StatelessWidget {
  const _PanelLayer({
    required this.visible,
    required this.progress,
    required this.overlay,
    required this.child,
  });

  /// 这一层是否在前台（决定是否接鼠标、是否跑 ticker）。
  ///
  /// ⚠️ 不参与几何：接缝的分工只看 [overlay]，否则 0 → 1 与 1 → 0 会算成两套。
  final bool visible;

  /// 切换进度：0 = 歌词，1 = 队列（**两层拿的是同一个**）。
  final Animation<double> progress;

  /// true = 覆盖层（队列，从右侧推入）；false = 底层（歌词）。
  final bool overlay;

  final Widget child;

  /// 单程时长。进入用 `easeOutCubic`、退出用它的反向，接缝在 250ms 内扫完。
  static const Duration duration = Duration(milliseconds: 250);

  /// 新面板跟着接缝一起走的横向偏移（逻辑像素）。
  ///
  /// 只在**新进来的那一层**加：旧面板若也位移，它被裁掉的那侧会先露出底片，闪一下。
  static const double drift = 16;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      // 子树透传：接缝移动不触发歌词 / 队列重建。
      child: TickerMode(enabled: visible, child: child),
      builder: (context, child) {
        final p = Curves.easeOutCubic.transform(progress.value.clamp(0.0, 1.0));
        // 静止态走两条捷径，别让"被盖住"的那层每帧白白绘制：
        // - 完全藏起来 → `Opacity(0)`（`RenderOpacity` 在 alpha 0 时直接返回；
        //   ⚠️ 空的 `ClipRect` **不会**短路，子树照样被画一遍再裁掉）；
        // - 完全铺满 → 不挂 `ClipRect`，省掉一次裁剪层。
        final hidden = overlay ? p <= 0 : p >= 1;
        final full = overlay ? p >= 1 : p <= 0;
        return IgnorePointer(
          ignoring: !visible,
          child: hidden
              ? Opacity(opacity: 0, child: child)
              : full
              ? child
              : ClipRect(
                  clipper: SeamRevealClipper(progress: p, overlay: overlay),
                  // 只有覆盖层跟着接缝漂：底层若也位移，被裁掉的那侧会先露出底片。
                  child: overlay
                      ? Transform.translate(
                          offset: Offset(drift * (1 - p), 0),
                          child: child,
                        )
                      : child,
                ),
        );
      },
    );
  }
}

// ─── 窄版歌词/队列模式：内容块 + 迷你播放器，切换时同步滑动 ──

class _NarrowLyricsQueue extends StatefulWidget {
  final PlayerViewModel viewModel;
  final ThemeData theme;

  /// 当前标签（lyrics 或 queue）。
  final NarrowTab tab;

  /// 跨会话播放器界面状态（转交给 QueueView 恢复滚动）。
  final PlayerUiState uiState;

  /// 点「播放列表」按钮打开队列时置 true（转交 QueueView 首帧定位）。
  final bool locateOnOpen;

  /// 歌词控制器（页面级共享，宽/窄两处同一实例）。
  final LyricController lyricsController;

  /// 当前歌词是否含翻译副行（无翻译时禁用翻译开关）。
  final ValueListenable<bool>? hasTranslation;

  /// 当前曲目的歌词加载状态。
  final ValueListenable<LyricLoadState>? lyricsLoadState;

  /// 翻译显示开关变化回调（页面级，触发歌词重载）。
  final VoidCallback? onToggleTranslation;

  /// 歌词字号档位变化回调（页面级，负责写盘持久化）。
  final ValueChanged<LyricTextSize>? onTextSizeChanged;

  /// 点击歌词行回调（转交给 [LyricsView]，4.x 走 `LyricView.onLineTap`）。
  final ValueChanged<LyricLineDetails>? onLineTap;

  /// 打开歌词显示设置页。
  final VoidCallback? onOpenSettings;

  const _NarrowLyricsQueue({
    required this.viewModel,
    required this.theme,
    required this.tab,
    required this.uiState,
    required this.lyricsController,
    this.hasTranslation,
    this.lyricsLoadState,
    this.onToggleTranslation,
    this.onTextSizeChanged,
    this.onLineTap,
    this.onOpenSettings,
    this.locateOnOpen = false,
  });

  @override
  State<_NarrowLyricsQueue> createState() => _NarrowLyricsQueueState();
}

class _NarrowLyricsQueueState extends State<_NarrowLyricsQueue>
    with SingleTickerProviderStateMixin {
  /// 队列层是否还挂在树上。切回歌词后要留到接缝扫完（250ms）再卸载，
  /// 否则「队列 → 歌词」这一侧就没有推走的过程。
  late bool _queueMounted = widget.tab == NarrowTab.queue;

  /// 歌词 ↔ 队列的切换进度：0 = 歌词，1 = 队列。两层共用，见 [_PanelLayer]。
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: _PanelLayer.duration,
    value: _queueMounted ? 1 : 0,
  )..addStatusListener(_onRevealStatus);

  void _onRevealStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed &&
        mounted &&
        widget.tab != NarrowTab.queue) {
      setState(() => _queueMounted = false);
    }
  }

  @override
  void didUpdateWidget(_NarrowLyricsQueue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tab == oldWidget.tab) return;
    if (widget.tab == NarrowTab.queue) {
      // didUpdateWidget 在 build 之前：直接改字段即可，无需 setState。
      _queueMounted = true;
      _reveal.forward();
    } else {
      _reveal.reverse();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isQueue = widget.tab == NarrowTab.queue;
    // 歌词**常驻**：切到队列时只淡出 + 停 ticker，`LyricViewSession` 与整篇
    // 排版都保留，切回来不再重排（原来 AnimatedSwitcher 会销毁 State，
    // 每次切回都要重新 TextPainter.layout 整篇歌词，约 70ms）。
    // 队列仍按需挂载：它自己的滚动恢复与「打开时定位」都依赖 initState。
    return Stack(
      fit: StackFit.expand,
      children: [
        _PanelLayer(
          visible: !isQueue,
          progress: _reveal,
          overlay: false,
          child: LyricsView(
            controller: widget.lyricsController,
            theme: widget.theme,
            uiState: widget.uiState,
            isNarrow: true,
            hasTranslation: widget.hasTranslation,
            loadState: widget.lyricsLoadState,
            onToggleTranslation: widget.onToggleTranslation,
            onTextSizeChanged: widget.onTextSizeChanged,
            onLineTap: widget.onLineTap,
            onOpenSettings: widget.onOpenSettings,
          ),
        ),
        if (isQueue || _queueMounted)
          _PanelLayer(
            visible: isQueue,
            progress: _reveal,
            overlay: true,
            child: QueueView(
              viewModel: widget.viewModel,
              theme: widget.theme,
              isNarrow: true,
              uiState: widget.uiState,
              locateOnOpen: widget.locateOnOpen,
            ),
          ),
      ],
    );
  }
}

// ─── 信息块浮现动画（切换播放器↔歌词/队列时，info 模块缩放淡入）──

class _InfoReveal extends StatelessWidget {
  final Widget child;

  const _InfoReveal({required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1.0),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Transform.scale(
          scale: t,
          alignment: Alignment.center,
          child: child,
        );
      },
      child: child,
    );
  }
}

// ─── Right panel: lyrics / queue content ─────────────────────

class _RightPanel extends StatefulWidget {
  final PlayerViewModel viewModel;
  final ThemeData theme;
  final bool showQueue;

  /// 跨会话播放器界面状态（转交给 QueueView 恢复滚动）。
  final PlayerUiState uiState;

  /// 点「播放列表」按钮打开队列时置 true（转交 QueueView 首帧定位）。
  final bool locateOnOpen;

  /// 歌词控制器（页面级共享，宽/窄两处同一实例）。
  final LyricController lyricsController;

  /// 当前歌词是否含翻译副行（无翻译时禁用翻译开关）。
  final ValueListenable<bool>? hasTranslation;

  /// 当前曲目的歌词加载状态。
  final ValueListenable<LyricLoadState>? lyricsLoadState;

  /// 翻译显示开关变化回调（页面级，触发歌词重载）。
  final VoidCallback? onToggleTranslation;

  /// 歌词字号档位变化回调（页面级，负责写盘持久化）。
  final ValueChanged<LyricTextSize>? onTextSizeChanged;

  /// 点击歌词行回调（转交给 [LyricsView]，4.x 走 `LyricView.onLineTap`）。
  final ValueChanged<LyricLineDetails>? onLineTap;

  /// 打开歌词显示设置页。
  final VoidCallback? onOpenSettings;

  const _RightPanel({
    required this.viewModel,
    required this.theme,
    required this.showQueue,
    required this.uiState,
    required this.lyricsController,
    this.hasTranslation,
    this.lyricsLoadState,
    this.onToggleTranslation,
    this.onTextSizeChanged,
    this.onLineTap,
    this.onOpenSettings,
    this.locateOnOpen = false,
  });

  @override
  State<_RightPanel> createState() => _RightPanelState();
}

class _RightPanelState extends State<_RightPanel>
    with SingleTickerProviderStateMixin {
  /// 队列层是否还挂在树上（退场动画期间保留，播完才卸载）。
  late bool _queueMounted = widget.showQueue;

  /// 歌词 ↔ 队列的切换进度：0 = 歌词，1 = 队列。两层共用，见 [_PanelLayer]。
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: _PanelLayer.duration,
    value: widget.showQueue ? 1 : 0,
  )..addStatusListener(_onRevealStatus);

  void _onRevealStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted && !widget.showQueue) {
      setState(() => _queueMounted = false);
    }
  }

  @override
  void didUpdateWidget(_RightPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showQueue == oldWidget.showQueue) return;
    if (widget.showQueue) {
      // 必须在 build 之前挂上，否则这一帧队列层不在树上、接缝里没有内容。
      _queueMounted = true;
      _reveal.forward();
    } else {
      _reveal.reverse();
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Content（歌词常驻，队列按需挂载）────
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _PanelLayer(
                visible: !widget.showQueue,
                progress: _reveal,
                overlay: false,
                child: LyricsView(
                  controller: widget.lyricsController,
                  theme: widget.theme,
                  uiState: widget.uiState,
                  hasTranslation: widget.hasTranslation,
                  loadState: widget.lyricsLoadState,
                  onToggleTranslation: widget.onToggleTranslation,
                  onTextSizeChanged: widget.onTextSizeChanged,
                  onLineTap: widget.onLineTap,
                  onOpenSettings: widget.onOpenSettings,
                ),
              ),
              if (widget.showQueue || _queueMounted)
                _PanelLayer(
                  visible: widget.showQueue,
                  progress: _reveal,
                  overlay: true,
                  child: QueueView(
                    viewModel: widget.viewModel,
                    theme: widget.theme,
                    uiState: widget.uiState,
                    locateOnOpen: widget.locateOnOpen,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── AppBar tab（切换歌词/播放列表/右栏内容，选中高亮+文字）────

class _AppBarTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 图标尺寸；不影响墨迹高度与命中区。
  final double iconSize;

  /// 选中时把图标换成「关闭」、tooltip 变「关闭」（窄模式标签用，再点退出）。
  final bool closeWhenSelected;

  const _AppBarTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.iconSize = 20,
    this.closeWhenSelected = false,
  });

  /// 展开 / 收起（选中态）的时长：比面板接缝（250ms）快一档 —— 胶囊是"控件先
  /// 就位"，内容随后才推过来。
  static const Duration _expandDuration = Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(20);
    // 未选中=仅图标+tooltip；选中=高亮 + 图标换「关闭」（可选）+ 文本（再点退出）。
    final displayIcon = closeWhenSelected && selected ? Icons.close : icon;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      // 选中态的所有变化（底色、投影、图标色、文字宽度）都由同一个 0→1 驱动：
      // 只给文字加动画、底色却瞬变的话，展开过程中会看到"文字跑到胶囊外面"。
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: selected ? 1 : 0),
        duration: _expandDuration,
        curve: Curves.easeOutCubic,
        builder: (context, t, _) {
          return DecoratedBox(
            // 不描边；投影只给选中态 —— 未选中保持轻，两个胶囊不会都浮在底片上。
            decoration: BoxDecoration(
              color: Color.lerp(Colors.transparent, scheme.primaryContainer, t),
              borderRadius: radius,
              boxShadow: t <= 0
                  ? null
                  : [
                      for (final shadow in bottomDropShadow(scheme))
                        shadow.copyWith(
                          color: shadow.color.withValues(
                            alpha: shadow.color.a * t,
                          ),
                        ),
                    ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Tooltip(
                  message: closeWhenSelected && selected
                      ? context.l10n.commonClose
                      : label,
                  child: SizedBox(
                    // 固定墨迹高度（不随图标尺寸变化）。
                    height: 36,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            displayIcon,
                            size: iconSize,
                            color: Color.lerp(
                              scheme.onSurfaceVariant,
                              scheme.onPrimaryContainer,
                              t,
                            ),
                          ),
                          // 标签靠"宽度因子 + 透明度"收放：胶囊底色由外层
                          // DecoratedBox 跟随行宽，所以宽度动画天然带着底色走，
                          // 不需要 AnimatedSize（它会把 3px 投影一起裁掉）。
                          ClipRect(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              widthFactor: t,
                              child: Opacity(
                                opacity: t,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(
                                    label,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: scheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 揭开幕布 **且** 内容就绪之后才挂上 [child]，之后一直保留。
///
/// 注意别在这里加整块淡入：`FadeTransition` 在 opacity < 1 时是 saveLayer，
/// 面板（Retina 约 1400×1200）每帧重合成要 20~25ms，实测反而比"直接出现"
/// 多掉十几帧。
class _RevealGate extends StatefulWidget {
  const _RevealGate({
    required this.progress,
    required this.threshold,
    required this.canShow,
    required this.child,
    this.pending,
  });

  /// 展开进度（0 → 1）。
  final ValueListenable<double> progress;

  /// 进度达到该值才允许挂载。
  final double threshold;

  /// [progress] 之外的额外条件（如歌词文档是否就绪）。
  final bool Function() canShow;

  /// [canShow] 依赖的通知源；变化时重新判断一次。
  final Listenable? pending;

  final Widget child;

  @override
  State<_RevealGate> createState() => _RevealGateState();
}

class _RevealGateState extends State<_RevealGate> {
  /// 兜底时限：进度过半后若面板条件仍不满足（如歌词一直停在 `loading`），
  /// 到点无条件放行，避免右半屏永久空白。
  static const _fallbackDelay = Duration(milliseconds: 500);

  bool _shown = false;
  Timer? _fallback;

  @override
  void initState() {
    super.initState();
    _shown = _reached() && widget.canShow();
    if (_shown) return;
    widget.progress.addListener(_maybeShow);
    widget.pending?.addListener(_maybeShow);
    // 进度已过半、只等面板条件时，从此刻开始计时。
    if (_reached()) _startFallback();
  }

  @override
  void dispose() {
    _fallback?.cancel();
    widget.progress.removeListener(_maybeShow);
    widget.pending?.removeListener(_maybeShow);
    super.dispose();
  }

  bool _reached() => widget.progress.value >= widget.threshold;

  void _maybeShow() {
    if (_shown || !_reached()) return;
    _startFallback();
    if (!widget.canShow()) return;
    _detach();
    setState(() => _shown = true);
  }

  void _startFallback() => _fallback ??= Timer(_fallbackDelay, _forceShow);

  void _forceShow() {
    _fallback = null;
    if (_shown || !mounted) return;
    _detach();
    setState(() => _shown = true);
  }

  /// 显示过之后不再关心：拆掉监听与定时器，逐帧零开销。
  void _detach() {
    _fallback?.cancel();
    _fallback = null;
    widget.progress.removeListener(_maybeShow);
    widget.pending?.removeListener(_maybeShow);
  }

  @override
  Widget build(BuildContext context) =>
      _shown ? widget.child : const SizedBox.expand();
}
