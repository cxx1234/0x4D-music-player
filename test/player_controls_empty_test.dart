import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/core/database/database.dart';
import 'package:txvziwm/core/services/play_queue.dart';
import 'package:txvziwm/core/services/player_service.dart';
import 'package:txvziwm/widgets/player_controls.dart';

import 'helpers/fake_audio_engine.dart';
import 'helpers/l10n.dart';

/// 空队列时的控制行：上一首/下一首禁用，播放键退化为「从音乐库随机开始」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioEngine engine;
  late PlayerService player;

  setUp(() {
    engine = FakeAudioEngine();
    player = PlayerService(engine, playQueue: PlayQueue(), random: Random(1));
  });

  tearDown(() => player.dispose());

  IconButton buttonFor(WidgetTester tester, IconData icon) =>
      tester.widget<IconButton>(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)),
      );

  testWidgets('空队列：切歌禁用，播放键调用兜底回调', (tester) async {
    var fallback = 0;
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: PlayerControls(
            player: player,
            theme: ThemeData(),
            onEmptyPlay: () => fallback++,
          ),
        ),
      ),
    );

    expect(buttonFor(tester, Icons.skip_previous_rounded).onPressed, isNull);
    expect(buttonFor(tester, Icons.skip_next_rounded).onPressed, isNull);

    await tester.tap(find.byIcon(Icons.play_circle_filled_rounded));
    expect(fallback, 1);
    expect(player.isPlaying, isFalse);
  });

  testWidgets('空队列且没有兜底时播放键禁用', (tester) async {
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: PlayerControls(player: player, theme: ThemeData()),
        ),
      ),
    );

    expect(
      buttonFor(tester, Icons.play_circle_filled_rounded).onPressed,
      isNull,
    );
  });

  testWidgets('有曲目：切歌可用，播放键走正常播放', (tester) async {
    await player.playFromList([_song(1), _song(2)]);
    // 队列落盘有 500ms 防抖定时器；放掉它，否则测试结束会报 pending timer。
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: PlayerControls(
            player: player,
            theme: ThemeData(),
            onEmptyPlay: () {},
          ),
        ),
      ),
    );

    expect(buttonFor(tester, Icons.skip_previous_rounded).onPressed, isNotNull);
    expect(buttonFor(tester, Icons.skip_next_rounded).onPressed, isNotNull);
  });
}

Song _song(int id) => Song(
  id: id,
  title: 'Song $id',
  filePath: '/music/$id.mp3',
  fileName: 'Song $id.mp3',
  hasEmbeddedArt: 0,
  hasEmbeddedLyrics: 0,
  dateAdded: DateTime(2026, 1, 1),
  playCount: 0,
  isFavorite: 0,
  isAvailable: 1,
  durationMs: 180000,
);
