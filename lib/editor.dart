import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home.dart' show categoryGlyph;
import 'model.dart';
import 'store.dart';
import 'swipe.dart';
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
  late Watch _status = _initial.status ?? widget.store.lastWatch;
  late String _channel = _initial.channel;
  late final _options = widget.store.platformOptions(_kind);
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
          actionsPadding: const EdgeInsets.only(right: Warm.page),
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
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(72, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 24,
                  children: [
                    _identity(),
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
                    _section(
                      '简介',
                      TextFormField(
                        initialValue: _description,
                        decoration: InputDecoration(
                          hintText: _kind.isCreator ? '填写创作者简介' : '填写作品简介',
                        ),
                        minLines: 3,
                        maxLines: null,
                        onChanged: (s) => _description = s,
                      ),
                    ),
                    if (_kind.isWork) _section('状态', _statusButtons()),
                    if (_kind.hasChannel)
                      _section(
                        _kind.channelLabel,
                        _PlatformField(
                          initial: _channel,
                          options: _options,
                          hint: '平台名称或网址',
                          onChanged: (s) => _channel = s,
                        ),
                      ),
                    if (_kind.isCreator) ...[
                      _section(
                        '观看进度',
                        TextFormField(
                          initialValue: _progress,
                          decoration: const InputDecoration(hintText: '记录当前进度'),
                          minLines: 1,
                          maxLines: null,
                          maxLength: 100,
                          onChanged: (s) => _progress = s,
                        ),
                      ),
                      _section(
                        '代表作',
                        _kind.hasImage
                            ? _imagePicker()
                            : TextFormField(
                                initialValue: _masterpiece,
                                decoration: const InputDecoration(
                                  hintText: '作品名称',
                                ),
                                onChanged: (s) => _masterpiece = s,
                              ),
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

  Widget _identity() {
    final label = _kind.isWork ? '${_kind.label}名称' : _kind.nameLabel;
    const line = UnderlineInputBorder(borderSide: BorderSide(color: Warm.line));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          autofocus: widget.initial == null,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          initialValue: _name,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            filled: false,
            labelText: '$label（必填）',
            labelStyle: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hintText: '输入${_kind.nameLabel}',
            hintStyle: const TextStyle(
              fontSize: 22,
              color: Warm.muted,
              fontWeight: FontWeight.w600,
            ),
            contentPadding: const EdgeInsets.only(top: 8, bottom: 12),
            enabledBorder: line,
            border: line,
            focusedBorder: line.copyWith(
              borderSide: const BorderSide(color: Warm.accent, width: 2),
            ),
            suffixIcon: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: categoryGlyph(_kind, 44),
            ),
          ),
          textInputAction: TextInputAction.next,
          onChanged: (s) => _name = s,
          validator: (s) =>
              (s ?? '').trim().isEmpty ? '请填写${_kind.nameLabel}' : null,
        ),
        if (_kind.hasAuthor) ...[
          const SizedBox(height: 16),
          TextFormField(
            initialValue: _author,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.person_outline_rounded, size: 21),
              labelText: '作者',
            ),
            textInputAction: TextInputAction.next,
            onChanged: (s) => _author = s,
          ),
        ],
      ],
    );
  }

  Widget _section(String title, Widget? child, {Widget? action}) {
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
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ?action,
          ],
        ),
        ?child,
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
        final capacity = ((width + 8) / (minimum + 8)).floor();
        final count = capacity >= Watch.values.length
            ? Watch.values.length
            : capacity.clamp(1, 3);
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
                          ? Warm.tint
                          : Warm.surface,
                      foregroundColor: _status == value
                          ? Warm.onTint
                          : Warm.ink,
                      side: BorderSide(
                        color: _status == value ? Warm.accent : Warm.line,
                      ),
                    ),
                    onPressed: () => setState(() => _status = value),
                    child: Text(
                      value.label,
                      style: const TextStyle(fontWeight: FontWeight.normal),
                    ),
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
    if (_profiles.isEmpty) return _section('平台', null, action: add);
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
                          child: _PlatformField(
                            initial: draft.name,
                            options: _options,
                            label: '平台名称',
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
                      autovalidateMode: AutovalidateMode.onUnfocus,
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

class _PlatformField extends StatefulWidget {
  const _PlatformField({
    required this.initial,
    required this.options,
    required this.onChanged,
    this.label,
    this.hint,
  });

  final String initial;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String? label, hint;

  @override
  State<_PlatformField> createState() => _PlatformFieldState();
}

class _PlatformFieldState extends State<_PlatformField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: _controller,
    textInputAction: widget.label == null
        ? TextInputAction.done
        : TextInputAction.next,
    onChanged: widget.onChanged,
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint,
      suffixIcon: widget.options.isEmpty
          ? null
          : PopupMenuButton<String>(
              tooltip: '选择已有平台',
              icon: const Icon(Icons.expand_more_rounded, color: Warm.accent),
              position: PopupMenuPosition.under,
              color: Warm.surface,
              elevation: 0,
              shape: Warm.cardShape,
              onSelected: (text) {
                _controller.value = TextEditingValue(
                  text: text,
                  selection: TextSelection.collapsed(offset: text.length),
                );
                widget.onChanged(text);
              },
              itemBuilder: (_) => [
                for (final option in widget.options)
                  PopupMenuItem(value: option, child: Text(option)),
              ],
            ),
    ),
  );
}

typedef NameEdit = ({String name, String note});

Future<void> renameGame(
  BuildContext context,
  ArchiveStore store,
  Entry game, {
  Story? story,
}) async {
  final initial = (name: story?.name ?? game.name, note: story?.note ?? '');
  final result = await showDialog<NameEdit>(
    context: context,
    builder: (_) => NameDialog(
      title: story == null ? '修改游戏名' : '编辑剧情',
      label: story == null ? '游戏名称' : '剧情名称',
      initial: initial.name,
      note: story?.note,
    ),
  );
  if (result == null || result == initial || !context.mounted) return;
  try {
    if (story == null) {
      await store.renameGame(game.id, result.name);
    } else {
      await store.editStory(game.id, story.id, result.name, result.note);
    }
  } catch (_) {
    if (context.mounted) notice(context, '未能保存更改，请重试');
  }
}

class NameDialog extends StatefulWidget {
  const NameDialog({
    super.key,
    required this.title,
    required this.label,
    this.initial = '',
    this.note,
  });
  final String title, label, initial;
  final String? note;
  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  late String _value = widget.initial;
  late String _note = widget.note ?? '';
  bool _error = false;
  void _submit() {
    if (_value.trim().isEmpty) {
      setState(() => _error = true);
      return;
    }
    Navigator.pop<NameEdit>(context, (name: _value.trim(), note: _note.trim()));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 12,
      children: [
        TextFormField(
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
          textInputAction: widget.note == null
              ? TextInputAction.done
              : TextInputAction.next,
          onFieldSubmitted: widget.note == null ? (_) => _submit() : null,
        ),
        if (widget.note != null)
          TextFormField(
            initialValue: widget.note,
            decoration: const InputDecoration(hintText: '备注（选填）'),
            minLines: 2,
            maxLines: 5,
            textInputAction: TextInputAction.newline,
            onChanged: (s) => _note = s,
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(onPressed: _submit, child: const Text('保存')),
    ],
  );
}
