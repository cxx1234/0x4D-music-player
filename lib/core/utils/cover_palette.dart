import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 取色用的解码边长：16×16 足够算平均色，解码成本可以忽略。
const int _kSampleSize = 16;

/// 缓存上限：歌手页同时只用一个封面，超了整体清空比维护 LRU 简单。
const int _kCacheLimit = 32;

final Map<String, Color?> _cache = <String, Color?>{};

/// 封面平均色：按路径缓存；路径为空或解码失败返回 null。
///
/// 只解到 16×16 再求平均，比让调色板库重新解一次原图便宜得多。
Future<Color?> averageCoverColor(String? path) async {
  if (path == null || path.isEmpty) return null;
  if (_cache.containsKey(path)) return _cache[path];

  Color? color;
  try {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: _kSampleSize,
      targetHeight: _kSampleSize,
    );
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    frame.image.dispose();
    codec.dispose();
    if (data != null) color = averageOfRgba(data.buffer.asUint8List());
  } catch (_) {
    // 文件被删 / 不是图片：当作没有封面，调用方回退到主题色。
    color = null;
  }

  if (_cache.length >= _kCacheLimit) _cache.clear();
  _cache[path] = color;
  return color;
}

/// RGBA 字节求平均；完全透明的像素不参与（边缘常带一圈全透明）。
@visibleForTesting
Color averageOfRgba(Uint8List rgba) {
  var r = 0;
  var g = 0;
  var b = 0;
  var count = 0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] == 0) continue;
    r += rgba[i];
    g += rgba[i + 1];
    b += rgba[i + 2];
    count++;
  }
  if (count == 0) return const Color(0xFF000000);
  return Color.fromARGB(
    255,
    (r / count).round(),
    (g / count).round(),
    (b / count).round(),
  );
}

/// 清空取色缓存（测试用）。
@visibleForTesting
void clearCoverPaletteCache() => _cache.clear();
