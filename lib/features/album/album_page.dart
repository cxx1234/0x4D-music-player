import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/constants/layout.dart';
import '../../core/constants/list_density.dart';
import '../../core/database/database.dart';
import '../../core/services/service_locator.dart';
import '../../core/utils/duration_format.dart';
import '../../core/utils/grid_layout.dart';
import '../../core/utils/logger.dart';
import '../../core/utils/memoized_filter.dart';
import '../../core/utils/search_util.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/cached_album_art.dart';
import '../../widgets/context_menu.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/detail_header.dart';
import '../../widgets/detail_top_bar.dart';
import '../../widgets/grid_size_builder.dart';
import '../../widgets/grid_size_button.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/morph_menu.dart';
import '../../widgets/page_toolbar.dart';
import '../../widgets/search_empty_state.dart';
import '../../widgets/song_tile.dart';
import '../../widgets/toolbar_search_field.dart';
import '../playlist/song_actions.dart';
import '../shell/shell_controller.dart';
import 'album_view_model.dart';

/// 专辑副标题：优先显示 albumArtist；无则显示「多位歌手」。
String _albumSubtitle(AppLocalizations l10n, Album album) {
  final artist = album.albumArtist?.trim();
  return (artist == null || artist.isEmpty) ? l10n.albumVariousArtists : artist;
}

class AlbumsPage extends StatefulWidget {
  /// Shell 控制器：⌘F 的「聚焦当前 tab 搜索」动作由此到达本页。
  final ShellController? controller;

  const AlbumsPage({super.key, this.controller});

