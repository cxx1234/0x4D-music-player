import 'package:flutter/material.dart';

/// 圆底：半透明黑。三点直接压在封面图上，靠它保证任何底色下都看得清。
const Color _kChipColor = Color(0x73000000); // black @ 45%

/// 图标与命中区的比例，圆放大时图标跟着走。
const double _kIconRatio = 0.7;

/// 封面右下角的「更多」三点。
///
/// 直接压在封面图上，所以不用主题色（亮色封面上会糊成一片）：半透明黑底 +
/// 白图标，任何封面都有对比度。显隐、命中与焦点由 `CoverCard` 统一控制。
class CardMoreButton extends StatelessWidget {
  const CardMoreButton({
    super.key,
    required this.size,
    required this.tooltip,
    required this.onTap,
  });

  /// 命中区边长，随封面尺寸算（见 `CoverCard` 的 `_moreButtonSize`）。
  final double size;

  final String tooltip;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        // 带色 Material（而不是 transparency）才能让水波画在底色之上。
        color: _kChipColor,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              Icons.more_vert,
              size: size * _kIconRatio,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
