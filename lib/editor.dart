import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'model.dart';
import 'store.dart';
import 'tag_picker.dart';
import 'theme.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.store,
    required this.kind,
    this.initial,
  });

  final ArchiveStore store;
  final Kind kind;
  final Entry? initial;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

String _normalizeUrl(String value) {
  final text = value.trim();
  if (text.toLowerCase().startsWith('www.') && !text.contains(RegExp(r'\s'))) {
    return 'https://$text';
  }
  return text;
}

class _ProfileDraft {
  _ProfileDraft([Profile profile = const Profile('', '')])
    : name = profile.name,
      url = profile.url;

  String name;
  String url;

  Profile get value => Profile(name.trim(), _normalizeUrl(url));
}

class _EditorPageState extends State<EditorPage> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  Kind get _kind => widget.kind;
  late final _initial =
      widget.initial ?? Entry(id: newId(), kind: _kind, name: '');
  late String _name = _initial.name;
  late String _author = _initial.author;
  late String _description = _initial.description;
  late Watch _status = _initial.status ?? Watch.later;
  late String _channel = _initial.channel;
  late List<String> _tags = _initial.tags;
  late final _profiles = _initial.profiles.map(_ProfileDraft.new).toList();
  late String _progress = _initial.progress;
  late String _masterpiece = _initial.masterpiece;
  late String _image = _initial.image;

  Future<void> _save() async {
    if (_busy) return;
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !invalid.first.mounted) return;
        Scrollable.ensureVisible(
          invalid.first.context,
          duration: const Duration(milliseconds: 220),
          alignment: 0.25,
        );
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await widget.store.save(
        Entry(
          id: _initial.id,
          kind: _kind,
          name: _name.trim(),
          author: _author.trim(),
          description: _description.trim(),
          status: _kind.isWork ? _status : null,
          channel: _normalizeUrl(_channel),
          tags: _tags,
          profiles: _profiles
              .map((draft) => draft.value)
              .where(
                (profile) => profile.name.isNotEmpty || profile.url.isNotEmpty,
              )
              .toList(),
          progress: _progress.trim(),
          masterpiece: _masterpiece.trim(),
          image: _image,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showError('未能保存，填写的内容已保留，请重试');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickImage() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final result = await widget.store.pickImage();
      if (mounted && result != null) _image = result;
    } catch (_) {
      if (mounted) _showError('无法读取图片，请重新选择');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.initial == null ? '新增' : '编辑';
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            '$action${_kind.label}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              TextButton(
                onPressed: _save,
                style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                child: const Text(
                  '保存',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: AbsorbPointer(
            absorbing: _busy,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Warm.page, 16, Warm.page, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUnfocus,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 20,
                  children: [
                    TextFormField(
                      initialValue: _name,
                      decoration: InputDecoration(
                        labelText: '${_kind.nameLabel}（必填）',
                      ),
                      textInputAction: TextInputAction.next,
                      onChanged: (s) => _name = s,
                      validator: (s) => (s ?? '').trim().isEmpty
                          ? '请填写${_kind.nameLabel}'
                          : null,
                    ),
                    if (_kind.hasAuthor)
                      TextFormField(
                        initialValue: _author,
                        decoration: const InputDecoration(labelText: '作者'),
                        textInputAction: TextInputAction.next,
                        onChanged: (s) => _author = s,
                      ),
                    if (_kind.isCreator) ...[
                      _section(
                        '标签',
                        TagPicker(
                          pool: widget.store.tags,
                          selected: _tags,
                          onChanged: (tags) => setState(() => _tags = tags),
                        ),
                      ),
                      _platforms(),
                    ],
                    TextFormField(
                      initialValue: _description,
                      decoration: const InputDecoration(
                        labelText: '简介',
                        alignLabelWithHint: true,
                      ),
                      minLines: 4,
                      maxLines: null,
                      onChanged: (s) => _description = s,
                    ),
                    if (_kind.isWork) _section('状态', _statusButtons()),
                    if (_kind.hasChannel)
                      TextFormField(
                        initialValue: _channel,
                        decoration: InputDecoration(
                          labelText: _kind.channelLabel,
                          hintText: '平台名称或网址',
                        ),
                        onChanged: (s) => _channel = s,
                      ),
                    if (_kind.isCreator) ...[
                      TextFormField(
                        initialValue: _progress,
                        decoration: const InputDecoration(
                          labelText: '观看进度',
                          alignLabelWithHint: true,
                        ),
                        minLines: 1,
                        maxLines: null,
                        maxLength: 100,
                        onChanged: (s) => _progress = s,
                      ),
                      if (_kind.hasImage)
                        _section('代表作', _imagePicker())
                      else
                        TextFormField(
                          initialValue: _masterpiece,
                          decoration: const InputDecoration(labelText: '代表作名称'),
                          onChanged: (s) => _masterpiece = s,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, Widget child, {Widget? action}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ?action,
          ],
        ),
        child,
      ],
    );
  }

  Widget _statusButtons() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minimum = math.max(
          48.0,
          MediaQuery.textScalerOf(context).scale(14) * 2 + 16,
        );
        final width = constraints.maxWidth;
        final count = ((width + 8) / (minimum + 8)).floor().clamp(
          1,
          Watch.values.length,
        );
        final buttonWidth = (width - 8 * (count - 1)) / count;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in Watch.values)
              SizedBox(
                width: buttonWidth,
                child: Semantics(
                  selected: _status == value,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: _status == value
                          ? Warm.accent
                          : Warm.surface,
                      foregroundColor: _status == value
                          ? Warm.surface
                          : Warm.ink,
                      side: BorderSide(
                        color: _status == value ? Warm.accent : Warm.line,
                      ),
                    ),
                    onPressed: () => setState(() => _status = value),
                    child: Text(value.label),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _platforms() {
    final add = TextButton.icon(
      onPressed: () => setState(() => _profiles.add(_ProfileDraft())),
      icon: const Icon(Icons.add_rounded, size: 20),
      label: const Text('添加平台'),
      style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
    );
    if (_profiles.isEmpty) {
      return Align(alignment: Alignment.centerLeft, child: add);
    }
    return _section(
      '平台',
      action: add,
      Column(
        spacing: 12,
        children: [
          for (final draft in _profiles)
            Card(
              key: ObjectKey(draft),
              child: Padding(
                padding: const EdgeInsets.all(Warm.inset),
                child: Column(
                  spacing: 12,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: TextFormField(
                            initialValue: draft.name,
                            decoration: const InputDecoration(
                              labelText: '平台名称',
                            ),
                            textInputAction: TextInputAction.next,
                            onChanged: (s) => draft.name = s,
                          ),
                        ),
                        IconButton(
                          tooltip: '移除平台',
                          icon: const Icon(
                            Icons.remove_circle_outline_rounded,
                            color: Warm.muted,
                          ),
                          onPressed: () =>
                              setState(() => _profiles.remove(draft)),
                        ),
                      ],
                    ),
                    TextFormField(
                      initialValue: draft.url,
                      decoration: const InputDecoration(
                        labelText: '个人主页链接',
                        hintText: 'https://',
                        errorMaxLines: 2,
                      ),
                      keyboardType: TextInputType.url,
                      onChanged: (s) => draft.url = s,
                      validator: (s) {
                        final url = _normalizeUrl(s ?? '');
                        if (url.isEmpty ||
                            (isWebLink(url) && !url.contains(RegExp(r'\s')))) {
                          return null;
                        }
                        return '请填写 http:// 或 https:// 开头的网址';
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _imagePicker() {
    if (_image.isEmpty) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          backgroundColor: Warm.surface,
          minimumSize: const Size(0, 88),
          side: const BorderSide(color: Warm.line),
        ),
        onPressed: _pickImage,
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('选择图片'),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Image(
            image: ResizeImage(
              FileImage(widget.store.imageFile(_image)),
              width: 1200,
              height: 720,
              policy: ResizeImagePolicy.fit,
            ),
            width: double.infinity,
            height: 196,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Padding(
              padding: EdgeInsets.all(Warm.inset),
              child: Text('无法显示图片'),
            ),
          ),
          const Divider(),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: _pickImage,
                  child: const Text('更换图片'),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () => setState(() => _image = ''),
                  child: const Text(
                    '移除图片',
                    style: TextStyle(color: Warm.danger),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