  @override
  State<AlbumsPage> createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage> {
  final _viewModel = AlbumsViewModel();
  bool _searchActive = false;
  String _query = '';
  final _albumFilterCache = QueryFilterCache<Album>();

  /// 搜索框句柄：⌘F 已在搜索态时要重新聚焦并全选。
  final _searchKey = GlobalKey<ToolbarSearchFieldState>();
  StreamSubscription<ShellAction>? _actionSub;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onChanged);
    _viewModel.start();
    _actionSub = widget.controller?.actions.listen(_onShellAction);
  }

  @override
  void dispose() {
    _actionSub?.cancel();
    _viewModel.removeListener(_onChanged);
    _viewModel.dispose();
    super.dispose();
  }

  /// ⌘F：动作是广播，只有当前 tab 响应（否则切到别的 tab 也会被点亮搜索）。
  void _onShellAction(ShellAction action) {
    if (action != ShellAction.focusSearch) return;
    if (widget.controller?.tab.value == NavigationItem.albums) _focusSearch();
  }

  /// 打开搜索；已打开则聚焦并全选。
  void _focusSearch() {
    if (_searchActive) {
      _searchKey.currentState?.focusAndSelectAll();
      return;
    }
    setState(() => _searchActive = true);
    // 新挂载的搜索框要等这一帧布局完才拿得到 State。
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _searchKey.currentState?.focusAndSelectAll(),
    );
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  // ─── Search ─────────────────────────────────────────────

  List<Album> get _filteredAlbums => _albumFilterCache.get(
    normalizeQuery(_query),
    _viewModel.albums,
    (q, source) => source
        .where(
          (a) =>
              containsIgnoreCase(a.name, q) ||
              containsIgnoreCase(a.albumArtist, q),
        )
        .toList(),
  );

  void _enterSearch() => setState(() => _searchActive = true);

  void _exitSearch() => setState(() {
    _searchActive = false;
    _query = '';
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loading = _viewModel.loading;
    final albums = _filteredAlbums;

    return Column(
      children: [
        // 加载中保留标题栏，只把内容区换成骨架 —— 切 tab 时不会先白屏再跳出版面。
        _buildAppBar(loading ? null : albums.length),
        const Divider(height: 1),
        if (loading)
          const Expanded(child: GridSkeleton())
        else if (albums.isEmpty)
          _searchActive
              ? Expanded(child: SearchEmptyState(query: _query))
              : _buildEmptyState(theme)
        else
          Expanded(child: _buildGrid(albums)),
      ],
    );
  }

  Widget _buildAppBar(int? count) {
    return PageToolbar(
      title: context.l10n.albumTitle,
      subtitle: count == null
          ? null
          : (_searchActive
                ? context.l10n.albumMatch(count)
                : context.l10n.albumCount(count)),
      actions: _searchActive
          ? [
              ToolbarSearchField(
                key: _searchKey,
                hintText: context.l10n.albumSearchHint,
                onChanged: (v) => setState(() => _query = v),
                onClose: _exitSearch,
              ),
            ]
          : [
              const GridSizeButton(),
              IconButton(
                icon: const Icon(Icons.search),
                tooltip: context.l10n.commonSearch,
                onPressed: _enterSearch,
              ),
            ],
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.album, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              context.l10n.albumEmptyTitle,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.albumEmptyHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(List<Album> albums) {
    // 网格尺寸变化只重建这一棵子树（保活页是缓存实例，父级重建传不进来，
    // 见 Pitfalls C21）。
    return GridSizeBuilder(
      builder: (context, gridSize) => Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.hardEdge,
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(
            kContentInset,
            kContentInset,
            kContentInset,
            16,
          ),
          gridDelegate: SliverGridDelegateWithClampedExtent(
            maxCrossAxisExtent: gridSize.maxCrossAxisExtent,
            minCrossAxisCount: 2,
            maxCrossAxisCount: gridSize.maxCrossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 8,
            // 封面按宽取方形，下面固定高文字块 —— 见 CoverCard.kCaptionHeight。
            childAspectRatio: 1,
            mainAxisExtentExtra: CoverCard.kCaptionHeight,
          ),
          itemCount: albums.length,
          itemBuilder: (context, index) {
            final album = albums[index];
            // Builder 提供卡片自身的 context：菜单锚点要取卡片自己的 RenderBox
            // （itemBuilder 的 context 会解析到 RenderSliverGrid）。
            return Builder(
              builder: (cardContext) => CoverCard(
                cover: CachedAlbumArt(
                  albumArtFilePath: album.albumArtFilePath,
                  hasEmbeddedArt: album.albumArtFilePath != null,
                  size: double.infinity,
                  borderRadius: 0,
                  decodeSizeHint: gridSize.maxCrossAxisExtent,
                ),
                title: album.name,
                subtitle: _albumSubtitle(context.l10n, album),
                onTap: () => _openAlbumDetail(context, album),
                // 触屏没有三点，长按是卡片菜单的唯一入口。
                onLongPress: () => _showAlbumMenu(album, cardContext),
                onSecondaryTap: (ctx) => _showAlbumMenu(album, ctx),
                // 悬停动作（桌面）：中央播放按钮 + 右下角三点。
                onPlay: () => _playAlbum(album),
                playTooltip: context.l10n.playerPlayAll,
                onMore: () => _showAlbumMenu(album, cardContext),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openAlbumDetail(BuildContext context, Album album) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => AlbumDetailPage(album: album)));
  }

  /// 专辑卡片的菜单：长按 / 鼠标右键 / 封面右下角三点**三处共用**。
  ///
  /// 不设「打开详情」——点卡片本身就是打开详情，右键重列一遍是重复项。菜单同
  /// 播放列表卡片那一套（从卡片底边向上长出来），两处观感一致。
  Future<void> _showAlbumMenu(Album album, BuildContext cardContext) async {
    final cardRect = overlayRectOf(cardContext);
    if (cardRect == null) return;

    // 顺序按误操作风险排（危险/少用的放上面），最常用的「播放全部」压在底边。
    final value = await showCardMenu<String>(
      context: cardContext,
      cardRect: cardRect,
      entries: [
        MorphMenuEntry(context.l10n.albumAddToQueue, 'queue'),
        MorphMenuEntry(context.l10n.playerPlayAll, 'play'),
      ],
    );
    if (value == null || !mounted) return;

    switch (value) {
      case 'play':
        await _playAlbum(album);
      case 'queue':
        final songs = await _albumSongs(album);
        if (songs == null) return;
        // 空队列时 addToQueue 会自动开始播放（与歌曲菜单同一入口语义）。
        await ServiceLocator.player.addToQueue(songs);
    }
  }

  /// 播放整张专辑：菜单「播放全部」与卡片悬停播放按钮共用。
  Future<void> _playAlbum(Album album) async {
    final songs = await _albumSongs(album);
    if (songs == null) return;
    ServiceLocator.player.playFromList(songs, startIndex: 0);
  }

  /// 取专辑内歌曲；空专辑弹提示并返回 `null`。
  Future<List<Song>?> _albumSongs(Album album) async {
    final songs = await ServiceLocator.songRepo.getSongsByAlbum(album.id);
    if (!mounted) return null;
    if (songs.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.albumNoPlayable)));
      return null;
    }
    return songs;
  }
}

// ─── Album Detail Page ─────────────────────────────────────

class AlbumDetailPage extends StatefulWidget {
  final Album album;

  const AlbumDetailPage({super.key, required this.album});

  @override
  State<AlbumDetailPage> createState() => _AlbumDetailPageState();
}

class _AlbumDetailPageState extends State<AlbumDetailPage> {
  /// 折叠进度：0 = 展开（顶栏不显示标题，交给下方大标题），1 = 折叠。
  final _titleOpacity = ValueNotifier<double>(0);

  @override
  void dispose() {
    _titleOpacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 头部模糊底片要延伸到顶栏后面：顶栏一开始透明，折叠出标题时才补背景。
      extendBodyBehindAppBar: true,
      appBar: DetailTopBar(
        title: widget.album.name,
        titleOpacity: _titleOpacity,
        backgroundOpacity: _titleOpacity,
      ),
      body: _AlbumDetailContent(
        album: widget.album,
        titleOpacity: _titleOpacity,
      ),
    );
  }
}

