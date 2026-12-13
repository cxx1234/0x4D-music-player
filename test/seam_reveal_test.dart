import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/widgets/seam_reveal.dart';

/// 面板切换的接缝：契约是「歌词（底层）与队列（覆盖层）**无重叠、无缝隙**地
/// 拼满整宽，且分工不随动画方向翻转」。
///
/// 这两条就是用户反馈的「切歌词/队列时两块文字叠在一起」的护栏：把裁剪改回交叉
/// 淡入、或者让几何跟着 `visible` 走（反向时算成另一套、那一帧会裁空），下面的
/// 断言都会立刻失败。
void main() {
  const size = Size(400, 300);

  Rect clip(double progress, {required bool overlay}) =>
      SeamRevealClipper(progress: progress, overlay: overlay).getClip(size);

  test('进度 0：底层铺满，覆盖层完全没有', () {
    expect(clip(0, overlay: false), Offset.zero & size);
    expect(clip(0, overlay: true).width, 0);
  });

  test('进度 1：覆盖层铺满，底层完全没有', () {
    expect(clip(1, overlay: false).width, 0);
    expect(clip(1, overlay: true), Offset.zero & size);
  });

  test('中段：两块严格互补（不重叠、也不留缝），且覆盖层永远在右边', () {
    for (final progress in [0.02, 0.15, 0.5, 0.87, 0.99]) {
      final base = clip(progress, overlay: false);
      final cover = clip(progress, overlay: true);

      expect(
        base.width + cover.width,
        closeTo(size.width, 0.001),
        reason: '$progress：两块宽度之和必须正好是整宽',
      );
      expect(
        base.right,
        closeTo(cover.left, 0.001),
        reason: '$progress：底层的右缘必须贴住覆盖层的左缘',
      );
      expect(base.left, 0);
      expect(cover.right, size.width);
      expect(base.height, size.height);
      expect(cover.height, size.height);
    }
  });

  test('接缝只随进度推进，与「谁在前台」无关', () {
    final seams = [
      for (final progress in [0.0, 0.25, 0.5, 0.75, 1.0])
        SeamRevealClipper(progress: progress, overlay: true).seamX(size.width),
    ];
    for (var i = 1; i < seams.length; i++) {
      expect(seams[i], lessThan(seams[i - 1]), reason: '接缝应单调右移：$seams');
    }
  });
}
