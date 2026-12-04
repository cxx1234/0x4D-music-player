import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/list_density.dart';
import '../../core/database/database.dart';
import '../../core/services/player_service.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n.dart';
import '../../widgets/context_menu.dart';
import '../../widgets/song_tile.dart';
import '../song_info/song_info_dialog.dart';
import 'player_ui_state.dart';
import 'player_view_model.dart';

/// 列表上下边缘淡出的高度：行内容淡到透明（露出播放页底片），不是压一层实色。
const double _kQueueEdgeFade = 24;

/// 队列底部状态行文案：跟随循环/随机模式变化。
///
/// - off + 未随机：顺序播放（滚动到底显示「· 到底了」）
/// - off + 随机：随机播放（滚动到底显示「· 到底了」）
/// - all：循环整个列表（随机循环时也显示「随机播放」，到底不变）
/// - one：单曲循环
///
/// [atBottom]：列表滚动到底时传 true，追加「· 到底了」（仅不循环模式有意义）。
String queueFooterText(
  AppLocalizations l10n,
  PlayerRepeatMode repeatMode,
  bool isShuffled, {
  bool atBottom = false,
}) {
  switch (repeatMode) {
    case PlayerRepeatMode.one:
      return l10n.queueRepeatOne;
    case PlayerRepeatMode.all:
      return isShuffled ? l10n.queueShuffle : l10n.queueRepeatAll;
    case PlayerRepeatMode.off:
      final base = isShuffled ? l10n.queueShuffle : l10n.queueSequential;
      return atBottom ? '$base${l10n.queueAtBottomSuffix}' : base;
  }
}

/// 队列底部状态行图标：与文案同步。
IconData _queueFooterIcon(PlayerRepeatMode repeatMode, bool isShuffled) {
  switch (repeatMode) {
    case PlayerRepeatMode.one:
      return Icons.repeat_one_rounded;
    case PlayerRepeatMode.all:
      return isShuffled ? Icons.shuffle_rounded : Icons.repeat_rounded;
    case PlayerRepeatMode.off:
      return isShuffled ? Icons.shuffle_rounded : Icons.playlist_play_rounded;
  }
}

/// 判断固定行高列表的第 [index] 项是否落在可见区间 [pixels, pixels+viewportDimension) 内。
///
/// 部分可见也算可见；只有完全在视口外才返回 false（用于「定位」按钮显隐）。
bool isQueueItemInView({
  required int index,
  required double itemExtent,
  required double pixels,
  required double viewportDimension,
}) {
  final top = index * itemExtent;
  final bottom = top + itemExtent;
  return bottom > pixels && top < pixels + viewportDimension;
}

/// 当前播放队列视图：清空 / 选择删除 / 手动排序。
class QueueView extends StatefulWidget {
  final PlayerViewModel viewModel;
  final ThemeData theme;

  /// 窄版内嵌时传 true：「共 N 首」左侧加 margin（宽版右栏为 false，无 margin）。
  final bool isNarrow;

  /// 跨会话播放器界面状态：滚动位置/当前歌在此读写，重开不重滚。
  final PlayerUiState uiState;

  /// 点「播放列表」按钮新打开队列时为 true：挂载后若当前播放项不在视口内
  /// （即「定位」按钮可见）则自动定位到当前播放项。
  final bool locateOnOpen;

  const QueueView({
    super.key,
    required this.viewModel,
    required this.theme,
    this.isNarrow = false,
    required this.uiState,
    this.locateOnOpen = false,
  });

  @override
  State<QueueView> createState() => _QueueViewState();
}

class _QueueViewState extends State<QueueView> {
  bool _deleteMode = false;
  bool _reorderMode = false;
  final Set<int> _selectedIndices = {};
  late final ScrollController _scrollController;

  // 列表上方/下方是否还有内容：只在被裁掉的那一侧做边缘淡出。
  bool _topFaded = false;
  // 列表是否已滚到底（状态行据此显示「· 到底了」）。
  bool _bottomFaded = false;

  // 「定位」按钮：当前高亮项不在视口内时显示。
  bool _showLocate = false;

  // 上次已知的当前播放索引；变化时自动滚动到高亮项。
  int? _lastCurrentIndex;

