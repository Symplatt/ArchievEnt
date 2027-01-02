import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'model.dart';

class ArchiveStore extends ChangeNotifier {
  static const _channel = MethodChannel('cn.symplatt.archievent/archive');
  ArchiveData _data = const ArchiveData([], []);
  String _directory = '';
  bool _previous = false;
  bool get hasPrevious => _previous;
  Watch get lastWatch => _data.lastWatch ?? Watch.later;
  bool get hasData =>
      _data.entries.isNotEmpty ||
      _data.tags.isNotEmpty ||
      _data.lastWatch != null;
  List<String> get tags => List.unmodifiable(_data.tags);
  List<Entry> get ongoing => _data.entries
      .where((e) => e.kind.isWork && e.status == Watch.watching)
      .toList();
  List<Entry> ofKind(Kind kind) =>
      _data.entries.where((e) => e.kind == kind).toList();

  List<String> platformOptions(Kind kind) {
    final options = <String, String>{};
    void add(String value) {
      final text = value.trim();
      if (text.isEmpty) return;
      // 网址的路径与查询参数可能区分大小写。
      final key = isWebLink(text) ? text : text.toLowerCase();
      options.putIfAbsent(key, () => text);
    }

    for (final entry in _data.entries) {
      if (kind.isCreator && entry.kind.isCreator) {
        for (final profile in entry.profiles) {
          add(profile.platform);
        }
      } else if (kind.hasChannel && entry.kind == kind) {
        add(entry.channel);
      }
    }
    return options.values.toList();
  }

  Entry? find(String id) => _data.entries.where((e) => e.id == id).firstOrNull;
  Entry _collection(String id) =>
      _data.entries.firstWhere((e) => e.id == id && e.kind == Kind.collection);

  Future<void> load() async {
    final result = (await _channel.invokeMapMethod<String, dynamic>('load'))!;
    _data = ArchiveData.decode(result['data'] as String);
    _directory = result['directory'] as String;
    _previous = result['previous'] as bool;
    notifyListeners();
  }

  // 连续调整剧情或滑动删除时，下一次修改基于上次成功写入的结果。
  Future<void> _pending = Future.value();
  Future<void> _change(ArchiveData Function(ArchiveData) change) {
    final op = _pending.then((_) async {
      final next = change(_data);
      final old = {for (final e in _data.entries) e.id: e};
      final updates = <Entry>[];
      final obsolete = _data.images.toSet().difference(next.images.toSet());
      for (final e in next.entries) {
        if (!identical(old.remove(e.id), e)) updates.add(e);
      }
      await _channel.invokeMethod<void>('write', {
        'changes': jsonEncode(updates),
        if (next.lastWatch != _data.lastWatch)
          'lastWatch': next.lastWatch?.name,
        'remove': old.keys.toList(),
        if (!identical(_data.tags, next.tags)) 'tags': next.tags,
        'obsolete': obsolete.toList(),
      });
      _data = next;
      notifyListeners();
    });
    _pending = op.catchError((Object error) {
      debugPrint('ArchievEnt write failed: ${error.runtimeType}');
    });
    return op;
  }

  Future<void> save(Entry entry) => _change((data) => data.put(entry));
  Future<void> remove(String id) => _change(
    (data) => ArchiveData(
      data.entries.where((e) => e.id != id).toList(),
      data.tags,
      lastWatch: data.lastWatch,
    ),
  );
  Future<void> removeTag(String tag) => _change((data) => data.withoutTag(tag));

  Future<void> renameGame(String id, String name) => _change((data) {
    final game = data.entries.firstWhere(
      (e) => e.id == id && (e.kind == Kind.game || e.kind == Kind.collection),
    );
    return data.put(game.copyWith(name: name));
  });
  Future<void> editStory(String id, String key, String name, String note) =>
      _stories(id, (list) {
        final index = list.indexWhere((s) => s.id == key);
        if (index >= 0) list[index] = Story(key, name, note: note);
      });
  Future<void> addStory(String id, String name, {String note = ''}) =>
      _stories(id, (list) => list.add(Story(newId(), name, note: note)));
  Future<void> removeStory(String id, String key) =>
      _stories(id, (list) => list.removeWhere((s) => s.id == key));
  Future<void> moveStory(String id, String key, String target, bool after) =>
      _stories(id, (list) {
        final from = list.indexWhere((s) => s.id == key);
        if (from < 0 || key == target) return;
        final item = list.removeAt(from);
        final to = list.indexWhere((s) => s.id == target);
        list.insert(to < 0 ? from : to + (after ? 1 : 0), item);
      });
  Future<void> _stories(String id, void Function(List<Story>) edit) =>
      _change((data) {
        final entry = _collection(id);
        final stories = entry.stories.toList();
        edit(stories);
        return data.put(entry.copyWith(stories: stories));
      });

  Future<String?> pickImage() => _channel.invokeMethod<String>('pickImage');
  File imageFile(String name) => File('$_directory/$name');
  Future<void> openLink(String text) {
    if (!isWebLink(text)) throw const FormatException('网址无效');
    return _channel.invokeMethod<void>('openLink', text.trim());
  }

  Future<bool> export({bool previous = false}) async {
    await _pending;
    return await _channel.invokeMethod<bool>('export', previous) ?? false;
  }

  Future<ArchiveData?> previewImport() async {
    await _pending;
    final text = await _channel.invokeMethod<String>('import');
    if (text == null) return null;
    return ArchiveData.decode(text);
  }

  Future<void> discardImport() => _channel.invokeMethod<void>('discard');
  Future<void> restore(ArchiveData next) async {
    await _pending;
    _previous = (await _channel.invokeMethod<bool>('restore'))!;
    _data = next;
    notifyListeners();
  }
}
