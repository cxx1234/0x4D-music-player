import 'package:flutter/material.dart';

import '../core/constants/list_density.dart';

/// 通用列表行：行首图标 + 标题 + 副标题 + 右侧图标，布局与 [SongTile] 一致
/// （标题 + 副标题组成一个块整体垂直居中，行高随 [ListDensity] 与各列表
/// `itemExtent` 对齐；无副标题时也保持同一行高，避免行高不齐）。
///
/// 供歌手、播放列表选择等「非歌曲」实体列表复用。
/// 使用：
/// ```dart
/// ListItemTile(
///   leading: CircleAvatar(child: Text('A')),
///   title: artist.name,
///   subtitle: '10 首歌曲 · 2 张专辑',
///   trailing: const Icon(Icons.chevron_right),
///   onTap: () => _open(artist),
/// )
/// ```
class ListItemTile extends StatelessWidget {
  const ListItemTile({
    super.key,
    required this.leading,
    required this.title,
    this.density = ListDensity.comfortable,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onSecondaryTap,
  });

  /// 显示密度；交给调用方传当前设置值，与列表 `itemExtent` 同源。
  final ListDensity density;

  /// 行首图标（头像/图标等）。
  final Widget leading;

  /// 标题。
  final String title;

  /// 副标题（可选），小一号、偏灰。
  final String? subtitle;

  /// 右侧图标（可选）。
  final Widget? trailing;

  /// 点击回调。
  final VoidCallback? onTap;

  /// 鼠标右键（次级点击）回调，参数是行自己的 context（用于算菜单锚点）。
  ///
  /// 主键点击仍走 [onTap]；两个手势在手势竞技场里互不抢。
  final void Function(BuildContext rowContext)? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitleStyle = ListDensity.subtitleStyle(theme);
    final row = ListTile(
      // 与 SongTile 一致：行首 / 行尾都是 16。
      contentPadding: EdgeInsetsDirectional.only(
        start: ListDensity.horizontalTitleGap,
        end: ListDensity.horizontalTitleGap,
      ),
      // 与 SongTile 一致：文本块整体垂直居中并保持行高。副标题在 title 里，
      // ListTile 一律按「单行」排版，必须显式给行高才不会在外层 itemExtent
      // 的列表里被挤到上方（详见 SongTile 同名参数注释）。
      minVerticalPadding: density.verticalPadding,
      minTileHeight: density.rowHeight,
      // 与 SongTile 一致：高亮 / 悬停都是圆角块。
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(density.highlightRadius),
      ),
      horizontalTitleGap: ListDensity.horizontalTitleGap,
      // 与 SongTile 同理：默认的 compact 密度会把行首块钳到 48 并缩掉间距。
      visualDensity: VisualDensity.standard,
      // 与 SongTile 共用同一套列表排版。
      titleTextStyle: ListDensity.titleStyle(theme),
      leading: leading,
      // 紧凑档单行「标题 · 副标题」，理由见 SongTile._buildCompactTitle。
      title: density.isCompact
          ? Text.rich(
              TextSpan(
                text: title,
                children: [
                  if (subtitle != null) ...[
                    TextSpan(text: ' · ', style: subtitleStyle),
                    TextSpan(text: subtitle, style: subtitleStyle),
                  ],
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: subtitleStyle,
                  ),
              ],
            ),
      subtitle: null,
      trailing: trailing,
      onTap: onTap,
    );

    if (onSecondaryTap == null) return row;
    // 右键 / Control+点击 / 双指轻点；主键点击仍由 ListTile 自己的 InkWell 处理。
    return GestureDetector(
      onSecondaryTap: () => onSecondaryTap!(context),
      child: row,
    );
  }
}
