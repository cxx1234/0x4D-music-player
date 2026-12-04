import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:txvziwm/widgets/cover_card.dart';

import 'helpers/l10n.dart';

/// 封面卡片的悬停动作（播放按钮 + 封面右下角三点）。
///
/// 契约（见 `docs/UI-Rules.md` §20）：
/// - 桌面：未悬停时覆盖层不接点击、点封面仍是打开详情；悬停或键盘进入后显形可点。
/// - 触屏：没有 hover，两个动作不构建；长按仍是菜单入口。

Widget _harness({
  Size size = const Size(200, 260),
  VoidCallback? onTap,
  VoidCallback? onLongPress,
  VoidCallback? onPlay,
  VoidCallback? onMore,
}) {
  return localizedApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: CoverCard(
            cover: const ColoredBox(color: Colors.blue),
            title: 'Album',
            subtitle: 'Artist',
            onTap: onTap ?? () {},
            onLongPress: onLongPress,
            onPlay: onPlay,
            onMore: onMore,
          ),
        ),
      ),
    ),
  );
}

Future<TestGesture> _hoverCard(WidgetTester tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(tester.getCenter(find.byType(CoverCard)));
  await tester.pump();
  return gesture;
}

Iterable<double> _revealOpacities(WidgetTester tester) => tester
    .widgetList<AnimatedOpacity>(
      find.descendant(
        of: find.byType(CoverCard),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .map((w) => w.opacity);

void main() {
  group('桌面平台', () {
    testWidgets(
      '未悬停时覆盖层不接点击，点封面仍是打开详情',
      variant: TargetPlatformVariant.desktop(),
      (tester) async {
        var taps = 0;
        var plays = 0;
        await tester.pumpWidget(
          _harness(onTap: () => taps++, onPlay: () => plays++),
        );

        expect(_revealOpacities(tester), everyElement(0));

        // 播放按钮在树里但透明度 0，命中要穿透到卡片本身。
        await tester.tapAt(
          tester.getCenter(find.byIcon(Icons.play_arrow_rounded)),
        );
        await tester.pump();

        expect(plays, 0);
        expect(taps, 1, reason: '隐藏态的三点/播放按钮不能吃掉封面的点击');
      },
    );

    testWidgets(
      '悬停后播放按钮与三点显形，点了不触发卡片点击',
      variant: TargetPlatformVariant.desktop(),
      (tester) async {
        var taps = 0;
        var plays = 0;
        var mores = 0;
        await tester.pumpWidget(
          _harness(
            onTap: () => taps++,
            onPlay: () => plays++,
            onMore: () => mores++,
          ),
        );

        final gesture = await _hoverCard(tester);
        await tester.pumpAndSettle();
        expect(_revealOpacities(tester), everyElement(1));

        await tester.tap(find.byIcon(Icons.play_arrow_rounded));
        await tester.pumpAndSettle();
        expect(plays, 1);
        expect(taps, 0);

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        expect(mores, 1);
        expect(taps, 0);

        // 移出卡片后恢复隐藏，再把点击还给卡片。
        await gesture.moveTo(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(_revealOpacities(tester), everyElement(0));
      },
    );

    testWidgets(
      '播放按钮与三点随卡片尺寸缩放：小格子不会被控件占满封面',
      variant: TargetPlatformVariant.desktop(),
      (tester) async {
        double iconSize(IconData icon) =>
            tester.widget<Icon>(find.byIcon(icon)).size!;

        await tester.pumpWidget(
          _harness(size: const Size(140, 184), onPlay: () {}, onMore: () {}),
        );
        final smallPlay = iconSize(Icons.play_arrow_rounded);
        final smallMore = iconSize(Icons.more_vert);

        await tester.pumpWidget(
          _harness(size: const Size(260, 342), onPlay: () {}, onMore: () {}),
        );
        final largePlay = iconSize(Icons.play_arrow_rounded);
        final largeMore = iconSize(Icons.more_vert);

        expect(smallPlay, lessThan(largePlay));
        expect(smallMore, lessThan(largeMore));
        expect(smallMore, lessThan(smallPlay));
      },
    );

    testWidgets(
      '键盘 Tab 进卡片后动作显形，可继续 Tab 到播放键触发',
      variant: TargetPlatformVariant.desktop(),
      (tester) async {
        var plays = 0;
        await tester.pumpWidget(_harness(onPlay: () => plays++));

        // 隐形态：动作被 ExcludeFocus 排除，Tab 只停在卡片本身。
        expect(_revealOpacities(tester), everyElement(0));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(
          _revealOpacities(tester),
          everyElement(1),
          reason: '卡片拿到焦点后动作应显形，否则键盘用户看不到入口',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(plays, 1);
      },
    );
  });

  group('触屏平台', () {
    testWidgets(
      '不构建播放与三点，长按仍是菜单入口',
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      (tester) async {
        var taps = 0;
        var longs = 0;
        var plays = 0;
        await tester.pumpWidget(
          _harness(
            onTap: () => taps++,
            onLongPress: () => longs++,
            onPlay: () => plays++,
            onMore: () {},
          ),
        );

        expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
        expect(find.byIcon(Icons.more_vert), findsNothing);
        expect(_revealOpacities(tester), isEmpty);

        await tester.longPress(find.byType(CoverCard));
        await tester.pumpAndSettle();
        expect(longs, 1);
        expect(taps, 0);
        expect(plays, 0);
      },
    );
  });
}
