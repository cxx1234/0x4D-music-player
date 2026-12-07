import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/constants/list_density.dart';
import 'package:txvziwm/core/database/database.dart';
import 'package:txvziwm/widgets/cached_album_art.dart';
import 'package:txvziwm/widgets/list_item_tile.dart';
import 'package:txvziwm/widgets/song_tile.dart';

import 'helpers/l10n.dart';

/// 构造歌曲；[artist]/[album] 为 null 表示文件缺少对应 ID3 字段。
Song _song(int id, {String? title, String? artist, String? album}) {
  final t = title ?? 'Track $id';
  return Song(
    id: id,
    title: t,
    artist: artist,
    album: album,
    filePath: '/music/$t.mp3',
    fileName: '$t.mp3',
    hasEmbeddedArt: 0,
    hasEmbeddedLyrics: 0,
    dateAdded: DateTime(2020),
    playCount: 0,
    isFavorite: 0,
    isAvailable: 1,
  );
}

/// 真实列表环境：`itemExtent` 会把每一行的高度紧约束为该值。
Future<void> _pumpList(
  WidgetTester tester,
  List<Song> songs, {
  bool showIndex = true,
  ListDensity density = ListDensity.comfortable,
}) async {
  await tester.pumpWidget(
    localizedApp(
      home: Scaffold(
        body: ListView.builder(
          itemExtent: density.rowHeight,
          itemCount: songs.length,
          itemBuilder: (context, index) => SongTile(
            song: songs[index],
            density: density,
            leadingText: showIndex ? '${index + 1}' : null,
          ),
        ),
      ),
    ),
  );
}

/// 命中「显示文本包含 [needle]」的行内文本：普通 [Text] 与 [Text.rich] 都算。
///
/// 紧凑档把标题与副标题并进同一个 `TextSpan`，`find.text` 找不到独立副标题。
Finder _textContaining(String needle) => find.byWidgetPredicate((widget) {
  if (widget is! Text) return false;
  final plain = widget.data ?? widget.textSpan?.toPlainText();
  return plain?.contains(needle) ?? false;
});

/// 第 [index] 行的矩形。
Rect _rowRect(WidgetTester tester, int index) =>
    tester.getRect(find.byType(SongTile).at(index));

