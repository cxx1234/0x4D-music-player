import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/constants/layout.dart';
import '../../core/constants/list_density.dart';
import '../../core/database/database.dart';
import '../../core/services/service_locator.dart';
import '../../core/utils/cover_palette.dart';
import '../../core/utils/index_letters.dart';
import '../../core/utils/logger.dart';
import '../../core/utils/memoized_filter.dart';
import '../../core/utils/scroll_title.dart';
import '../../core/utils/search_util.dart';
import '../../l10n/l10n.dart';
import '../../widgets/loading_state.dart';
import '../../widgets/artist_hero.dart';
import '../../widgets/cached_album_art.dart';
import '../../widgets/card_surface.dart';
import '../../widgets/context_menu.dart';
import '../../widgets/detail_top_bar.dart';
import '../../widgets/hover_play_avatar.dart';
import '../../widgets/index_scrollbar.dart';
import '../../widgets/list_density_builder.dart';
import '../../widgets/list_item_tile.dart';
import '../../widgets/page_toolbar.dart';
import '../../widgets/play_all_button.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/search_empty_state.dart';
import '../../widgets/song_tile.dart';
import '../../widgets/toolbar_search_field.dart';
import '../album/album_page.dart';
import '../playlist/song_actions.dart';
import '../shell/shell_controller.dart';
import 'artist_view_model.dart';

class ArtistsPage extends StatefulWidget {
  /// Shell 控制器：⌘F 的「聚焦当前 tab 搜索」动作由此到达本页。
  final ShellController? controller;

  const ArtistsPage({super.key, this.controller});

  @override
  State<ArtistsPage> createState() => _ArtistsPageState();
}

