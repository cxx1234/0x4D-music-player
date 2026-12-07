import 'package:flutter/material.dart';

/// 卡片表面：无 blur 的「3 条实线底部投影」+ 可选水波。
///
/// 替代 `Card(elevation: N)` —— Material elevation 阴影在 Impeller 的 macOS
/// SDF 路径上开销高（尤其弱 GPU / Intel）；`blurRadius: 0` 的 BoxShadow 是纯色
/// 填充，不触发 blur shader，弱 GPU 上也近乎零成本。
///
/// 内部结构：
/// ```
/// Container(
///   clipBehavior: Clip.hardEdge,
///   decoration: BoxDecoration(color, borderRadius, boxShadow),
///   foregroundDecoration: BoxDecoration(borderRadius, 1px outlineVariant),
///   child: Material(type: transparency, child: InkWell(child)),
/// )
/// ```
/// `Material(type: transparency)` 让 InkWell 的墨迹能画在卡片表面之上（与
/// `Card` + `InkWell` 的行为一致），同时不遮挡 `Container` 绘制的底部投影。
class CardSurface extends StatelessWidget {
  const CardSurface({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    this.color,
    this.borderRadius = 12,
    this.showShadow = true,
  });

  /// 卡片内容。
  final Widget child;

  /// 点击回调（可选；提供了才包 `InkWell`）。
  final VoidCallback? onTap;

  /// 长按回调（可选）。
  final VoidCallback? onLongPress;

  /// 鼠标右键（次级点击）回调，参数是**卡片自己的** context。
  ///
  /// 传 context 而不是矩形：锚点必须在点击发生的那一刻现取（网格滚动后卡片
  /// 位置就变了），由 `context_menu.dart` 换算到 overlay 坐标。
  final void Function(BuildContext cardContext)? onSecondaryTap;

  /// 卡片底色；默认按亮度分档（见 [CardSurface.build]）。
  ///
  /// 深色用 `surfaceContainerHigh`（比页面亮，抬升语义正确）；
  /// 浅色用 `surfaceContainerLowest` —— M3 的浅色容器是**往下压**的（n-90，
  /// 带种子色相），`surfaceContainerHigh` 在浅色下读起来就是一块灰紫的板子。
  final Color? color;

  /// 圆角。
  final double borderRadius;

  /// 是否绘制底部投影；关闭则纯平面。
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(borderRadius);
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        // 浅色往下压的容器色会显灰（M3 的 surfaceContainerHigh 在浅色下是 n-90），
        // 所以浅色取「最亮的一档」当卡面，深色才用 High 把卡片抬起来。
        color:
            color ??
            (scheme.brightness == Brightness.light
                ? scheme.surfaceContainerLowest
                : scheme.surfaceContainerHigh),
        borderRadius: radius,
        boxShadow: showShadow ? bottomDropShadow(scheme) : null,
      ),
      // 描边必须画在 **foreground**：放在 decoration 上会被不透明的封面图盖掉
      // 内侧一半（`Border.all` 以边线为中心，child 的裁剪路径却是外侧圆角，
      // 两者在圆角处还会错开，露出暗角）。
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: kCardBorderAlpha),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: (onTap != null || onLongPress != null || onSecondaryTap != null)
            ? InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
                // ListTile 不参与这里：卡片没有内层 InkWell 抢次级点击。
                onSecondaryTap: onSecondaryTap == null
                    ? null
                    : () => onSecondaryTap!(context),
                child: child,
              )
            : child,
      ),
    );
  }
}

/// 卡片描边透明度：`outlineVariant` 太实，压在封面上会读成"框住图片"。
const double kCardBorderAlpha = 0.4;

/// 3 条无 blur 实线底部投影：偏移 (0,1)/(0,2)/(0,3)、透明度递减。
///
/// `blurRadius: 0` → 纯色填充，不触发 Impeller 的 SDF blur。
/// 颜色用 [ColorScheme.shadow]，暗色模式自动适配。
List<BoxShadow> bottomDropShadow(ColorScheme scheme) {
  final shadow = scheme.shadow;
  return [
    BoxShadow(
      color: shadow.withValues(alpha: 0.10),
      blurRadius: 0,
      offset: const Offset(0, 1),
    ),
    BoxShadow(
      color: shadow.withValues(alpha: 0.07),
      blurRadius: 0,
      offset: const Offset(0, 2),
    ),
    BoxShadow(
      color: shadow.withValues(alpha: 0.04),
      blurRadius: 0,
      offset: const Offset(0, 3),
    ),
  ];
}
