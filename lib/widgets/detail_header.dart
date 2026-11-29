import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'play_all_button.dart';

/// 详情块尺寸分档。
enum DetailHeaderForm { compact, regular, tall }

/// 分档边界（窗口高度，逻辑像素）。
const double kDetailHeaderCompactMaxHeight = 820;
const double kDetailHeaderTallMinHeight = 1080;

/// 详情块布局解析结果：分档 + 封面边长 + 垂直内边距（逻辑像素）。
@immutable
class DetailHeaderLayout {
  final DetailHeaderForm form;
  final double coverSize;
  final double verticalPadding;

  const DetailHeaderLayout({
    required this.form,
    required this.coverSize,
    required this.verticalPadding,
  });

  /// 头部总高（封面高 + 上下内边距）；右列最高 164（标题两行），低于最小封面，
  /// 所以封面恒为最高元素，总高可由此直接算出。
  double get height => coverSize + verticalPadding * 2;
}

/// 按窗口高度解析详情块尺寸（专辑/播放列表/我的收藏三处共用的唯一出处）。
///
/// 高度分三档，让详情块在矮窗口少占列表空间、在高窗口把封面放大：
/// - `< 820` → compact：封面 170、垂直内边距 22（总高 214）
/// - `< 1080` → regular：封面 180、垂直内边距 28（总高 236）
/// - `>= 1080` → tall：封面 210、垂直内边距 32（总高 274）
///
/// 最小封面 170 仍高于两行标题的右列（164），封面始终是决定总高的元素，
/// 标题换行不会让头部跳动。
DetailHeaderLayout resolveDetailHeaderLayout(double windowHeight) {
  if (windowHeight < kDetailHeaderCompactMaxHeight) {
    return const DetailHeaderLayout(
      form: DetailHeaderForm.compact,
      coverSize: 170,
      verticalPadding: 22,
    );
  }
  if (windowHeight < kDetailHeaderTallMinHeight) {
    return const DetailHeaderLayout(
      form: DetailHeaderForm.regular,
      coverSize: 180,
      verticalPadding: 28,
    );
  }
  return const DetailHeaderLayout(
    form: DetailHeaderForm.tall,
    coverSize: 210,
    verticalPadding: 32,
  );
}

/// 封面块：圆角裁切 + 0.5px 淡描边（亮色封面压在亮背景上时仍能看出边界）。
Widget _coverFrame({
  required ThemeData theme,
  required double size,
  required double radius,
  required Widget child,
}) {
  return Container(
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        width: 0.5,
      ),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: size, height: size, child: child),
    ),
  );
}

/// 详情块标题（`headlineSmall` + bold，最多 2 行）。
Widget _titleText(ThemeData theme, String title) {
  return Text(
    title,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
  );
}

