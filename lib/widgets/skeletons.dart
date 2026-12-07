import '../core/constants/layout.dart';
import 'package:flutter/material.dart';

import '../core/constants/list_density.dart';
import '../core/utils/grid_layout.dart';
import 'cover_card.dart';
import 'grid_size_builder.dart';
import 'list_density_builder.dart';

/// 骨架屏的脉冲外壳：整棵骨架共用一个 1.2s 的透明度呼吸（0.55 ↔ 1.0）。
///
/// 不用 shimmer 渐变：渐变要铺一层 shader / 离屏层，而骨架是整页常驻的；
/// 纯 opacity 是合成层已经处理好的廉价属性。非选中 tab 由 `TickerMode` 停表。
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    lowerBound: 0.55,
    upperBound: 1,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _controller, child: widget.child);
  }
}

/// 单个占位块。
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    this.width,
    this.height,
    this.radius = 6,
    this.shape = BoxShape.rectangle,
  });

  final double? width;
  final double? height;
  final double radius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        shape: shape,
        borderRadius: shape == BoxShape.circle
            ? null
            : BorderRadius.circular(radius),
      ),
    );
  }
}

/// 歌曲 / 歌手列表的骨架：行高与封面尺寸跟随当前 `ListDensity`。
class SongListSkeleton extends StatelessWidget {
  const SongListSkeleton({super.key, this.rowCount = 14, this.circle = false});

  final int rowCount;

  /// 歌手列表用圆形头像占位（对应 `ListItemTile` 的 CircleAvatar）。
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return ListDensityBuilder(
      builder: (context, density) => SkeletonPulse(
        child: ListView.builder(
          // 骨架不参与滚动：它只占位，滚了也没有内容。
          physics: const NeverScrollableScrollPhysics(),
          // 与真实列表同一套：左 16（+ 行内 16 = 内容 32）、右 14 给滚动条。
          padding: const EdgeInsets.fromLTRB(kListInset, 4, kListEndInset, 16),
          itemExtent: density.rowHeight,
          itemCount: rowCount,
          itemBuilder: (context, _) =>
              _RowSkeleton(density: density, circle: circle),
        ),
      ),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton({required this.density, required this.circle});

  final ListDensity density;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SkeletonBlock(
          // 圆形占位是歌手头像（M3 avatar 40），矩形占位是歌曲封面（56），两者不同尺寸。
          width: circle ? density.avatarSize : density.coverSize,
          height: circle ? density.avatarSize : density.coverSize,
          radius: circle ? 0 : density.coverRadius,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SkeletonBlock(height: 12, width: double.infinity),
              if (!density.isCompact) ...[
                const SizedBox(height: 8),
                const FractionallySizedBox(
                  widthFactor: 0.45,
                  child: SkeletonBlock(height: 10),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 封面网格的骨架：列数 / 格子高度与真实网格共用同一套 delegate 参数。
class GridSkeleton extends StatelessWidget {
  const GridSkeleton({super.key, this.cellCount = 12});

  final int cellCount;

  @override
  Widget build(BuildContext context) {
    return GridSizeBuilder(
      builder: (context, gridSize) => SkeletonPulse(
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            kContentInset,
            kContentInset,
            kContentInset,
            16,
          ),
          gridDelegate: SliverGridDelegateWithClampedExtent(
            maxCrossAxisExtent: gridSize.maxCrossAxisExtent,
            minCrossAxisCount: 2,
            maxCrossAxisCount: gridSize.maxCrossAxisCount,
            mainAxisSpacing: 24,
            crossAxisSpacing: 24,
            childAspectRatio: 1,
            mainAxisExtentExtra: CoverCard.kCaptionHeight,
          ),
          itemCount: cellCount,
          itemBuilder: (context, _) => const _CardSkeleton(),
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(child: SkeletonBlock(radius: 10)),
        SizedBox(
          height: CoverCard.kCaptionHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SkeletonBlock(height: 12, width: double.infinity),
                SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: 0.55,
                  child: SkeletonBlock(height: 10),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
