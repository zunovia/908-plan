// メモとフォルダのモデル（純 Dart）。端末内の Hive Map との相互変換は、知らない形・壊れた値で落ちない。

/// 保存形式の版。
const int notesSchemaVersion = 1;

/// タイトルの最大文字数（入力で止める）。
const int memoTitleMax = 80;

/// 本文の最大文字数（入力で止める）。
const int memoBodyMax = 10000;

/// フォルダ名の最大文字数（入力で止める）。
const int folderNameMax = 30;

/// メモ。[folderId] が null なら未分類。
class Memo {
  const Memo({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
    this.folderId,
  });

  final String id;
  final String title;
  final String body;

  /// null = 未分類。
  final String? folderId;
  final int createdAt;
  final int updatedAt;

  Memo copyWith({String? title, String? body, Object? folderId = _keep, int? updatedAt}) => Memo(
        id: id,
        title: title ?? this.title,
        body: body ?? this.body,
        folderId: identical(folderId, _keep) ? this.folderId : folderId as String?,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toMap() => {
        'v': notesSchemaVersion,
        'id': id,
        'title': title,
        'body': body,
        'folderId': folderId,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  /// 壊れた値なら null（一覧から外す。落とさない）。
  static Memo? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    final title = raw['title'];
    final body = raw['body'];
    final folder = raw['folderId'];
    final created = _int(raw['createdAt']);
    final updated = _int(raw['updatedAt']) ?? created;
    if (title != null && title is! String) return null;
    if (body != null && body is! String) return null;
    if (created == null || updated == null) return null;
    return Memo(
      id: id,
      title: (title as String?) ?? '',
      body: (body as String?) ?? '',
      folderId: (folder is String && folder.isNotEmpty) ? folder : null,
      createdAt: created,
      updatedAt: updated,
    );
  }

  /// タイトルも本文も空白だけか（保存しない）。
  bool get isBlank => title.trim().isEmpty && body.trim().isEmpty;
}

const Object _keep = Object();

/// フォルダ。[order] は作った順の連番（小さいほど先）。
class NoteFolder {
  const NoteFolder({required this.id, required this.name, required this.createdAt, required this.order});

  final String id;
  final String name;
  final int createdAt;
  final int order;

  NoteFolder copyWith({String? name}) =>
      NoteFolder(id: id, name: name ?? this.name, createdAt: createdAt, order: order);

  Map<String, Object?> toMap() => {
        'v': notesSchemaVersion,
        'id': id,
        'name': name,
        'createdAt': createdAt,
        'order': order,
      };

  static NoteFolder? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final created = _int(raw['createdAt']);
    if (id is! String || id.isEmpty || name is! String || name.trim().isEmpty || created == null) return null;
    return NoteFolder(id: id, name: name, createdAt: created, order: _int(raw['order']) ?? created);
  }
}

int? _int(Object? v) => v is int ? v : (v is num && v.isFinite ? v.toInt() : null);

/// 一覧の絞り込み。
class NoteFilter {
  const NoteFilter._(this.kind, this.folderId);

  /// すべて。
  static const NoteFilter all = NoteFilter._(NoteFilterKind.all, null);

  /// 未分類。
  static const NoteFilter uncategorized = NoteFilter._(NoteFilterKind.uncategorized, null);

  /// 特定のフォルダ。
  const NoteFilter.folder(String id) : this._(NoteFilterKind.folder, id);

  final NoteFilterKind kind;
  final String? folderId;

  @override
  bool operator ==(Object other) => other is NoteFilter && other.kind == kind && other.folderId == folderId;

  @override
  int get hashCode => Object.hash(kind, folderId);
}

enum NoteFilterKind { all, uncategorized, folder }