class _AlbumDetailContent extends StatefulWidget {
  final Album album;

  /// 顶栏标题透明度（折叠进度），由可折叠详情块写入。
  final ValueNotifier<double> titleOpacity;

  const _AlbumDetailContent({required this.album, required this.titleOpacity});

  @override
  State<_AlbumDetailContent> createState() => _AlbumDetailContentState();
}

class _AlbumDetailContentState extends State<_AlbumDetailContent> {
  List<Song> _songs = [];

  /// 平铺的行结构：多碟时含 `Disc N` 标题行，单碟时全是歌曲行。
  List<_AlbumRow> _rows = [];
  bool _loading = true;

  StreamSubscription<List<Song>>? _songsSub;

  /// 列表与可折叠详情块共用：滚过阈值即折叠详情块。
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // 实时查询：页面开着时新增/删除歌曲（扫描、文件夹监视）立刻反映到列表。
    _songsSub = ServiceLocator.songRepo
        .watchSongsByAlbum(widget.album.id)
        .listen(_applySongs, onError: _onSongsError);
  }

  void _applySongs(List<Song> songs) {
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _rows = _buildRows(songs);
      _loading = false;
    });
  }

  void _onSongsError(Object error, StackTrace stackTrace) {
    AppLogger.error('DB', 'Album detail live query failed', error, stackTrace);
  }

  @override
  void dispose() {
    _songsSub?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// 是否多碟专辑（出现 >1 个不同的碟号）。
  bool _hasMultipleDiscs(List<Song> songs) =>
      songs.map((s) => s.discNumber ?? 1).toSet().length > 1;

  /// 按碟分组生成平铺行：多碟时在每组前插入 `Disc N` 标题行。
  List<_AlbumRow> _buildRows(List<Song> songs) {
    if (!_hasMultipleDiscs(songs)) {
      return [for (var i = 0; i < songs.length; i++) _AlbumRow.song(i)];
    }
    final indicesByDisc = <int, List<int>>{};
    for (var i = 0; i < songs.length; i++) {
      final disc = songs[i].discNumber ?? 1;
      indicesByDisc.putIfAbsent(disc, () => []).add(i);
    }
    final discs = indicesByDisc.keys.toList()..sort();
    final rows = <_AlbumRow>[];
    for (final disc in discs) {
      rows.add(_AlbumRow.header(disc));
      rows.addAll([for (final i in indicesByDisc[disc]!) _AlbumRow.song(i)]);
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final player = ServiceLocator.player;

    if (_loading) return const LoadingState();

    return ListenableBuilder(
      // uiListenable（切歌/播放态/队列）：只订 currentSongNotifier 的话，
      // 播放/暂停翻转不会重建，行内「播放中」指示会滞后。
      listenable: player.uiListenable,
      builder: (context, _) {
        return Column(
          children: [
            // 可折叠详情块：滚动后吸附成一行「歌曲数 · 总时长 + 播放全部」。
            CollapsibleDetailHeader(
              scrollController: _scroll,
              progress: widget.titleOpacity,
              coverBuilder: (size, radius) => CachedAlbumArt(
                albumArtFilePath: widget.album.albumArtFilePath,
                hasEmbeddedArt: widget.album.albumArtFilePath != null,
                size: size,
                borderRadius: radius,
              ),
              title: widget.album.name,
              subtitle: _albumSubtitle(context.l10n, widget.album),
              year: widget.album.year,
              info: detailInfoLabel(context.l10n, _songs),
              // 封面色调铺在展开态头部：与歌手页 hero 同一套模糊底片，
              // 并盖住顶栏那段（顶栏透明）。
              backdropArt: widget.album.albumArtFilePath,
              topInset: layoutConfig.detailTopBarHeight,
              onPlayAll: () =>
                  ServiceLocator.player.playFromList(_songs, startIndex: 0),
            ),
            // Song list
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.hardEdge,
                child: ListView.builder(
                  controller: _scroll,
                  padding: kDetailSongListPadding,
                  itemCount: _rows.length,
                  itemBuilder: (context, index) {
                    final row = _rows[index];
                    if (row.isHeader) {
                      return _DiscHeader(disc: row.disc!);
                    }
                    final song = _songs[row.songIndex];
                    final isCurrent = song.id == player.currentSong?.id;
                    return SongTile(
                      song: song,
                      // 专辑详情固定紧凑档：曲目表一行一首，不随全局密度变化。
                      density: ListDensity.albumDetail,
                      isCurrentSong: isCurrent,
                      isPlaying: isCurrent && player.isPlaying,
                      onTap: () => ServiceLocator.player.playFromList(
                        _songs,
                        startIndex: row.songIndex,
                      ),
                      leadingText: song.trackNumber?.toString() ?? '',
                      // 页头已写专辑名，行内只留歌手（合辑里逐行不同）。
                      subtitleMode: SongSubtitleMode.artistOnly,
                      menuBuilder: (song) => songMenuItems(context.l10n, song),
                      onMenuSelected: (song, value) async {
                        await handleSongMenuAction(context, song, value);
                        // 菜单动作不改变本页列表内容，无需重查。
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 专辑详情列表中的一行：`Disc N` 标题行或歌曲行。
class _AlbumRow {
  final int? disc;
  final int songIndex;

  const _AlbumRow.header(this.disc) : songIndex = -1;
  const _AlbumRow.song(this.songIndex) : disc = null;

  bool get isHeader => disc != null;
}

/// 多碟专辑的分碟标题行。
class _DiscHeader extends StatelessWidget {
  final int disc;

  const _DiscHeader({required this.disc});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 0, 8),
      child: Text(
        // 中英都走 ARB（en 保留全大写，zh「光盘N」）—— 这是唯一一处「全大写 + 宽字距」
        // 的区块标题，所以文字本身必须来自 l10n，不能写死。
        context.l10n.albumDiscLabel(disc),
        style: theme.textTheme.labelLarge?.copyWith(
          color: sectionAccent(theme.colorScheme),
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
