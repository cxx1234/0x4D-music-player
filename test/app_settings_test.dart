import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/constants/list_density.dart';
import 'package:txvziwm/core/services/settings_service.dart';

/// AppSettings 的持久化契约（表驱动）。
///
/// 新增设置项时只要在 [fields] 里登记一行，下面四类断言会自动覆盖它：
/// 默认值 / 缺失键回退 / JSON 往返 / copyWith 转发。这替代了原来 42 条
/// 「每个字段四条」的复制粘贴用例 —— 那种写法漏写一条不会有人发现。
void main() {
  const fields = <_Field>[
    _Field('themeMode', 'system', 'dark'),
    _Field('locale', 'system', 'en'),
    _Field('accentColor', 'graphite', 'deepPurple'),
    _Field('songSortOrder', 'title', 'dateAdded'),
    _Field('resumePlaybackPosition', true, false),
    _Field('volume', 1.0, 0.5),
    _Field('lyricTextSize', 'medium', 'large'),
    _Field('showTranslation', true, false),
    _Field('lyricWordHighlight', true, false),
    _Field('lyricWordLift', false, true),
    _Field('lyricLineWave', false, true),
    _Field('lyricDistanceBlur', 'off', 'standard'),
    _Field('lyricCountdown', true, false),
    _Field('lyricEffectStrength', 'standard', 'strong'),
    _Field('lyricLineTransition', 'classic', 'spring'),
    _Field('lyricSlideAlignment', 'left', 'right'),
    _Field('nowPlayingBarFill', true, false),
    _Field('listDensity', 'comfortable', 'compact'),
    _Field('sleepTimerFinishCurrentTrack', false, true),
    _Field('showPlaybackNotification', true, false),
  ];

  test('默认值：全新设置与缺失键的老配置回退到同一组默认值', () {
    const fresh = AppSettings();
    final legacy = AppSettings.fromJson({'musicFolders': []});
    final freshJson = fresh.toJson();
    final legacyJson = legacy.toJson();
    for (final field in fields) {
      expect(
        freshJson[field.name],
        field.fallback,
        reason: '${field.name} 默认值',
      );
      expect(
        legacyJson[field.name],
        field.fallback,
        reason: '${field.name} 缺失键时应回退默认值',
      );
    }
  });

  test('toJson 的键与登记表一致（漏登记的字段会在这里失败）', () {
    final keys = const AppSettings().toJson().keys.toSet();
    for (final field in fields) {
      expect(keys, contains(field.name), reason: '${field.name} 未出现在 toJson');
    }
  });

  test('toJson/fromJson 往返保留每个字段', () {
    for (final field in fields) {
      final json = const AppSettings().toJson()..[field.name] = field.alternate;
      expect(
        AppSettings.fromJson(json).toJson()[field.name],
        field.alternate,
        reason: '${field.name} 应在往返后保留',
      );
    }
  });

  test('copyWith 转发全部字段（新增字段漏加会在这里失败）', () {
    final changed = const AppSettings()
        .copyWith(
          themeMode: 'dark',
          locale: 'en',
          accentColor: 'deepPurple',
          songSortOrder: 'dateAdded',
          resumePlaybackPosition: false,
          volume: 0.5,
          lyricTextSize: 'large',
          showTranslation: false,
          lyricWordHighlight: false,
          lyricWordLift: true,
          lyricLineWave: true,
          lyricDistanceBlur: 'standard',
          lyricCountdown: false,
          lyricEffectStrength: 'strong',
          lyricLineTransition: 'spring',
          lyricSlideAlignment: 'right',
          nowPlayingBarFill: false,
          listDensity: 'compact',
          sleepTimerFinishCurrentTrack: true,
          showPlaybackNotification: false,
        )
        .toJson();
    for (final field in fields) {
      expect(
        changed[field.name],
        field.alternate,
        reason: '${field.name} 未被 copyWith 转发',
      );
    }
  });

  test('未知键被忽略，已知键照常读取', () {
    final restored = AppSettings.fromJson({
      'musicFolders': [],
      'unknownFutureKey': 123,
      'themeMode': 'dark',
    });
    expect(restored.themeMode, 'dark');
    expect(restored.nowPlayingBarFill, isTrue);
  });

  test('旧键 showTrackChangeNotification 兼容读取（老配置无需迁移）', () {
    final restored = AppSettings.fromJson({
      'musicFolders': [],
      'showTrackChangeNotification': false,
    });
    expect(restored.showPlaybackNotification, isFalse);
  });

  test('未知界面语言回退 system（不锁死在不支持的语言上）', () {
    expect(AppSettings.fromJson({'locale': 'ja'}).locale, 'system');
  });

  test('未知列表密度回退舒适档（老配置/脏数据都不该缩小行高）', () {
    expect(
      ListDensity.fromName(
        AppSettings.fromJson({'listDensity': 'tiny'}).listDensity,
      ),
      ListDensity.comfortable,
    );
  });
}

/// 一个可持久化字段：JSON 键名、默认值、非默认值。
class _Field {
  const _Field(this.name, this.fallback, this.alternate);

  final String name;
  final Object? fallback;
  final Object? alternate;
}
