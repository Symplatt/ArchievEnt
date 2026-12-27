import 'dart:io';

import 'package:flutter/material.dart';

import 'editor.dart';
import 'model.dart';
import 'store.dart';
import 'theme.dart';

class DetailPage extends StatelessWidget {
  const DetailPage({super.key, required this.store, required this.id});

  final ArchiveStore store;
  final String id;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final entry = store.find(id);
        if (entry == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('档案不存在')),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(
              '${entry.kind.label}详情',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: '编辑',
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => EditorPage(
                      store: store,
                      kind: entry.kind,
                      initial: entry,
                    ),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Warm.page, 16, Warm.page, 24),
              child: SelectionArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    _overview(entry),
                    if (entry.description.isNotEmpty)
                      _section(
                        '简介',
                        Text(
                          entry.description,
                          style: const TextStyle(fontSize: 16, height: 1.75),
                        ),
                      ),
                    if (entry.channel.isNotEmpty)
                      _section(
                        entry.kind.channelLabel,
                        _link(context, entry.channel),
                      ),
                    if (entry.completedAt != null)
                      _section('看完时间', Text(_formatDate(entry.completedAt!))),
                    if (entry.profiles.isNotEmpty)
                      _section('平台', _platforms(context, entry)),
                    if (entry.progress.isNotEmpty)
                      _section('观看进度', Text(entry.progress)),
                    if (entry.masterpiece.isNotEmpty)
                      _section('代表作', Text(entry.masterpiece)),
                    if (entry.image.isNotEmpty)
                      _section(
                        '代表作',
                        _Artwork(file: store.imageFile(entry.image)),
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

  Widget _overview(Entry entry) {
    final info = [if (entry.status != null) entry.status!.label, ...entry.tags];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          entry.name,
          style: const TextStyle(
            fontSize: 26,
            height: 1.32,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (entry.author.isNotEmpty)
          Text(
            entry.author,
            semanticsLabel: '作者 ${entry.author}',
            style: const TextStyle(color: Warm.muted, fontSize: 16),
          ),
        if (info.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in info)
                DecoratedBox(
                  decoration: const ShapeDecoration(
                    color: Warm.tint,
                    shape: StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: Warm.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _section(String label, Widget child) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Warm.inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Warm.muted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            DefaultTextStyle.merge(
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: Warm.ink,
              ),
              child: child,
            ),
          ],
        ),
      ),
    );
  }

  Widget _platforms(BuildContext context, Entry entry) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final (index, profile) in entry.profiles.indexed) ...[
          if (index > 0) const Divider(),
          if (profile.name.isNotEmpty) Text(profile.name),
          if (profile.url.isNotEmpty) _link(context, profile.url),
        ],
      ],
    );
  }

  Widget _link(BuildContext context, String value) {
    if (!isWebLink(value)) return Text(value);
    return Semantics(
      link: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () async {
          try {
            await store.openLink(value);
          } catch (_) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(content: Text('无法打开链接，请检查网址或浏览器')));
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(value, style: const TextStyle(color: Warm.accent)),
              ),
              const Icon(
                Icons.open_in_new_rounded,
                size: 20,
                color: Warm.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.file});

  final File file;

  Widget _image(int maxSide) {
    return Image(
      image: ResizeImage(
        FileImage(file),
        width: maxSide,
        height: maxSide,
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.contain,
      semanticLabel: '代表作图片',
      errorBuilder: (_, _, _) => const Center(child: Text('无法显示图片')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '查看大图',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('代表作')),
              body: SafeArea(
                top: false,
                child: InteractiveViewer(
                  maxScale: 6,
                  child: SizedBox.expand(child: _image(4096)),
                ),
              ),
            ),
          ),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80, maxHeight: 340),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _image(1200),
          ),
        ),
      ),
    );
  }
}