class _ArtistsPageState extends State<ArtistsPage> {
  final _viewModel = ArtistsViewModel();
  bool _searchActive = false;
  String _query = '';
  final _artistFilterCache = QueryFilterCache<Artist>();
  final _scrollController = ScrollController();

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
    _scrollController.dispose();
    _viewModel.removeListener(_onChanged);
    _viewModel.dispose();
    super.dispose();
  }

  /// ⌘F：动作是广播，只有当前 tab 响应（否则切到别的 tab 也会被点亮搜索）。
  void _onShellAction(ShellAction action) {
    if (action != ShellAction.focusSearch) return;
    if (widget.controller?.tab.value == NavigationItem.artists) _focusSearch();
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

  List<Artist> get _filteredArtists => _artistFilterCache.get(
    normalizeQuery(_query),
    _viewModel.artists,
    (q, source) => source.where((a) => containsIgnoreCase(a.name, q)).toList(),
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
    final artists = _filteredArtists;

    return Column(
      children: [
        // 加载中保留标题栏，只把内容区换成骨架。
        _buildAppBar(loading ? null : artists.length),
        const Divider(height: 1),
        if (loading)
          const Expanded(child: SongListSkeleton(circle: true))
        else if (artists.isEmpty)
          _searchActive
              ? Expanded(child: SearchEmptyState(query: _query))
              : _buildEmptyState(theme)
        else
          Expanded(child: _buildList(artists)),
      ],
    );
  }

  Widget _buildAppBar(int? count) {
    return PageToolbar(
      title: context.l10n.artistTitle,
      subtitle: count == null
          ? null
          : (_searchActive
                ? context.l10n.artistMatch(count)
                : context.l10n.artistCount(count)),
      actions: _searchActive
          ? [
              ToolbarSearchField(
                key: _searchKey,
                hintText: context.l10n.artistSearchHint,
                onChanged: (v) => setState(() => _query = v),
                onClose: _exitSearch,
              ),
            ]
          : [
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
            Icon(Icons.person, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              context.l10n.artistEmptyTitle,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.artistEmptyHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(List<Artist> artists) {
    // 局部订阅密度：本页在 Shell 里是缓存的同一个 widget 实例，父级重建传下来的
    // 还是同一个对象，被 Element 短路后本页根本不会 build（Pitfalls C21）。
    return ListDensityBuilder(
      builder: (context, density) => _buildArtistListView(artists, density),
    );
  }

  Widget _buildArtistListView(List<Artist> artists, ListDensity density) {
    return IndexScrollbar(
      controller: _scrollController,
      itemCount: artists.length,
      itemExtent: density.rowHeight,
      letterOfIndex: (i) =>
          indexLetterFor(artists[i].nameSortKey, artists[i].name),
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.hardEdge,
        child: ListView.builder(
          controller: _scrollController,
          // 左：容器 16 + 行内 16 = 内容左缘 32；右 14 给滚动条让通道。
          padding: const EdgeInsets.fromLTRB(kListInset, 4, kListEndInset, 16),
          itemExtent: density.rowHeight,
          itemCount: artists.length,
          itemBuilder: (context, index) {
            final artist = artists[index];
            final stats = _viewModel.statsFor(artist);
            final albumCount = stats.albumCount;
            final songCount = stats.songCount;
            final statsText = albumCount > 0
                ? '${context.l10n.artistSongs(songCount)}'
                      ' · ${context.l10n.artistAlbums(albumCount)}'
                : context.l10n.artistSongs(songCount);
            return ListItemTile(
              density: density,
              leading: HoverPlayAvatar(
                label: artist.name,
                // M3 的头像 token 是 40（图片才是 56），紧凑档 32 保持 8 的留白。
                size: density.avatarSize,
                // 无歌曲时不构建播放态，悬停仍是普通头像。
                enabled: songCount > 0,
                onPlayAll: () => _playAllSongs(artist),
              ),
              title: artist.name,
              // 计数跟着密度走：舒适档是「名字 / 计数」两行（与歌曲行同一节奏，
              // 名字也能吃满整行宽度）；紧凑档只有一行，计数挪到行尾箭头左侧。
              subtitle: density.isCompact ? null : statsText,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (density.isCompact) ...[
                    Text(
                      statsText,
                      style: ListDensity.subtitleStyle(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Icon(Icons.chevron_right),
                ],
              ),
              onTap: () => _openArtistDetail(context, artist),
              // 右键：与歌曲行同一位置（行尾菜单槽位）。
              onSecondaryTap: (rowContext) =>
                  _showArtistMenu(artist, rowContext),
            );
          },
        ),
      ),
    );
  }

  void _openArtistDetail(BuildContext context, Artist artist) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ArtistDetailPage(artist: artist)));
  }

  /// 歌手行的右键菜单：只有「播放全部」。
  ///
  /// 不设「查看详情」——点行本身就是进详情，右键重列一遍是重复项。菜单从行尾
  /// 的菜单槽位长出来，与歌曲行的三点按钮同一位置。
  Future<void> _showArtistMenu(Artist artist, BuildContext rowContext) async {
    final rowRect = overlayRectOf(rowContext);
    if (rowRect == null) return;

    final value = await showRowMenu<String>(
      context: rowContext,
      rowRect: rowRect,
      entries: [
        PopupMenuItem(value: 'play', child: Text(context.l10n.playerPlayAll)),
      ],
    );
    if (value != 'play' || !mounted) return;
    await _playAllSongs(artist);
  }

  /// 播放某位歌手的全部歌曲；右键菜单「播放全部」与行首头像的悬停按钮共用。
  Future<void> _playAllSongs(Artist artist) async {
    final songs = await ServiceLocator.songRepo.getSongsByArtist(artist.id);
    if (!mounted) return;
    if (songs.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.artistNoPlayable)));
      return;
    }
    ServiceLocator.player.playFromList(songs, startIndex: 0);
  }
}

// ─── Artist Detail Page ────────────────────────────────────

class ArtistDetailPage extends StatefulWidget {
  final Artist artist;

  const ArtistDetailPage({super.key, required this.artist});

  @override
  State<ArtistDetailPage> createState() => _ArtistDetailPageState();
}

class _ArtistDetailPageState extends State<ArtistDetailPage> {
  /// 顶栏标题进度：0 = 隐藏（顶部大标题还在），1 = 显示（大标题已滚出）。
  final _titleOpacity = ValueNotifier<double>(0);

  /// hero 上的前景色（名字与顶栏图标共用），由内容区按封面平均色算出来。
  final _heroForeground = ValueNotifier<Color?>(null);

