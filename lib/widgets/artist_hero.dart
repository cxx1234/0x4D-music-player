import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'blurred_cover_backdrop.dart';

/// 歌手页 hero 的三档（按窗口高度），与详情块同一套分档思路。
enum ArtistHeroForm { compact, regular, tall }

/// 分档边界（窗口高度，逻辑像素）。
const double kArtistHeroCompactMaxHeight = 820;
const double kArtistHeroTallMinHeight = 1080;

/// 名字降档的窗口宽度：再窄下去 45px 的名字在左区会折成三四行。
const double kArtistHeroNarrowWidth = 720;

/// 名字区距 hero 左缘。
const double kArtistHeroNameLeft = 26;

/// 名字区距 hero 底边（也就是那条 1px 线）。
const double kArtistHeroNameBottom = 24;

/// 顶栏遮住 hero 顶部 16px 的轻 scrim：macOS 红绿灯压在深色封面上会看不见。
const double kArtistHeroTopScrim = 16;

/// 名字字号的降档阶梯：从布局给的档位字号开始往下试，第一个「两行放得下」的胜出。
const List<double> kArtistHeroNameSizeSteps = <double>[45, 36, 32, 28, 24, 20];

/// 名字左区留给文字的最大高度（留出底边内边距）。
double artistHeroNameMaxHeight(ArtistHeroLayout layout) =>
    layout.bandHeight - kArtistHeroNameBottom;

/// 名字字号：一行放不下会自然折成两行，两行还超出可用宽/高时降一档再试。
///
/// 长名字不再只是被省略号截断 —— 先缩字号把名字尽量展示完整，阶梯到底
/// （20px）仍放不下才回到 `maxLines: 2` + 省略号。
double resolveArtistHeroNameSize({
  required String name,
  required TextStyle? base,
  required double maxWidth,
  required double maxHeight,
  required double startSize,
  required TextScaler textScaler,
  required TextDirection textDirection,
}) {
  final steps = [
    if (startSize < kArtistHeroNameSizeSteps.first) startSize,
    for (final size in kArtistHeroNameSizeSteps)
      if (size <= startSize) size,
  ];
  for (final size in steps) {
    final painter = TextPainter(
      text: TextSpan(
        text: name,
        style: base?.copyWith(fontSize: size),
      ),
      maxLines: 2,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: maxWidth);
    final fits = !painter.didExceedMaxLines && painter.height <= maxHeight;
    painter.dispose();
    if (fits) return size;
  }
  return steps.isEmpty ? startSize : steps.last;
}

@immutable
class ArtistHeroLayout {
  const ArtistHeroLayout({
    required this.form,
    required this.bandHeight,
    required this.nameFontSize,
    required this.topInset,
  });

  final ArtistHeroForm form;

  /// 顶栏下方的内容高度，也是清晰封面的高度。
  final double bandHeight;

  /// 名字字号（窄窗口降档）。
  final double nameFontSize;

  /// 顶栏高度：hero 从窗口顶端开始画，模糊底片盖住顶栏，名字与封面从这条线下开始。
  final double topInset;

  /// hero 总高（含顶栏那段）。
  double get totalHeight => topInset + bandHeight;

  /// 右侧清晰封面的宽度：贴右缘、裁上下。窗口再宽也不超过带高的 1.5 倍，
  /// 否则方形封面会被裁得只剩中间一条横切面；窄窗口再退成方形（1 倍），
  /// 免得封面把左边的名字区挤没。
  double coverWidth(double width) => math.min(
    width * 0.70,
    bandHeight * (width < kArtistHeroNarrowWidth ? 1.0 : 1.5),
  );

  /// 封面的左缘（贴右缘，所以从右边倒推）。
  double coverLeft(double width) => width - coverWidth(width);

  /// 封面左缘的羽化带：模糊底片在这里过渡到清晰封面。
  double fadeWidth(double width) =>
      math.min(width * 0.10, coverWidth(width) * 0.25);

