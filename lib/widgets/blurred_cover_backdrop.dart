import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 模糊底片的模糊半径：够大才只剩色块，又不会糊成一团灰。
const double kCoverBackdropBlur = 48;

/// 底片解码宽度的默认上限（物理像素）。
const int kCoverBackdropMaxDecodeWidth = 2048;

/// 底片解码宽度：显示宽 × 设备像素比，钳到 64~[maxDecodeWidth] 物理像素。
///
/// 几十像素半径的模糊已经抹掉细节，按整窗宽 × DPR 解码（1440 窗约 2880）
/// 纯属浪费；整窗底片可以传更小的上限。
int coverBackdropDecodeWidth(
  double logicalWidth,
  double dpr, {
  int maxDecodeWidth = kCoverBackdropMaxDecodeWidth,
}) {
  final lower = maxDecodeWidth < 64 ? maxDecodeWidth : 64;
  return (logicalWidth * dpr).round().clamp(lower, maxDecodeWidth).toInt();
}

/// 封面模糊放大后当底片：铺满父级、自带裁剪与 scrim。
///
/// 模糊会向外多画约 3σ，必须显式 `ClipRect` —— 父级 `Stack` 只在**布局**溢出时
/// 才裁剪，绘制层的模糊外溢它管不到，不裁就会从边缘漏出一圈渐隐的颜色。
class BlurredCoverBackdrop extends StatelessWidget {
  const BlurredCoverBackdrop({
    super.key,
    required this.artPath,
    required this.scrim,
    this.blurSigma = kCoverBackdropBlur,
    this.maxDecodeWidth = kCoverBackdropMaxDecodeWidth,
    this.fallback,
  });

  /// 封面文件路径。
  final String artPath;

  /// 压在模糊图上的一层（主题背景色带 alpha），把封面平均色拉向 UI 基调。
  final Color scrim;

  final double blurSigma;

  /// 解码宽度上限（物理像素）：模糊后看不出分辨率差异，整窗底片可调小省内存。
  final int maxDecodeWidth;

  /// 图片读不出来时的替补；为空则不画。
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // 底片自成一合成层：`ImageFiltered(sigma 48)` 是一次 saveLayer，父级任何重绘
    // 都会重跑一遍模糊（Retina 全窗几十 ms）。它只随尺寸 / 封面路径变化，与
    // 页面内容无关。播放页与歌手头部都用它，所以放在组件内统一生效。
    return RepaintBoundary(
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 放大一点再模糊，边缘才不会透出底色；模糊层是静态的，不随滚动变化。
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: blurSigma,
                sigmaY: blurSigma,
              ),
              child: Transform.scale(
                scale: 1.2,
                child: LayoutBuilder(
                  builder: (context, constraints) => Image.file(
                    File(artPath),
                    fit: BoxFit.cover,
                    cacheWidth: coverBackdropDecodeWidth(
                      constraints.maxWidth,
                      dpr,
                      maxDecodeWidth: maxDecodeWidth,
                    ),
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stackTrace) =>
                        fallback ?? const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            ColoredBox(color: scrim),
          ],
        ),
      ),
    );
  }
}
