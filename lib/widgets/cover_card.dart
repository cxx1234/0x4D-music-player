import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'card_more_button.dart';
import 'card_surface.dart';

/// 悬停动作的淡入淡出时长（与歌词工具条、封面 hover 放大同一节奏）。
const Duration _kActionsFade = Duration(milliseconds: 160);

/// 悬停时压在封面上的遮罩：把封面压低，白色圆底与图标才立得住。
const Color _kCoverScrim = Color(0x5C000000); // black @ 36%

/// 播放按钮直径取封面短边的这个比例，再钳在 [_kPlayMinSize]–[_kPlayMaxSize]。
/// 格子宽度从 ~140 到 260，固定 56 在小格子里快赶上封面一半，在大格子里又偏小。
const double _kPlaySizeRatio = 0.28;
const double _kPlayMinSize = 40;
const double _kPlayMaxSize = 64;

/// 图标与 Tooltip 间距都按直径取比例，按钮缩放时观感一致。
const double _kPlayIconRatio = 0.54;
const double _kPlayTooltipRatio = 0.7;

/// 三点的直径同样取封面短边比例，钳在 [_kMoreMinSize]–[_kMoreMaxSize]；
/// 贴边距离按直径取比例（图标比例在 `CardMoreButton` 里）。
const double _kMoreSizeRatio = 0.1;
const double _kMoreMinSize = 16;
const double _kMoreMaxSize = 26;
const double _kMoreInsetRatio = 0.4;

/// 鼠标压在播放按钮上时的放大倍数。
const double _kPlayHoverScale = 1.08;

/// 播放按钮圆底：低饱和度、略透明的主题色。
///
/// 亮度压到 0.34 以下、静止态 alpha 0.82：白圆的 30% 白在浅色封面上会整块融掉，
/// 白箭头只剩自己浮着；压暗的主题色才能让白箭头在亮底和暗底上都立得住。
/// 悬停时补到完全不透明（[solid] = 1），按钮变成一块实心色。
Color _playChipColor(ColorScheme scheme, {double solid = 0}) {
  final hsl = HSLColor.fromColor(scheme.primary);
  return hsl
      .withSaturation(hsl.saturation * 0.5)
      .withLightness(hsl.lightness.clamp(0.0, 0.34))
      .toColor()
      .withValues(alpha: 0.82 + 0.18 * solid);
}

/// 封面卡片：封面（弹性填满）+ 标题 + 副标题 + 悬停动作。
///
/// 供专辑 Grid、播放列表 Grid 等封面网格复用。
/// - 封面区使用 [Expanded] 弹性填满剩余高度，保证下方文字在任何格子宽下不被裁切。
/// - **悬停动作只在桌面平台构建**：封面压一层轻遮罩，中央浮出播放按钮、右下角
///   浮出三点。触屏没有 hover，两个动作直接不构建 —— 菜单入口交给长按，
///   播放入口交给详情页（与 Apple Music 一致）。
/// - 播放按钮只吃自己的命中区：点封面其他位置仍是 [onTap]。
/// - [onLongPress] / [onSecondaryTap] 可选：长按 / 鼠标右键回调（参数是卡片
///   context，供 `context_menu` 换算锚点）。
///
/// 使用：
/// ```dart
/// CoverCard(
///   cover: CachedAlbumArt(size: double.infinity, ...),
///   title: album.name,
///   subtitle: album.artist,
///   onTap: () => _openDetail(album),
///   onPlay: () => _playAll(album),
///   onMore: () => _showMenu(album),
/// )
/// ```
class CoverCard extends StatefulWidget {
  /// 卡片底部文字块高度（标题 + 副标题两行 + 上下各 8 内边距）。
  ///
  /// 网格把它当 `mainAxisExtentExtra`，配合 `childAspectRatio: 1` 让封面严格 1:1。
  /// 数值对应默认主题：内边距 24 + bodyMedium(20) + 间距 4 + bodySmall(16)；
  /// 系统字号放大时文字块会自己变高、封面（`Expanded`）相应缩小，不会溢出。
  static const double kCaptionHeight = 64;

  const CoverCard({
    super.key,
    required this.cover,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    this.onPlay,
    this.playTooltip,
    this.onMore,
    this.moreTooltip,
  });

  /// 封面内容，通常传 `CachedAlbumArt(size: double.infinity)` 或 `PlaylistCover`。
  final Widget cover;

  /// 标题。
  final String title;

  /// 副标题。
  final String? subtitle;

  /// 点击回调。
  final VoidCallback onTap;

  /// 长按回调（可选）。触屏没有三点时，这是卡片菜单的唯一入口。
  final VoidCallback? onLongPress;

  /// 鼠标右键（次级点击）回调，参数是卡片自己的 context（用于算菜单锚点）。
  final void Function(BuildContext cardContext)? onSecondaryTap;

  /// 封面中央播放按钮的回调（可选；非空才渲染按钮）。
  final VoidCallback? onPlay;

  /// 播放按钮的 Tooltip；缺省用「播放」。
  final String? playTooltip;

  /// 封面右下角三点的回调（可选；非空才渲染三点）。
  final VoidCallback? onMore;

  /// 三点的 Tooltip；缺省用「更多」。
  final String? moreTooltip;

  @override
  State<CoverCard> createState() => _CoverCardState();
}

class _CoverCardState extends State<CoverCard> {
  bool _hovering = false;
  bool _focusWithin = false;

