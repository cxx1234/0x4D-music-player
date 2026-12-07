import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

/// 悬停动作的淡入淡出时长（与封面卡、歌词工具条同一节奏）。
const Duration _kFadeDuration = Duration(milliseconds: 160);

/// 行首首字头像：桌面端悬停（或键盘聚焦到所在行）时，圆圈变成「播放全部」按钮。
///
/// 供歌手列表等「点行进详情」的实体列表复用。默认直径 44 与 `SongTile` 舒适档
/// 封面同宽；紧凑列表传 `size: ListDensity.compact.coverSize` 保持标题左对齐。
///
/// - **只在桌面平台构建播放态**：触屏没有 hover，点行仍进详情页播放
///   （与封面卡同一套约定，见 `docs/UI-Rules.md`）。
/// - **播放按钮只吃自己的命中区**：未悬形时点击穿透到行，行的 onTap 不受影响。
/// - **键盘可达**：监听所在行的 `FocusNode`（`Focus.maybeOf`），行获得焦点即
///   显形，再 Tab 就能进入按钮；隐藏态 `IgnorePointer` + `ExcludeFocus`，
///   不给「看不见的按钮」留 Tab 站点。
class HoverPlayAvatar extends StatefulWidget {
  const HoverPlayAvatar({
    super.key,
    required this.label,
    required this.onPlayAll,
    this.enabled = true,
    this.size = kSize,
  });

  /// 默认直径 = M3 的 avatar token 40（`ListDensity.comfortable.avatarSize`）。
  ///
  /// ⚠️ 不要跟着 `coverSize`（56）走：M3 的 list item 里图片是 56×56、头像才是 40×40。
  static const double kSize = 40;

  /// 实际边长；紧凑列表传列表密度的封面尺寸。
  final double size;

  /// 圆圈里的首字；空串时显示「?」。
  final String label;

  /// 「播放全部」回调。
  final VoidCallback onPlayAll;

  /// 是否有可播歌曲；false 时不构建播放态，悬停仍是普通头像。
  final bool enabled;

  @override
  State<HoverPlayAvatar> createState() => _HoverPlayAvatarState();
}

class _HoverPlayAvatarState extends State<HoverPlayAvatar> {
  bool _hovering = false;

  static bool get _hoverEnabled => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => true,
    _ => false,
  };

  void _setHovering(bool value) {
    if (_hovering != value) setState(() => _hovering = value);
  }

  Widget _buildAvatar() {
    final theme = Theme.of(context);
    return CircleAvatar(
      radius: widget.size / 2,
      backgroundColor: theme.colorScheme.primaryContainer,
      child: Text(
        widget.label.isNotEmpty ? widget.label[0].toUpperCase() : '?',
        style: TextStyle(
          // 首字母跟着直径缩放：两档直径差 24，写死字号会让舒适档看着空。
          fontSize: widget.size * 0.4,
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 触屏、或没有可播歌曲时：普通头像，不参与悬停/焦点。
    if (!_hoverEnabled || !widget.enabled) return _buildAvatar();

    // 所在行的 InkWell 焦点节点：行获得焦点就显形，按钮才进入 Tab 序。
    final rowFocus = Focus.maybeOf(context);
    if (rowFocus == null) return _buildInteractive(_hovering);
    return ListenableBuilder(
      listenable: rowFocus,
      builder: (context, _) =>
          _buildInteractive(_hovering || rowFocus.hasFocus),
    );
  }

  Widget _buildInteractive(bool visible) {
    return MouseRegion(
      onEnter: (_) => _setHovering(true),
      onExit: (_) => _setHovering(false),
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildAvatar(),
            IgnorePointer(
              ignoring: !visible,
              child: ExcludeFocus(
                excluding: !visible,
                child: AnimatedOpacity(
                  opacity: visible ? 1 : 0,
                  duration: _kFadeDuration,
                  curve: Curves.easeOut,
                  child: AnimatedScale(
                    scale: visible ? 1 : 0.9,
                    duration: _kFadeDuration,
                    curve: Curves.easeOut,
                    child: _PlayAllButton(
                      tooltip: context.l10n.playerPlayAll,
                      onTap: widget.onPlayAll,
                      size: widget.size,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 盖住整个头像的「播放全部」圆钮：主题色实心底 + 白箭头。
class _PlayAllButton extends StatelessWidget {
  const _PlayAllButton({
    required this.tooltip,
    required this.onTap,
    required this.size,
  });

  final String tooltip;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.primary,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Center(
            child: Icon(
              Icons.play_arrow_rounded,
              // 播放按钮随头像缩放：32 的头像里 24 会顶满。
              size: size * 0.55,
              color: scheme.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