/// 详情页头部：封面块 + 标题 + 副标题 + 信息 + 可选操作。
///
/// 供专辑详情、播放列表详情、我的收藏、歌手详情等「信息块 + 播放全部」详情块复用。
/// - 封面尺寸随窗口高度分档（见 [resolveDetailHeaderLayout]）。[coverBuilder]
///   会拿到解析出的边长与圆角（[kCoverRadius]），调用方据此创建
///   `CachedAlbumArt` / `PlaylistCover` / 占位容器，尺寸只有这一个出处。
/// - [coverBuilder] 为 null 时只渲染文本列（歌手详情没有歌手图片，用这种纯文字条）。
/// - 封面外叠 0.5px 淡描边，压住浅色封面与背景同色的情况。
/// - 自带 `Material(color: surface, elevation: 0)` + 底边线，与下方列表区分隔。
/// - [action] 通常放 [PlayAllButton]，位于信息文本下方。
/// - 右侧文本列相对封面垂直居中：封面高于文本时上下留白均分。
///
/// 使用：
/// ```dart
/// DetailHeader(
///   coverBuilder: (size, radius) => CachedAlbumArt(
///     size: size,
///     borderRadius: radius,
///     ...
///   ),
///   title: album.name,
///   subtitle: album.artist,
///   info: '${songs.length} 首歌曲',
///   action: PlayAllButton(onPlayAll: _playAll),
/// )
/// ```
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    this.coverBuilder,
    required this.title,
    this.subtitle,
    this.year,
    this.info,
    this.action,
  });

  /// 封面圆角（与封面边长一起传给 [coverBuilder]）。
  static const double kCoverRadius = 12;

  /// 头部左右内边距与「封面 ↔ 文本列」间距。
  /// 折叠脚本（[CollapsibleDetailHeader]）要据此算出飞行按钮的起止位置。
  static const double kHorizontalPadding = 40;
  static const double kContentGap = 36;

  /// 封面构建器：参数是解析出的正方边长与圆角；为 null 时只渲染文本列。
  final Widget Function(double size, double radius)? coverBuilder;

  /// 标题。
  final String title;

  /// 副标题（可选）。
  final String? subtitle;

  /// 发行年份（可选）：与 [subtitle] 同一行显示为 `Artist · 2019`。
  final int? year;

  /// 信息文本，如「12 首歌曲」。
  final String? info;

  /// 操作区，如 [PlayAllButton]。
  final Widget? action;

  /// 副标题行：`Artist · 2019`（缺哪个就省哪个）。
  String get _subtitleLine =>
      [?subtitle, if (year != null) '$year'].join(' · ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = resolveDetailHeaderLayout(MediaQuery.sizeOf(context).height);
    return Material(
      color: theme.colorScheme.surface,
      elevation: 0,
      shape: Border(
        bottom: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: kHorizontalPadding,
          vertical: layout.verticalPadding,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (coverBuilder != null) ...[
              _coverFrame(
                theme: theme,
                size: layout.coverSize,
                radius: kCoverRadius,
                child: coverBuilder!(layout.coverSize, kCoverRadius),
              ),
              const SizedBox(width: kContentGap),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _titleText(theme, title),
                  if (subtitle != null || year != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _subtitleLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (info != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      info!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (action != null) ...[const SizedBox(height: 12), action!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 可折叠详情块：展开时是完整 [DetailHeader]，页面开始滚动后吸附收起成一行
/// `信息文本 ───── [播放全部]`。
///
/// 只有**展开 / 折叠**两个状态（滚动阈值触发 + [kFoldDuration] 动画），不会停在
/// 半折的中间态；「播放全部」始终是**同一个按钮**，在展开位置（信息文本下方）
/// 与折叠位置的右缘之间做位移动画，读起来是从左下方「飞」到右侧。
///
/// 页面把同一个 [scrollController] 交给下方列表：[scrollController] 滚过
/// [kCollapseThreshold] 即折叠，回到起点即展开。[progress] 暴露
/// 0（展开）→ 1（折叠）的进度，供 `DetailTopBar.titleOpacity` 淡入顶栏标题。
class CollapsibleDetailHeader extends StatefulWidget {
  const CollapsibleDetailHeader({
    super.key,
    required this.scrollController,
    required this.progress,
    required this.title,
    this.subtitle,
    this.year,
    required this.info,
    this.collapsedInfo,
    this.coverBuilder,
    required this.onPlayAll,
    this.playAllEnabled = true,
  });

  /// 折叠行高度；比按钮（48）高出 8，上下各留 4px，按钮不会贴着底边线。
  static const double kCollapsedHeight = 56;

  /// 滚动超过该距离即折叠（回到 0 展开）；带回差，避免边界抖动。
  static const double kCollapseThreshold = 12;

  /// 折叠 / 展开动画时长。
  static const Duration kFoldDuration = Duration(milliseconds: 220);

  /// 下方列表使用的滚动控制器（监听它决定何时折叠）。
  final ScrollController scrollController;

  /// 折叠进度：0 = 展开，1 = 折叠。页面的 `DetailTopBar.titleOpacity` 用它。
  final ValueNotifier<double> progress;

  final String title;
  final String? subtitle;
  final int? year;

  /// 展开态信息行，同时也是折叠行左侧的默认文本。
  final String info;

  /// 折叠行文本；为空时用 [info]。
  final String? collapsedInfo;

  /// 封面构建器，与 [DetailHeader.coverBuilder] 相同；为 null 时不显示封面。
  final Widget Function(double size, double radius)? coverBuilder;

  /// 「播放全部」回调（按钮在展开与折叠态共用）。
  final VoidCallback onPlayAll;

  /// 列表为空时禁用「播放全部」（与 `PlayAllButton.enabled` 同义）。
  final bool playAllEnabled;

  @override
  State<CollapsibleDetailHeader> createState() =>
      _CollapsibleDetailHeaderState();
}

class _CollapsibleDetailHeaderState extends State<CollapsibleDetailHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fold = AnimationController(
    vsync: this,
    duration: CollapsibleDetailHeader.kFoldDuration,
    reverseDuration: CollapsibleDetailHeader.kFoldDuration,
  );

  late final Animation<double> _curve = CurvedAnimation(
    parent: _fold,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  /// 展开态「歌手 · 年份 + 数量 · 时长」块与「播放全部」的实测位置/尺寸：
  /// 折叠后两者都要精确落到目标位置，不能靠手写常量。
  final _metaKey = GlobalKey();
  final _buttonKey = GlobalKey();
  Rect? _metaRect;
  Size? _buttonSize;

  /// 没量到之前按 Material 最小点击区 48 估。
  double get _buttonHeight => _buttonSize?.height ?? 48;

  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
    _fold.addListener(_reportProgress);
  }

  @override
  void didUpdateWidget(covariant CollapsibleDetailHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_onScroll);
      widget.scrollController.addListener(_onScroll);
    }
    if (oldWidget.progress != widget.progress) {
      // 新 notifier 立刻拿到当前进度，避免顶栏标题停在旧值。
      widget.progress.value = _curve.value;
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    _fold.dispose();
    super.dispose();
  }

  void _reportProgress() => widget.progress.value = _curve.value;

  /// 折叠会让出多少高度给列表：这段高度同时也从列表的可滚动距离里扣掉。
  double get _collapseDelta =>
      resolveDetailHeaderLayout(MediaQuery.sizeOf(context).height).height -
      CollapsibleDetailHeader.kCollapsedHeight;

  /// 动画进行中不响应滚动，否则高度变化引起的布局抖动会反复触发阈值。
  void _onScroll() {
    if (_fold.isAnimating || !widget.scrollController.hasClients) return;
    final position = widget.scrollController.position;
    if (!position.hasContentDimensions) return;
    final offset = position.pixels;

    if (!_collapsed) {
      if (offset <= CollapsibleDetailHeader.kCollapseThreshold) return;
      // 回弹途中（已过底）不折叠，等弹簧回到范围内再说。
      if (offset > position.maxScrollExtent) return;
      // 折叠后可视区变高 delta、可滚动距离同步减少 delta。剩余距离不够时折叠会
      // 把列表直接变成"滚不动"，offset 被夹回 0，紧接着又满足"回到顶部展开"，
      // 表现为吸上去又弹回来。这种情况不值得折叠，保持展开即可。
      if (position.maxScrollExtent <= _collapseDelta) return;
      _setCollapsed(true);
    } else if (offset <= 0) {
      _setCollapsed(false);
    }
  }

  void _setCollapsed(bool collapsed) {
    setState(() => _collapsed = collapsed);
    collapsed ? _fold.forward() : _fold.reverse();
  }

  /// 首帧后量一次展开态的位置：文本块（相对本组件）与按钮尺寸。
  /// 只有真的变化才 `setState`，避免 post-frame → rebuild 的自激循环。
  void _measure() {
    if (!mounted) return;
    final self = context.findRenderObject();
    if (self is! RenderBox || !self.hasSize) return;

    var metaRect = _metaRect;
    final metaBox = _metaKey.currentContext?.findRenderObject();
    if (metaBox is RenderBox && metaBox.hasSize) {
      metaRect =
          metaBox.localToGlobal(Offset.zero, ancestor: self) & metaBox.size;
    }

    var buttonSize = _buttonSize;
    final buttonBox = _buttonKey.currentContext?.findRenderObject();
    if (buttonBox is RenderBox && buttonBox.hasSize) {
      buttonSize = buttonBox.size;
    }

    if (metaRect == _metaRect && buttonSize == _buttonSize) return;
    setState(() {
      _metaRect = metaRect;
      _buttonSize = buttonSize;
    });
  }

  /// 折叠行副标题：`歌手 · 年份`（缺哪个就省哪个）。
  String get _subtitleLine =>
      [?widget.subtitle, if (widget.year != null) '${widget.year}'].join(' · ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = resolveDetailHeaderLayout(MediaQuery.sizeOf(context).height);
    final expanded = layout.height;
    final subtitleLine = _subtitleLine;

    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final t = _curve.value;
        return Material(
          color: theme.colorScheme.surface,
          elevation: 0,
          shape: Border(
            bottom: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: SizedBox(
            height: lerpDouble(
              expanded,
              CollapsibleDetailHeader.kCollapsedHeight,
              t,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final metaRect = _metaRect;
                return ClipRect(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: t > 0.5,
                          child: ExcludeSemantics(
                            excluding: t > 0.5,
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              maxHeight: double.infinity,
                              child: _buildExpandedLayer(
                                theme,
                                layout,
                                subtitleLine,
                                t,
                                // 量到位置之前由占位那份顶上，量到后换成飞行块。
                                showInlineMeta: metaRect == null,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (metaRect != null)
                        _buildFlyingMeta(
                          theme,
                          subtitleLine,
                          metaRect,
                          width,
                          t,
                        ),
                      _buildFlyingButton(width, layout, expanded, t),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// 展开层：封面 + 标题淡出，文本块与按钮只留占位（由上层飞行块绘制）。
  Widget _buildExpandedLayer(
    ThemeData theme,
    DetailHeaderLayout layout,
    String subtitleLine,
    double t, {
    required bool showInlineMeta,
  }) {
    final cover = widget.coverBuilder;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: DetailHeader.kHorizontalPadding,
        vertical: layout.verticalPadding,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (cover != null) ...[
            Opacity(
              // 封面比标题更快退场，飞行中的文字不会压在它上面。
              opacity: (1 - 1.8 * t).clamp(0.0, 1.0),
              child: _coverFrame(
                theme: theme,
                size: layout.coverSize,
                radius: DetailHeader.kCoverRadius,
                child: cover(layout.coverSize, DetailHeader.kCoverRadius),
              ),
            ),
            const SizedBox(width: DetailHeader.kContentGap),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(opacity: 1 - t, child: _titleText(theme, widget.title)),
                const SizedBox(height: 4),
                Opacity(
                  opacity: showInlineMeta ? 1 : 0,
                  child: KeyedSubtree(
                    key: _metaKey,
                    child: _buildMeta(theme, subtitleLine),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(height: _buttonHeight),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 两行文字：`歌手 · 年份` / `数量 · 总时长`（展开与折叠同一套样式，只有位置变）。
  Widget _buildMeta(ThemeData theme, String subtitleLine) {
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (subtitleLine.isNotEmpty) ...[
          Text(
            subtitleLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
          const SizedBox(height: 4),
        ],
        Text(
          widget.collapsedInfo ?? widget.info,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ],
    );
  }

  /// 文本块从展开位置飞到折叠行：左缘对准内边距、右缘给按钮留位、垂直居中。
  Widget _buildFlyingMeta(
    ThemeData theme,
    String subtitleLine,
    Rect rect,
    double width,
    double t,
  ) {
    final endWidth =
        (width -
                DetailHeader.kHorizontalPadding * 2 -
                (_buttonSize?.width ?? 120) -
                12)
            .clamp(0.0, double.infinity)
            .toDouble();
    final endTop = (CollapsibleDetailHeader.kCollapsedHeight - rect.height) / 2;
    return Positioned(
      left: lerpDouble(rect.left, DetailHeader.kHorizontalPadding, t),
      top: lerpDouble(rect.top, endTop, t),
      width: lerpDouble(rect.width, endWidth, t),
      child: IgnorePointer(
        ignoring: t < 0.5,
        child: ExcludeSemantics(
          excluding: t < 0.5,
          child: _buildMeta(theme, subtitleLine),
        ),
      ),
    );
  }

  /// 展开位置：信息文本下方左侧；折叠位置：折叠行右缘。
  Widget _buildFlyingButton(
    double width,
    DetailHeaderLayout layout,
    double expanded,
    double t,
  ) {
    final buttonHeight = _buttonHeight;
    final startLeft =
        DetailHeader.kHorizontalPadding +
        (widget.coverBuilder == null
            ? 0
            : layout.coverSize + DetailHeader.kContentGap);
    final startTop = expanded - layout.verticalPadding - buttonHeight;
    final endTop =
        (CollapsibleDetailHeader.kCollapsedHeight - buttonHeight) / 2;
    final endLeft = _buttonSize == null
        ? startLeft
        : width - DetailHeader.kHorizontalPadding - _buttonSize!.width;

    return Positioned(
      left: lerpDouble(startLeft, endLeft, t),
      top: lerpDouble(startTop, endTop, t),
      child: KeyedSubtree(
        key: _buttonKey,
        child: PlayAllButton(
          onPlayAll: widget.onPlayAll,
          enabled: widget.playAllEnabled,
        ),
      ),
    );
  }
}