void main() {
  // 两种密度都必须满足同一组布局不变量：行高 = itemExtent、内容相对行中心居中。
  for (final density in ListDensity.values) {
    final extent = density.rowHeight;
    final tag = density.name;

    testWidgets('[$tag] 缺少 ID3（无歌手/专辑）的歌曲：标题与封面仍垂直居中', (tester) async {
      await _pumpList(tester, [
        _song(1, artist: null, album: null),
      ], density: density);

      final row = _rowRect(tester, 0);
      expect(row.height, extent);

      // 标题应与整行同心中线对齐（ListTile 单行模式内容居中）。
      expect(
        tester.getRect(_textContaining('Track 1')).center.dy,
        closeTo(row.center.dy, 0.5),
      );
      // 行首序号槽位同理，不能被挤到上方。
      expect(
        tester.getRect(find.text('1')).center.dy,
        closeTo(row.center.dy, 0.5),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('[$tag] 有歌手/专辑的歌曲：内容垂直居中（回归保护）', (tester) async {
      await _pumpList(tester, [
        _song(1, artist: '歌手', album: '专辑'),
      ], density: density);

      final row = _rowRect(tester, 0);
      expect(row.height, extent);

      // 文本块整体居中：块中心 = 行中心。紧凑档标题与副标题在同一个 Text 里。
      final titleRect = tester.getRect(_textContaining('Track 1'));
      final tailRect = tester.getRect(_textContaining('歌手'));
      expect(
        (titleRect.top + tailRect.bottom) / 2,
        closeTo(row.center.dy, 0.5),
      );
    });

    testWidgets('[$tag] 有/无副标题的行高一致，内容都居中', (tester) async {
      await _pumpList(
        tester,
        [
          _song(1, artist: '歌手', album: '专辑'),
          _song(2, artist: null, album: null),
        ],
        showIndex: false,
        density: density,
      );
      final withMeta = _rowRect(tester, 0);
      final withoutMeta = _rowRect(tester, 1);
      expect(withMeta.height, extent);
      expect(withoutMeta.height, extent);

      // 封面在两行中相对行中心的偏移应一致。
      final covers = find.byType(CachedAlbumArt);
      expect(
        tester.getRect(covers.at(0)).center.dy - withMeta.center.dy,
        closeTo(
          tester.getRect(covers.at(1)).center.dy - withoutMeta.center.dy,
          0.5,
        ),
      );
    });

    testWidgets('[$tag] ListItemTile 无副标题时同样保持行高与居中', (tester) async {
      await tester.pumpWidget(
        localizedApp(
          home: Scaffold(
            body: ListView.builder(
              itemExtent: extent,
              itemCount: 2,
              itemBuilder: (context, index) => ListItemTile(
                density: density,
                leading: const SizedBox(width: 32, height: 32),
                title: 'Item $index',
                subtitle: index == 0 ? '副标题' : null,
              ),
            ),
          ),
        ),
      );

      for (var i = 0; i < 2; i++) {
        final rowFinder = find.byType(ListItemTile).at(i);
        final row = tester.getRect(rowFinder);
        expect(row.height, extent, reason: '第 $i 行行高');
        final icon = find.descendant(
          of: rowFinder,
          matching: find.byType(SizedBox),
        );
        expect(
          tester.getRect(icon).center.dy,
          closeTo(row.center.dy, 0.5),
          reason: '第 $i 行行首图标居中',
        );
      }
    });
  }

  testWidgets('序号在固定槽位内居中：位数不同时槽位中心不变', (tester) async {
    // 槽宽固定（两档同为 ListDensity.leadingSlotWidth），数字在槽内居中；
    // 位数只改变字形宽度，槽位中心（以及封面 / 标题的左缘）必须一动不动。
    Future<double> centreOf(String label) async {
      await tester.pumpWidget(
        localizedApp(
          home: Scaffold(
            body: ListView(
              itemExtent: ListDensity.compact.rowHeight,
              children: [
                SongTile(
                  song: _song(1),
                  density: ListDensity.compact,
                  leadingText: label,
                ),
              ],
            ),
          ),
        ),
      );
      return tester.getRect(find.text(label)).center.dx;
    }

    final oneDigit = await centreOf('1');
    final threeDigits = await centreOf('123');
    expect(threeDigits, closeTo(oneDigit, 0.5));
  });

  testWidgets('序号右缘不随密度变化（两档对齐）', (tester) async {
    // 槽位宽度一度跟着密度缩（36 → 28），右对齐的序号就在两档间左右跳 8px。
    Future<double> rightEdgeOf(ListDensity density) async {
      await _pumpList(tester, [_song(1)], density: density);
      return tester.getRect(find.text('1')).right;
    }

    final comfortable = await rightEdgeOf(ListDensity.comfortable);
    final compact = await rightEdgeOf(ListDensity.compact);
    expect(compact, closeTo(comfortable, 0.5));
  });

  testWidgets('紧凑档「播放中」封面上的等化器不溢出', (tester) async {
    // 等化器三根柱子曾写死 3+1 的宽度：14 的盒子里占 15 → 横向溢出 1px，
    // 播放中的行会在封面上露出一条溢出条纹。
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: ListView(
            itemExtent: ListDensity.compact.rowHeight,
            children: [
              SongTile(
                song: _song(1, artist: '歌手'),
                density: ListDensity.compact,
                isCurrentSong: true,
                isPlaying: true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('紧凑档把标题与歌手并成一行', (tester) async {
    await _pumpList(tester, [
      _song(1, artist: '歌手', album: '专辑'),
    ], density: ListDensity.compact);

    // 标题不再是独立 Text：标题与歌手在同一个单行文本里。
    expect(find.text('Track 1'), findsNothing);
    expect(_textContaining('Track 1 · 歌手'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('行内容左右都是 16（不沿用 M3 默认的 end 24）', (tester) async {
    // 行首的 16 是 M3 的 list item leading-space（高亮带边缘 → leading），必须由行
    // 自己给；行尾同样 16 —— Flutter 的 M3 默认是 start 16 / end 24，与 token 的
    // 16/16 不符（flutter/flutter#141919）。
    await _pumpList(tester, [_song(1, artist: '歌手')]);

    final padding =
        tester.widget<ListTile>(find.byType(ListTile)).contentPadding
            as EdgeInsetsDirectional;
    expect(padding.start, 16);
    expect(padding.end, 16);
  });
}
