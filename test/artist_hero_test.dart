import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:txvziwm/core/utils/cover_palette.dart';
import 'package:txvziwm/widgets/artist_hero.dart';

/// WCAG 对比度，用于校验配色结果（与实现无关的独立算法）。
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('resolveArtistHeroLayout', () {
    ArtistHeroLayout at(double height, {double width = 1200}) =>
        resolveArtistHeroLayout(
          windowHeight: height,
          windowWidth: width,
          topInset: 52,
        );

    test('三档：< 820 是 240、< 1080 是 260、其余 280', () {
      expect(at(819).bandHeight, 240);
      expect(at(819).form, ArtistHeroForm.compact);
      expect(at(820).bandHeight, 260);
      expect(at(1079).bandHeight, 260);
      expect(at(1079).form, ArtistHeroForm.regular);
      expect(at(1080).bandHeight, 280);
      expect(at(1080).form, ArtistHeroForm.tall);
    });

    test('总高含顶栏那段', () {
      expect(at(900).totalHeight, 52 + 260);
    });

    test('窄窗口名字降档到 36', () {
      expect(at(900, width: 719).nameFontSize, 36);
      expect(at(900, width: 720).nameFontSize, 45);
    });
  });

  group('名字字号降档', () {
    final base = ThemeData.light().textTheme.displayMedium!.copyWith(
      fontWeight: FontWeight.w100,
    );

    double resolve(
      String name, {
      double maxWidth = 700,
      double maxHeight = 236,
      double start = 45,
    }) => resolveArtistHeroNameSize(
      name: name,
      base: base,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      startSize: start,
      textScaler: TextScaler.noScaling,
      textDirection: TextDirection.ltr,
    );

    test('短名字保持档位字号', () {
      expect(resolve('Aimer'), 45);
    });

    // 测试字体每个字形都是 1em 宽，所以用字符数控制需要几行：
    // 35 字符在 45px 下两行放不下（35 × 45 > 2 × 700），降到 36px 正好放得下。
    const wrappedName = 'Aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

    test('长名字降一档，且降档后两行确实放得下', () {
      expect(wrappedName.length, 35);
      final size = resolve(wrappedName);
      expect(size, lessThan(45));

      final painter = TextPainter(
        text: TextSpan(
          text: wrappedName,
          style: base.copyWith(fontSize: size),
        ),
        maxLines: 2,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 700);
      expect(painter.didExceedMaxLines, isFalse);
      painter.dispose();
    });

    test('窄窗口从 36 起步，不会反弹回 45', () {
      expect(resolve('Aimer', start: 36), 36);
      expect(resolve('x' * 120, start: 36), lessThanOrEqualTo(36));
    });

    test('极端长名字降到阶梯底（20）', () {
      expect(resolve('x' * 400), 20);
    });

    test('可用高度不够时也降档，而不是顶出 band', () {
      expect(resolve('Long Artist Name Here', maxHeight: 40), lessThan(45));
    });
  });

  group('封面几何', () {
    final layout = resolveArtistHeroLayout(
      windowHeight: 900,
      windowWidth: 1440,
      topInset: 52,
    );

    test('贴右缘：左缘 = 宽 − 封面宽', () {
      expect(
        layout.coverLeft(1440),
        closeTo(1440 - layout.coverWidth(1440), 0.001),
      );
    });

    test('宽度上限是带高的 1.5 倍，方形封面不会被裁成一条', () {
      // 1440 窗口：0.70w = 1008，被 260 × 1.5 = 390 压住。
      expect(layout.coverWidth(1440), closeTo(390, 0.001));
      expect(layout.coverWidth(900), closeTo(390, 0.001));
    });

    test('窄窗口（< 720）封面退成方形，名字区不会被挤没', () {
      const band = 260.0;
      // 719 窗口：0.70w = 503，方形上限 260 先生效。
      expect(layout.coverWidth(719), closeTo(band, 0.001));
      // 720 窗口起回到 1.5 倍上限。
      expect(layout.coverWidth(720), closeTo(band * 1.5, 0.001));
      expect(layout.nameMaxWidth(719), greaterThan(300));
    });

    test('羽化带不超过封面宽的 1/4，名字宽度止于它之前', () {
      expect(
        layout.fadeWidth(1440),
        lessThanOrEqualTo(layout.coverWidth(1440) / 4),
      );
      expect(
        layout.nameMaxWidth(1440),
        lessThanOrEqualTo(layout.coverLeft(1440) - layout.fadeWidth(1440)),
      );
      // 再窄也留出能放两行字的最小宽度。
      expect(layout.nameMaxWidth(200), greaterThanOrEqualTo(96));
    });
  });

  group('resolveArtistHeroTint', () {
    final light = ThemeData.light().colorScheme;
    final dark = ThemeData.dark().colorScheme;

    test('深色封面在浅色主题下用白字，且够 4.5:1', () {
      final tint = resolveArtistHeroTint(
        average: const Color(0xFF101010),
        scheme: light,
      );
      expect(tint.foreground, Colors.white);
      expect(tint.contrast, greaterThanOrEqualTo(4.5));
    });

    test('浅色封面在浅色主题下用主题正文色（深字），避免深字压深图的反向错误', () {
      final tint = resolveArtistHeroTint(
        average: const Color(0xFFF2ECE0),
        scheme: light,
      );
      expect(tint.foreground, light.onSurface);
      expect(tint.contrast, greaterThanOrEqualTo(4.5));
    });

    test('任何平均色都靠 scrim 兜到 4.5:1 以上', () {
      for (final scheme in [light, dark]) {
        for (final average in const [
          Color(0xFF808080),
          Color(0xFF3B3B3B),
          Color(0xFFF5F5F5),
          Color(0xFF1E88E5),
          Color(0xFFE53935),
        ]) {
          final tint = resolveArtistHeroTint(average: average, scheme: scheme);
          expect(
            tint.contrast,
            greaterThanOrEqualTo(4.5),
            reason: 'average=$average scheme=${scheme.brightness}',
          );
        }
      }
    });

    test('前景色只会是主题正文色或白色，且对比度与实算一致', () {
      for (final average in const [
        Color(0xFF000000),
        Color(0xFF7F7F7F),
        Color(0xFFFFFFFF),
      ]) {
        final tint = resolveArtistHeroTint(average: average, scheme: light);
        expect(tint.foreground, anyOf(light.onSurface, Colors.white));
        final backdrop = Color.alphaBlend(tint.scrim, average);
        expect(
          tint.contrast,
          closeTo(_contrast(backdrop, tint.foreground), 0.001),
        );
      }
    });
  });

  group('averageOfRgba', () {
    test('求平均并跳过全透明像素', () {
      final bytes = Uint8List.fromList([
        255, 0, 0, 255, //
        0, 0, 255, 255, //
        255, 255, 255, 0, // 全透明，不参与
      ]);
      expect(averageOfRgba(bytes), const Color(0xFF800080));
    });

    test('全透明时退回黑色（调用方按"没有封面"处理）', () {
      expect(
        averageOfRgba(Uint8List.fromList([0, 0, 0, 0])),
        const Color(0xFF000000),
      );
    });

    test('空字节返回黑色，不越界', () {
      expect(averageOfRgba(Uint8List(0)), const Color(0xFF000000));
    });
  });

  group('ArtistHero', () {
    final layout = resolveArtistHeroLayout(
      windowHeight: 900,
      windowWidth: 1200,
      topInset: 52,
    );
    final scheme = ThemeData.light().colorScheme;
    final tint = resolveArtistHeroTint(
      average: const Color(0xFF202020),
      scheme: scheme,
    );

    Future<void> pump(WidgetTester tester, Widget hero) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SizedBox(width: 1200, child: hero)),
        ),
      );
    }

    testWidgets('高度 = 顶栏 + 带高，名字贴左下角', (tester) async {
      await pump(
        tester,
        ArtistHero(
          artistName: 'Artist',
          layout: layout,
          tint: tint,
          albumArtFilePath: null,
        ),
      );

      expect(
        tester.getSize(find.byType(ArtistHero)).height,
        layout.totalHeight,
      );
      final name = tester.getRect(find.text('Artist'));
      expect(name.left, closeTo(kArtistHeroNameLeft, 0.5));
      expect(
        name.bottom,
        closeTo(layout.totalHeight - kArtistHeroNameBottom, 0.5),
      );
    });

    testWidgets('没有封面时显示 CD 图标，圆心落在底边线上（下半被裁）', (tester) async {
      await pump(
        tester,
        ArtistHero(
          artistName: 'Artist',
          layout: layout,
          tint: tint,
          albumArtFilePath: null,
        ),
      );

      final icon = tester.getRect(find.byIcon(Icons.album_rounded));
      expect(icon.center.dy, closeTo(layout.totalHeight, 1));
      expect(icon.width, closeTo(layout.bandHeight * 1.15, 0.5));
    });

    testWidgets('底部有一条 outlineVariant 的 1px 线', (tester) async {
      await pump(
        tester,
        ArtistHero(
          artistName: 'Artist',
          layout: layout,
          tint: tint,
          albumArtFilePath: null,
        ),
      );

      final line = find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == scheme.outlineVariant,
      );
      expect(line, findsOneWidget);
      expect(tester.getSize(line).height, 1);
      expect(tester.getRect(line).bottom, closeTo(layout.totalHeight, 0.5));
    });

    testWidgets('有封面时清晰封面铺满整个 hero、贴右缘，模糊层被 ClipRect 兜住', (tester) async {
      await pump(
        tester,
        ArtistHero(
          artistName: 'Artist',
          layout: layout,
          tint: tint,
          // 文件不存在也能建出 Image 的布局盒（errorBuilder 只影响绘制）。
          albumArtFilePath: '/nonexistent-cover.png',
        ),
      );

      final images = find.byType(Image);
      expect(images, findsNWidgets(2)); // 模糊底片 + 清晰封面
      final cover = tester.getRect(images.last);
      expect(cover.top, closeTo(0, 0.5));
      expect(cover.height, closeTo(layout.totalHeight, 0.5));
      expect(cover.right, closeTo(1200, 0.5));
      // 模糊会向外多画约 3σ，必须显式裁剪，否则会从底部漏色。
      expect(
        find.ancestor(of: images.first, matching: find.byType(ClipRect)),
        findsWidgets,
      );
    });

    testWidgets('长名字自动降字号，仍贴左下、不出 band', (tester) async {
      await pump(
        tester,
        ArtistHero(
          artistName: 'Aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          layout: layout,
          tint: tint,
          albumArtFilePath: null,
        ),
      );

      final text = tester.widget<Text>(find.byType(Text));
      expect(text.style?.fontSize, isNotNull);
      expect(text.style!.fontSize!, lessThan(45));
      final name = tester.getRect(find.byType(Text));
      expect(name.left, closeTo(kArtistHeroNameLeft, 0.5));
      expect(name.top, greaterThanOrEqualTo(layout.topInset));
    });

    testWidgets('超长名字只占两行，不溢出', (tester) async {
      await pump(
        tester,
        ArtistHero(
          artistName: 'A very long artist name ' * 6,
          layout: layout,
          tint: tint,
          albumArtFilePath: null,
        ),
      );

      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.byType(Text));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
    });
  });
}