  @override
  void dispose() {
    _titleOpacity.dispose();
    _heroForeground.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // hero 的模糊底片要延伸到顶栏后面：顶栏一开始透明，出标题时才补背景。
      extendBodyBehindAppBar: true,
      appBar: DetailTopBar(
        title: widget.artist.name,
        titleOpacity: _titleOpacity,
        overlayForegroundColor: _heroForeground,
      ),
      // uiListenable（切歌 / 播放态 / 队列）：切歌与播放/暂停翻转都要刷新行内
      // 高亮，与其他详情页（专辑/播放列表/我的收藏）用法保持一致。
      body: ListenableBuilder(
        listenable: ServiceLocator.player.uiListenable,
        builder: (context, _) => _ArtistDetailContent(
          artist: widget.artist,
          titleOpacity: _titleOpacity,
          heroForeground: _heroForeground,
        ),
      ),
    );
  }
}

class _ArtistDetailContent extends StatefulWidget {
  final Artist artist;

  /// 顶栏标题透明度（是否显示由页面滚动位置决定）。
  final ValueNotifier<double> titleOpacity;

  /// hero 前景色：内容区算出后写回，顶栏图标在透明态用它。
  final ValueNotifier<Color?> heroForeground;

  const _ArtistDetailContent({
    required this.artist,
    required this.titleOpacity,
    required this.heroForeground,
  });

  @override
  State<_ArtistDetailContent> createState() => _ArtistDetailContentState();
}

