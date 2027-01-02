import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

enum Kind {
  anime('动画'),
  comic('漫画'),
  novel('小说'),
  fanfic('同人文'),
  fanart('同人图'),
  artist('画师作品'),
  game('游戏'),
  collection('游戏剧情'),
  movie('电影');

  const Kind(this.label);
  final String label;

  bool get isWork => hasChannel || this == movie;
  bool get hasChannel => this == anime || hasAuthor;
  bool get hasAuthor => this == comic || this == novel;
  bool get isCreator => this == fanfic || hasImage;
  bool get hasImage => this == fanart || this == artist;
  String get nameLabel => switch (this) {
    fanart || fanfic => '作者名',
    artist => '画师名称',
    game || collection => '游戏名称',
    _ => '名称',
  };
  String get channelLabel => this == anime ? '观看渠道' : '阅读渠道';
}

// 顺序和不能拆分的分组在这里维护。界面只处理每行的实际内容。
const _groups = [
  [Kind.anime],
  [Kind.comic],
  [Kind.novel],
  [Kind.fanfic, Kind.fanart],
  [Kind.artist],
  [Kind.game, Kind.collection],
  [Kind.movie],
];
const categoryColumns = 3;
List<List<Kind>> get categoryRows {
  final rows = <List<Kind>>[];
  for (final group in _groups) {
    if (rows.isEmpty || rows.last.length + group.length > categoryColumns) {
      rows.add([]);
    }
    rows.last.addAll(group);
  }
  return rows;
}

enum Watch {
  watching('在看'),
  following('追更'),
  done('已看'),
  later('待看'),
  paused('搁置'),
  dropped('放弃');

  const Watch(this.label);
  final String label;
}

final _random = Random.secure();
String newId() => List.generate(
  16,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
final _id = RegExp(r'^[0-9a-f]{32}$');
final _cover = RegExp(r'^[0-9a-f]{64}\.img$');
bool _singleLine(String s) => !s.contains(RegExp(r'[\n\r]'));
bool validTag(String text) {
  final value = text.trim();
  return value.isNotEmpty &&
      _singleLine(value) &&
      value.characters.length <= 10;
}

bool isWebLink(String text) {
  final url = Uri.tryParse(text.trim());
  return url != null &&
      (url.isScheme('https') || url.isScheme('http')) &&
      url.host.isNotEmpty;
}

typedef Json = Map<String, dynamic>;
void _require(bool condition) {
  if (!condition) throw const FormatException('档案格式不正确');
}

class Profile {
  const Profile(this.name, this.url);
  final String name, url;
  String get platform => name.trim().isNotEmpty
      ? name.trim()
      : Uri.tryParse(url.trim())?.host ?? '';
  Json toJson() => {'name': name, 'url': url};
  factory Profile.fromJson(Json data) =>
      Profile(data['name'] as String, data['url'] as String);
}

class Story {
  const Story(this.id, this.name, {this.note = ''});
  final String id, name, note;
  Json toJson() => {'id': id, 'name': name, if (note.isNotEmpty) 'note': note};
  factory Story.fromJson(Json data) => Story(
    data['id'] as String,
    data['name'] as String,
    note: data['note'] as String? ?? '',
  );
}

class Entry {
  const Entry({
    required this.id,
    required this.kind,
    required this.name,
    this.author = '',
    this.description = '',
    this.status,
    this.channel = '',
    this.completedAt,
    this.tags = const [],
    this.profiles = const [],
    this.progress = '',
    this.masterpiece = '',
    this.image = '',
    this.stories = const [],
  });
  final String id,
      name,
      author,
      description,
      channel,
      progress,
      masterpiece,
      image;
  final Kind kind;
  final Watch? status;
  final DateTime? completedAt;
  final List<String> tags;
  final List<Profile> profiles;
  final List<Story> stories;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return name.toLowerCase().contains(q) ||
        description.toLowerCase().contains(q);
  }

  Entry copyWith({
    String? name,
    DateTime? completedAt,
    List<String>? tags,
    List<Story>? stories,
  }) => Entry(
    id: id,
    kind: kind,
    name: name ?? this.name,
    author: author,
    description: description,
    status: status,
    channel: channel,
    completedAt: completedAt ?? this.completedAt,
    tags: tags ?? this.tags,
    profiles: profiles,
    progress: progress,
    masterpiece: masterpiece,
    image: image,
    stories: stories ?? this.stories,
  );

  Entry onSave(Entry? previous) {
    _require(previous == null || previous.kind == kind);
    if (!kind.isWork) return this;
    final finished = status == Watch.done && previous?.status != Watch.done;
    return copyWith(
      completedAt: finished ? DateTime.now() : previous?.completedAt,
    );
  }

  Json toJson() => {
    'id': id,
    'kind': kind.name,
    'name': name,
    if (kind != Kind.collection) 'description': description,
    if (kind.hasAuthor) 'author': author,
    if (kind.isWork) ...{
      'status': status!.name,
      if (kind.hasChannel) 'channel': channel,
      'completedAt': completedAt?.millisecondsSinceEpoch,
    },
    if (kind.isCreator) ...{
      'tags': tags,
      'profiles': profiles,
      'progress': progress,
      if (kind.hasImage) 'image': image else 'masterpiece': masterpiece,
    },
    if (kind == Kind.collection) 'stories': stories,
  };

  factory Entry.fromJson(Json data) {
    final kind = Kind.values.byName(data['kind'] as String);
    final stamp = data['completedAt'] as int?;
    final entry = Entry(
      id: data['id'] as String,
      kind: kind,
      name: data['name'] as String,
      description: kind == Kind.collection ? '' : data['description'] as String,
      author: kind.hasAuthor ? data['author'] as String : '',
      status: kind.isWork
          ? Watch.values.byName(data['status'] as String)
          : null,
      channel: kind.hasChannel ? data['channel'] as String : '',
      completedAt: stamp == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(stamp),
      tags: kind.isCreator ? List<String>.from(data['tags'] as List) : const [],
      profiles: kind.isCreator
          ? (data['profiles'] as List)
                .cast<Json>()
                .map(Profile.fromJson)
                .toList()
          : const [],
      progress: kind.isCreator ? data['progress'] as String : '',
      masterpiece: kind == Kind.fanfic ? data['masterpiece'] as String : '',
      image: kind.hasImage ? data['image'] as String : '',
      stories: kind == Kind.collection
          ? (data['stories'] as List).cast<Json>().map(Story.fromJson).toList()
          : const [],
    );
    _require(data.keys.toSet().containsAll(entry.toJson().keys));
    entry.validate();
    return entry;
  }

  void validate() {
    _require(_id.hasMatch(id) && name.trim().isNotEmpty && _singleLine(name));
    _require(
      kind.isWork == (status != null) && (kind.isWork || completedAt == null),
    );
    _require(status != Watch.done || completedAt != null);
    _require(
      _singleLine(author) && _singleLine(channel) && _singleLine(masterpiece),
    );
    _require(
      tags.toSet().length == tags.length &&
          tags.every((s) => validTag(s) && s == s.trim()),
    );
    _require(progress.characters.length <= 100);
    _require(image.isEmpty || _cover.hasMatch(image));
    for (final p in profiles) {
      _require(
        _singleLine(p.name) &&
            _singleLine(p.url) &&
            (p.url.isEmpty || isWebLink(p.url)) &&
            (p.name + p.url).trim().isNotEmpty,
      );
    }
    final ids = <String>{};
    for (final s in stories) {
      _require(
        _id.hasMatch(s.id) &&
            ids.add(s.id) &&
            s.name.trim().isNotEmpty &&
            _singleLine(s.name),
      );
    }
  }
}