  // 定位请求去重：同一帧内多次触发只排一次 post-frame 回调（队列被替换时会
  // 连发多次通知，每次都排一个 animateTo 会相互打架）。
  bool _scrollScheduled = false;

  // 边缘状态刷新去重（ScrollMetricsNotification 可能在布局期间连发）。
  bool _refreshScheduled = false;

  PlayerViewModel get vm => widget.viewModel;
  ThemeData get theme => widget.theme;

  // 展示用队列与当前下标：随机开启时用播放排列（effective），否则用逻辑队列。
  List<Song> get _displayQueue => vm.isShuffled ? vm.effectiveQueue : vm.queue;
  int get _displayIndex => vm.isShuffled ? vm.effectiveIndex : vm.currentIndex;

  // 展示位置 → 逻辑下标（供 jumpTo/removeFromQueue 使用）。
  int _toLogicalIndex(int displayIndex) =>
      vm.isShuffled ? vm.logicalIndexForEffective(displayIndex) : displayIndex;

  @override
  void initState() {
    super.initState();
    _lastCurrentIndex = _displayIndex;
    // 重开判断：当前歌与上次会话相同 → 恢复滚动位置；不同（离开期间切歌）→ 跟随当前歌。
    final follow = vm.currentSong?.id != widget.uiState.lastCurrentSongId;
    widget.uiState.lastCurrentSongId = vm.currentSong?.id;
    // 恢复旧偏移的前提：**队列没换过**（歌曲数与保存时一致）且不需要跟随当前歌。
    // 队列被替换后（如 65 首 → 42 首）旧偏移属于上一版内容，用它初始化会让
    // ScrollPosition 先超范围、再在 layout 中被纠正——曾因此触发
    // 'haveDimensions == (_lastMetrics != null)' 断言（歌词 → 播放队列切换 +
    // 队列被替换的场景）。
    final canRestore =
        !follow && widget.uiState.queueScrollItemCount == _displayQueue.length;
    _scrollController = ScrollController(
      initialScrollOffset: canRestore ? widget.uiState.queueScrollOffset : 0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.locateOnOpen) {
        // 点「播放列表」按钮新打开队列：当前播放项不在视口（等同「定位」按钮
        // 可见）→ 自动定位到当前项。
        if (_scrollController.hasClients &&
            !_isCurrentInView(_scrollController.position)) {
          _scrollToCurrent();
        }
      } else if (follow) {
        _scrollToCurrent();
      }
      // 无论走哪条分支都按真实位置同步一次：`_scrollToCurrent` 在「当前项已经
      // 在目标位置」时不会移动，也就不会发出滚动通知 —— 少了这一次，边缘淡出
      // 要等用户真正滚动/窗口重绘后才出现。
      _refreshScrollState();
    });
  }

  @override
  void didUpdateWidget(QueueView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_lastCurrentIndex != _displayIndex) {
      _lastCurrentIndex = _displayIndex;
      widget.uiState.lastCurrentSongId = vm.currentSong?.id;
      // 当前播放项变化后自动滚动到高亮位置（删除/拖拽模式下不打扰用户）。
      if (!_deleteMode && !_reorderMode) {
        _scheduleScrollToCurrent();
      }
    }
  }

  @override
  void dispose() {
    // 滚动偏移已由 _handleScroll 实时写回 uiState（dispose 时 Scrollable 已
    // detach、读不到 offset，不能在此时保存）。
    _scrollController.dispose();
    super.dispose();
  }

  // 队列固定紧凑档：itemExtent 保证滚动偏移精确（index * extent），
  // 不会像“逐行估算高度”那样在大列表下累积误差导致高亮滚动失效。
  // 行高与行组件必须同源，都读 [_kQueueDensity]。
  static const ListDensity _kQueueDensity = ListDensity.queue;
  static double get _kQueueTileExtent => _kQueueDensity.rowHeight;

  // 当前项距视口顶部的预留：避开顶部边缘淡出（约 24 高）。
  static const double _kCurrentTopInset = 30;

  /// 排一次"定位到当前播放项"（一帧内多次调用只生效一次）。
  void _scheduleScrollToCurrent() {
    if (_scrollScheduled) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      _scrollToCurrent();
    });
  }

  // 滚动到当前播放项并置于视口顶部下方（先快后慢 easeOutCubic，400ms）。
  void _scrollToCurrent() {
    if (!mounted) return;
    final index = _displayIndex;
    final queue = _displayQueue;
    if (index < 0 || index >= queue.length) return;
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    // ⚠️ 列表尚未拿到滚动范围（刚挂载 / 刚被替换）时 maxScrollExtent 无意义，
    // 此时发起动画会与 layout 中的尺寸纠正相互干扰，因此直接跳过。
    if (!position.hasContentDimensions) return;

    // 偏移 = index * 固定行高 - 顶部预留：当前项贴到视口顶部下方 30pt
    // （列表到底时钳制到底部）。
    final target = (index * _kQueueTileExtent - _kCurrentTopInset).clamp(
      0.0,
      position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleDeleteMode() {
    setState(() {
      _deleteMode = !_deleteMode;
      if (!_deleteMode) {
        _selectedIndices.clear();
      }
      _reorderMode = false;
      // 模式切换后列表重建，边缘状态一并复位。
      _topFaded = false;
      _bottomFaded = false;
    });
    // 下一帧列表重建完成后，按当前滚动位置重新计算边缘状态。
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshScrollState());
  }

  void _toggleReorderMode() {
    // 随机模式下展示的是排列坐标，与逻辑下标不一致，拖拽排序语义混乱——禁用。
    if (vm.isShuffled) return;
    setState(() {
      _reorderMode = !_reorderMode;
      if (_reorderMode) {
        _deleteMode = false;
        _selectedIndices.clear();
      }
      _topFaded = false;
      _bottomFaded = false;
    });
    // 下一帧列表重建完成后，按当前滚动位置重新计算边缘状态。
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshScrollState());
  }

  /// 下一帧刷新边缘状态（去重）。
  ///
  /// `ScrollMetricsNotification` 可能在布局期间派发，直接 `setState` 会触发
  /// 「build 期间 setState」；排到帧后统一处理。
  void _scheduleRefreshScrollState() {
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshScheduled = false;
      _refreshScrollState();
    });
  }

  // 按当前滚动位置重新计算边缘状态与定位按钮（模式切换/恢复后调用）。
  void _refreshScrollState() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    // 还没有滚动范围时 extentAfter 不可读（列表刚挂载）。
    if (!position.hasContentDimensions) return;
    final topFaded = position.extentBefore > 0;
    final bottomFaded = position.extentAfter > 0;
    final showLocate = !_isCurrentInView(position);
    if (topFaded != _topFaded ||
        bottomFaded != _bottomFaded ||
        showLocate != _showLocate) {
      setState(() {
        _topFaded = topFaded;
        _bottomFaded = bottomFaded;
        _showLocate = showLocate;
      });
    }
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.queueClearTitle),
        content: Text(context.l10n.queueClearConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.l10n.commonClear),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await vm.clearQueue();
    }
  }

  /// 队列行的右键菜单：「歌曲信息」+「从队列移除」。
  ///
  /// 没有「播放这首」——点行本身就是跳过去播（与歌曲行右键不含「播放」是同一条
  /// 理由）。菜单锚在行尾的菜单槽位，与歌曲行三点按钮同一位置。
  Future<void> _showRowMenu(BuildContext rowContext, int displayIndex) async {
    final rowRect = overlayRectOf(rowContext);
    if (rowRect == null) return;

    final queue = _displayQueue;
    if (displayIndex < 0 || displayIndex >= queue.length) return;
    final song = queue[displayIndex];

    final value = await showRowMenu<String>(
      context: rowContext,
      rowRect: rowRect,
      entries: [
        PopupMenuItem(value: 'info', child: Text(context.l10n.songInfoTitle)),
        PopupMenuItem(value: 'remove', child: Text(context.l10n.queueRemove)),
      ],
    );
    if (!mounted || value == null) return;
    if (value == 'info') {
      await showSongInfoDialog(context, song.id);
      return;
    }
    if (value != 'remove') return;
    // 随机模式下展示位置 ≠ 逻辑下标，必须换算（与批量删除同一处理）。
    await vm.removeFromQueue(_toLogicalIndex(displayIndex));
  }

  Future<void> _deleteSelected() async {
    // 先把选中项从展示位置换算成逻辑下标，再降序删除——
    // 随机模式下若直接按展示位置删，排列位移会让下标失效。
    final sorted = _selectedIndices.map(_toLogicalIndex).toList()
      ..sort((a, b) => b.compareTo(a));
    for (final i in sorted) {
      await vm.removeFromQueue(i);
    }
    if (!mounted) return;
    setState(() {
      _selectedIndices.clear();
      _deleteMode = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final queue = _displayQueue;
    if (queue.isEmpty) {
      return Center(
        child: Text(
          context.l10n.queueEmpty,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Column(
      children: [
        // 工具条：不铺背景色（播放页整页底片直接透上来），也不再有滚动阴影。
        Material(
          type: MaterialType.transparency,
          child: _buildToolbar(queue.length),
        ),
        // 列表：边缘淡出改成「行内容淡到透明」（ShaderMask + dstIn），不再压
        // 一层 surface 色遮罩 —— 播放页背景是封面底片，实色遮罩会在底片上
        // 切出一条硬边浅色带子。
        Expanded(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            // 必须每次 build 给一个新闭包：`RenderShaderMask` 的 setter 对
            // 「相等」的 callback 直接 return、不 markNeedsPaint，而实例方法
            // 的 tear-off 在多次 build 之间是 == 的 —— 用 tear-off 时窗口没
            // 重绘，淡出就不会随滚动状态出现。
            shaderCallback: (rect) =>
                _buildEdgeFadeShader(rect, _topFaded, _bottomFaded),
            child: NotificationListener<ScrollMetricsNotification>(
              // 尺寸/范围变化（挂载、恢复位置、队列增删）不会发 ScrollNotification，
              // 这里补一次，保证边缘淡出不用等用户滚动就正确。
              onNotification: (_) {
                _scheduleRefreshScrollState();
                return false;
              },
              child: NotificationListener<ScrollNotification>(
                onNotification: _handleScroll,
                child: Material(
                  type: MaterialType.transparency,
                  clipBehavior: Clip.hardEdge,
                  child: _reorderMode
                      ? _buildReorderableList(queue)
                      : _buildList(queue),
                ),
              ),
            ),
          ),
        ),
        // 状态行：始终钉在底部，不铺背景色（底片直接透上来）。
        if (!_deleteMode && !_reorderMode) _buildFooter(),
      ],
    );
  }

  // 当前高亮项是否在视口内（部分可见也算）——完全不可见时显示「定位」。
  bool _isCurrentInView(ScrollMetrics metrics) {
    final index = _displayIndex;
    if (index < 0 || index >= _displayQueue.length) return true;
    return isQueueItemInView(
      index: index,
      itemExtent: _kQueueTileExtent,
      pixels: metrics.pixels,
      viewportDimension: metrics.viewportDimension,
    );
  }

  // 滚动时实时保存偏移（供重开恢复）并更新「到底」状态、定位按钮显隐。
  bool _handleScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    // 持续写回：与 dispose 时机解耦（dispose 时 Scrollable 已 detach，读不到 offset）。
    // 同时记下当时的队列长度：队列若被替换过，这个偏移就不再可用于恢复。
    widget.uiState.queueScrollOffset = metrics.pixels;
    widget.uiState.queueScrollItemCount = _displayQueue.length;
    final topFaded = metrics.extentBefore > 0;
    final bottomFaded = metrics.extentAfter > 0;
    final showLocate = !_isCurrentInView(metrics);
    if (topFaded != _topFaded ||
        bottomFaded != _bottomFaded ||
        showLocate != _showLocate) {
      setState(() {
        _topFaded = topFaded;
        _bottomFaded = bottomFaded;
        _showLocate = showLocate;
      });
    }
    return false;
  }

  // 播放模式合并按钮三态图标：顺序 / 列表循环 / 随机循环。
  IconData _playModeIcon(PlayerRepeatMode repeat, bool shuffled) {
    if (repeat == PlayerRepeatMode.all) {
      return shuffled ? Icons.shuffle_rounded : Icons.repeat_rounded;
    }
    return Icons.playlist_play_rounded;
  }

  String _playModeTooltip(PlayerRepeatMode repeat, bool shuffled) {
    if (repeat == PlayerRepeatMode.all) {
      return shuffled
          ? context.l10n.queueShuffle
          : context.l10n.queueModeRepeatAll;
    }
    return context.l10n.queueSequential;
  }

  Widget _buildToolbar(int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          Padding(
            padding: EdgeInsets.only(left: widget.isNarrow ? 12 : 0),
            child: Text(
              context.l10n.queueTotalCount(count),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const Spacer(),
          if (_showLocate)
            IconButton(
              icon: const Icon(Icons.my_location_rounded, size: 20),
              tooltip: context.l10n.queueLocate,
              onPressed: _scrollToCurrent,
            ),
          if (_deleteMode) ...[
            IconButton(
              icon: const Icon(Icons.close, size: 20),
              tooltip: context.l10n.commonCancel,
              onPressed: _toggleDeleteMode,
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: Icon(
                Icons.delete_rounded,
                size: 20,
                color: _selectedIndices.isNotEmpty
                    ? theme.colorScheme.error
                    : null,
              ),
              tooltip: context.l10n.queueDeleteSelected(
                _selectedIndices.length,
              ),
              onPressed: _selectedIndices.isNotEmpty ? _deleteSelected : null,
            ),
          ] else if (_reorderMode) ...[
            IconButton(
              icon: const Icon(Icons.check, size: 20),
              tooltip: context.l10n.playlistDoneSorting,
              onPressed: _toggleReorderMode,
            ),
          ] else ...[
            // 随机模式下展示的是排列坐标，拖拽排序语义混乱——隐藏手动排序入口。
            // 条件按钮放在常驻按钮左侧：出现/消失只影响左侧，不挤动最右常驻按钮。
            if (!vm.isShuffled)
              IconButton(
                icon: const Icon(Icons.reorder_rounded, size: 20),
                tooltip: context.l10n.playlistManualSort,
                onPressed: _toggleReorderMode,
              ),
            IconButton(
              icon: const Icon(Icons.checklist_rounded, size: 20),
              tooltip: context.l10n.queueSelectDelete,
              onPressed: _toggleDeleteMode,
            ),
            IconButton(
              icon: const Icon(Icons.delete_sweep_rounded, size: 20),
              tooltip: context.l10n.queueClearTooltip,
              onPressed: _confirmClear,
            ),
            // 单曲循环独立按钮（单曲循环时高亮，关闭回到基础模式）。
            IconButton(
              icon: Icon(
                Icons.repeat_one_rounded,
                size: 20,
                color: vm.repeatMode == PlayerRepeatMode.one
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              tooltip: context.l10n.queueSingleRepeat,
              onPressed: vm.toggleSingleRepeat,
            ),
            // 播放模式合并按钮：顺序 / 列表循环 / 随机循环 三态循环。
            // 单曲循环时显示基础模式但不高亮（由单曲循环按钮高亮）。
            // 常驻按钮最右：随机开关/定位显隐都不会移动播放模式与单曲循环。
            IconButton(
              icon: Icon(
                _playModeIcon(vm.baseRepeatMode, vm.isShuffled),
                // playlist_play_rounded 字形留白多、观感偏小，放大到 22 与其他图标看齐。
                size: vm.baseRepeatMode == PlayerRepeatMode.all ? 20 : 22,
                color: vm.repeatMode != PlayerRepeatMode.one
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              tooltip: context.l10n.queuePlayModeTooltip(
                _playModeTooltip(vm.baseRepeatMode, vm.isShuffled),
              ),
              onPressed: vm.cyclePlayMode,
            ),
          ],
        ],
      ),
    );
  }

  /// 上下边缘淡出的 shader：只把**被裁掉的那一侧**的 alpha 渐变到 0。
  ///
  /// [BlendMode.dstIn] 用 shader 的 alpha 乘行内容的 alpha，所以行是淡成
  /// 透明（底片自然透出来），不会像实色遮罩那样在底片上留一条硬边色带。
  Shader _buildEdgeFadeShader(Rect rect, bool topFaded, bool bottomFaded) {
    const opaque = Color(0xFF000000);
    const transparent = Color(0x00000000);
    final height = rect.height;
    if (height <= 0) {
      return const LinearGradient(colors: [opaque, opaque]).createShader(rect);
    }
    final stop = math.min(_kQueueEdgeFade, height / 3) / height;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        topFaded ? transparent : opaque,
        opaque,
        opaque,
        bottomFaded ? transparent : opaque,
      ],
      stops: [0, stop, 1 - stop, 1],
    ).createShader(rect);
  }

  Widget _buildFooter() {
    final icon = _queueFooterIcon(vm.repeatMode, vm.isShuffled);
    final text = queueFooterText(
      context.l10n,
      vm.repeatMode,
      vm.isShuffled,
      // 列表滚动到底（extentAfter == 0）时才显示「· 到底了」。
      atBottom: !_bottomFaded,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<Song> queue) {
    final displayIndex = _displayIndex;
    return ListView.builder(
      controller: _scrollController,
      itemExtent: _kQueueTileExtent,
      padding: const EdgeInsets.symmetric(vertical: 4),
      itemCount: queue.length,
      itemBuilder: (context, index) {
        final song = queue[index];
        final isCurrent = index == displayIndex;
        final isDimmed = vm.isShuffled && !isCurrent && index < displayIndex;
        return _buildListTile(song, index, isCurrent, isDimmed: isDimmed);
      },
    );
  }

  Widget _buildReorderableList(List<Song> queue) {
    final displayIndex = _displayIndex;
    return ReorderableListView.builder(
      scrollController: _scrollController,
      itemExtent: _kQueueTileExtent,
      padding: const EdgeInsets.symmetric(vertical: 4),
      buildDefaultDragHandles: false,
      itemCount: queue.length,
      onReorderItem: (oldIndex, newIndex) {
        vm.moveInQueue(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final song = queue[index];
        final isCurrent = index == displayIndex;
        final isDimmed = vm.isShuffled && !isCurrent && index < displayIndex;
        return _buildListTile(
          song,
          index,
          isCurrent,
          isDimmed: isDimmed,
          key: ValueKey(song.filePath),
        );
      },
    );
  }

  Widget _buildListTile(
    Song song,
    int index,
    bool isCurrent, {
    bool isDimmed = false,
    Key? key,
  }) {
    // 随机模式下当前歌之前的已播部分置灰淡出（Apple Music 风格）。
    return Opacity(
      opacity: isDimmed ? 0.45 : 1.0,
      child: SongTile(
        key: key,
        song: song,
        // 队列固定紧凑档（不随设置），与 [_kQueueTileExtent] 同源。
        density: _kQueueDensity,
        isCurrentSong: isCurrent,
        // 队列行以 leading（播放图标/序号）指示当前项，且不显示封面，
        // 故 isPlaying 实际不参与绘制；仍按统一约定传入。
        isPlaying: isCurrent && vm.isPlaying,
        // 队列用 leading 指示当前项（播放图标/序号），隐藏行尾音量图标避免重复
        showCurrentIndicator: false,
        // 排序/删除模式下关掉右键：那两个模式里行上的手势已经是拖拽/勾选，
        // 再弹一个只含「从队列移除」的菜单只会打架。
        onSecondaryTap: (rowContext, song) => _showRowMenu(rowContext, index),
        contextMenuEnabled: !_deleteMode && !_reorderMode,
        onTap: _deleteMode
            ? () {
                setState(() {
                  if (_selectedIndices.contains(index)) {
                    _selectedIndices.remove(index);
                  } else {
                    _selectedIndices.add(index);
                  }
                });
              }
            : (isCurrent ? null : () => vm.jumpTo(_toLogicalIndex(index))),
        // 尾部补白把「槽位 → 标题」补到与其它列表一致的紧凑档间距；
        // 序号右对齐，间距不随位数变化。
        leading: Padding(
          padding: EdgeInsetsDirectional.only(
            end: _kQueueDensity.leadingEndPadding,
          ),
          child: _deleteMode
              ? Checkbox(
                  value: _selectedIndices.contains(index),
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        _selectedIndices.add(index);
                      } else {
                        _selectedIndices.remove(index);
                      }
                    });
                  },
                )
              : _reorderMode
              ? ReorderableDragStartListener(
                  index: index,
                  child: SizedBox(
                    width: _kQueueDensity.leadingSlotWidth,
                    height: _kQueueDensity.leadingSlotHeight,
                    child: Center(
                      child: Icon(
                        Icons.drag_handle,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : SizedBox(
                  width: _kQueueDensity.leadingSlotWidth,
                  height: _kQueueDensity.leadingSlotHeight,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: isCurrent
                        ? Icon(
                            Icons.play_arrow_rounded,
                            color: theme.colorScheme.primary,
                            size: 20,
                          )
                        : Text(
                            '${index + 1}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                ),
        ),
      ),
    );
  }
}
