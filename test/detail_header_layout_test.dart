import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/widgets/blurred_cover_backdrop.dart';
import 'package:txvziwm/widgets/detail_header.dart';
import 'package:txvziwm/widgets/detail_top_bar.dart';
import 'package:txvziwm/widgets/play_all_button.dart';

import 'helpers/l10n.dart';

/// 最近的 [Opacity] 祖先的透明度（模糊底片折叠时靠它淡出）。
double _backdropOpacity(WidgetTester tester) {
  var opacity = 1.0;
  tester.element(find.byType(BlurredCoverBackdrop)).visitAncestorElements((a) {
    final widget = a.widget;
    if (widget is Opacity) {
      opacity = widget.opacity;
      return false;
    }
    return true;
  });
  return opacity;
}

Widget _header({
  String title = 'Album',
  String? subtitle = 'Artist',
  int? year,
  String? info = '12 首歌曲',
  String? backdropArt,
  DetailHeaderTitleStyle titleStyle = DetailHeaderTitleStyle.hero,
}) => MaterialApp(
  home: Scaffold(
    // Column 给子级无限高约束，与详情页里「头部 + 列表」的结构一致。
    body: Column(
      children: [
        DetailHeader(
          coverBuilder: _cover,
          title: title,
          titleStyle: titleStyle,
          subtitle: subtitle,
          year: year,
          info: info,
          backdropArt: backdropArt,
        ),
      ],
    ),
  ),
);

Widget _cover(double size, double radius) => ColoredBox(
  color: Color(0xFF000000),
  child: SizedBox(width: size, height: size),
);

Future<void> _pumpAtHeight(WidgetTester tester, double windowHeight) async {
  tester.view.physicalSize = Size(1200, windowHeight);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_header());
}

