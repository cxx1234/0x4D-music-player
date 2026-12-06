import '../core/constants/layout.dart';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'blurred_cover_backdrop.dart';
import 'play_all_button.dart';

/// 详情块尺寸分档。
enum DetailHeaderForm { compact, regular, tall }

/// 详情块标题的排版档位。
enum DetailHeaderTitleStyle {
  /// 大而极轻：专辑详情的主视觉（`displaySmall` + `w100`）。
  hero,

  /// 小一号的粗体：播放列表 / 我的收藏（`headlineLarge` + `w700`）。
  bold,
}

/// 分档边界（窗口高度，逻辑像素）。
const double kDetailHeaderCompactMaxHeight = 820;
const double kDetailHeaderTallMinHeight = 1080;

/// 折叠行里文本块与按钮之间的间隙；文本列右缘按它让位，超长省略。
const double _kMetaButtonGap = 12;

/// 详情块模糊底片的 scrim 强度：这里的字比 hero 小，压得重一些，
/// 主题的 onSurface / onSurfaceVariant 才稳定够对比度。
const double kDetailHeaderBackdropScrim = 0.70;

/// 详情页歌曲列表的内边距。
///
/// **左 24 + 行首 16 = 40**，与 [DetailHeader.kHorizontalPadding] 同值：曲目封面、
/// 头部封面、以及滚动折叠后停在左侧的统计信息，三者在同一条竖线上
/// （`_buildFlyingMeta` 的折叠落点就是 `kHorizontalPadding`）。
/// 顶部 / 底部 16：正在播放的高亮行不贴着详情块底边线；右 16 与其它歌曲列表一致。
const EdgeInsets kDetailSongListPadding = EdgeInsets.fromLTRB(
  24,
  kContentInset,
  kContentInset,
  kContentInset,
);

/// 详情块的模糊底片：封面放大模糊 + 主题背景色 scrim，铺满整块头部。
Widget _backdrop(BuildContext context, String artPath) {
  final scheme = Theme.of(context).colorScheme;
  return BlurredCoverBackdrop(
    artPath: artPath,
    scrim: scheme.surface.withValues(alpha: kDetailHeaderBackdropScrim),
  );
}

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

/// 详情块标题（最多 2 行）。
/// [DetailHeaderTitleStyle.hero] 单行字号：36（大而极轻的主视觉）。
const double kDetailHeaderTitleSize = 36;

/// [DetailHeaderTitleStyle.hero] 要换行时降到 26：两行约 64px，
/// 仍塞得进最小档（封面 170）的右列，头部不会被长标题撑高，
/// 飞行按钮也不会被裁在盒子里。
const double kDetailHeaderTitleWrappedSize = 26;

/// [DetailHeaderTitleStyle.bold] 单行的兜底字号；正常取主题 `headlineLarge`。
const double kDetailHeaderBoldTitleSize = 32;

/// [DetailHeaderTitleStyle.bold] 要换行时降到的字号（两行约 58px）。
const double kDetailHeaderBoldTitleWrappedSize = 24;

/// 解析出的标题样式：基础 `TextStyle`（已含字重）+ 单行 / 换行两档字号。
@immutable
class DetailHeaderTitleSpec {
  const DetailHeaderTitleSpec({
    required this.base,
    required this.size,
    required this.wrappedSize,
  });

  final TextStyle? base;
  final double size;
  final double wrappedSize;
}

/// 按档位从主题取字号，字重在这里统一（调用方不自己拼样式）。
DetailHeaderTitleSpec resolveDetailHeaderTitleSpec(
  ThemeData theme,
  DetailHeaderTitleStyle style,
) {
  switch (style) {
    case DetailHeaderTitleStyle.hero:
      return DetailHeaderTitleSpec(
        base: theme.textTheme.displaySmall?.copyWith(
          fontWeight: FontWeight.w100,
        ),
        size: kDetailHeaderTitleSize,
        wrappedSize: kDetailHeaderTitleWrappedSize,
      );
    case DetailHeaderTitleStyle.bold:
      final base = theme.textTheme.headlineLarge;
      final size = base?.fontSize ?? kDetailHeaderBoldTitleSize;
      return DetailHeaderTitleSpec(
        base: base?.copyWith(fontWeight: FontWeight.w700),
        size: size,
        wrappedSize: math.min(kDetailHeaderBoldTitleWrappedSize, size),
      );
  }
}

/// 标题：单行用大字号，换行就自动降一号（同 `maxLines: 2`，超长省略）。
Widget _titleText(ThemeData theme, String title, DetailHeaderTitleStyle style) {
  final spec = resolveDetailHeaderTitleSpec(theme, style);
  return LayoutBuilder(
    builder: (context, constraints) {
      final size = _titleSize(
        context: context,
        text: title,
        spec: spec,
        maxWidth: constraints.maxWidth,
      );
      return Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: spec.base?.copyWith(fontSize: size),
      );
    },
  );
}

