import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/database/database.dart';
import 'package:txvziwm/core/utils/duration_format.dart';
import 'package:txvziwm/l10n/app_localizations.dart';

import 'helpers/l10n.dart';

Song _song({int? durationMs}) => Song(
  id: 1,
  title: 'Track',
  filePath: '/music/track.flac',
  fileName: 'track.flac',
  hasEmbeddedArt: 0,
  hasEmbeddedLyrics: 0,
  dateAdded: DateTime(2020),
  playCount: 0,
  isFavorite: 0,
  isAvailable: 1,
  durationMs: durationMs,
);

const int _minute = 60 * 1000;

void main() {
  late AppLocalizations zh;
  late AppLocalizations en;

  setUpAll(() async {
    zh = await loadL10n();
    en = await loadL10n(const Locale('en'));
  });

  group('formatLocalizedDuration', () {
    test('不足一小时只显示分钟', () {
      expect(formatLocalizedDuration(zh, 43 * _minute), '43 分钟');
      expect(formatLocalizedDuration(en, 1 * _minute), '1 minute');
      expect(formatLocalizedDuration(en, 43 * _minute), '43 minutes');
    });

    test('满一小时且有余分钟时小时 + 分钟', () {
      expect(formatLocalizedDuration(zh, 72 * _minute), '1 小时 12 分钟');
      expect(formatLocalizedDuration(en, 61 * _minute), '1 hour 1 minute');
      expect(formatLocalizedDuration(en, 72 * _minute), '1 hour 12 minutes');
    });

    test('整小时不带 0 分钟', () {
      expect(formatLocalizedDuration(zh, 120 * _minute), '2 小时');
      expect(formatLocalizedDuration(en, 120 * _minute), '2 hours');
    });

    test('四舍五入到分钟，低于 1 分钟按 1 分钟计', () {
      expect(formatLocalizedDuration(zh, 10 * 1000), '1 分钟');
      expect(formatLocalizedDuration(zh, 59 * _minute + 40 * 1000), '1 小时');
    });

    test('无有效时长返回 null', () {
      expect(formatLocalizedDuration(zh, null), isNull);
      expect(formatLocalizedDuration(zh, 0), isNull);
      expect(formatLocalizedDuration(zh, -1), isNull);
    });
  });

  group('songsTotalDurationMs', () {
    test('跳过 durationMs 为空的曲目', () {
      final songs = [
        _song(durationMs: 3 * _minute),
        _song(durationMs: null),
        _song(durationMs: 2 * _minute),
      ];

      expect(songsTotalDurationMs(songs), 5 * _minute);
      expect(songsTotalDurationMs(const []), 0);
    });
  });

  group('detailInfoLabel', () {
    test('数量后接总时长', () {
      final songs = [
        _song(durationMs: 3 * _minute),
        _song(durationMs: 2 * _minute),
      ];

      expect(detailInfoLabel(zh, songs), '2 首歌曲 · 5 分钟');
      expect(detailInfoLabel(en, songs), '2 songs · 5 minutes');
    });

    test('全无时长时只显示数量', () {
      expect(detailInfoLabel(zh, [_song()]), '1 首歌曲');
      expect(detailInfoLabel(en, [_song()]), '1 song');
    });

    test('空列表不显示时长', () {
      expect(detailInfoLabel(zh, const []), '0 首歌曲');
      expect(detailInfoLabel(en, const []), 'No songs');
    });
  });
}
