import 'package:flutter/material.dart';

import '../core/constants/list_density.dart';
import '../core/constants/motion.dart';
import '../core/database/database.dart';
import '../l10n/l10n.dart';
import 'cached_album_art.dart';

/// 副标题展示范围。
///
/// 详情页页头已经写着专辑名或歌手名时，再逐行重复只是噪声：
/// 专辑详情传 [artistOnly]、歌手详情传 [albumOnly]。
enum SongSubtitleMode {
  /// 歌手 · 专辑（有则显示，缺一个就只显示另一个）。
  artistAndAlbum,

  /// 只显示歌手；该曲没有歌手时回落到专辑。
  artistOnly,

  /// 只显示专辑；该曲没有专辑时回落到歌手。
  albumOnly,
}

/// 歌曲行组件：封面 + 标题 + 歌手/专辑 + 时长 + 播放态高亮 + 可选"更多"菜单。
///
/// 供音乐库、专辑详情、歌手详情等页面复用。
class SongTile extends StatefulWidget {
  /// 舒适档行高（历史默认值）。
  ///
  /// 行高唯一出处是 [ListDensity.rowHeight]；调用方的 `ListView.itemExtent`
  /// 与 `IndexScrollbar.itemExtent` 必须读同一个 [ListDensity]。
  static double get kRowHeight => ListDensity.comfortable.rowHeight;

  final Song song;

  /// 显示密度：默认舒适档（两行、64 高）。
  ///
  /// 紧凑档行高 48、封面 32，标题与副标题合并成一行「标题 · 歌手」。
  /// 队列传 [ListDensity.queue]（= 紧凑档），播放页不传（舒适档）。
  final ListDensity density;

  /// 是否为当前播放歌曲：决定整行高亮（底色 + 主色标题/副标题/时长 + 行首指示）。
  final bool isCurrentSong;

  /// 是否正在播放当前歌曲；**仅在 [isCurrentSong] 为 true 时生效**
  /// （封面播放中遮罩 + 行尾音量图标）。各调用方都需传，否则同一首歌在不同
  /// 页面的高亮表现会不一致。
  final bool isPlaying;

  final VoidCallback? onTap;

  /// 自定义行首组件；为 null 时显示封面。
  final Widget? leading;

  /// 行首序号/轨号文本；非空时显示内置的固定 36×32 居中槽位（优先于默认封面）。
  final String? leadingText;

  /// 副标题展示范围，默认「歌手 · 专辑」。
  ///
  /// 详情页页头已重复展示其中一项时收窄，避免每行都是同一串字。
  /// 收窄后首选字段为空会回落到另一项，副标题不会整行消失。
  final SongSubtitleMode subtitleMode;

  /// 构建"更多"菜单项；为 null 时不显示菜单。
  final List<PopupMenuEntry<String>> Function(Song song)? menuBuilder;

  /// 菜单项点击回调，参数为菜单 value 与歌曲。
  final void Function(Song song, String value)? onMenuSelected;

  /// 是否显示"当前播放"行尾指示图标（音量/暂停）。
  /// 某些列表（如播放队列）用 leading 指示当前项，传 false 可避免重复。
  final bool showCurrentIndicator;

  /// 鼠标右键（次级点击）回调，参数是行自己的 context 与歌曲。
  ///
  /// 行内**有**三点菜单（[menuBuilder] 非空）时不会触发 —— 那种行右键等价于点
  /// 三点，直接调 `showButtonMenu()`（位置与动画天然一致），所以音乐库 / 专辑
  /// 详情 / 歌手详情 / 我的收藏 / 播放列表详情这五个调用点无需任何改动。
  ///
  /// 锚点由调用方用 `context_menu.dart` 的 `overlayRectOf` + `rowMenuSlot` 算，
  /// 与三点按钮同位置。
  final void Function(BuildContext rowContext, Song song)? onSecondaryTap;

  /// 右键是否响应，默认 true。
  ///
  /// 排序/删除这类「行上已经另有拖拽/勾选手势」的模式里传 false：右键菜单会和
  /// 那些手势打架（有内层三点菜单时也同样被关掉）。
  final bool contextMenuEnabled;

  /// 三点菜单是否可用，默认 true。
  ///
  /// 排序这类「整行是拖拽命中区」的模式里传 false：按钮**置灰但保留**，
  /// 行内容不会因为按钮消失而突然变宽。
  final bool menuEnabled;

  const SongTile({
    super.key,
    required this.song,
    this.density = ListDensity.comfortable,
    this.isCurrentSong = false,
    this.isPlaying = false,
    this.onTap,
    this.leading,
    this.leadingText,
    this.subtitleMode = SongSubtitleMode.artistAndAlbum,
    this.menuBuilder,
    this.onMenuSelected,
    this.onSecondaryTap,
    this.contextMenuEnabled = true,
    this.menuEnabled = true,
    this.showCurrentIndicator = true,
  });