class _ArtistDetailContentState extends State<_ArtistDetailContent>
    with SingleTickerProviderStateMixin {
  List<Album> _albums = [];
  List<Song> _songs = [];
  bool _loading = true;

  StreamSubscription<List<Song>>? _songsSub;

  /// 丢弃过期的专辑查询结果（连续两次歌曲发射时只应用最后一次）。
  int _loadToken = 0;

  /// 整页滚动：顶部大标题与列表共用一个滚动区。
  final _scroll = ScrollController();

  /// 专辑横向轨道：用于判断左右两端是否还有内容（提示可横滑）。
  final _albumScroll = ScrollController();
  bool _albumMoreLeft = false;
  bool _albumMoreRight = false;

  /// hero 里名字文本的实测高度；量到之前不做标题切换。
  final _nameKey = GlobalKey();
  double _nameExtent = 0;
  bool _titleShown = false;

  /// hero 布局：随窗口尺寸变化，进而在 build / didChangeDependencies 里刷新。
  late ArtistHeroLayout _heroLayout;

  /// 最新专辑封面的平均色（null = 没有封面或还没算完）。
  Color? _coverAverage;
  String? _coverAveragePath;
  int _paletteToken = 0;

  /// 滚动区与「歌曲」区块标题：量两者相对位置，判断标题是否已贴住顶栏。
  final _viewportKey = GlobalKey();
  final _songsHeaderKey = GlobalKey();
  bool _songsHeaderStuck = false;
  bool _stuckSyncScheduled = false;

  /// 顶栏标题的吸附淡入（220ms）；不跟随滚动，避免半透明中间态。
  late final AnimationController _titleFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 220),
  );

  late final Animation<double> _titleCurve = CurvedAnimation(
    parent: _titleFade,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery 只能在这里（或 build 里）读，滚动监听里读会抛断言。
    _heroLayout = _resolveHeroLayout();
  }

  ArtistHeroLayout _resolveHeroLayout() => resolveArtistHeroLayout(
    windowHeight: MediaQuery.sizeOf(context).height,
    windowWidth: MediaQuery.sizeOf(context).width,
    topInset: layoutConfig.detailTopBarHeight,
  );

  /// 顶栏标题的阈值：名字开始被顶栏裁掉时（hero 高 − 名字高 − 名字下内边距）。
  double get _titleThreshold =>
      _heroLayout.totalHeight - _nameExtent - kArtistHeroNameBottom;

  /// hero 用的封面：最新那张专辑（列表按年份升序，取末尾）。
  String? get _heroCoverPath =>
      _albums.isEmpty ? null : _albums.last.albumArtFilePath;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _albumScroll.addListener(_onAlbumScroll);
    _titleFade.addListener(() => widget.titleOpacity.value = _titleCurve.value);
    // 实时查询：页面开着时新增/删除歌曲（扫描、文件夹监视）立刻反映到列表。
    _songsSub = ServiceLocator.songRepo
        .watchSongsByArtist(widget.artist.id)
        .listen(_applySongs, onError: _onSongsError);
  }

  void _applySongs(List<Song> songs) {
    unawaited(_applySongsWithAlbums(songs));
  }

  Future<void> _applySongsWithAlbums(List<Song> songs) async {
    final token = ++_loadToken;
    // 只按该歌手歌曲的 albumId 集合定向查专辑——不再无谓地全表拉取。
    final ids = <int>{
      for (final s in songs)
        if (s.albumId != null) s.albumId!,
    };
    final fetched = await ServiceLocator.songRepo.getAlbumsByIds(ids);
    if (!mounted || token != _loadToken) return;

    // 专辑按该歌手歌曲的 albumId 派生：合集/多歌手专辑每位参与歌手都能看到。
    final albumById = {for (final a in fetched) a.id: a};
    final albumsById = <int, Album>{};
    for (final s in songs) {
      final albumId = s.albumId;
      if (albumId == null) continue;
      final album = albumById[albumId];
      if (album != null) albumsById[albumId] = album;
    }
    final albums = albumsById.values.toList()
      ..sort((a, b) {
        final byYear = (a.year ?? 0).compareTo(b.year ?? 0);
        if (byYear != 0) return byYear;
        return a.name.compareTo(b.name);
      });

    setState(() {
      _albums = albums;
      _songs = songs;
      _loading = false;
    });
    _syncCoverAverage();
  }

  /// 封面换了就重算平均色（16×16 小图解码，很便宜；结果按路径缓存）。
  void _syncCoverAverage() {
    final path = _heroCoverPath;
    if (path == _coverAveragePath) return;
    _coverAveragePath = path;
    _coverAverage = null;
    unawaited(_loadCoverAverage(path));
  }

  Future<void> _loadCoverAverage(String? path) async {
    final token = ++_paletteToken;
    final color = await averageCoverColor(path);
    if (!mounted || token != _paletteToken) return;
    setState(() => _coverAverage = color);
  }

  void _onSongsError(Object error, StackTrace stackTrace) {
    AppLogger.error('DB', 'Artist detail live query failed', error, stackTrace);
  }

  @override
  void dispose() {
    _songsSub?.cancel();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _albumScroll.removeListener(_onAlbumScroll);
    _albumScroll.dispose();
    _titleFade.dispose();
    super.dispose();
  }

  /// 大标题滚出去一半 → 顶栏补上标题；滚回接近它 → 撤掉。带回差、动画期间不响应。
  void _onScroll() {
    // 吸顶判定与标题淡入是两件事：标题动画期间也要跟着更新。
    _scheduleStuckSync();
    if (_titleFade.isAnimating || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (!position.hasContentDimensions) return;
    final show = shouldShowTopBarTitle(
      offset: position.pixels,
      threshold: _titleThreshold,
      currentlyShown: _titleShown,
    );
    if (show == _titleShown) return;
    setState(() => _titleShown = show);
    show ? _titleFade.forward() : _titleFade.reverse();
  }

  /// 布局之后才知道「歌曲」标题滚到哪儿，所以每次滚动后补一帧再量（只挂一个）。
  void _scheduleStuckSync() {
    if (_stuckSyncScheduled) return;
    _stuckSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _stuckSyncScheduled = false;
      _syncSongsHeaderStuck();
    });
  }

  /// 「歌曲」标题贴住滚动区顶边时，用 Stack 里的吸顶副本接住它。
  void _syncSongsHeaderStuck() {
    if (!mounted) return;
    final header = _songsHeaderKey.currentContext?.findRenderObject();
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (header is! RenderBox || viewport is! RenderBox) return;
    if (!header.hasSize || !viewport.hasSize) return;
    // 相对滚动区顶边的纵向位置。视口顶边就是窗口顶边（body 延伸到了顶栏后面），
    // 减掉顶栏高度才是"贴住顶栏下沿"。
    final top = header.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final stuck = top <= layoutConfig.detailTopBarHeight + 0.5;
    if (stuck == _songsHeaderStuck) return;
    setState(() => _songsHeaderStuck = stuck);
  }

  /// 左右淡出提示的宽度。
  static const double _kAlbumFadeWidth = 32;

  /// 吸顶行落下的位移与时长：从顶栏下方滑进来，抹掉快速滚动时的瞬间切换。
  static const double _kStuckSlideOffset = 8;
  static const Duration _kStuckSlideDuration = Duration(milliseconds: 150);

  /// 与队列上下边缘的淡出同一套：`surface` → 透明，`IgnorePointer` 不挡点击。
  Widget _buildAlbumFade(
    ThemeData theme, {
    required bool atStart,
    required bool visible,
  }) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: atStart ? Alignment.centerLeft : Alignment.centerRight,
              end: atStart ? Alignment.centerRight : Alignment.centerLeft,
              colors: [
                theme.colorScheme.surface,
                theme.colorScheme.surface.withValues(alpha: 0),
              ],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  /// 专辑轨道左右两端是否还能滑（不溢出时两边都不提示）。
  void _onAlbumScroll() {
    if (!mounted || !_albumScroll.hasClients) return;
    final position = _albumScroll.position;
    if (!position.hasContentDimensions) return;
    final moreLeft = position.pixels > 1;
    final moreRight = position.pixels < position.maxScrollExtent - 1;
    if (moreLeft == _albumMoreLeft && moreRight == _albumMoreRight) return;
    setState(() {
      _albumMoreLeft = moreLeft;
      _albumMoreRight = moreRight;
    });
  }

  /// 名字块高度随名字换行/字号变化，量到才算阈值。
  void _measureName() {
    if (!mounted) return;
    final box = _nameKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    if (box.size.height == _nameExtent) return;
    setState(() => _nameExtent = box.size.height);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingState();

    final theme = Theme.of(context);
    _heroLayout = _resolveHeroLayout();
    // 封面平均色 → hero 配色；没封面时用主题色当基调（同一套对比度判定）。
    final heroTint = resolveArtistHeroTint(
      average: _coverAverage ?? theme.colorScheme.primaryContainer,
      scheme: theme.colorScheme,
    );
    // 名字文本高度随换行/字号变化，首帧后量一次，作为顶栏标题的切换阈值。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureName();
      // 轨道内容宽度要到首帧后才知道，用它决定左右淡出提示是否出现。
      _onAlbumScroll();
      _syncSongsHeaderStuck();
      // 顶栏图标在透明态用 hero 的前景色（build 里写 notifier 会触发重建）。
      widget.heroForeground.value = heroTint.foreground;
    });

    // 整页滚动：名字 → 专辑区块 → 歌曲区块 → 歌曲列表共用 _scroll，
    // 顶部名字随内容滚出去，由顶栏标题补位。
    return Material(
      type: MaterialType.transparency,
      clipBehavior: Clip.hardEdge,
      child: Stack(
        fit: StackFit.expand,
        children: [
          KeyedSubtree(
            key: _viewportKey,
            child: ListDensityBuilder(
              builder: (context, density) =>
                  _buildScrollView(theme, heroTint, density),
            ),
          ),
          // 「歌曲」标题滚到顶栏下方就由这个副本接住，歌曲行从它后面滑过。
          // 吸附瞬间从顶栏下方滑入 8px：快速滚动时看不见生硬的切换。
          if (_songsHeaderStuck)
            Positioned(
              // 顶栏透明叠在 hero 上，吸顶行要落在它下沿。
              top: layoutConfig.detailTopBarHeight,
              left: 0,
              right: 0,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: -_kStuckSlideOffset, end: 0),
                duration: _kStuckSlideDuration,
                curve: Curves.easeOutCubic,
                builder: (context, dy, child) =>
                    Transform.translate(offset: Offset(0, dy), child: child),
                child: _buildSongsHeader(theme, sticky: true),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScrollView(
    ThemeData theme,
    ArtistHeroTint heroTint,
    ListDensity density,
  ) {
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        // 顶部 hero：模糊封面打底 + 右侧贴边封面 + 大名字（见 artist_hero.dart）
        SliverToBoxAdapter(
          child: ArtistHero(
            artistName: widget.artist.name,
            layout: _heroLayout,
            tint: heroTint,
            albumArtFilePath: _heroCoverPath,
            nameKey: _nameKey,
          ),
        ),
        // Albums section
        if (_albums.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _SectionHeader(
              title: context.l10n.artistSectionAlbums(_albums.length),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              // 专辑卡片区域顶部留 5pt，与上方标题栏隔开；水平方向交给内层
              // ListView 的 40pt，与歌曲行内容同一条竖线。
              padding: const EdgeInsets.only(top: 5),
              child: Column(
                children: [
                  SizedBox(
                    height: _kAlbumCardHeight + _kAlbumShadowRoom,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ListView.builder(
                            controller: _albumScroll,
                            scrollDirection: Axis.horizontal,
                            // 40 = 歌曲行内容线，卡片左缘与曲目封面齐平。
                            padding: const EdgeInsets.symmetric(horizontal: 40),
                            itemCount: _albums.length,
                            itemBuilder: (context, index) {
                              final album = _albums[index];
                              return _ArtistAlbumCard(album: album);
                            },
                          ),
                        ),
                        // 左右淡出提示：只在真能滑的那一侧出现（与队列上下
                        // 边缘的淡出同一套做法）。
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: _kAlbumFadeWidth,
                          child: _buildAlbumFade(
                            theme,
                            atStart: true,
                            visible: _albumMoreLeft,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: _kAlbumFadeWidth,
                          child: _buildAlbumFade(
                            theme,
                            atStart: false,
                            visible: _albumMoreRight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 横向列表下方的空白区域，分隔专辑卡片与「歌曲」标题；
                  // 区块标题的上内边距只留 8（吸顶时它要贴住顶栏），差额补在这里。
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ],

        // Songs section
        SliverToBoxAdapter(
          child: KeyedSubtree(
            key: _songsHeaderKey,
            child: _buildSongsHeader(theme),
          ),
        ),
        SliverPadding(
          // 左 24 + 行首 16 = 内容 **40**：与专辑卡、以及专辑 / 播放列表详情页的
          // 曲目内容同一条竖线（那两页的 40 来自 DetailHeader 的内缩）。
          // 区块标题与 hero 名字不在这一档（16 / 26），是这一页的刻意分层。
          padding: const EdgeInsets.fromLTRB(24, 4, 16, 16),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final song = _songs[index];
              final player = ServiceLocator.player;
              final isCurrent = song.id == player.currentSong?.id;
              return SongTile(
                song: song,
                density: density,
                isCurrentSong: isCurrent,
                isPlaying: isCurrent && player.isPlaying,
                // 页头已写歌手名，行内只留专辑（同一歌手下逐行不同）。
                subtitleMode: SongSubtitleMode.albumOnly,
                onTap: () => ServiceLocator.player.playFromList(
                  _songs,
                  startIndex: index,
                ),
                menuBuilder: (song) => songMenuItems(context.l10n, song),
                onMenuSelected: (song, value) async {
                  await handleSongMenuAction(context, song, value);
                  // 菜单动作不改变本页列表内容，无需重查。
                },
              );
            }, childCount: _songs.length),
          ),
        ),
      ],
    );
  }

  /// 「歌曲」区块标题：展开态（滚动区里）与吸顶副本必须是同一份内容 + 同一套
  /// 内边距，切换瞬间两者位置重合，看不出跳动。
  Widget _buildSongsHeader(ThemeData theme, {bool sticky = false}) {
    final header = _SectionHeader(
      title: context.l10n.artistSectionSongs(_songs.length),
      padding: _kSongsHeaderPadding,
      trailing: PlayAllButton(
        onPlayAll: () =>
            ServiceLocator.player.playFromList(_songs, startIndex: 0),
      ),
    );
    if (!sticky) return header;
    // 不透明底色挡住从下面滑过的歌曲行，底部一条 hairline 与列表分开。
    return Material(
      color: theme.colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          Divider(height: 1, color: theme.colorScheme.outlineVariant),
        ],
      ),
    );
  }
}