  /// 只有桌面平台有 hover 语义；触屏不构建覆盖层，也就不需要任何常显占位。
  static bool get _hoverActionsEnabled => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => true,
    _ => false,
  };

  /// 悬停或卡片子树有焦点时显形：键盘进来后才可点，不给「看不见的按钮」留
  /// Tab 站点（空格激活隐形按钮见 `test/keyboard_focus_test.dart`）。
  bool get _actionsVisible => _hovering || _focusWithin;

  void _setHovering(bool value) {
    if (_hovering != value) setState(() => _hovering = value);
  }

  void _setFocusWithin(bool value) {
    if (_focusWithin != value) setState(() => _focusWithin = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onPlay = widget.onPlay;
    final onMore = widget.onMore;
    final hasActions =
        _hoverActionsEnabled && (onPlay != null || onMore != null);

    // 封面网格卡片自成一合成层：卡内涟漪/悬停等绘制不连带整片可见网格重绘。
    return Focus(
      // 只借它观察焦点（hasFocus 已包含后代），自己不占 Tab 站点。
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _setFocusWithin,
      child: MouseRegion(
        onEnter: (_) => _setHovering(true),
        onExit: (_) => _setHovering(false),
        child: RepaintBoundary(
          child: CardSurface(
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            onSecondaryTap: widget.onSecondaryTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 封面：弹性填满剩余高度，保证下方文字在任何格子宽下不被裁切
                Expanded(
                  child: hasActions
                      ? LayoutBuilder(
                          builder: (context, constraints) {
                            final playSize = _playButtonSize(constraints);
                            final moreSize = _moreButtonSize(constraints);
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                widget.cover,
                                // 遮罩只负责对比度，永不接点击（否则点封面进不了详情）。
                                Positioned.fill(
                                  child: _Reveal(
                                    visible: _actionsVisible,
                                    blockTaps: false,
                                    child: const ColoredBox(
                                      color: _kCoverScrim,
                                    ),
                                  ),
                                ),
                                if (onPlay != null)
                                  Center(
                                    child: _Reveal(
                                      visible: _actionsVisible,
                                      scaleFrom: 0.9,
                                      child: _PlayButton(
                                        size: playSize,
                                        tooltip:
                                            widget.playTooltip ??
                                            context.l10n.playerPlay,
                                        onTap: onPlay,
                                      ),
                                    ),
                                  ),
                                if (onMore != null)
                                  Positioned(
                                    right: moreSize * _kMoreInsetRatio,
                                    bottom: moreSize * _kMoreInsetRatio,
                                    child: _Reveal(
                                      visible: _actionsVisible,
                                      child: CardMoreButton(
                                        size: moreSize,
                                        tooltip:
                                            widget.moreTooltip ??
                                            context.l10n.commonMore,
                                        onTap: onMore,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        )
                      : widget.cover,
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          widget.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 播放按钮直径：封面短边的 [_kPlaySizeRatio]，钳在 [_kPlayMinSize]–[_kPlayMaxSize]。
double _playButtonSize(BoxConstraints constraints) {
  final shortSide = constraints.maxWidth < constraints.maxHeight
      ? constraints.maxWidth
      : constraints.maxHeight;
  return (shortSide * _kPlaySizeRatio).clamp(_kPlayMinSize, _kPlayMaxSize);
}

/// 三点的直径：封面短边的 [_kMoreSizeRatio]，钳在 [_kMoreMinSize]–[_kMoreMaxSize]。
double _moreButtonSize(BoxConstraints constraints) {
  final shortSide = constraints.maxWidth < constraints.maxHeight
      ? constraints.maxWidth
      : constraints.maxHeight;
  return (shortSide * _kMoreSizeRatio).clamp(_kMoreMinSize, _kMoreMaxSize);
}

/// 封面中央的播放按钮：低饱和主题色圆底 + 实心白图标。
///
/// 鼠标压上去再放大 8%：卡片整体显形只是淡入，动作本身需要一个「可点」的反馈。
class _PlayButton extends StatefulWidget {
  const _PlayButton({
    required this.size,
    required this.tooltip,
    required this.onTap,
  });

  /// 直径，随封面尺寸算（见 [_playButtonSize]）。
  final double size;

  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  bool _hovered = false;

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: widget.tooltip,
      verticalOffset: widget.size * _kPlayTooltipRatio,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: AnimatedScale(
          scale: _hovered ? _kPlayHoverScale : 1,
          duration: _kActionsFade,
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: _kActionsFade,
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _playChipColor(scheme, solid: _hovered ? 1 : 0),
            ),
            // 底色画在 Container 上，水波仍要有个 Material 才落得下来。
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: widget.onTap,
                customBorder: const CircleBorder(),
                child: SizedBox.square(
                  dimension: widget.size,
                  child: Icon(
                    Icons.play_arrow_rounded,
                    size: widget.size * _kPlayIconRatio,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 覆盖层的显隐包装：只改透明度（不改布局），隐藏态不吃点击、不进焦点序。
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.visible,
    required this.child,
    this.scaleFrom,
    this.blockTaps = true,
  });

  final bool visible;
  final Widget child;

  /// 淡入时从该缩放值弹回 1；`null` 表示只淡入。
  final double? scaleFrom;

  /// 隐藏时是否屏蔽点击。遮罩必须传 `false`：它常驻在封面之上。
  final bool blockTaps;

  @override
  Widget build(BuildContext context) {
    Widget content = AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: _kActionsFade,
      curve: Curves.easeOut,
      child: child,
    );
    final from = scaleFrom;
    if (from != null) {
      content = AnimatedScale(
        scale: visible ? 1 : from,
        duration: _kActionsFade,
        curve: Curves.easeOut,
        child: content,
      );
    }
    if (!blockTaps) return IgnorePointer(child: content);
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeFocus(excluding: !visible, child: content),
    );
  }
}
