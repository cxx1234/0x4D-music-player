import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/database/database.dart';
import 'package:txvziwm/features/player/queue_row.dart';

import 'helpers/l10n.dart';

Song _song(int id) => Song(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: 'Album',
  filePath: '/music/$id.mp3',
  fileName: '$id.mp3',
  hasEmbeddedArt: 0,
  hasEmbeddedLyrics: 0,
  dateAdded: DateTime(2020),
  playCount: 0,
  isFavorite: 0,
  isAvailable: 1,
);

void main() {
  testWidgets('排序模式：可拖动且不会因条目缺 key 崩', (tester) async {
    // 曾经的崩溃点：条目是包在外面的 `Opacity`，key 塞在里面那个 SongTile 上，
    // ReorderableListView 读 `item.key!` 直接抛「Every item must have a key」。
    final reordered = <(int, int)>[];
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemExtent: QueueRow.density.rowHeight,
            itemCount: 2,
            onReorderItem: (oldIndex, newIndex) =>
                reordered.add((oldIndex, newIndex)),
            itemBuilder: (context, index) => QueueRow(
              key: ValueKey(index),
              song: _song(index + 1),
              index: index,
              isCurrent: false,
              isPlaying: false,
              reorderMode: true,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.drag_indicator), findsNWidgets(2));

    // 把第一行往下拖过一行的距离：命中区是行首槽位里的把手。
    final handle = find.byIcon(Icons.drag_indicator).first;
    await tester.timedDrag(
      handle,
      const Offset(0, 90),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(reordered, isNotEmpty, reason: '拖完应该触发一次重排');
  });

  testWidgets('普通模式行首显示序号，当前项显示播放图标', (tester) async {
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: Column(
            children: [
              QueueRow(
                song: _song(1),
                index: 0,
                isCurrent: true,
                isPlaying: true,
              ),
              QueueRow(
                song: _song(2),
                index: 1,
                isCurrent: false,
                isPlaying: false,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsNothing);
  });

  testWidgets('删除模式行首换成勾选框', (tester) async {
    var selected = false;
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: QueueRow(
            song: _song(1),
            index: 0,
            isCurrent: false,
            isPlaying: false,
            deleteMode: true,
            onSelectedChanged: (value) => selected = value,
          ),
        ),
      ),
    );

    expect(find.text('1'), findsNothing, reason: '删除模式不再显示序号');
    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
    expect(checkbox.value, isFalse);

    await tester.tap(find.byType(Checkbox));
    await tester.pump();

    expect(selected, isTrue);
  });
}