  /// 名字可用的最大宽度：止于羽化带之前，文字不会压在渐变上。
  double nameMaxWidth(double width) => math.max(
    96,
    coverLeft(width) - fadeWidth(width) - kArtistHeroNameLeft - 16,
  );
}

/// 按窗口尺寸解析 hero 布局；[topInset] 传顶栏高度（hero 含顶栏那段）。
ArtistHeroLayout resolveArtistHeroLayout({
  required double windowHeight,
  required double windowWidth,
  required double topInset,
}) {
  final form = windowHeight < kArtistHeroCompactMaxHeight
      ? ArtistHeroForm.compact
      : windowHeight < kArtistHeroTallMinHeight
      ? ArtistHeroForm.regular
      : ArtistHeroForm.tall;
  final bandHeight = switch (form) {
    ArtistHeroForm.compact => 240.0,
    ArtistHeroForm.regular => 260.0,
    ArtistHeroForm.tall => 280.0,
  };
  return ArtistHeroLayout(
    form: form,
    bandHeight: bandHeight,
    nameFontSize: windowWidth < kArtistHeroNarrowWidth ? 36 : 45,
    topInset: topInset,
  );
}

/// hero 的配色：背景基调 + 压在模糊图上的 scrim + 前景色。
@immutable
class ArtistHeroTint {
  const ArtistHeroTint({
    required this.scrim,
    required this.foreground,
    required this.contrast,
  });

  /// 画在模糊底片上的一层（主题背景色带 alpha），把封面平均色拉向 UI 基调。
  final Color scrim;

  /// 名字与图标用的前景色。
  final Color foreground;

  /// 前景色与底片的实际对比度（1~21），用于兜底判断与测试。
  final double contrast;
}

/// scrim 的候选透明度：从轻到重，第一个满足对比度的胜出。
const List<double> _kScrimSteps = <double>[0.30, 0.45, 0.60, 0.74];

/// 解析 hero 配色。
///
/// 底色 = 封面平均色（没有封面时传主题色）叠一层 [ColorScheme.surface] 的
/// scrim，前景色在 `onSurface` 与白色之间取对比度更高的那个；都不够 4.5:1
/// 时加重 scrim 再试 —— 浅色界面 + 深色封面不会再出现"深字压深图"。
ArtistHeroTint resolveArtistHeroTint({
  required Color average,
  required ColorScheme scheme,
}) {
  ArtistHeroTint? best;
  for (final alpha in _kScrimSteps) {
    final scrim = scheme.surface.withValues(alpha: alpha);
    final backdrop = Color.alphaBlend(scrim, average);
    final onSurface = _contrast(backdrop, scheme.onSurface);
    final white = _contrast(backdrop, Colors.white);
    final useWhite = white > onSurface;
    final tint = ArtistHeroTint(
      scrim: scrim,
      foreground: useWhite ? Colors.white : scheme.onSurface,
      contrast: useWhite ? white : onSurface,
    );
    best = tint;
    if (tint.contrast >= 4.5) return tint;
  }
  return best!;
}

/// WCAG 对比度（1~21）。
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// 歌手页顶部 hero：模糊封面打底，右侧贴边封面，左侧大名字，底部 1px 分隔线。
class ArtistHero extends StatelessWidget {
  const ArtistHero({
    super.key,
    required this.artistName,
    required this.layout,
    required this.tint,
    this.albumArtFilePath,
    this.nameKey,
  });

  final String artistName;
  final ArtistHeroLayout layout;
  final ArtistHeroTint tint;

  /// 清晰封面 / 模糊底片的来源；为空时用 CD 图标回退。
  final String? albumArtFilePath;

  /// 名字文本的 key：页面用它量高度，决定顶栏标题何时补上。
  final GlobalKey? nameKey;