/// 一行排得下就保持大字号，否则降档 —— 用一次 `TextPainter` 试排，纯函数式、可测。
double _titleSize({
  required BuildContext context,
  required String text,
  required DetailHeaderTitleSpec spec,
  required double maxWidth,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: spec.base?.copyWith(fontSize: spec.size),
    ),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: maxWidth);
  final fitsOneLine = !painter.didExceedMaxLines;
  painter.dispose();
  return fitsOneLine ? spec.size : spec.wrappedSize;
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
    this.backdropArt,
    this.titleStyle = DetailHeaderTitleStyle.hero,
  });

  /// 封面文件路径：非空时用它铺一层模糊底片（专辑详情的「封面色调」头部）。
  final String? backdropArt;

  /// 标题排版档位：专辑详情用 [DetailHeaderTitleStyle.hero]（默认），
  /// 播放列表 / 我的收藏用 [DetailHeaderTitleStyle.bold]（小一号的粗体）。
  final DetailHeaderTitleStyle titleStyle;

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
    final content = Padding(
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
                _titleText(theme, title, titleStyle),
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
    );

    final art = backdropArt;
    return Material(
      color: theme.colorScheme.surface,
      elevation: 0,
      shape: Border(
        bottom: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: art == null
          ? content
          : Stack(
              children: [
                Positioned.fill(child: _backdrop(context, art)),
                content,
              ],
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
    this.backdropArt,
    this.topInset = 0,
    this.titleStyle = DetailHeaderTitleStyle.hero,
  });

  /// 封面文件路径：非空时展开态铺一层模糊底片，折叠过程中随进度淡出。
  final String? backdropArt;

  /// 标题排版档位，与 [DetailHeader.titleStyle] 同义。
  final DetailHeaderTitleStyle titleStyle;

  /// 顶栏高度：页面开了 `extendBodyBehindAppBar` 时传它，头部整体下移，
  /// 模糊底片顺带盖住顶栏那段（顶栏透明时看到的就是它）。
  final double topInset;

  /// 折叠行高度；比按钮（48）高出 8，上下各留 4px，按钮不会贴着底边线。
  static const double kCollapsedHeight = 56;

  /// 滚动超过该距离即折叠（回到 0 展开）；带回差，避免边界抖动。
  static const double kCollapseThreshold = 12;

  /// 折叠 / 展开动画时长。
  static const Duration kFoldDuration = Duration(milliseconds: 220);

  /// 折叠行按钮的右缘留白；展开态用的是 [DetailHeader.kHorizontalPadding]，
  /// 折叠行更靠外，按钮不会被挤到文本列上。
  static const double kCollapsedRightPadding = 20;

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

  /// 内容盒（顶栏那段之外）的 key：飞行块的坐标都相对它，测量也必须以它为基准。
  final _boxKey = GlobalKey();

  /// 展开层的 key：标题换成两行（大字号）时内容会比分档高度高，得按实测放开。
  final _expandedKey = GlobalKey();

  /// 展开层的实测高度（0 = 还没量到）。
  double _expandedExtent = 0;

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
    // 基准是内容盒而不是整块 Material：开了 topInset 后两者差一个顶栏高度，
    // 用 Material 当基准会把飞行文本整体画低一截（压到播放全部上）。
    final self = _boxKey.currentContext?.findRenderObject();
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

    var expandedExtent = _expandedExtent;
    final expandedBox = _expandedKey.currentContext?.findRenderObject();
    if (expandedBox is RenderBox && expandedBox.hasSize) {
      expandedExtent = expandedBox.size.height;
    }

    if (metaRect == _metaRect &&
        buttonSize == _buttonSize &&
        expandedExtent == _expandedExtent) {
      return;
    }
    setState(() {
      _metaRect = metaRect;
      _buttonSize = buttonSize;
      _expandedExtent = expandedExtent;
    });
  }

  /// 折叠行副标题：`歌手 · 年份`（缺哪个就省哪个）。
  String get _subtitleLine =>
      [?widget.subtitle, if (widget.year != null) '${widget.year}'].join(' · ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = resolveDetailHeaderLayout(MediaQuery.sizeOf(context).height);
    // 分档高度是「封面 + 内边距」的期望值；标题两行（36px 大字号）时右列更高，
    // 展开态要按实测放开，否则按钮会被裁在盒子里、飞行位置也会压到信息行。
    final expanded = math.max(layout.height, _expandedExtent);
    final subtitleLine = _subtitleLine;

    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

    return AnimatedBuilder(
      animation: _curve,
      builder: (context, _) {
        final t = _curve.value;
        final art = widget.backdropArt;
        return Material(
          color: theme.colorScheme.surface,
          elevation: 0,
          shape: Border(
            bottom: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Stack(
            // 底片高度固定（顶栏 + 展开高），只栅格化一次；折叠时由 Stack 裁掉下半，
            // 透明度随进度收回，折叠行仍是干净的 surface。
            clipBehavior: Clip.hardEdge,
            children: [
              if (art != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: widget.topInset + expanded,
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: _backdrop(context, art),
                  ),
                ),
              Padding(
                padding: EdgeInsets.only(top: widget.topInset),
                child: SizedBox(
                  key: _boxKey,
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
              ),
            ],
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
      key: _expandedKey,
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
                Opacity(
                  opacity: 1 - t,
                  child: _titleText(theme, widget.title, widget.titleStyle),
                ),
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
                DetailHeader.kHorizontalPadding -
                CollapsibleDetailHeader.kCollapsedRightPadding -
                (_buttonSize?.width ?? 120) -
                _kMetaButtonGap)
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
        : width -
              CollapsibleDetailHeader.kCollapsedRightPadding -
              _buttonSize!.width;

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
