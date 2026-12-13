import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/app/theme.dart';
import 'package:txvziwm/core/models/accent_color.dart';

double _linear(double v) =>
    v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) * ((v + 0.055) / 1.055);

double _luminance(Color c) =>
    0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b);

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// 区块强调色（多碟专辑的碟标题）的契约：**比 primary 安静，但仍然读得清**。
///
/// 它是一段 14pt/w700 的文字，按 WCAG 要 ≥ 4.5:1。M3 的 `primary` 在浅色主题下
/// 本来就贴着 4.5（实测 4.77–4.92），所以这条护栏是"降饱和不许过头"的限位器 ——
/// 主题色是可增删的枚举，任何一个新 seed 都不能让它掉到线以下。
void main() {
  test('每个主题色、明暗两套下，区块强调色对背景都 ≥ 4.5:1', () {
    final failures = <String>[];
    for (final accent in AccentColor.values) {
      final seed = accent.seedColor();
      for (final theme in [
        AppTheme.light(seed: seed),
        AppTheme.dark(seed: seed),
      ]) {
        final scheme = theme.colorScheme;
        final ratio = _contrast(sectionAccent(scheme), scheme.surface);
        if (ratio < 4.5) {
          failures.add(
            '${accent.name}/${theme.brightness.name}: ${ratio.toStringAsFixed(2)}',
          );
        }
      }
    }
    expect(failures, isEmpty, reason: '对比度不足：\n${failures.join('\n')}');
  });

  test('区块强调色确实比 primary 淡（彩度更低，色相不变）', () {
    for (final accent in AccentColor.values) {
      final scheme = AppTheme.light(seed: accent.seedColor()).colorScheme;
      final primary = HSLColor.fromColor(scheme.primary);
      final accentHsl = HSLColor.fromColor(sectionAccent(scheme));
      expect(accentHsl.saturation, lessThan(primary.saturation));
      // 8bit 量化会让色相有零点几度的抖动。
      expect(accentHsl.hue, closeTo(primary.hue, 1));
    }
  });
}