  bool get _hasCover =>
      albumArtFilePath != null && albumArtFilePath!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: layout.totalHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Stack(
            children: [
              // ClipRect 必须显式加：模糊会向外多画约 3σ，而 Stack 只在布局
              // 溢出时才裁剪，不裁就会从底部漏出一层渐隐的颜色。
              Positioned.fill(
                child: ClipRect(child: _buildBackdrop(context, theme, width)),
              ),
              if (_hasCover)
                _buildCover(context, width)
              else
                _buildCdIcon(theme),
              // 底部 1px 分隔线：画在 CD / 封面之上，CD 的半个圆就是被它截断的。
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 1,
                child: ColoredBox(color: theme.colorScheme.outlineVariant),
              ),
              _buildName(context, theme, width),
            ],
          );
        },
      ),
    );
  }

  /// 模糊封面（仅 hero 区域）；没有封面时退回主题色渐变。
  Widget _buildBackdrop(BuildContext context, ThemeData theme, double width) {
    final path = albumArtFilePath;
    final bottom = Stack(
      fit: StackFit.expand,
      children: [
        if (!_hasCover)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [tint.scrim, theme.colorScheme.primaryContainer],
              ),
            ),
            child: const SizedBox.expand(),
          ),
        if (_hasCover) ...[
          BlurredCoverBackdrop(artPath: path!, scrim: tint.scrim),
        ],
        // 顶栏压着的 16px 再压暗一点，让 macOS 红绿灯看得见。
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: kArtistHeroTopScrim,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.18 : 0.10,
                  ),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return bottom;
  }

  /// 右侧贴边封面：裁上下，左缘用渐变遮罩羽化进模糊底片。
  Widget _buildCover(BuildContext context, double width) {
    final coverWidth = layout.coverWidth(width);
    final fade = layout.fadeWidth(width);
    final left = layout.coverLeft(width) - fade;
    // 从窗口顶端一直铺到底边：只铺带高会在顶栏下沿留一条"封面被裁"的接缝。
    return Positioned(
      left: left,
      top: 0,
      width: coverWidth + fade,
      height: layout.totalHeight,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          // 前 fade 像素全透明，之后渐变到不透明。
          stops: [fade / (coverWidth + fade), 1],
          colors: const [Colors.transparent, Colors.white],
        ).createShader(rect),
        child: Image.file(
          File(albumArtFilePath!),
          fit: BoxFit.cover,
          cacheWidth: _decodeWidth(context, coverWidth + fade),
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => const SizedBox.expand(),
        ),
      ),
    );
  }

  /// 无封面：CD 立在底线后面（圆心落在底边线上，下半被裁）。
  Widget _buildCdIcon(ThemeData theme) {
    final diameter = layout.bandHeight * 1.15;
    return Positioned(
      right: kArtistHeroNameLeft,
      bottom: -diameter / 2,
      width: diameter,
      height: diameter,
      child: ExcludeSemantics(
        child: Icon(
          Icons.album_rounded,
          size: diameter,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
        ),
      ),
    );
  }

  Widget _buildName(BuildContext context, ThemeData theme, double width) {
    final maxWidth = layout.nameMaxWidth(width);
    final base = (theme.textTheme.displayMedium ?? const TextStyle()).copyWith(
      fontWeight: FontWeight.w100,
      letterSpacing: -1,
      color: tint.foreground,
    );
    final style = base.copyWith(
      fontSize: resolveArtistHeroNameSize(
        name: artistName,
        base: base,
        maxWidth: maxWidth,
        maxHeight: artistHeroNameMaxHeight(layout),
        startSize: layout.nameFontSize,
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
      ),
    );
    return Positioned(
      left: kArtistHeroNameLeft,
      top: layout.topInset,
      bottom: 0,
      width: maxWidth,
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: kArtistHeroNameBottom),
          child: KeyedSubtree(
            key: nameKey,
            child: Semantics(
              header: true,
              child: Text(
                artistName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 解码宽度：按显示宽 × 设备像素比降采样，钳到 64~2048 物理像素。
  int _decodeWidth(BuildContext context, double logical) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return (logical * dpr).round().clamp(64, 2048);
  }
}