void main() {
  group('resolveDetailHeaderLayout', () {
    test('矮窗口走 compact：封面 170、垂直内边距 22、总高 214', () {
      final layout = resolveDetailHeaderLayout(700);
      expect(layout.form, DetailHeaderForm.compact);
      expect(layout.coverSize, 170);
      expect(layout.verticalPadding, 22);
      expect(layout.height, 214);
    });

    test('820 是 compact / regular 的分界：819.9 仍 compact，820 起 regular', () {
      expect(resolveDetailHeaderLayout(819.9).form, DetailHeaderForm.compact);
      expect(resolveDetailHeaderLayout(820).form, DetailHeaderForm.regular);
      expect(resolveDetailHeaderLayout(820).coverSize, 180);
      expect(resolveDetailHeaderLayout(820).height, 236);
    });

    test('1080 起进入 tall：封面 210、垂直内边距 32、总高 274', () {
      expect(resolveDetailHeaderLayout(1079.9).form, DetailHeaderForm.regular);
      expect(resolveDetailHeaderLayout(1080).form, DetailHeaderForm.tall);
      expect(resolveDetailHeaderLayout(1080).coverSize, 210);
      expect(resolveDetailHeaderLayout(1080).verticalPadding, 32);
      expect(resolveDetailHeaderLayout(1080).height, 274);
    });

    test('最小封面高于两行标题的文本列（164），封面始终决定总高', () {
      expect(resolveDetailHeaderLayout(0).coverSize, greaterThan(164));
    });
  });

  group('DetailHeader 随窗口高度换档', () {
    testWidgets('700 高窗口：封面 170、上下内边距 22、头部 214', (tester) async {
      await _pumpAtHeight(tester, 700);

      final header = find.byType(DetailHeader);
      expect(tester.getSize(_coverOf(header)), const Size(170, 170));
      expect(_outerPadding(header, tester).top, 22);
      expect(tester.getSize(header).height, 214);
    });

    testWidgets('900 高窗口：封面 180、上下内边距 28、头部 236', (tester) async {
      await _pumpAtHeight(tester, 900);

      final header = find.byType(DetailHeader);
      expect(tester.getSize(_coverOf(header)), const Size(180, 180));
      expect(_outerPadding(header, tester).top, 28);
      expect(tester.getSize(header).height, 236);
    });

    testWidgets('1200 高窗口：封面 210、上下内边距 32、头部 274', (tester) async {
      await _pumpAtHeight(tester, 1200);

      final header = find.byType(DetailHeader);
      expect(tester.getSize(_coverOf(header)), const Size(210, 210));
      expect(_outerPadding(header, tester).top, 32);
      expect(tester.getSize(header).height, 274);
    });

    testWidgets('水平内边距与封面↔文本间距不随档位变化', (tester) async {
      await _pumpAtHeight(tester, 700);
      final header = find.byType(DetailHeader);
      expect(_outerPadding(header, tester).left, 40);
      final compactGap = _gapWidth(tester);

      await _pumpAtHeight(tester, 1200);
      expect(_outerPadding(header, tester).left, 40);
      expect(_gapWidth(tester), compactGap);
    });
  });

  group('DetailHeader 无封面变体', () {
    testWidgets('不传 coverBuilder 时只渲染文本列，不出现封面块', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [DetailHeader(title: 'Artist', info: '12 首歌曲')],
            ),
          ),
        ),
      );

      expect(find.text('Artist'), findsOneWidget);
      expect(find.text('12 首歌曲'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DetailHeader),
          matching: find.byType(ClipRRect),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(DetailHeader),
          matching: find.byWidgetPredicate(
            (w) => w is Container && w.foregroundDecoration != null,
          ),
        ),
        findsNothing,
      );
    });
  });

  group('DetailHeader 封面描边', () {
    testWidgets('封面叠一层 0.5px 的淡描边', (tester) async {
      await tester.pumpWidget(_header());

      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(DetailHeader),
          matching: find.byWidgetPredicate(
            (w) => w is Container && w.foregroundDecoration != null,
          ),
        ),
      );
      final decoration = container.foregroundDecoration! as BoxDecoration;
      final border = decoration.border! as Border;
      expect(border.top.width, 0.5);
      expect(border.top.color.a, closeTo(0.6, 0.01));
      expect(
        decoration.borderRadius,
        BorderRadius.circular(DetailHeader.kCoverRadius),
      );
    });
  });

  group('DetailHeader 副标题行', () {
    testWidgets('歌手与年份同一行：Artist · 2019', (tester) async {
      await tester.pumpWidget(_header(year: 2019));

      expect(find.text('Artist · 2019'), findsOneWidget);
    });

    testWidgets('没有年份时只显示歌手', (tester) async {
      await tester.pumpWidget(_header());

      expect(find.text('Artist'), findsOneWidget);
    });

    testWidgets('只有年份时不带前导分隔符', (tester) async {
      await tester.pumpWidget(_header(subtitle: null, year: 2019));

      expect(find.text('2019'), findsOneWidget);
    });

    testWidgets('歌手与年份都没有时整行省略', (tester) async {
      await tester.pumpWidget(_header(subtitle: null));

      expect(find.textContaining(' · '), findsNothing);
    });
  });
  group('标题字号', () {
    Future<double?> pumpTitle(WidgetTester tester, String title) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_header(title: title));
      return tester.widget<Text>(find.text(title)).style?.fontSize;
    }

    testWidgets('短标题一行放得下：用大字号 36', (tester) async {
      expect(await pumpTitle(tester, 'Flower'), kDetailHeaderTitleSize);
    });

    testWidgets('长标题要换行：自动降到 26，头部高度不变', (tester) async {
      const long = 'A very long album title that surely wraps onto two lines';
      expect(await pumpTitle(tester, long), kDetailHeaderTitleWrappedSize);
      expect(tester.getSize(find.byType(DetailHeader)).height, 236);
    });
  });

  group('标题排版档位', () {
    Future<TextStyle?> pumpTitleStyle(
      WidgetTester tester, {
      String title = 'Flower',
      DetailHeaderTitleStyle titleStyle = DetailHeaderTitleStyle.hero,
    }) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_header(title: title, titleStyle: titleStyle));
      return tester.widget<Text>(find.text(title)).style;
    }

    testWidgets('默认 hero：极轻字重，单行用 36', (tester) async {
      final style = await pumpTitleStyle(tester);

      expect(style?.fontSize, kDetailHeaderTitleSize);
      expect(style?.fontWeight, FontWeight.w100);
    });

    testWidgets('bold：字号取主题 headlineLarge，字重 w700', (tester) async {
      final style = await pumpTitleStyle(
        tester,
        titleStyle: DetailHeaderTitleStyle.bold,
      );
      final headlineLarge = Theme.of(
        tester.element(find.text('Flower')),
      ).textTheme.headlineLarge;

      expect(style?.fontSize, headlineLarge?.fontSize);
      expect(style?.fontWeight, FontWeight.w700);
    });

    testWidgets('bold 长标题换行降到 24，头部高度不变', (tester) async {
      const long = 'A very long playlist name that surely wraps onto two lines';
      final style = await pumpTitleStyle(
        tester,
        title: long,
        titleStyle: DetailHeaderTitleStyle.bold,
      );

      expect(style?.fontSize, kDetailHeaderBoldTitleWrappedSize);
      expect(tester.getSize(find.byType(DetailHeader)).height, 236);
    });
  });

  group('详情块模糊底片', () {
    testWidgets('不传 backdropArt 时不铺底片（默认行为不变）', (tester) async {
      await _pumpAtHeight(tester, 900);

      expect(find.byType(BlurredCoverBackdrop), findsNothing);
    });

    testWidgets('传 backdropArt 时铺一层被裁剪的模糊底片，头高不变', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_header(backdropArt: '/nonexistent-cover.png'));

      expect(find.byType(BlurredCoverBackdrop), findsOneWidget);
      // 模糊会向外多画约 3σ，底片内部必须自带 ClipRect。
      expect(
        find.descendant(
          of: find.byType(BlurredCoverBackdrop),
          matching: find.byType(ClipRect),
        ),
        findsOneWidget,
      );
      // 底片是 Positioned.fill，不参与布局：头高仍是 236。
      expect(tester.getSize(find.byType(DetailHeader)).height, 236);
    });
  });

  group('CollapsibleDetailHeader 吸附折叠', () {
    late ScrollController controller;
    late ValueNotifier<double> progress;

    Widget buildPage({
      int itemCount = 40,
      String info = '12 首歌曲 · 43 分钟',
      String? backdropArt,
      double topInset = 0,
    }) => localizedApp(
      home: Scaffold(
        body: Column(
          children: [
            CollapsibleDetailHeader(
              scrollController: controller,
              progress: progress,
              coverBuilder: (size, radius) =>
                  const ColoredBox(color: Color(0xFF000000)),
              title: 'Album',
              subtitle: 'Artist',
              year: 2019,
              info: info,
              backdropArt: backdropArt,
              topInset: topInset,
              onPlayAll: () {},
            ),
            Expanded(
              child: ListView.builder(
                controller: controller,
                itemCount: itemCount,
                itemBuilder: (context, index) => const SizedBox(height: 72),
              ),
            ),
          ],
        ),
      ),
    );

    Future<void> pumpAt900(
      WidgetTester tester, {
      int itemCount = 40,
      String? info,
      String? backdropArt,
      double topInset = 0,
    }) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      controller = ScrollController();
      progress = ValueNotifier<double>(0);
      addTearDown(controller.dispose);
      addTearDown(progress.dispose);
      await tester.pumpWidget(
        buildPage(
          itemCount: itemCount,
          info: info ?? '12 首歌曲 · 43 分钟',
          backdropArt: backdropArt,
          topInset: topInset,
        ),
      );
      // 首帧后的测量（post-frame）需要再走一帧才生效。
      await tester.pump();
    }

    double headerHeight(WidgetTester tester) =>
        tester.getSize(find.byType(CollapsibleDetailHeader)).height;

    testWidgets('展开态是完整详情块（900 高窗口 = 236）', (tester) async {
      await pumpAt900(tester);

      expect(headerHeight(tester), 236);
      // 展开层留一份（不透明占位）+ 飞行块一份；此时飞行块就在展开位置。
      expect(find.text('12 首歌曲 · 43 分钟'), findsNWidgets(2));
      expect(find.text('Artist · 2019'), findsNWidgets(2));
      // 展开位置：封面右侧（40 + 180 + 36 = 256）。
      expect(
        tester.getRect(find.text('12 首歌曲 · 43 分钟').last).left,
        closeTo(256, 0.5),
      );
      expect(progress.value, 0);
    });

    testWidgets('滚动后吸附成 56px 一行，播放全部飞到右缘', (tester) async {
      await pumpAt900(tester);

      controller.jumpTo(60);
      await tester.pumpAndSettle();

      expect(headerHeight(tester), CollapsibleDetailHeader.kCollapsedHeight);
      expect(progress.value, 1);
      // 文本块飞到左缘 40，两行整体在 56px 里垂直居中。
      final subtitle = tester.getRect(find.text('Artist · 2019').last);
      final info = tester.getRect(find.text('12 首歌曲 · 43 分钟').last);
      expect(subtitle.left, closeTo(DetailHeader.kHorizontalPadding, 0.5));
      expect(info.left, closeTo(DetailHeader.kHorizontalPadding, 0.5));
      expect(subtitle.top, closeTo(6, 1));
      expect(info.bottom, closeTo(50, 1));
      final button = tester.getRect(find.byType(PlayAllButton));
      expect(
        button.right,
        closeTo(1200 - CollapsibleDetailHeader.kCollapsedRightPadding, 0.5),
      );
      expect(button.center.dy, closeTo(28, 0.5));
    });

    testWidgets('折叠行文本列只给按钮让出「按钮宽 + 12」，长文本不压到按钮上', (tester) async {
      const longInfo =
          '12 songs · 43 minutes - a deliberately long line so the text column '
          'has to stop before the play-all button instead of running under it';
      await pumpAt900(tester, info: longInfo);

      controller.jumpTo(60);
      await tester.pumpAndSettle();

      final info = tester.getRect(find.text(longInfo).last);
      final button = tester.getRect(find.byType(PlayAllButton));
      expect(info.left, closeTo(DetailHeader.kHorizontalPadding, 0.5));
      expect(info.right, closeTo(button.left - 12, 0.5));
    });

    testWidgets('展开态铺着模糊底片，折叠后淡出到 0（折叠行保持干净 surface）', (tester) async {
      await pumpAt900(tester, backdropArt: '/nonexistent-cover.png');

      expect(find.byType(BlurredCoverBackdrop), findsOneWidget);
      expect(_backdropOpacity(tester), 1);

      controller.jumpTo(60);
      await tester.pumpAndSettle();
      expect(_backdropOpacity(tester), 0);

      controller.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_backdropOpacity(tester), 1);
    });

    testWidgets('topInset 把整块下移，模糊底片盖住顶栏那段', (tester) async {
      await pumpAt900(
        tester,
        backdropArt: '/nonexistent-cover.png',
        topInset: 52,
      );

      // 展开高 236 + 顶栏 52
      expect(headerHeight(tester), 236 + 52);
      final backdrop = tester.getRect(find.byType(BlurredCoverBackdrop));
      expect(backdrop.top, closeTo(0, 0.5));
      expect(backdrop.bottom, closeTo(236 + 52, 0.5));

      controller.jumpTo(60);
      await tester.pumpAndSettle();
      // 折叠行仍是 56，整体 56 + 52
      expect(
        headerHeight(tester),
        CollapsibleDetailHeader.kCollapsedHeight + 52,
      );
    });

    testWidgets('topInset 下飞行文本仍与占位重合，播放全部不压信息行', (tester) async {
      const info = '12 首歌曲 · 43 分钟';
      await pumpAt900(tester, topInset: 52);

      final inline = tester.getRect(find.text(info).first);
      final flying = tester.getRect(find.text(info).last);
      // 测量基准必须是内容盒：差一个顶栏高度就会把文本画到按钮上。
      expect(flying.top, closeTo(inline.top, 0.5));
      expect(flying.left, closeTo(inline.left, 0.5));

      final button = tester.getRect(find.byType(PlayAllButton));
      expect(button.top, greaterThanOrEqualTo(flying.bottom));
    });

    testWidgets('回到顶部后重新展开', (tester) async {
      await pumpAt900(tester);

      controller.jumpTo(60);
      await tester.pumpAndSettle();
      expect(headerHeight(tester), CollapsibleDetailHeader.kCollapsedHeight);

      controller.jumpTo(0);
      await tester.pumpAndSettle();

      expect(headerHeight(tester), 236);
      expect(progress.value, 0);
    });

    testWidgets('列表太短、折叠后就会滚不动时不吸附（不会吸上去又弹回来）', (tester) async {
      // 900 高、展开态 236 → 列表可视区 664；10 行 = 720，可滚动距离只剩 56，
      // 远小于折叠让出的 180 —— 折叠会让列表直接不可滚动、offset 被夹回 0。
      await pumpAt900(tester, itemCount: 10);

      controller.jumpTo(20);
      await tester.pumpAndSettle();

      expect(headerHeight(tester), 236);
      expect(progress.value, 0);
      // 再多走几帧也不会来回吸/弹。
      await tester.pump(const Duration(milliseconds: 400));
      expect(headerHeight(tester), 236);
    });

    testWidgets('折叠后仍可滚动时保持折叠，滚动位置不被打回', (tester) async {
      // 15 行 = 1080，可视区 664 → 可滚动 416 > 180，折叠后仍剩 236。
      await pumpAt900(tester, itemCount: 15);

      controller.jumpTo(60);
      await tester.pumpAndSettle();
      expect(headerHeight(tester), CollapsibleDetailHeader.kCollapsedHeight);

      await tester.pump(const Duration(milliseconds: 400));
      expect(headerHeight(tester), CollapsibleDetailHeader.kCollapsedHeight);
      expect(controller.position.pixels, greaterThan(0));
    });

    testWidgets('折叠动画中途不溢出', (tester) async {
      await pumpAt900(tester);

      controller.jumpTo(60);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));

      expect(tester.takeException(), isNull);
      final mid = headerHeight(tester);
      expect(mid, lessThan(236));
      expect(mid, greaterThan(CollapsibleDetailHeader.kCollapsedHeight));
    });
  });

  group('DetailTopBar 标题透明度', () {
    testWidgets('titleOpacity 0 时标题完全透明，1 时完整显示', (tester) async {
      final opacity = ValueNotifier<double>(0);
      addTearDown(opacity.dispose);

      await tester.pumpWidget(
        localizedApp(
          home: Scaffold(
            appBar: DetailTopBar(title: 'Album', titleOpacity: opacity),
            body: const SizedBox(),
          ),
        ),
      );

      Opacity titleOpacity() => tester.widget<Opacity>(
        find
            .ancestor(of: find.text('Album'), matching: find.byType(Opacity))
            .first,
      );

      expect(titleOpacity().opacity, 0);

      opacity.value = 1;
      await tester.pump();

      expect(titleOpacity().opacity, 1);
    });

    testWidgets('backgroundOpacity 让顶栏背景从透明淡到 surface，图标不动', (tester) async {
      final progress = ValueNotifier<double>(0);
      addTearDown(progress.dispose);

      await tester.pumpWidget(
        localizedApp(
          home: Scaffold(
            appBar: DetailTopBar(
              title: 'Album',
              titleOpacity: progress,
              backgroundOpacity: progress,
            ),
            body: const SizedBox(),
          ),
        ),
      );

      ColoredBox bar() => tester.widget<ColoredBox>(
        find
            .ancestor(
              of: find.byIcon(Icons.arrow_back),
              matching: find.byType(ColoredBox),
            )
            .first,
      );

      expect(bar().color.a, 0);
      // 没给 overlayForegroundColor：图标保持主题色，不被改写成白色。
      expect(tester.widget<Icon>(find.byIcon(Icons.arrow_back)).color, isNull);

      progress.value = 1;
      await tester.pump();

      expect(bar().color.a, 1);
    });
  });
}

Finder _coverOf(Finder header) =>
    find.descendant(of: header, matching: find.byType(ClipRRect));

/// 封面与文本列之间的间距（Row 里唯一「只有宽度」的 SizedBox）。
double _gapWidth(WidgetTester tester) {
  final gap = tester.widget<SizedBox>(
    find
        .descendant(
          of: find.byType(DetailHeader),
          matching: find.byWidgetPredicate(
            (w) => w is SizedBox && w.width != null && w.height == null,
          ),
        )
        .first,
  );
  return gap.width!;
}

EdgeInsets _outerPadding(Finder header, WidgetTester tester) {
  final padding = tester.widget<Padding>(
    find.descendant(of: header, matching: find.byType(Padding)).first,
  );
  return padding.padding as EdgeInsets;
}