  @override
  State<SongTile> createState() => _SongTileState();
}

class _SongTileState extends State<SongTile> {
  /// 行尾三点菜单的句柄。
  ///
  /// 右键要用它调到**同一个** `PopupMenuButton`，位置才会和点三点一模一样；
  /// 自己算个矩形再 `showMenu` 是另一份定位逻辑，迟早会走样。
  final _menuKey = GlobalKey<PopupMenuButtonState<String>>();

  /// 只收次级点击（右键 / Control+点击 / 双指轻点）。主键点击仍由 ListTile 自己
  /// 的 InkWell 处理 —— 那个 InkWell 只注册了主键手势，两者不抢。
  void _onSecondaryTap() {
    if (!widget.contextMenuEnabled) return;
    if (widget.menuBuilder != null) {
      _menuKey.currentState?.showButtonMenu();
      return;
    }
    widget.onSecondaryTap?.call(context, widget.song);
  }

  /// 副标题实际要显示的字段。
  ///
  /// 只含能显示的项（空串视同缺失）：两个都为空时返回空列表，行内不渲染副标题。
  /// [SongSubtitleMode] 收窄后的回落也在这里完成；副标题存不存在（`isNotEmpty`）
  /// 与渲染共用这一份判断，避免「算出来有副标题、实际 Row 为空」的分歧。
  List<String> _subtitleParts() {
    final song = widget.song;
    final artist = song.artist;
    final album = song.album;
    final hasArtist = artist != null && artist.isNotEmpty;
    final hasAlbum = album != null && album.isNotEmpty;
    switch (widget.subtitleMode) {
      case SongSubtitleMode.artistOnly:
        final preferred = hasArtist ? artist : album;
        return [if (preferred != null && preferred.isNotEmpty) preferred];
      case SongSubtitleMode.albumOnly:
        final preferred = hasAlbum ? album : artist;
        return [if (preferred != null && preferred.isNotEmpty) preferred];
      case SongSubtitleMode.artistAndAlbum:
        return [if (hasArtist) artist, if (hasAlbum) album];
    }
  }

