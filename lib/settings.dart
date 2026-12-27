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
                    '管理三类创作者共用的标签',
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
                    'ArchievEnt  1.0.0',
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

class _Tags extends StatelessWidget {
  const _Tags({required this.store});
  final ArchiveStore store;
  Future<void> _delete(BuildContext context, String tag) async {
    try {
      await store.removeTag(tag);
    } catch (_) {
      if (context.mounted) notice(context, '未能删除标签，请重试');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('标签一览')),
    body: SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (_, _) {
          final tags = store.tags;
          if (tags.isEmpty) {
            return const Center(
              child: Text(
                '暂无标签',
                style: TextStyle(color: Warm.muted, fontSize: 16),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(Warm.page, 12, Warm.page, 24),
            itemCount: tags.length + 1,
            separatorBuilder: (_, i) =>
                i == 0 ? const SizedBox(height: 12) : const Divider(),
            itemBuilder: (_, i) {
              if (i == 0) {
                return const Text(
                  '删除后，所有创作者档案都会移除该标签。',
                  style: TextStyle(color: Warm.muted, height: 1.5),
                );
              }
              final tag = tags[i - 1];
              return Padding(
                key: ValueKey(tag),
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(tag, style: const TextStyle(fontSize: 16)),
                    ),
                    IconButton(
                      tooltip: '删除 $tag',
                      onPressed: () => _delete(context, tag),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Warm.danger,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );
}