/// 「歌曲」标题（吸顶行）的内边距：展开态与吸顶副本必须一致，切换才无缝。
const _kSongsHeaderPadding = EdgeInsets.fromLTRB(16, 8, 16, 8);

/// 区块标题（专辑 / 歌曲）。左右都 16 —— 和 hero 名字（26）、行内容（40）都不同，
/// 这是这一页的分层：标题贴页面边线，卡片与曲目封面再内缩一档。
/// 「歌曲」标题还要当吸顶行，上内边距压到 8 才能贴住顶栏。
class _SectionHeader extends StatelessWidget {
  final String title;

  /// 标题右侧的操作（「歌曲」区块放 [PlayAllButton]）。
  final Widget? trailing;

  final EdgeInsetsGeometry padding;

  const _SectionHeader({
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 专辑卡宽度（封面边长同值）。
const double _kAlbumCardWidth = 200;

/// 封面 → 文本的间距。
const double _kAlbumCardGap = 6;

/// 文本区左右 / 底部留白。
///
/// 底部这 8 是必需的：卡片圆角 12 会把贴着底边的年份行切掉一角。
const EdgeInsets _kAlbumCaptionPadding = EdgeInsets.fromLTRB(8, 0, 8, 8);

/// 文本区高度：两行标题（14 × 1.43 = 20/行）+ 2 + 年份行（12 × 1.33 = 16）+ 底 8
/// = 66，留 2px 余量。卡片高度由它推出，**不要**再写死一个魔数。
const double _kAlbumCaptionHeight = 68;

/// 卡片总高 = 封面 + 间距 + 文本区（轨道高度必须够，否则年份会被裁掉）。
const double _kAlbumCardHeight =
    _kAlbumCardWidth + _kAlbumCardGap + _kAlbumCaptionHeight;

/// 卡片圆角，与网格卡片（`CardSurface` 默认 12）一致。
const double _kAlbumCardRadius = 12;

/// 卡片底部投影需要的外扩空间：`bottomDropShadow()` 是 3 条 blur 0 的实线，
/// 最远偏移 3px。横向 `ListView` 会把条目**拉满视口高度**，卡片底边正好等于
/// 视口底边 → 投影被裁掉。轨道与条目各让出这 3px，投影才完整。
const double _kAlbumShadowRoom = 3;

class _ArtistAlbumCard extends StatelessWidget {
  final Album album;

  const _ArtistAlbumCard({required this.album});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 复用 CardSurface 的默认外观：`surfaceContainerHigh` 底 + 极轻的底部投影
    // + 1px `outlineVariant @ 60%` 描边 —— 和网格卡、底栏、文件夹横条同一套。
    // 卡片必须有底：页面背景是 `surface`，只画描边的话卡片和背景会糊在一起。
    // （描边由 CardSurface 画在 foreground，否则会被不透明的封面盖掉内侧一半。）
    return Padding(
      // 底部留出投影的高度，否则卡片底边贴着视口底边、投影被裁。
      padding: const EdgeInsets.only(right: 8, bottom: _kAlbumShadowRoom),
      child: CardSurface(
        borderRadius: _kAlbumCardRadius,
        onTap: () {
          // 跳转正式专辑详情页（DetailTopBar + 分碟 + 播放全部）
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => AlbumDetailPage(album: album)),
          );
        },
        child: SizedBox(
          width: _kAlbumCardWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _kAlbumCardWidth,
                height: _kAlbumCardWidth,
                child: CachedAlbumArt(
                  albumArtFilePath: album.albumArtFilePath,
                  hasEmbeddedArt: album.albumArtFilePath != null,
                  size: _kAlbumCardWidth,
                  borderRadius: 0,
                ),
              ),
              const SizedBox(height: _kAlbumCardGap),
              // 文本区贴顶：标题在上、年份**紧跟标题**（不沉底）。标题折成两行时
              // 年份自然往下挤，同一行卡片的封面位置不受影响。
              // 左右 / 底部 8：标题不贴封面边、年份不被圆角切。
              Expanded(
                child: Padding(
                  padding: _kAlbumCaptionPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Text(
                          album.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          // 与网格卡片（CoverCard 的 bodyMedium）同一档；
                          // 比歌曲行标题（`titleMedium` 16）小一级，不再出现"卡片比行还小"。
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      // 年份独立文本块：小一号、颜色更灰；不写手写括号，和副标题的
                      // 「· 」分隔保持一致。
                      //
                      // 缺年份**不留空**：卡片是固定文本区高度（两行标题 + 年份），
                      // 空着会在卡底留一块比邻居多 30px 的白。用一条 em dash 占位 ——
                      // 语言无关（不进 ARB）、天然读作"没有这项数据"，颜色比年份再淡
                      // 一档（安静档），不去抢注意力。
                      const SizedBox(height: 2),
                      Text(
                        album.year?.toString() ?? '—',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: album.year != null
                              ? theme.colorScheme.onSurfaceVariant
                              : quietMetaText(theme.colorScheme),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
