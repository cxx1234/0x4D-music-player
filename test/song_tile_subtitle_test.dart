import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/database/database.dart';
import 'package:txvziwm/widgets/song_tile.dart';

import 'helpers/l10n.dart';

/// 副标题展示范围：详情页页头已重复展示某一项时不再逐行重复。
///
/// 契约：收窄后首选字段为空要回落到另一项，副标题不会整行消失（否则行内
/// 视觉重心和其他行对不齐）。
Song _song({String? artist = '歌手', String? album = '专辑'}) => Song(
  id: 1,
  title: 'Track',
  artist: artist,
  album: album,
  filePath: '/music/track.mp3',
  fileName: 'track.mp3',
  durationMs: 200000,
  hasEmbeddedArt: 0,
  hasEmbeddedLyrics: 0,
  dateAdded: DateTime(2020),
  playCount: 0,
  isFavorite: 0,
  isAvailable: 1,
);

Future<void> _pump(
  WidgetTester tester, {
  required SongSubtitleMode mode,
  // 显式传 null 才是「缺失」；省略参数时用有值的默认样本。
  String? artist = '歌手',
  String? album = '专辑',
}) async {
  await tester.pumpWidget(
    localizedApp(
      home: Scaffold(
        body: SongTile(
          song: _song(artist: artist, album: album),
          subtitleMode: mode,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('默认模式：歌手 · 专辑 都显示', (tester) async {
    await _pump(tester, mode: SongSubtitleMode.artistAndAlbum);

    expect(find.text('歌手'), findsOneWidget);
    expect(find.text('专辑'), findsOneWidget);
    expect(find.text(' · '), findsOneWidget);
  });

  testWidgets('artistOnly：只留歌手，专辑不再逐行重复', (tester) async {
    await _pump(tester, mode: SongSubtitleMode.artistOnly);

    expect(find.text('歌手'), findsOneWidget);
    expect(find.text('专辑'), findsNothing);
    expect(find.text(' · '), findsNothing);
  });

  testWidgets('albumOnly：只留专辑，歌手不再逐行重复', (tester) async {
    await _pump(tester, mode: SongSubtitleMode.albumOnly);

    expect(find.text('专辑'), findsOneWidget);
    expect(find.text('歌手'), findsNothing);
    expect(find.text(' · '), findsNothing);
  });

  testWidgets('收窄后首选字段缺失：回落到另一项，副标题不消失', (tester) async {
    await _pump(tester, mode: SongSubtitleMode.artistOnly, artist: null);
    expect(find.text('专辑'), findsOneWidget);

    await _pump(tester, mode: SongSubtitleMode.albumOnly, album: null);
    expect(find.text('歌手'), findsOneWidget);
  });

  testWidgets('两个字段都为空：不渲染副标题', (tester) async {
    await _pump(
      tester,
      mode: SongSubtitleMode.artistAndAlbum,
      artist: '',
      album: null,
    );

    expect(find.text(' · '), findsNothing);
    // 只剩标题一行
    expect(find.text('Track'), findsOneWidget);
    expect(tester.getSize(find.byType(ListTile)).height, SongTile.kRowHeight);
  });
}
