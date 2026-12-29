import 'package:flutter/material.dart';

import 'model.dart';
import 'theme.dart';

/// 编辑过程中只修改当前草稿。标签池由档案保存事务统一更新。
class TagPicker extends StatefulWidget {
  const TagPicker({
    super.key,
    required this.pool,
    required this.selected,
    required this.onChanged,
  });

  final List<String> pool;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  State<TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends State<TagPicker> {
  final _query = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add(String value) {
    final tag = value.trim();
    if (!validTag(tag) || widget.selected.contains(tag)) return;
    widget.onChanged([...widget.selected, tag]);
    _query.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (widget.selected.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final tag in widget.selected)
                InputChip(
                  key: ValueKey(tag),
                  label: Text(
                    tag,
                    softWrap: true,
                    overflow: TextOverflow.visible,
                  ),
                  shape: const StadiumBorder(),
                  side: BorderSide.none,
                  backgroundColor: Warm.tint,
                  labelStyle: const TextStyle(
                    color: Warm.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.normal,
                  ),
                  deleteButtonTooltipMessage: '移除 $tag',
                  deleteIcon: const Icon(Icons.close_rounded, size: 17),
                  deleteIconColor: const Color(0xffaba5a2),
                  onDeleted: () =>
                      widget.onChanged([...widget.selected]..remove(tag)),
                ),
            ],
          ),
        ListenableBuilder(
          listenable: Listenable.merge([_query, _focus]),
          builder: (context, _) {
            final text = _query.text.trim();
            final keyword = text.toLowerCase();
            final valid = validTag(text);
            final selected = widget.selected.toSet();
            final canCreate =
                valid &&
                !selected.contains(text) &&
                !widget.pool.contains(text);
            final matches = _focus.hasFocus || keyword.isNotEmpty
                ? widget.pool.where(
                    (tag) =>
                        !selected.contains(tag) &&
                        tag.toLowerCase().contains(keyword),
                  )
                : const <String>[];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  focusNode: _focus,
                  controller: _query,
                  textInputAction: TextInputAction.done,
                  scrollPadding: const EdgeInsets.only(bottom: 176),
                  decoration: InputDecoration(
                    hintText: '搜索或新建标签',
                    errorText: text.isNotEmpty && !valid ? '标签最多 10 个字符' : null,
                    suffixIcon: canCreate
                        ? TextButton.icon(
                            onPressed: () => _add(text),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('创建'),
                          )
                        : text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空搜索',
                            onPressed: _query.clear,
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                  ),
                  onSubmitted: _add,
                ),
                if (matches.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 152),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 8),
                      primary: false,
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final tag in matches)
                            ActionChip(
                              shape: const StadiumBorder(),
                              labelStyle: const TextStyle(
                                fontWeight: FontWeight.normal,
                              ),
                              side: const BorderSide(color: Warm.line),
                              backgroundColor: Warm.surface,
                              label: Text(
                                tag,
                                softWrap: true,
                                overflow: TextOverflow.visible,
                              ),
                              onPressed: () => _add(tag),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