  /// 副标题：按 [SongSubtitleMode] 收窄后的字段，` · ` 连接、自动省略。比标题
  /// 小一号、偏灰；当前播放时整行都使用主题色。
  Widget _buildSubtitle(
    List<String> parts,
    TextStyle? baseStyle,
    Color primaryColor,
  ) {
    final Color? highlight = widget.isCurrentSong ? primaryColor : null;
    return Row(
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) Text(' · ', style: baseStyle?.copyWith(color: highlight)),
          Flexible(
            child: Text(
              parts[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: baseStyle?.copyWith(color: highlight),
            ),
          ),
        ],
      ],
    );
  }

  /// 行首：自定义 [leading] > 内置序号 [leadingText] > 默认封面。
  Widget _buildLeading(ThemeData theme, Color primaryColor) {
    final leading = widget.leading;
    final leadingText = widget.leadingText;
    final isCurrentSong = widget.isCurrentSong;
    final numberStyle = ListDensity.metaStyle(theme);
    final isPlaying = widget.isPlaying;
    final song = widget.song;
    // 局部别名可被提升类型，所以这里不用 `!`。
    if (leading != null) return leading;
    if (leadingText != null) {
      // 内置序号/轨号：固定槽位（两档同为 [ListDensity.leadingSlotWidth]），
      // 槽宽固定所以封面位置与位数无关。数字在槽内**居中**：右对齐时 1 位数
      // 会挤到槽尾、离封面很近，居中让 1–3 位数的视觉重心一致。
      return SizedBox(
        width: widget.density.leadingSlotWidth,
        height: widget.density.leadingSlotHeight,
        child: Align(
          alignment: Alignment.center,
          child: Text(
            leadingText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: numberStyle.copyWith(
              color: isCurrentSong ? primaryColor : null,
            ),
          ),
        ),
      );
    }
    final coverSize = widget.density.coverSize;
    final coverRadius = widget.density.coverRadius;
    return SizedBox(
      width: coverSize,
      height: coverSize,
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(coverRadius),
            child: CachedAlbumArt(
              albumArtFilePath: song.albumArtFilePath,
              hasEmbeddedArt: song.hasEmbeddedArt == 1,
              size: coverSize,
              borderRadius: coverRadius,
            ),
          ),
          // 播放中遮罩只在「当前歌曲 + 正在播放」时出现：非当前曲即使调用方
          // 误传 isPlaying 也不会点亮，保证各列表高亮语义一致。
          if (isCurrentSong && isPlaying)
            ClipRRect(
              borderRadius: BorderRadius.circular(coverRadius),
              child: Container(
                color: Colors.black26,
                alignment: Alignment.center,
                child: _AnimatedPlayingIcon(
                  color: Colors.white,
                  size: widget.density.isCompact ? 14 : 18,
                ),
              ),
            ),
          if (isCurrentSong && !isPlaying)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                width: widget.density.isCompact ? 11 : 14,
                height: widget.density.isCompact ? 11 : 14,
                decoration: BoxDecoration(
                  color: primaryColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.music_note,
                  size: widget.density.isCompact ? 7 : 8,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 紧凑档标题：标题与首选副标题字段合并成一行「标题 · 歌手」。
  ///
  /// 单行时不能用 `Row` + 两个 `Flexible`：两边都会被截断，两边都读不全。
  /// 用 `Text.rich` 让省略号作用于整行，至少保住标题。
  Widget _buildCompactTitle(
    ThemeData theme,
    List<String> parts,
    Color primaryColor,
  ) {
    final highlight = widget.isCurrentSong ? primaryColor : null;
    final tailStyle = ListDensity.subtitleStyle(
      theme,
    ).copyWith(color: highlight ?? theme.colorScheme.onSurfaceVariant);
    return Text.rich(
      TextSpan(
        text: widget.song.title,
        style: TextStyle(
          color: highlight,
          fontWeight: widget.isCurrentSong ? FontWeight.bold : null,
        ),
        children: [
          if (parts.isNotEmpty) ...[
            TextSpan(text: ' · ', style: tailStyle),
            TextSpan(text: parts.first, style: tailStyle),
          ],
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 字段别名：本类从 StatelessWidget 改成 StatefulWidget 后，下面的排版代码
    // 保持原样可读（避免满屏 widget.xxx 干扰真正改动的 diff）。
    final song = widget.song;
    final isCurrentSong = widget.isCurrentSong;
    final isPlaying = widget.isPlaying;
    final menuBuilder = widget.menuBuilder;
    final onMenuSelected = widget.onMenuSelected;
    final showCurrentIndicator = widget.showCurrentIndicator;
    final duration = song.durationMs;
    final durationStr = duration != null
        ? '${(duration / 60000).floor()}:${((duration % 60000) / 1000).round().toString().padLeft(2, '0')}'
        : null;
    final primaryColor = theme.colorScheme.primary;
    // 只判断「有没有菜单回调」：菜单内容依赖实时播放状态（随机开关/是否已在
    // 队列），已在 itemBuilder 内按需构建；若在这里真构建一次，会为每行每次
    // 重建都跑 songMenuItems（内含 O(n) 队列查）。
    final hasMenu = menuBuilder != null;
    // 与渲染共用同一份解析：收窄/空值回落都在 _subtitleParts 里完成。
    final subtitleParts = _subtitleParts();
    // 标题样式由 ListTile.titleTextStyle 统一给（见 ListDensity.titleStyle），
    // 副标题在 title 里，需要显式换成一档小字、偏灰。
    final subtitleStyle = ListDensity.subtitleStyle(theme);
    final durationStyle = ListDensity.metaStyle(theme);

    final row = ListTile(
      selected: isCurrentSong,
      selectedTileColor: primaryColor.withValues(alpha: 0.1),
      // 圆角高亮：`shape` 既画 `Ink` 的底色块，也是 InkWell 的 customBorder，
      // 所以悬停/按压的水波也会跟着裁圆。
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.density.highlightRadius),
      ),
      // M3 的 list item leading-space 是 16，指的是「高亮带边缘 → leading」，
      // 由行自己给；行尾同样 16 —— Flutter 的 M3 默认 end 24 与 token 的 16/16
      // 有已知偏差（flutter/flutter#141919），行尾不该比行首多缩。
      contentPadding: EdgeInsetsDirectional.only(
        start: ListDensity.horizontalTitleGap,
        end: ListDensity.horizontalTitleGap,
      ),
      minVerticalPadding: widget.density.verticalPadding,
      // 封面 → 标题的间距。`ListTile` 的实现是 `titleStart = leading 宽 + gap`，
      // 所以这个值同时决定左侧间距；行尾那一侧另有 trailing 的 gap，别为了左边
      // 去改它（右侧会一起变宽）。
      horizontalTitleGap: ListDensity.horizontalTitleGap,
      // 固定标准密度：macOS 的 ThemeData 默认是 `VisualDensity.compact`，它会把
      // 行首块高度钳到 `56 + density`（−8 → 48），56 的封面被压成 56×48；
      // 同时 `horizontalTitleGap` 也要被缩掉 `2 × density.horizontal`
      // （16 → 12）。两处都不是我们想要的，所以在这里显式拉平。
      visualDensity: VisualDensity.standard,
      // 标题排版见 `ListDensity.titleStyle`（`titleMedium`）：紧凑档的 Text.rich 也继承它。
      titleTextStyle: ListDensity.titleStyle(theme),
      // 必须显式给行高：SongTile 把副标题放进 title 里，对 ListTile 而言永远是
      // 「单行」模式，它会按默认高 56 算 titleY/leadingY 再居中；若与外层
      // `itemExtent` 不一致，多出的差值全落在底部 → 内容整体偏移。
      // 固定成 density.rowHeight 后排版尺寸与 itemExtent 一致，内容都居中。
      minTileHeight: widget.density.rowHeight,
      leading: _buildLeading(theme, primaryColor),
      // 标题 + 副标题组成一个块，整体垂直居中（ListTile 单行模式 titleY 居中）。
      // 紧凑档只有一行，见 [_buildCompactTitle]。
      title: widget.density.isCompact
          ? _buildCompactTitle(theme, subtitleParts, primaryColor)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isCurrentSong ? primaryColor : null,
                    fontWeight: isCurrentSong ? FontWeight.bold : null,
                  ),
                ),
                // 两行之间的间距由字号自带的半行距给出（1.5 / 1.33），
                // 不再另塞 SizedBox。
                if (subtitleParts.isNotEmpty)
                  _buildSubtitle(subtitleParts, subtitleStyle, primaryColor),
              ],
            ),
      subtitle: null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showCurrentIndicator && isCurrentSong)
            Padding(
              // 与右侧时长文本拉开间距（原 8 太贴近，视觉上像连在一起）
              padding: const EdgeInsets.only(right: 12),
              child: Icon(
                isPlaying ? Icons.volume_up_rounded : Icons.pause_rounded,
                size: 18,
                color: primaryColor,
              ),
            ),
          if (durationStr != null)
            Text(
              durationStr,
              // 时长属于行尾附属文字，走 `ListDensity.metaStyle`（`labelSmall`）。
              style: durationStyle.copyWith(
                color: isCurrentSong ? primaryColor : null,
              ),
            ),
          if (hasMenu) ...[
            const SizedBox(width: 6),
            PopupMenuButton<String>(
              key: _menuKey,
              popUpAnimationStyle: kPopupMenuAnimationStyle,
              tooltip: context.l10n.commonMore,
              iconSize: widget.density.isCompact ? 18 : 24,
              enabled: widget.menuEnabled,
              // PopupMenuButton 会给 Icon 一个显式颜色，禁用态的灰就不生效了，
              // 所以这里自己按 M3 的 disabled 透明度（0.38）上色。
              iconColor: widget.menuEnabled
                  ? null
                  : theme.colorScheme.onSurface.withValues(alpha: 0.38),
              icon: const Icon(Icons.more_vert),
              onSelected: (value) => onMenuSelected?.call(song, value),
              // 菜单项依赖实时播放状态（随机开关/是否已在队列），必须在每次
              // 打开时重新求值，不能复用 build 时捕获的 [menu]——列表页只
              // 订阅切歌/播放态，切循环/随机模式不会触发本行重建。
              itemBuilder: (context) => menuBuilder(song),
            ),
          ],
        ],
      ),
      onTap: widget.onTap,
    );

    // 既没有三点菜单、也没人要右键（或右键被关掉）的行不包这层手势。
    if (!hasMenu &&
        (widget.onSecondaryTap == null || !widget.contextMenuEnabled)) {
      return row;
    }
    return GestureDetector(onSecondaryTap: _onSecondaryTap, child: row);
  }
}

/// 播放中的等化器动画图标。
class _AnimatedPlayingIcon extends StatefulWidget {
  final Color color;

  /// 图标边长；紧凑档封面只有 32，18 会显得占满。
  final double size;

  const _AnimatedPlayingIcon({required this.color, this.size = 18});

  @override
  State<_AnimatedPlayingIcon> createState() => _AnimatedPlayingIconState();
}

class _AnimatedPlayingIconState extends State<_AnimatedPlayingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 三根柱子的宽度/间距/高度都按 size 派生：固定 3+1 的写法在 14 的盒子里
    // 会横向溢出（3×(3+2)=15 > 14），紧凑档封面上会露出一条溢出条纹。
    final barWidth = widget.size / 5;
    final barGap = widget.size / 16;
    final minBarHeight = widget.size * 0.25;
    final barRange = widget.size * 0.6;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final value = _controller.value;
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(3, (i) {
              final h =
                  minBarHeight + value * barRange * (i % 2 == 0 ? 1 : 0.6);
              return Container(
                width: barWidth,
                height: h,
                margin: EdgeInsets.symmetric(horizontal: barGap),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(barWidth / 2),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
