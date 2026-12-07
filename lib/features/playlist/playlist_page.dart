import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../core/constants/layout.dart';
import '../../core/constants/motion.dart';
import '../../core/database/database.dart';
import '../../core/services/service_locator.dart';
import '../../core/utils/grid_layout.dart';
import '../../core/utils/m3u_match.dart';
import '../../core/utils/memoized_filter.dart';
import '../../core/utils/search_util.dart';
import '../../l10n/l10n.dart';
import '../../widgets/card_surface.dart';
import '../../widgets/context_menu.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/grid_size_builder.dart';
import '../../widgets/grid_size_button.dart';
import '../../widgets/morph_menu.dart';
import '../../widgets/page_toolbar.dart';
import '../../widgets/search_empty_state.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/toolbar_search_field.dart';
import '../shell/shell_controller.dart';
import 'favorites_page.dart';
import 'playlist_cover.dart';
import 'playlist_detail_page.dart';
import 'playlist_io.dart';
import 'playlist_view_model.dart';

class PlaylistPage extends StatefulWidget {
  /// Shell 控制器（macOS 菜单「新建播放列表」动作由此到达本页）。
  final ShellController? controller;

  const PlaylistPage({super.key, this.controller});

  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  final _viewModel = PlaylistsViewModel();
  bool _searchActive = false;
  String _query = '';
  final _playlistFilterCache = QueryFilterCache<Playlist>();
  StreamSubscription<ShellAction>? _actionSub;

  /// 搜索框句柄：⌘F 已在搜索态时要重新聚焦并全选。
  final _searchKey = GlobalKey<ToolbarSearchFieldState>();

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

