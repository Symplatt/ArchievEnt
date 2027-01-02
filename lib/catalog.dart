import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:lpinyin/lpinyin.dart';

import 'detail.dart';
import 'editor.dart';
import 'model.dart';
import 'store.dart';
import 'swipe.dart';
import 'theme.dart';

// 同一首字母下，英文标题在前，中文标题按拼音排列。
String _gameSortKey(String name) {
  final text = name.trim().toLowerCase();
  if (text.isEmpty) return text;
  if (!ChineseHelper.isChinese(text[0])) return '${text[0]}0$text';
  try {
    final pinyin = PinyinHelper.getPinyin(text);
    if (pinyin.isNotEmpty) return '${pinyin[0]}1$pinyin';
  } on PinyinException {
    // 词典没有收录的生僻字保留原文排序。
  }
  return text;
}

enum _Sort {
  name('按名称排序'),
  added('按添加时间排序');

  const _Sort(this.label);
  final String label;
}

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, required this.store, required this.kind});
  final ArchiveStore store;
  final Kind kind;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  ArchiveStore get store => widget.store;
  Kind get kind => widget.kind;
  _Sort? _sort;
  bool _descending = false;

  void _selectSort(_Sort value) => _update(() {
    _descending = value == _sort && !_descending;
    _sort = value;
  });

  bool _searching = false;
  String _query = '';
  Watch? _filter;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _update(VoidCallback change) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(change);
  }

  void _toggleSearch() => _update(() {
    _searching = !_searching;
    _query = '';
  });

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _persist(Future<void> action) async {
    try {
      await action;
    } catch (_) {
      if (mounted) notice(context, '未能保存更改，请重试');
    }
  }

  Future<void> _add({String? gameId}) async {
    if (kind != Kind.collection) {
      _open(EditorPage(store: store, kind: kind));
      return;
    }
    final result = await showDialog<NameEdit>(
      context: context,
      builder: (_) => NameDialog(
        title: gameId == null ? '新建合集' : '新增剧情',
        label: gameId == null ? '游戏名称' : '剧情名称',
        note: gameId == null ? null : '',
      ),
    );
    if (!mounted || result == null) return;
    if (gameId != null) {
      await _persist(store.addStory(gameId, result.name, note: result.note));
    } else {
      await _persist(
        store.save(Entry(id: newId(), kind: kind, name: result.name)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final actionStyle = IconButton.styleFrom(
          foregroundColor: Warm.accent,
          fixedSize: const Size.square(48),
          padding: EdgeInsets.zero,
          iconSize: 26,
        );
        return PopScope(
          canPop: !_searching,
          onPopInvokedWithResult: (popped, _) {
            if (!popped && _searching) _toggleSearch();
          },
          child: Scaffold(
            appBar: AppBar(
              title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(kind.label, maxLines: 1),
              ),
              actions: [
                PopupMenuButton<_Sort>(
                  tooltip: '排序',
                  style: actionStyle,
                  icon: const Icon(Icons.sort_rounded),
                  position: PopupMenuPosition.under,
                  color: Warm.surface,
                  elevation: 2,
                  shadowColor: const Color(0x38866B60),
                  shape: const RoundedRectangleBorder(
                    side: BorderSide(color: Warm.line),
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  onSelected: _selectSort,
                  itemBuilder: (_) => [
                    for (final option in _Sort.values)
                      PopupMenuItem(
                        value: option,
                        child: Row(
                          children: [
                            Expanded(child: Text(option.label)),
                            const SizedBox(width: 12),
                            SizedBox.square(
                              dimension: 20,
                              child: _sort == option
                                  ? Icon(
                                      _descending
                                          ? Icons.arrow_downward_rounded
                                          : Icons.arrow_upward_rounded,
                                      semanticLabel: _descending ? '倒序' : '正序',
                                      color: Warm.accent,
                                      size: 20,
                                    )
                                  : null,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                IconButton(
                  style: actionStyle,
                  tooltip: _searching ? '关闭搜索' : '搜索',
                  onPressed: _toggleSearch,
                  icon: Icon(
                    _searching ? Icons.close_rounded : Icons.search_rounded,
                  ),
                ),
                IconButton(
                  style: actionStyle,
                  tooltip: kind == Kind.collection ? '新建合集' : '新增',
                  onPressed: () => _add(),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Warm.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_searching)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 12),
                        child: TextField(
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: (text) => _update(() => _query = text),
                          decoration: InputDecoration(
                            hintText: kind == Kind.collection
                                ? '搜索游戏或剧情名称'
                                : '搜索名称或简介',
                            prefixIcon: const Icon(Icons.search_rounded),
                          ),
                        ),
                      ),
                    if (kind.isWork)
                      _FilterBar(
                        value: _filter,
                        onChanged: (f) => _update(() => _filter = f),
                      ),
                    const SizedBox(height: 12),
                    Expanded(child: _entries()),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _empty(bool filtered, String label, IconData icon) {
    return LayoutBuilder(
      builder: (_, box) => SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.only(
            top: math.max(12, (box.maxHeight - 120) * .33),
          ),
          child: Column(
            children: [
              Icon(
                filtered ? Icons.search_off_rounded : icon,
                color: Warm.accent,
                size: 42,
              ),
              const SizedBox(height: 14),
              Text(
                filtered ? '没有匹配的结果' : label,
                style: const TextStyle(color: Warm.muted, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _entries() {
    final query = _query.trim().toLowerCase();
    final entries = store.ofKind(kind);
    // 数据库和备份均以新到旧存储，编辑不改变原始位置。
    final games = kind == Kind.game || kind == Kind.collection;
    if (_sort == _Sort.name || (games && _sort == null)) {
      final keys = {
        for (final e in entries)
          e.id: games ? _gameSortKey(e.name) : e.name.toLowerCase(),
      };
      mergeSort(
        entries,
        compare: (a, b) {
          final order = keys[a.id]!.compareTo(keys[b.id]!);
          return _descending ? -order : order;
        },
      );
    }
    final ordered = _sort == _Sort.added && !_descending
        ? entries.reversed
        : entries;
    final visible = <Entry>[];
    for (final entry in ordered) {
      if (_filter != null && entry.status != _filter) continue;
      if (entry.matches(query)) {
        visible.add(entry);
      } else if (kind == Kind.collection) {
        final matches = entry.stories
            .where((s) => s.name.toLowerCase().contains(query))
            .toList();
        if (matches.isNotEmpty) visible.add(entry.copyWith(stories: matches));
      }
    }
    if (visible.isEmpty) {
      return _empty(
        query.isNotEmpty || _filter != null,
        kind == Kind.collection ? '还没有剧情合集' : '还没有${kind.label}档案',
        Icons.folder_open_rounded,
      );
    }
    return CustomScrollView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        if (kind == Kind.collection)
          for (final game in visible) _gameCard(game)
        else if (kind.isCreator)
          ..._platformSections(visible)
        else
          _cards(visible),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
      ],
    );
  }

  Iterable<Widget> _platformSections(List<Entry> entries) sync* {
    final labels = <String, String>{};
    final groups = <String, List<Entry>>{};
    for (final entry in entries) {
      final keys = <String>{};
      for (final profile in entry.profiles) {
        final name = profile.platform;
        if (name.isEmpty) continue;
        final key = name.toLowerCase();
        labels.putIfAbsent(key, () => name);
        keys.add(key);
      }
      if (keys.isEmpty) keys.add('');
      for (final key in keys) {
        (groups[key] ??= []).add(entry);
      }
    }
    final platforms = labels.keys.toList()..sort();
    if (groups.containsKey('')) platforms.add('');
    for (final key in platforms) {
      yield SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 12),
          child: Text(
            labels[key] ?? '未填写平台',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
        ),
      );
      yield _cards(groups[key]!);
    }
  }

  Widget _cards(List<Entry> entries) {
    final fields = _CardFields(kind, entries);
    Widget tile(BuildContext context, int index) {
      final entry = entries[index];
      void open() => _open(DetailPage(store: store, id: entry.id));
      return SwipeDelete(
        key: ValueKey(entry.id),
        radius: 18,
        onDelete: () => store.remove(entry.id),
        child: Card(
          shape: Warm.cardShape,
          clipBehavior: Clip.antiAlias,
          child: kind.hasImage
              ? _ArtistCard(store: store, entry: entry, open: open)
              : _TextRow(
                  entry: entry,
                  fields: fields,
                  open: open,
                  onRename: kind == Kind.game
                      ? () => renameGame(context, store, entry)
                      : null,
                ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 12),
      sliver: kind.hasImage
          ? SliverMasonryGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childCount: entries.length,
              itemBuilder: tile,
            )
          : SliverList.separated(
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: tile,
            ),
    );
  }

  Widget _gameCard(Entry game) {
    final stories = game.stories;
    // 标题和剧情分别处理左滑，避免删除单条时误删整个合集。
    return SliverPadding(
      key: ValueKey(game.id),
      padding: const EdgeInsets.only(bottom: 12),
      sliver: DecoratedSliver(
        decoration: const ShapeDecoration(
          color: Warm.surface,
          shape: Warm.cardShape,
        ),
        sliver: SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: Warm.inset,
            vertical: 6,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: SwipeDelete(
                  onDelete: () => store.remove(game.id),
                  child: Material(
                    color: Warm.surface,
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onLongPress: () => renameGame(context, store, game),
                            child: Container(
                              alignment: Alignment.centerLeft,
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Text(
                                game.name,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '新增剧情',
                          onPressed: () => _add(gameId: game.id),
                          icon: const Icon(
                            Icons.add_rounded,
                            color: Warm.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverReorderableList(
                itemCount: stories.length,
                onReorderItem: (from, to) {
                  if (from == to) return;
                  _persist(
                    store.moveStory(
                      game.id,
                      stories[from].id,
                      stories[to].id,
                      from < to,
                    ),
                  );
                },
                itemBuilder: (context, i) {
                  final story = stories[i];
                  return SwipeDelete(
                    key: ValueKey(story.id),
                    onDelete: () => store.removeStory(game.id, story.id),
                    child: Material(
                      color: Warm.surface,
                      child: Column(
                        children: [
                          const Divider(color: Color(0xFFF7F0E9)),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onLongPress: () => renameGame(
                                    context,
                                    store,
                                    game,
                                    story: story,
                                  ),
                                  child: Container(
                                    alignment: Alignment.centerLeft,
                                    constraints: const BoxConstraints(
                                      minHeight: 48,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          story.name,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            height: 1.5,
                                          ),
                                        ),
                                        if (story.note.trim().isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            story.note,
                                            style: const TextStyle(
                                              color: Color(0xFF917C70),
                                              fontSize: 13,
                                              height: 1.45,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              ReorderableDragStartListener(
                                index: i,
                                child: const SizedBox.square(
                                  dimension: 48,
                                  child: Icon(
                                    Icons.drag_handle_rounded,
                                    color: Warm.muted,
                                    semanticLabel: '拖动排序',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.value, required this.onChanged});
  final Watch? value;
  final ValueChanged<Watch?> onChanged;
  @override
  Widget build(BuildContext context) {
    const options = <Watch?>[null, ...Watch.values];
    final size = MediaQuery.textScalerOf(context).scale(15);
    return LayoutBuilder(
      builder: (_, bounds) {
        final width = math.max(
          math.max(48.0, 2 * size + 16),
          bounds.maxWidth / options.length,
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final option in options)
                Semantics(
                  selected: option == value,
                  button: true,
                  child: InkWell(
                    onTap: () => onChanged(option),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: width,
                      alignment: Alignment.center,
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 7,
                          horizontal: 8,
                        ),
                        decoration: BoxDecoration(
                          color: option == value ? Warm.accent : null,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          option?.label ?? '全部',
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.3,
                            color: option == value ? Warm.surface : Warm.muted,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// 每个筛选结果或同人文平台组只计算一次，组内卡片共用相同的行。
class _CardFields {
  _CardFields(Kind kind, List<Entry> entries)
    : author = kind.hasAuthor && entries.any((e) => e.author.trim().isNotEmpty),
      description =
          kind == Kind.movie ||
          kind == Kind.game ||
          entries.any((e) => e.description.trim().isNotEmpty),
      tags = kind == Kind.fanfic && entries.any((e) => e.tags.isNotEmpty),
      masterpiece =
          kind == Kind.fanfic &&
          entries.any((e) => e.masterpiece.trim().isNotEmpty);

  final bool author, description, tags, masterpiece;
}

class _TextRow extends StatelessWidget {
  const _TextRow({
    required this.entry,
    required this.fields,
    required this.open,
    this.onRename,
  });
  final _CardFields fields;
  final VoidCallback? onRename;
  final Entry entry;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final secondary = [
      if (fields.author)
        (
          e.author,
          '作者待填写',
          e.kind == Kind.novel ? Warm.novelAuthor : Warm.muted,
        ),
      if (fields.masterpiece)
        (
          e.masterpiece.trim().isEmpty ? '' : '《${e.masterpiece}》',
          '代表作待填写',
          Warm.muted,
        ),
      if (fields.description)
        (
          e.description.replaceAll(RegExp(r'[\r\n]+'), ' '),
          '简介待填写',
          Warm.muted,
        ),
    ];
    final active = e.status == Watch.watching;
    return InkWell(
      onTap: open,
      onLongPress: onRename,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Warm.inset,
          vertical: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    e.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (e.status != null)
                  ArchivePill(e.status!.label, active: active),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Warm.muted,
                  size: 20,
                ),
              ],
            ),
            if (fields.tags)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 3),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: e.tags.isEmpty
                      ? const Opacity(opacity: .72, child: ArchivePill('标签待填写'))
                      : TagList(e.tags),
                ),
              ),
            for (final (value, placeholder, color) in secondary)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  value.trim().isEmpty ? placeholder : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: value.trim().isEmpty
                        ? const Color(0xFF9A867B)
                        : color,
                    height: 1.45,
                    fontSize: 14,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({
    required this.entry,
    required this.store,
    required this.open,
  });
  final Entry entry;
  final ArchiveStore store;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: Warm.tint,
      child: Center(
        child: Icon(
          Icons.landscape_outlined,
          size: 42,
          color: Color(0xFFD58B67),
        ),
      ),
    );
    return InkWell(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1 / 1.12,
            child: entry.image.isEmpty
                ? placeholder
                : Image.file(
                    store.imageFile(entry.image),
                    fit: BoxFit.cover,
                    cacheWidth: 640,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Warm.inset,
              vertical: 14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (entry.tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  TagList(entry.tags, compact: true),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
