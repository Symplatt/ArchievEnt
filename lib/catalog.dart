import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'detail.dart';
import 'editor.dart';
import 'model.dart';
import 'store.dart';
import 'swipe.dart';
import 'theme.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({
    super.key,
    required this.store,
    required this.kind,
    this.collectionId,
  });
  final ArchiveStore store;
  final Kind kind;
  final String? collectionId;
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  ArchiveStore get store => widget.store;
  Kind get kind => widget.kind;
  String? get collection => widget.collectionId;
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

  Future<void> _add({Entry? rename}) async {
    if (kind != Kind.collection) {
      _open(EditorPage(store: store, kind: kind));
      return;
    }
    final id = collection;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(
        title: rename != null
            ? '重命名合集'
            : id == null
            ? '新建合集'
            : '新增剧情',
        label: id == null ? '游戏名称' : '剧情名称',
        initial: rename?.name ?? '',
      ),
    );
    if (!mounted || name == null) return;
    if (rename != null) {
      await _persist(store.renameCollection(rename.id, name));
    } else if (id != null) {
      await _persist(store.addStory(id, name));
    } else {
      await _persist(store.save(Entry(id: newId(), kind: kind, name: name)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final group = collection == null ? null : store.find(collection!);
        final title = group?.name ?? kind.label;
        return PopScope(
          canPop: !_searching,
          onPopInvokedWithResult: (popped, _) {
            if (!popped && _searching) _toggleSearch();
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: _searching ? '关闭搜索' : '搜索',
                  onPressed: _toggleSearch,
                  icon: Icon(
                    _searching ? Icons.close_rounded : Icons.search_rounded,
                  ),
                ),
                IconButton(
                  tooltip: group != null
                      ? '新增剧情'
                      : kind == Kind.collection
                      ? '新建合集'
                      : '新增',
                  onPressed: () => _add(),
                  icon: const Icon(
                    Icons.add_rounded,
                    size: 28,
                    color: Warm.accent,
                  ),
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
                                ? '搜索名称'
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
                    Expanded(
                      child: group == null ? _entries() : _stories(group),
                    ),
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
    final entries = store
        .ofKind(kind)
        .where(
          (e) => e.matches(_query) && (_filter == null || e.status == _filter),
        )
        .toList();
    if (entries.isEmpty) {
      return _empty(
        _query.trim().isNotEmpty || _filter != null,
        kind == Kind.collection ? '还没有剧情合集' : '还没有${kind.label}档案',
        Icons.folder_open_rounded,
      );
    }
    Widget tile(BuildContext context, int i) {
      final e = entries[i];
      void visit() => _open(
        e.kind == Kind.collection
            ? CatalogPage(store: store, kind: kind, collectionId: e.id)
            : DetailPage(store: store, id: e.id),
      );
      return SwipeDelete(
        key: ValueKey(e.id),
        radius: kind.hasImage ? 18 : 0,
        onDelete: () => store.remove(e.id),
        child: kind.hasImage
            ? _ArtistCard(store: store, entry: e, open: visit)
            : _TextRow(
                entry: e,
                open: visit,
                rename: () => _add(rename: e),
              ),
      );
    }

    if (kind.hasImage) {
      return LayoutBuilder(
        builder: (context, c) {
          final width = (c.maxWidth - 12) / 2;
          final height = MediaQuery.textScalerOf(context).scale(16);
          return GridView.builder(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 24),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisExtent: width * 1.12 + height * 3 + 32,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
            ),
            itemCount: entries.length,
            itemBuilder: tile,
          );
        },
      );
    }
    return ListView.separated(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      itemBuilder: tile,
      separatorBuilder: (_, _) => const Divider(),
      itemCount: entries.length,
    );
  }

  Widget _stories(Entry entry) {
    final query = _query.trim().toLowerCase();
    final stories = entry.stories
        .where((s) => s.name.toLowerCase().contains(query))
        .toList();
    if (stories.isEmpty) {
      return _empty(query.isNotEmpty, '暂无待看剧情', Icons.checklist_rounded);
    }
    return ReorderableListView.builder(
      scrollController: _scroll,
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: stories.length,
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, _) => Material(
        elevation: 5,
        shadowColor: Warm.muted,
        color: Warm.surface,
        child: child,
      ),
      onReorderItem: (from, to) {
        if (from == to) return;
        _persist(
          store.moveStory(
            entry.id,
            stories[from].id,
            stories[to].id,
            from < to,
          ),
        );
      },
      itemBuilder: (context, i) {
        final s = stories[i];
        Future<void> remove() => store.removeStory(entry.id, s.id);
        return ReorderableDelayedDragStartListener(
          key: ValueKey(s.id),
          index: i,
          child: SwipeDelete(
            onDelete: remove,
            child: Material(
              color: Warm.bg,
              child: Column(
                children: [
                  Row(
                    children: [
                      Checkbox(
                        value: false,
                        semanticLabel: '看完并移除',
                        onChanged: (_) => _persist(remove()),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Text(
                            s.name,
                            style: const TextStyle(fontSize: 16, height: 1.5),
                          ),
                        ),
                      ),
                      const SizedBox(
                        width: 48,
                        child: Icon(
                          Icons.drag_handle_rounded,
                          color: Warm.muted,
                          semanticLabel: '长按拖动排序',
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.label,
    required this.initial,
  });
  final String title, label, initial;
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late String _value = widget.initial;
  bool _error = false;
  void _submit() {
    if (_value.trim().isEmpty) {
      setState(() => _error = true);
      return;
    }
    Navigator.pop(context, _value.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: TextFormField(
      autofocus: true,
      initialValue: widget.initial,
      decoration: InputDecoration(
        hintText: widget.label,
        errorText: _error ? '请填写${widget.label}' : null,
      ),
      onChanged: (s) {
        _value = s;
        if (_error) setState(() => _error = false);
      },
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      TextButton(onPressed: _submit, child: const Text('保存')),
    ],
  );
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
                            fontWeight: option == value
                                ? FontWeight.w700
                                : FontWeight.w500,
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

String _platforms(Entry e) =>
    e.profiles.map((p) => p.name.isEmpty ? p.url : p.name).join(' · ');

class _TextRow extends StatelessWidget {
  const _TextRow({
    required this.entry,
    required this.open,
    required this.rename,
  });
  final Entry entry;
  final VoidCallback open, rename;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final secondary = [
      if (e.author.isNotEmpty) e.author,
      if (e.tags.isNotEmpty) e.tags.join(' · '),
      if (e.profiles.isNotEmpty) _platforms(e),
      if (e.masterpiece.isNotEmpty) '《${e.masterpiece}》',
      if (e.description.isNotEmpty)
        e.description.replaceAll(RegExp(r'[\r\n]+'), ' '),
    ];
    final active = e.status == Watch.watching;
    return Material(
      color: Warm.bg,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      e.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (e.kind == Kind.collection)
                    IconButton(
                      tooltip: '重命名合集',
                      onPressed: rename,
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: Warm.muted,
                      ),
                    ),
                  if (e.status != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        e.status!.label,
                        style: TextStyle(
                          color: active ? Warm.accent : Warm.muted,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Warm.muted,
                    size: 20,
                  ),
                ],
              ),
              for (final value in secondary)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Warm.muted,
                      height: 1.45,
                      fontSize: 14,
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
    return Material(
      color: Warm.surface,
      child: InkWell(
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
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
                  const SizedBox(height: 4),
                  if (entry.profiles.isNotEmpty)
                    Text(
                      _platforms(entry),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: Warm.muted,
                      ),
                    )
                  else
                    SizedBox(
                      height: MediaQuery.textScalerOf(context).scale(13) * 1.4,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