  /// macOS 菜单动作：新建/导入/导出播放列表。
  void _onShellAction(ShellAction action) {
    switch (action) {
      case ShellAction.newPlaylist:
        _createPlaylist();
      case ShellAction.importPlaylist:
        _importM3u();
      case ShellAction.exportPlaylist:
        _exportPlaylistFromMenu();
      case ShellAction.importFolder:
        break; // 文件夹动作属于音乐库页。
      case ShellAction.forceRescan:
        break; // 强制刷新属于音乐库页。
      case ShellAction.openAbout:
        break; // 关于页属于设置页。
      case ShellAction.focusSearch:
        // 动作是广播，只有当前 tab 响应。
        if (widget.controller?.tab.value == NavigationItem.playlists) {
          _focusSearch();
        }
    }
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

  // ─── Actions ───────────────────────────────────────────

  Future<void> _createPlaylist() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.playlistNew),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: context.l10n.commonName,
            hintText: context.l10n.playlistCreateHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(context.l10n.commonCreate),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    final id = await _viewModel.createPlaylist(name);
    // 实时查询是另一条异步链路，这里直接按 id 取，避免依赖它是否已发射。
    final created = await ServiceLocator.songRepo.getPlaylistById(id);
    if (!mounted) return;
    if (created != null) {
      await _openDetail(created);
    }
  }

  Future<void> _importM3u() async {
    // 一次只导入一个播放列表：`pickFile` 让原生面板禁用多选，避免用户选中
    // 多个文件后没有对应的处理流程（导入结果是「一个 m3u → 一个目标列表」）。
    final file = await FilePicker.pickFile(
      dialogTitle: context.l10n.playlistImport,
      type: FileType.custom,
      allowedExtensions: const ['m3u', 'm3u8'],
    );
    final filePath = file?.path;
    if (filePath == null || !mounted) return;

    final M3uMatchReport imported;
    try {
      imported = await importM3uFromFile(filePath);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.playlistImportReadFailed)),
        );
      }
      return;
    }
    if (imported.songs.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.playlistImportNoMatches)),
        );
      }
      return;
    }
    if (!mounted) return;

    // 与导出同理：等播放列表数据就绪再展示「选择目标列表」，否则冷启动
    // 立即导入时已有列表不会出现在可选目标里。
    await _viewModel.ensureLoaded();
    if (!mounted) return;

    final defaultName = p.basenameWithoutExtension(filePath);
    final targetId = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => _ImportTargetSheet(
        songs: imported.songs,
        skipped: imported.skipped,
        matchedByMetadata: imported.matchedByMetadata,
        defaultName: defaultName,
        playlists: _viewModel.playlists,
      ),
    );
    if (targetId == null || !mounted) return;

    int playlistId;
    String targetName;
    if (targetId == _ImportTargetSheet.createNew) {
      playlistId = await _viewModel.createPlaylist(defaultName);
      targetName = defaultName;
    } else {
      playlistId = targetId;
      targetName = _nameOf(targetId) ?? context.l10n.playlistFallbackName;
    }

    final added = await ServiceLocator.songRepo.addSongsToPlaylist(
      playlistId,
      imported.songs.map((s) => s.id).toList(),
    );
    if (!mounted) return;

    final l10n = context.l10n;
    final message = [
      l10n.playlistImported(added, targetName),
      if (imported.skipped > 0) l10n.playlistSkippedCount(imported.skipped),
    ].join(l10n.commonListSeparator);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// macOS 菜单「导出播放列表」：先选要导出的播放列表，再存为 M3U8。
  Future<void> _exportPlaylistFromMenu() async {
    // 冷启动首次构建时数据可能尚未加载完成（playlists 为空不等于真没有），
    // 先等数据就绪再判断，避免误报「没有可导出的播放列表」。
    await _viewModel.ensureLoaded();
    if (!mounted) return;
    final playlists = _viewModel.playlists;
    if (playlists.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.playlistExportEmpty)));
      return;
    }

    final selected = await showModalBottomSheet<Playlist>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 24, 12),
              child: Text(
                context.l10n.playlistChooseExport,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final pl in playlists)
                    ListTile(
                      leading: const Icon(Icons.playlist_play),
                      title: Text(pl.name),
                      onTap: () => Navigator.pop(context, pl),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;

    final l10n = context.l10n;
    final ({Uint8List bytes, int count}) content;
    try {
      content = await buildPlaylistM3u8(selected.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.playlistExportFailed)));
      return;
    }

    final uri = await FilePicker.saveFile(
      dialogTitle: l10n.playlistExport,
      fileName: '${selected.name}.m3u8',
      bytes: content.bytes,
    );
    if (uri == null || !mounted) return;
    // saveFile 已把 bytes 写入所选位置，uri 非空即成功。
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.playlistExported(content.count))),
    );
  }

  String? _nameOf(int id) {
    for (final pl in _viewModel.playlists) {
      if (pl.id == id) return pl.name;
    }
    return null;
  }

  Future<void> _rename(Playlist playlist) async {
    final controller = TextEditingController(text: playlist.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.playlistRename),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: context.l10n.commonName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(context.l10n.commonSave),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await _viewModel.renamePlaylist(playlist.id, name);
  }

  Future<void> _delete(Playlist playlist) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.playlistDelete),
        content: Text(context.l10n.playlistDeleteConfirm(playlist.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _viewModel.deletePlaylist(playlist.id);
    }
  }

  /// 播放列表卡片的统一菜单（三点按钮与长按共用），内容保持一致。
  ///
  /// 条目文案、渲染、宽度实测都走同一份数据（见 `morph_menu.dart`）。
  ///
  /// 顺序按**误操作风险**排：面板从卡片长出来、光标往往压在最下面一行（三点在
  /// 卡片右下角），所以危险动作放最远的一行，最常用的「播放」压在光标下。
  List<MorphMenuEntry<String>> _playlistEntries() => [
    MorphMenuEntry(context.l10n.commonDelete, 'delete'),
    MorphMenuEntry(context.l10n.playlistMenuRename, 'rename'),
    MorphMenuEntry(context.l10n.playlistMenuExport, 'export'),
    MorphMenuEntry(context.l10n.playerPlay, 'play'),
  ];

  /// 菜单项分发：播放 / 重命名 / 导出 / 删除。
  Future<void> _handlePlaylistMenu(Playlist playlist, String value) async {
    switch (value) {
      case 'play':
        await _playPlaylist(playlist);
        break;
      case 'rename':
        await _rename(playlist);
        break;
      case 'export':
        await _export(playlist);
        break;
      case 'delete':
        await _delete(playlist);
        break;
    }
  }

  /// 播放整个播放列表：菜单「播放」与卡片悬停播放按钮共用。
  Future<void> _playPlaylist(Playlist playlist) async {
    final songs = await ServiceLocator.songRepo.getSongsInPlaylist(playlist.id);
    if (!mounted) return;
    if (songs.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.playlistEmpty)));
      return;
    }
    ServiceLocator.player.playFromList(songs, startIndex: 0);
  }

  /// 导出播放列表为 M3U 文件。
  Future<void> _export(Playlist playlist) async {
    final l10n = context.l10n;
    final ({Uint8List bytes, int count}) content;
    try {
      content = await buildPlaylistM3u8(playlist.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.playlistExportFailed)));
      return;
    }

    final uri = await FilePicker.saveFile(
      dialogTitle: l10n.playlistExport,
      fileName: '${playlist.name}.m3u8',
      bytes: content.bytes,
    );
    if (uri == null || !mounted) return;
    // saveFile 已把 bytes 写入所选位置，uri 非空即成功。
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.playlistExported(content.count))),
    );
  }

  /// 卡片菜单：右下角三点、长按与鼠标右键**三处共用**，锚定整张卡片。
  ///
  /// 用容器变换弹出（`showCardMenu` → `MenuMorphRoute`）：卡片那个矩形连续长成
  /// 选项面板，而不是在卡片旁边淡入 —— 与睡眠定时菜单同一套观感（见
  /// `docs/UI-Rules.md` §11）。三处共用同一个函数，位置与动画才完全一致。
  Future<void> _showPlaylistMenu(
    Playlist playlist,
    BuildContext cardContext,
  ) async {
    // 锚点现取：网格滚动过之后卡片位置就变了（见 `context_menu.dart`）。
    final cardRect = overlayRectOf(cardContext);
    if (cardRect == null) return;

    final value = await showCardMenu<String>(
      context: cardContext,
      cardRect: cardRect,
      entries: _playlistEntries(),
    );
    if (value != null && mounted) {
      await _handlePlaylistMenu(playlist, value);
    }
  }

  Future<void> _openDetail(Playlist playlist) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlaylistDetailPage(playlist: playlist)),
    );
  }

  Future<void> _openFavorites() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const FavoritesPage()));
  }

  /// 「我的收藏」固定卡的右键菜单：只有「播放」。
  ///
  /// 点卡片本身是打开收藏页，所以「播放」在这里不是重复项。这条虽然也是
  /// `CardSurface`，但它长得像**一行**（图 + 标题 + 计数），所以菜单走行那套
  /// （标准弹出菜单、锚在条目右端），与歌曲行的菜单一模一样，而不是网格卡片那种
  /// 「从卡片底边长出来」。
  Future<void> _showFavoritesMenu(BuildContext cardContext) async {
    final cardRect = overlayRectOf(cardContext);
    if (cardRect == null) return;

    final value = await showRowMenu<String>(
      context: cardContext,
      rowRect: cardRect,
      entries: [
        PopupMenuItem(value: 'play', child: Text(context.l10n.playerPlay)),
      ],
    );
    if (value != 'play' || !mounted) return;

    final songs = await ServiceLocator.songRepo.getFavoriteSongs();
    if (!mounted) return;
    if (songs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.playlistFavoritesEmpty)),
      );
      return;
    }
    ServiceLocator.player.playFromList(songs, startIndex: 0);
  }

  // ─── Search ─────────────────────────────────────────────

  List<Playlist> get _filteredPlaylists => _playlistFilterCache.get(
    normalizeQuery(_query),
    _viewModel.playlists,
    (q, source) => source.where((p) => containsIgnoreCase(p.name, q)).toList(),
  );

  void _enterSearch() => setState(() => _searchActive = true);

  void _exitSearch() => setState(() {
    _searchActive = false;
    _query = '';
  });

  // ─── Build ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loading = _viewModel.loading;
    final playlists = _filteredPlaylists;

    return Column(
      children: [
        // 加载中保留标题栏，只把内容区换成骨架。
        _buildAppBar(loading ? null : playlists.length),
        const Divider(height: 1),
        Expanded(
          // “我的收藏”入口始终展示（即使无任何列表/收藏也是空态入口）；
          // 仅搜索模式下隐藏收藏卡片，按匹配结果展示。
          child: loading
              ? const GridSkeleton()
              : _searchActive
              ? (playlists.isEmpty
                    ? SearchEmptyState(query: _query)
                    : _buildContent(theme, playlists))
              : _buildContent(theme, playlists),
        ),
      ],
    );
  }

  Widget _buildAppBar(int? count) {
    return PageToolbar(
      title: context.l10n.playlistTitle,
      subtitle: count == null
          ? null
          : (_searchActive
                ? context.l10n.playlistMatch(count)
                : context.l10n.playlistCount(count)),
      actions: _searchActive
          ? [
              ToolbarSearchField(
                key: _searchKey,
                hintText: context.l10n.playlistSearchHint,
                onChanged: (v) => setState(() => _query = v),
                onClose: _exitSearch,
              ),
            ]
          : [
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: context.l10n.playlistNew,
                onPressed: _createPlaylist,
              ),
              const GridSizeButton(),
              IconButton(
                icon: const Icon(Icons.search),
                tooltip: context.l10n.commonSearch,
                onPressed: _enterSearch,
              ),
              PopupMenuButton<String>(
                popUpAnimationStyle: kPopupMenuAnimationStyle,
                tooltip: context.l10n.commonMore,
                // 默认 iconTheme.color 是固定纯黑/纯白（M2 遗留），显式指定跟随主题。
                iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                onSelected: (value) {
                  if (value == 'import') _importM3u();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'import',
                    child: Text(context.l10n.playlistImport),
                  ),
                ],
              ),
            ],
    );
  }

  /// 没有自建播放列表时的空态提示（居中于“我的收藏”卡片下方的剩余空间）。
  Widget _buildEmptyState(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kPageInset, vertical: 32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.playlist_play,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.playlistListEmpty,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.playlistListEmptyHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _createPlaylist,
              icon: const Icon(Icons.add),
              label: Text(context.l10n.playlistNew),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(ThemeData theme, List<Playlist> playlists) {
    return CustomScrollView(
      slivers: [
        // 搜索模式下收藏卡片收起（AnimatedSize 高度塌陷），网格平滑上移。
        SliverToBoxAdapter(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOutCubic,
            child: _searchActive
                ? const SizedBox.shrink()
                : _buildFavoritesCard(theme),
          ),
        ),
        // 没有自建播放列表时，收藏卡片下方给出空态提示；用剩余空间撑满并居中，
        // 与其他页面的空态一致（否则会贴在卡片下方、下面空一大片）。
        if (!_searchActive && playlists.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmptyState(theme),
          ),
        if (playlists.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                kContentInset,
                20,
                kContentInset,
                8,
              ),
              child: Text(
                context.l10n.playlistMyPlaylists,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          // 网格尺寸变化只重建这一棵子树（保活页是缓存实例，见 Pitfalls C21）。
          GridSizeBuilder(
            builder: (context, gridSize) => SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                kContentInset,
                0,
                kContentInset,
                16,
              ),
              sliver: SliverGrid(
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
                delegate: SliverChildBuilderDelegate((context, index) {
                  final playlist = playlists[index];
                  // Builder 提供卡片自身的 context，findRenderObject 才能取到卡片
                  // RenderBox（itemBuilder 的 context 会解析到 RenderSliverGrid）。
                  return Builder(
                    builder: (cardContext) => CoverCard(
                      cover: PlaylistCover(
                        playlistId: playlist.id,
                        size: double.infinity,
                        borderRadius: 0,
                        revision: _viewModel.songCountFor(playlist),
                        decodeSizeHint: gridSize.maxCrossAxisExtent,
                      ),
                      title: playlist.name,
                      subtitle: context.l10n.albumSongCount(
                        _viewModel.songCountFor(playlist),
                      ),
                      onTap: () => _openDetail(playlist),
                      onLongPress: () =>
                          _showPlaylistMenu(playlist, cardContext),
                      // 右键走同一个菜单：三种入口共用，位置与动画完全一致。
                      onSecondaryTap: (ctx) => _showPlaylistMenu(playlist, ctx),
                      // 悬停动作（桌面）：中央播放按钮 + 右下角三点；三点与长按、
                      // 右键共用一个菜单，锚点都是整张卡片，弹出来的动画完全一样。
                      onPlay: () => _playPlaylist(playlist),
                      playTooltip: context.l10n.playerPlay,
                      onMore: () => _showPlaylistMenu(playlist, cardContext),
                    ),
                  );
                }, childCount: playlists.length),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFavoritesCard(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(kContentInset),
      child: CardSurface(
        onTap: _openFavorites,
        // 右键只弹菜单（点击卡片本身才是打开收藏页），菜单只有「播放」——
        // 与卡片组同一套观感（从卡片底边向上长出来）。
        onSecondaryTap: _showFavoritesMenu,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.favorite,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.playlistFavorites,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.albumSongCount(_viewModel.favoriteCount),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 导入 M3U 时的目标选择弹层：新建（以文件名命名）或加入已有播放列表。
class _ImportTargetSheet extends StatelessWidget {
  /// 选中"新建播放列表"时返回的特殊 id。
  static const int createNew = -1;

  final List<Song> songs;
  final int skipped;
  final int matchedByMetadata;
  final String defaultName;
  final List<Playlist> playlists;

  const _ImportTargetSheet({
    required this.songs,
    required this.skipped,
    required this.matchedByMetadata,
    required this.defaultName,
    required this.playlists,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hintStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              context.l10n.playlistImportSheetTitle(songs.length),
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (matchedByMetadata > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                context.l10n.playlistImportMatchedByMetadata(matchedByMetadata),
                style: hintStyle,
              ),
            ),
          if (skipped > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                context.l10n.playlistImportUnmatched(skipped),
                style: hintStyle,
              ),
            ),
          ListTile(
            leading: const Icon(Icons.add),
            title: Text(context.l10n.playlistCreateNamed(defaultName)),
            onTap: () => Navigator.pop(context, createNew),
          ),
          if (playlists.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                context.l10n.playlistImportIntoExisting,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: playlists.length,
                itemBuilder: (context, index) {
                  final pl = playlists[index];
                  return ListTile(
                    leading: const Icon(Icons.queue_music_rounded),
                    title: Text(
                      pl.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.pop(context, pl.id),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
