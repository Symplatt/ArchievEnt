import 'dart:io';

import 'package:flutter/material.dart';

import 'editor.dart';
import 'home.dart' show categoryGlyph;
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
        void edit() => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                EditorPage(store: store, kind: entry.kind, initial: entry),
          ),
        );
        return Scaffold(
          appBar: AppBar(
            title: Text(
              '${entry.kind.label}详情',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (entry.kind == Kind.game)
                TextButton(onPressed: edit, child: const Text('编辑'))
              else
                IconButton(
                  tooltip: '编辑',
                  onPressed: edit,
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Warm.page, 16, Warm.page, 24),
              child: SelectionArea(
                child: DefaultTextStyle.merge(
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    color: Warm.ink,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: entry.kind == Kind.fanart ? 16 : 24,
                    children: [
                      if (entry.kind == Kind.fanart)
                        ..._fanart(context, entry)
                      else ...[
                        _overview(context, entry),
                        ?_facts(context, entry),
                        if (entry.description.isNotEmpty)
                          _section(
                            '简介',
                            Text(
                              entry.description,
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.75,
                              ),
                            ),
                          ),
                        if (entry.profiles.isNotEmpty)
                          _section('平台', _platforms(context, entry)),
                        if (entry.image.isNotEmpty)
                          _section(
                            '代表作',
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _Artwork(
                                file: store.imageFile(entry.image),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _fanart(BuildContext context, Entry entry) {
    const label = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Warm.muted,
    );
    Widget field(String name, Widget value) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(name, style: label),
        value,
      ],
    );

    Widget panel(Widget child) => Card(
      child: Padding(
        padding: const EdgeInsets.all(Warm.inset),
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 16, height: 1.5, color: Warm.ink),
          child: child,
        ),
      ),
    );

    return [
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            _fanartHeader(entry),
            if (entry.progress.isNotEmpty || entry.description.isNotEmpty)
              const Divider(),
            if (entry.progress.isNotEmpty) field('观看进度', Text(entry.progress)),
            if (entry.description.isNotEmpty)
              field('简介', Text(entry.description)),
          ],
        ),
      ),
      if (entry.profiles.isNotEmpty)
        panel(
          field(
            '平台',
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, profile) in entry.profiles.indexed) ...[
                  if (index > 0) const Divider(),
                  if (profile.url.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(profile.name),
                    )
                  else
                    _link(context, profile.url, platform: profile.name),
                ],
              ],
            ),
          ),
        ),
    ];
  }

  Widget _fanartHeader(Entry entry) {
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          entry.name,
          style: const TextStyle(
            fontSize: 26,
            height: 1.3,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (entry.tags.isNotEmpty) TagList(entry.tags),
      ],
    );
    if (entry.image.isEmpty) return identity;
    final artwork = _Artwork(file: store.imageFile(entry.image));
    return LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth * .38).clamp(0.0, 160.0);
        // 作者名一行不足六个汉字时，改为上下排布。
        if (box.maxWidth - width - 16 <
            MediaQuery.textScalerOf(context).scale(26) * 6) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [identity, artwork],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            SizedBox(width: width, child: artwork),
            Expanded(child: identity),
          ],
        );
      },
    );
  }

  Widget _overview(BuildContext context, Entry entry) {
    final title = Text(
      entry.name,
      style: const TextStyle(
        fontSize: 28,
        height: 1.32,
        fontWeight: FontWeight.w700,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Row(
          spacing: 16,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  if (entry.kind == Kind.game)
                    SelectionContainer.disabled(
                      child: GestureDetector(
                        onLongPress: () => renameGame(context, store, entry),
                        child: title,
                      ),
                    )
                  else
                    title,
                  if (entry.status != null || entry.author.isNotEmpty)
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (entry.status != null)
                          ArchivePill(entry.status!.label, active: true),
                        if (entry.author.isNotEmpty)
                          Text(
                            entry.author,
                            semanticsLabel: '作者 ${entry.author}',
                            style: const TextStyle(
                              color: Warm.muted,
                              fontSize: 16,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            categoryGlyph(entry.kind, 56),
          ],
        ),
        if (entry.tags.isNotEmpty) TagList(entry.tags),
      ],
    );
  }

  Widget? _facts(BuildContext context, Entry entry) {
    final fields = [
      if (entry.channel.isNotEmpty)
        (entry.kind.channelLabel, _link(context, entry.channel)),
      if (entry.completedAt != null)
        ('看完时间', Text(_formatDate(entry.completedAt!))),
      if (entry.progress.isNotEmpty) ('观看进度', Text(entry.progress)),
      if (entry.masterpiece.isNotEmpty) ('代表作', Text(entry.masterpiece)),
    ];
    if (fields.isEmpty) return null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Warm.inset,
          vertical: 6,
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(fontSize: 16, height: 1.5, color: Warm.ink),
          child: LayoutBuilder(
            builder: (context, box) {
              final labelWidth =
                  MediaQuery.textScalerOf(context).scale(14) * 4 + 4;
              final stacked = box.maxWidth < labelWidth * 3.5;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, field) in fields.indexed) ...[
                    if (index > 0) const Divider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Flex(
                        direction: stacked ? Axis.vertical : Axis.horizontal,
                        crossAxisAlignment: stacked
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        spacing: stacked ? 4 : 16,
                        children: [
                          SizedBox(
                            width: stacked ? null : labelWidth,
                            child: Text(
                              field.$1,
                              style: const TextStyle(
                                color: Warm.muted,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          if (stacked) field.$2 else Expanded(child: field.$2),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _section(String label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      child,
    ],
  );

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

  Widget _link(BuildContext context, String value, {String platform = ''}) {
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
                child: platform.isEmpty
                    ? Text(value, style: const TextStyle(color: Warm.accent))
                    : Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(platform),
                            Text(
                              value,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Warm.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _image(int maxSide, {Alignment alignment = Alignment.center}) {
    return Image(
      image: ResizeImage(
        FileImage(file),
        width: maxSide,
        height: maxSide,
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.contain,
      alignment: alignment,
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
          constraints: const BoxConstraints(
            minWidth: 48,
            minHeight: 80,
            maxHeight: 340,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _image(1200, alignment: Alignment.centerLeft),
          ),
        ),
      ),
    );
  }
}