class ArchiveData {
  const ArchiveData(this.entries, this.tags, {this.lastWatch});
  final Watch? lastWatch;
  final List<Entry> entries;
  final List<String> tags;
  Iterable<String> get images =>
      entries.map((e) => e.image).where((s) => s.isNotEmpty).toSet();

  factory ArchiveData.decode(String source) {
    final data = jsonDecode(source) as Json;
    _require(data['app'] == 'ArchievEnt' && data['schema'] == 1);
    final tags = List<String>.from(data['tags'] as List);
    final pool = tags.toSet();
    _require(
      pool.length == tags.length &&
          pool.every((s) => validTag(s) && s == s.trim()),
    );
    final entries = (data['entries'] as List)
        .cast<Json>()
        .map(Entry.fromJson)
        .toList();
    final ids = <String>{};
    for (final e in entries) {
      _require(ids.add(e.id) && pool.containsAll(e.tags));
    }
    return ArchiveData(
      entries,
      tags,
      lastWatch: data.containsKey('lastWatch')
          ? Watch.values.byName(data['lastWatch'] as String)
          : null,
    );
  }

  ArchiveData put(Entry entry) {
    final value = entry.onSave(
      entries.where((e) => e.id == entry.id).firstOrNull,
    );
    value.validate();
    final pool = {...tags, ...value.tags}.toList();
    final updated = entries.toList();
    final i = updated.indexWhere((e) => e.id == entry.id);
    if (i < 0) {
      updated.insert(0, value);
    } else {
      updated[i] = value;
    }
    return ArchiveData(
      updated,
      listEquals(tags, pool) ? tags : pool,
      lastWatch: value.status ?? lastWatch,
    );
  }

  ArchiveData withoutTag(String tag) => ArchiveData(
    [
      for (final e in entries)
        if (e.tags.contains(tag))
          e.copyWith(tags: e.tags.where((s) => s != tag).toList())
        else
          e,
    ],
    tags.where((s) => s != tag).toList(),
    lastWatch: lastWatch,
  );
}
