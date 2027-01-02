import 'package:flutter/material.dart';

import 'store.dart';
import 'swipe.dart';
import 'theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.store});
  final ArchiveStore store;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  ArchiveStore get store => widget.store;
  bool _busy = false;
  bool _confirming = false;

  Future<void> _backup({bool previous = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ok = await store.export(previous: previous);
      if (ok && mounted) notice(context, '已导出备份');
    } catch (_) {
      if (mounted) notice(context, '导出失败，请检查可用空间及保存位置');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() => _busy = true);
    var restoring = false;
    try {
      final data = await store.previewImport();
      if (!mounted || data == null) return;
      final count = data.entries.length;
      final tags = data.tags.length;
      final images = data.images.length;
      final stories = data.entries.fold<int>(0, (n, e) => n + e.stories.length);
      setState(() => _confirming = true);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(store.hasData ? '替换当前档案？' : '导入备份？'),
          content: Text(
            '备份包含 $count 份档案、$tags 个标签、$stories 条剧情和 $images 张图片。'
            '${store.hasData ? '\n\n导入会替换全部数据。应用将保留本次导入前的备份，覆盖上一次的本机备份。' : ''}',
            style: const TextStyle(height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(store.hasData ? '替换并导入' : '导入'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      setState(() => _confirming = false);
      restoring = true;
      await store.restore(data);
      if (mounted) notice(context, '已导入 $count 份档案');
    } catch (_) {
      if (mounted) {
        notice(context, restoring ? '导入失败，原档案已保留' : '无法读取备份，请检查文件格式、完整性和可用空间');
      }
    } finally {
      try {
        await store.discardImport();
      } catch (_) {
        debugPrint('ArchievEnt backup cleanup failed');
      }
      if (mounted) {
        setState(() {
          _confirming = false;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: SafeArea(
        top: false,
        child: AbsorbPointer(
          absorbing: _busy,
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(Warm.page, 16, Warm.page, 24),
              children: [
                _section('创作者', [
                  _option(
                    Icons.sell_outlined,
                    '标签一览',
                    '搜索和管理三类创作者共用的标签',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => _Tags(store: store),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 28),
                _section('数据备份', [
                  _option(
                    Icons.ios_share_rounded,
                    '导出备份',
                    '将全部档案、标签和图片保存为 ZIP 文件',
                    () => _backup(),
                  ),
                  _option(
                    Icons.file_download_outlined,
                    '导入备份',
                    '从 ZIP 文件恢复，确认后替换当前数据',
                    _import,
                  ),
                  if (store.hasPrevious)
                    _option(
                      Icons.history_rounded,
                      '导出上次导入前的备份',
                      '保存导入前留在本机的副本',
                      () => _backup(previous: true),
                    ),
                ]),
                if (_busy && !_confirming)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: LinearProgressIndicator(),
                  ),
                const SizedBox(height: 28),
                const Center(
                  child: Text(
                    'ArchievEnt  1.2.0',
                    style: TextStyle(color: Warm.muted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _section(String name, List<Widget> options) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        name,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (int i = 0; i < options.length; i++) ...[
              if (i > 0)
                const Divider(indent: Warm.inset, endIndent: Warm.inset),
              options[i],
            ],
          ],
        ),
      ),
    ],
  );

  Widget _option(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback action,
  ) => InkWell(
    onTap: action,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Warm.inset, vertical: 18),
      child: Row(
        children: [
          Icon(icon, color: Warm.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Warm.muted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, color: Warm.muted, size: 20),
        ],
      ),
    ),
  );
}

class _Tags extends StatefulWidget {
  const _Tags({required this.store});
  final ArchiveStore store;

  @override
  State<_Tags> createState() => _TagsState();
}

class _TagsState extends State<_Tags> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filter(String value) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _query = value);
  }

  Future<void> _delete(String tag) async {
    try {
      await widget.store.removeTag(tag);
    } catch (_) {
      if (mounted) notice(context, '未能删除标签，请重试');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('标签一览')),
    body: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Warm.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: _filter,
              decoration: InputDecoration(
                hintText: '搜索标签',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空搜索',
                        onPressed: () {
                          _search.clear();
                          _filter('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: widget.store,
                builder: (_, _) {
                  final all = widget.store.tags;
                  final keyword = _query.trim().toLowerCase();
                  final tags = keyword.isEmpty
                      ? all
                      : all
                            .where((tag) => tag.toLowerCase().contains(keyword))
                            .toList();
                  if (tags.isEmpty) {
                    return Center(
                      child: Text(
                        all.isEmpty ? '暂无标签' : '没有匹配的标签',
                        style: const TextStyle(color: Warm.muted, fontSize: 16),
                      ),
                    );
                  }
                  return ListView.separated(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.only(top: 18, bottom: 24),
                    itemCount: tags.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      if (i == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 6,
                          children: [
                            Text(
                              keyword.isEmpty
                                  ? '全部标签（${all.length}）'
                                  : '搜索结果（${tags.length}）',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Text(
                              '删除后，所有创作者档案都会移除该标签。',
                              style: TextStyle(
                                fontSize: 13,
                                color: Warm.muted,
                                height: 1.5,
                              ),
                            ),
                          ],
                        );
                      }
                      final tag = tags[i - 1];
                      return Card(
                        key: ValueKey(tag),
                        shape: Warm.cardShape,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Warm.inset,
                            vertical: 5,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ArchivePill(tag),
                                ),
                              ),
                              IconButton(
                                tooltip: '删除 $tag',
                                onPressed: () => _delete(tag),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Warm.danger,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
