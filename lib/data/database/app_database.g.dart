// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $FoldersTable extends Folders with TableInfo<$FoldersTable, FolderRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FoldersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 80),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('folder'),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lockMeta = const VerificationMeta('lock');
  @override
  late final GeneratedColumn<int> lock = GeneratedColumn<int>(
    'lock',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    name,
    color,
    icon,
    kind,
    sortOrder,
    lock,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'folders';
  @override
  VerificationContext validateIntegrity(Insertable<FolderRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color')) {
      context.handle(_colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(_iconMeta, icon.isAcceptableOrUnknown(data['icon']!, _iconMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('lock')) {
      context.handle(_lockMeta, lock.isAcceptableOrUnknown(data['lock']!, _lockMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FolderRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FolderRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      color: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}color'])!,
      icon: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}icon'])!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}kind'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      lock: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}lock'])!,
    );
  }

  @override
  $FoldersTable createAlias(String alias) {
    return $FoldersTable(attachedDatabase, alias);
  }
}

class FolderRow extends DataClass implements Insertable<FolderRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String name;
  final int color;
  final String icon;
  final int kind;
  final int sortOrder;

  /// 0 = open, 1 = locked, 2 = locked and hidden. Notes inside follow it.
  final int lock;
  const FolderRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.name,
    required this.color,
    required this.icon,
    required this.kind,
    required this.sortOrder,
    required this.lock,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['name'] = Variable<String>(name);
    map['color'] = Variable<int>(color);
    map['icon'] = Variable<String>(icon);
    map['kind'] = Variable<int>(kind);
    map['sort_order'] = Variable<int>(sortOrder);
    map['lock'] = Variable<int>(lock);
    return map;
  }

  FoldersCompanion toCompanion(bool nullToAbsent) {
    return FoldersCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      name: Value(name),
      color: Value(color),
      icon: Value(icon),
      kind: Value(kind),
      sortOrder: Value(sortOrder),
      lock: Value(lock),
    );
  }

  factory FolderRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FolderRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<int>(json['color']),
      icon: serializer.fromJson<String>(json['icon']),
      kind: serializer.fromJson<int>(json['kind']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      lock: serializer.fromJson<int>(json['lock']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<int>(color),
      'icon': serializer.toJson<String>(icon),
      'kind': serializer.toJson<int>(kind),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'lock': serializer.toJson<int>(lock),
    };
  }

  FolderRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? name,
    int? color,
    String? icon,
    int? kind,
    int? sortOrder,
    int? lock,
  }) => FolderRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    name: name ?? this.name,
    color: color ?? this.color,
    icon: icon ?? this.icon,
    kind: kind ?? this.kind,
    sortOrder: sortOrder ?? this.sortOrder,
    lock: lock ?? this.lock,
  );
  FolderRow copyWithCompanion(FoldersCompanion data) {
    return FolderRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      icon: data.icon.present ? data.icon.value : this.icon,
      kind: data.kind.present ? data.kind.value : this.kind,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      lock: data.lock.present ? data.lock.value : this.lock,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FolderRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('icon: $icon, ')
          ..write('kind: $kind, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('lock: $lock')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, createdAt, updatedAt, deletedAt, rev, name, color, icon, kind, sortOrder, lock);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FolderRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.name == this.name &&
          other.color == this.color &&
          other.icon == this.icon &&
          other.kind == this.kind &&
          other.sortOrder == this.sortOrder &&
          other.lock == this.lock);
}

class FoldersCompanion extends UpdateCompanion<FolderRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> name;
  final Value<int> color;
  final Value<String> icon;
  final Value<int> kind;
  final Value<int> sortOrder;
  final Value<int> lock;
  final Value<int> rowid;
  const FoldersCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.icon = const Value.absent(),
    this.kind = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.lock = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FoldersCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String name,
    required int color,
    this.icon = const Value.absent(),
    this.kind = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.lock = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       name = Value(name),
       color = Value(color);
  static Insertable<FolderRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? name,
    Expression<int>? color,
    Expression<String>? icon,
    Expression<int>? kind,
    Expression<int>? sortOrder,
    Expression<int>? lock,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
      if (icon != null) 'icon': icon,
      if (kind != null) 'kind': kind,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (lock != null) 'lock': lock,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FoldersCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? name,
    Value<int>? color,
    Value<String>? icon,
    Value<int>? kind,
    Value<int>? sortOrder,
    Value<int>? lock,
    Value<int>? rowid,
  }) {
    return FoldersCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      name: name ?? this.name,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      kind: kind ?? this.kind,
      sortOrder: sortOrder ?? this.sortOrder,
      lock: lock ?? this.lock,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (lock.present) {
      map['lock'] = Variable<int>(lock.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FoldersCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('icon: $icon, ')
          ..write('kind: $kind, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('lock: $lock, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, TagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 40),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, createdAt, updatedAt, deletedAt, rev, name, color, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(Insertable<TagRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color')) {
      context.handle(_colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TagRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      color: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}color'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class TagRow extends DataClass implements Insertable<TagRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String name;
  final int color;
  final int sortOrder;
  const TagRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.name,
    required this.color,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['name'] = Variable<String>(name);
    map['color'] = Variable<int>(color);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      name: Value(name),
      color: Value(color),
      sortOrder: Value(sortOrder),
    );
  }

  factory TagRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TagRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<int>(json['color']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<int>(color),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  TagRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? name,
    int? color,
    int? sortOrder,
  }) => TagRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    name: name ?? this.name,
    color: color ?? this.color,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  TagRow copyWithCompanion(TagsCompanion data) {
    return TagRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TagRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, createdAt, updatedAt, deletedAt, rev, name, color, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TagRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.name == this.name &&
          other.color == this.color &&
          other.sortOrder == this.sortOrder);
}

class TagsCompanion extends UpdateCompanion<TagRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> name;
  final Value<int> color;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const TagsCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TagsCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String name,
    required int color,
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       name = Value(name),
       color = Value(color);
  static Insertable<TagRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? name,
    Expression<int>? color,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TagsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? name,
    Value<int>? color,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return TagsCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      name: name ?? this.name,
      color: color ?? this.color,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagsCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotesTable extends Notes with TableInfo<$NotesTable, NoteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _plainTextMeta = const VerificationMeta('plainText');
  @override
  late final GeneratedColumn<String> plainText = GeneratedColumn<String>(
    'plain_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta('folderId');
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagIdsMeta = const VerificationMeta('tagIds');
  @override
  late final GeneratedColumn<String> tagIds = GeneratedColumn<String>(
    'tag_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _tintMeta = const VerificationMeta('tint');
  @override
  late final GeneratedColumn<int> tint = GeneratedColumn<int>(
    'tint',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isPinnedMeta = const VerificationMeta('isPinned');
  @override
  late final GeneratedColumn<bool> isPinned = GeneratedColumn<bool>(
    'is_pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_pinned" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isFavoriteMeta = const VerificationMeta('isFavorite');
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
    'is_favorite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_favorite" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta('isArchived');
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_archived" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<int> source = GeneratedColumn<int>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _trashedAtMeta = const VerificationMeta('trashedAt');
  @override
  late final GeneratedColumn<DateTime> trashedAt = GeneratedColumn<DateTime>(
    'trashed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _codeLanguageMeta = const VerificationMeta('codeLanguage');
  @override
  late final GeneratedColumn<String> codeLanguage = GeneratedColumn<String>(
    'code_language',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fontSizeMeta = const VerificationMeta('fontSize');
  @override
  late final GeneratedColumn<double> fontSize = GeneratedColumn<double>(
    'font_size',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sourceCaptureIdMeta = const VerificationMeta('sourceCaptureId');
  @override
  late final GeneratedColumn<String> sourceCaptureId = GeneratedColumn<String>(
    'source_capture_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardStyleMeta = const VerificationMeta('cardStyle');
  @override
  late final GeneratedColumn<String> cardStyle = GeneratedColumn<String>(
    'card_style',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cardColorMeta = const VerificationMeta('cardColor');
  @override
  late final GeneratedColumn<int> cardColor = GeneratedColumn<int>(
    'card_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lockMeta = const VerificationMeta('lock');
  @override
  late final GeneratedColumn<int> lock = GeneratedColumn<int>(
    'lock',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _cipherMeta = const VerificationMeta('cipher');
  @override
  late final GeneratedColumn<String> cipher = GeneratedColumn<String>(
    'cipher',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remindAtMeta = const VerificationMeta('remindAt');
  @override
  late final GeneratedColumn<String> remindAt = GeneratedColumn<String>(
    'remind_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    title,
    body,
    plainText,
    folderId,
    tagIds,
    tint,
    isPinned,
    isFavorite,
    isArchived,
    source,
    trashedAt,
    kind,
    codeLanguage,
    fontSize,
    sortOrder,
    sourceCaptureId,
    cardStyle,
    cardColor,
    lock,
    cipher,
    remindAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(Insertable<NoteRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    }
    if (data.containsKey('plain_text')) {
      context.handle(_plainTextMeta, plainText.isAcceptableOrUnknown(data['plain_text']!, _plainTextMeta));
    }
    if (data.containsKey('folder_id')) {
      context.handle(_folderIdMeta, folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta));
    }
    if (data.containsKey('tag_ids')) {
      context.handle(_tagIdsMeta, tagIds.isAcceptableOrUnknown(data['tag_ids']!, _tagIdsMeta));
    }
    if (data.containsKey('tint')) {
      context.handle(_tintMeta, tint.isAcceptableOrUnknown(data['tint']!, _tintMeta));
    }
    if (data.containsKey('is_pinned')) {
      context.handle(_isPinnedMeta, isPinned.isAcceptableOrUnknown(data['is_pinned']!, _isPinnedMeta));
    }
    if (data.containsKey('is_favorite')) {
      context.handle(_isFavoriteMeta, isFavorite.isAcceptableOrUnknown(data['is_favorite']!, _isFavoriteMeta));
    }
    if (data.containsKey('is_archived')) {
      context.handle(_isArchivedMeta, isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta));
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta, source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    }
    if (data.containsKey('trashed_at')) {
      context.handle(_trashedAtMeta, trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    }
    if (data.containsKey('code_language')) {
      context.handle(_codeLanguageMeta, codeLanguage.isAcceptableOrUnknown(data['code_language']!, _codeLanguageMeta));
    }
    if (data.containsKey('font_size')) {
      context.handle(_fontSizeMeta, fontSize.isAcceptableOrUnknown(data['font_size']!, _fontSizeMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('source_capture_id')) {
      context.handle(
        _sourceCaptureIdMeta,
        sourceCaptureId.isAcceptableOrUnknown(data['source_capture_id']!, _sourceCaptureIdMeta),
      );
    }
    if (data.containsKey('card_style')) {
      context.handle(_cardStyleMeta, cardStyle.isAcceptableOrUnknown(data['card_style']!, _cardStyleMeta));
    }
    if (data.containsKey('card_color')) {
      context.handle(_cardColorMeta, cardColor.isAcceptableOrUnknown(data['card_color']!, _cardColorMeta));
    }
    if (data.containsKey('lock')) {
      context.handle(_lockMeta, lock.isAcceptableOrUnknown(data['lock']!, _lockMeta));
    }
    if (data.containsKey('cipher')) {
      context.handle(_cipherMeta, cipher.isAcceptableOrUnknown(data['cipher']!, _cipherMeta));
    }
    if (data.containsKey('remind_at')) {
      context.handle(_remindAtMeta, remindAt.isAcceptableOrUnknown(data['remind_at']!, _remindAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      plainText: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}plain_text'])!,
      folderId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}folder_id']),
      tagIds: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}tag_ids'])!,
      tint: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}tint'])!,
      isPinned: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_pinned'])!,
      isFavorite: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_favorite'])!,
      isArchived: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_archived'])!,
      source: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}source'])!,
      trashedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}trashed_at']),
      kind: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}kind'])!,
      codeLanguage: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}code_language']),
      fontSize: attachedDatabase.typeMapping.read(DriftSqlType.double, data['${effectivePrefix}font_size']),
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      sourceCaptureId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_capture_id'],
      ),
      cardStyle: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}card_style']),
      cardColor: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}card_color']),
      lock: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}lock'])!,
      cipher: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}cipher']),
      remindAt: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}remind_at']),
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class NoteRow extends DataClass implements Insertable<NoteRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String title;
  final String body;
  final String plainText;
  final String? folderId;

  /// JSON array of tag ids (kept on the row so sync stays row-level).
  final String tagIds;
  final int tint;
  final bool isPinned;
  final bool isFavorite;
  final bool isArchived;
  final int source;
  final DateTime? trashedAt;

  /// 0 = rich text, 1 = code.
  final int kind;
  final String? codeLanguage;

  /// Per-note editor font size (null = app default).
  final double? fontSize;

  /// Manual (drag) order; lower first. 0 = never reordered.
  final int sortOrder;
  final String? sourceCaptureId;

  /// Card edge style and colour chosen for this note; null = app default.
  final String? cardStyle;
  final int? cardColor;

  /// 0 = open, 1 = locked, 2 = locked and hidden.
  final int lock;

  /// Encrypted title, body and text of a locked note. While this is set,
  /// those three columns are empty.
  final String? cipher;

  /// Floating yyyy-MM-ddTHH:mm at which to be reminded of the note.
  final String? remindAt;
  const NoteRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.title,
    required this.body,
    required this.plainText,
    this.folderId,
    required this.tagIds,
    required this.tint,
    required this.isPinned,
    required this.isFavorite,
    required this.isArchived,
    required this.source,
    this.trashedAt,
    required this.kind,
    this.codeLanguage,
    this.fontSize,
    required this.sortOrder,
    this.sourceCaptureId,
    this.cardStyle,
    this.cardColor,
    required this.lock,
    this.cipher,
    this.remindAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    map['plain_text'] = Variable<String>(plainText);
    if (!nullToAbsent || folderId != null) {
      map['folder_id'] = Variable<String>(folderId);
    }
    map['tag_ids'] = Variable<String>(tagIds);
    map['tint'] = Variable<int>(tint);
    map['is_pinned'] = Variable<bool>(isPinned);
    map['is_favorite'] = Variable<bool>(isFavorite);
    map['is_archived'] = Variable<bool>(isArchived);
    map['source'] = Variable<int>(source);
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<DateTime>(trashedAt);
    }
    map['kind'] = Variable<int>(kind);
    if (!nullToAbsent || codeLanguage != null) {
      map['code_language'] = Variable<String>(codeLanguage);
    }
    if (!nullToAbsent || fontSize != null) {
      map['font_size'] = Variable<double>(fontSize);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    if (!nullToAbsent || sourceCaptureId != null) {
      map['source_capture_id'] = Variable<String>(sourceCaptureId);
    }
    if (!nullToAbsent || cardStyle != null) {
      map['card_style'] = Variable<String>(cardStyle);
    }
    if (!nullToAbsent || cardColor != null) {
      map['card_color'] = Variable<int>(cardColor);
    }
    map['lock'] = Variable<int>(lock);
    if (!nullToAbsent || cipher != null) {
      map['cipher'] = Variable<String>(cipher);
    }
    if (!nullToAbsent || remindAt != null) {
      map['remind_at'] = Variable<String>(remindAt);
    }
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      title: Value(title),
      body: Value(body),
      plainText: Value(plainText),
      folderId: folderId == null && nullToAbsent ? const Value.absent() : Value(folderId),
      tagIds: Value(tagIds),
      tint: Value(tint),
      isPinned: Value(isPinned),
      isFavorite: Value(isFavorite),
      isArchived: Value(isArchived),
      source: Value(source),
      trashedAt: trashedAt == null && nullToAbsent ? const Value.absent() : Value(trashedAt),
      kind: Value(kind),
      codeLanguage: codeLanguage == null && nullToAbsent ? const Value.absent() : Value(codeLanguage),
      fontSize: fontSize == null && nullToAbsent ? const Value.absent() : Value(fontSize),
      sortOrder: Value(sortOrder),
      sourceCaptureId: sourceCaptureId == null && nullToAbsent ? const Value.absent() : Value(sourceCaptureId),
      cardStyle: cardStyle == null && nullToAbsent ? const Value.absent() : Value(cardStyle),
      cardColor: cardColor == null && nullToAbsent ? const Value.absent() : Value(cardColor),
      lock: Value(lock),
      cipher: cipher == null && nullToAbsent ? const Value.absent() : Value(cipher),
      remindAt: remindAt == null && nullToAbsent ? const Value.absent() : Value(remindAt),
    );
  }

  factory NoteRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      plainText: serializer.fromJson<String>(json['plainText']),
      folderId: serializer.fromJson<String?>(json['folderId']),
      tagIds: serializer.fromJson<String>(json['tagIds']),
      tint: serializer.fromJson<int>(json['tint']),
      isPinned: serializer.fromJson<bool>(json['isPinned']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      source: serializer.fromJson<int>(json['source']),
      trashedAt: serializer.fromJson<DateTime?>(json['trashedAt']),
      kind: serializer.fromJson<int>(json['kind']),
      codeLanguage: serializer.fromJson<String?>(json['codeLanguage']),
      fontSize: serializer.fromJson<double?>(json['fontSize']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      sourceCaptureId: serializer.fromJson<String?>(json['sourceCaptureId']),
      cardStyle: serializer.fromJson<String?>(json['cardStyle']),
      cardColor: serializer.fromJson<int?>(json['cardColor']),
      lock: serializer.fromJson<int>(json['lock']),
      cipher: serializer.fromJson<String?>(json['cipher']),
      remindAt: serializer.fromJson<String?>(json['remindAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'plainText': serializer.toJson<String>(plainText),
      'folderId': serializer.toJson<String?>(folderId),
      'tagIds': serializer.toJson<String>(tagIds),
      'tint': serializer.toJson<int>(tint),
      'isPinned': serializer.toJson<bool>(isPinned),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'isArchived': serializer.toJson<bool>(isArchived),
      'source': serializer.toJson<int>(source),
      'trashedAt': serializer.toJson<DateTime?>(trashedAt),
      'kind': serializer.toJson<int>(kind),
      'codeLanguage': serializer.toJson<String?>(codeLanguage),
      'fontSize': serializer.toJson<double?>(fontSize),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'sourceCaptureId': serializer.toJson<String?>(sourceCaptureId),
      'cardStyle': serializer.toJson<String?>(cardStyle),
      'cardColor': serializer.toJson<int?>(cardColor),
      'lock': serializer.toJson<int>(lock),
      'cipher': serializer.toJson<String?>(cipher),
      'remindAt': serializer.toJson<String?>(remindAt),
    };
  }

  NoteRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? title,
    String? body,
    String? plainText,
    Value<String?> folderId = const Value.absent(),
    String? tagIds,
    int? tint,
    bool? isPinned,
    bool? isFavorite,
    bool? isArchived,
    int? source,
    Value<DateTime?> trashedAt = const Value.absent(),
    int? kind,
    Value<String?> codeLanguage = const Value.absent(),
    Value<double?> fontSize = const Value.absent(),
    int? sortOrder,
    Value<String?> sourceCaptureId = const Value.absent(),
    Value<String?> cardStyle = const Value.absent(),
    Value<int?> cardColor = const Value.absent(),
    int? lock,
    Value<String?> cipher = const Value.absent(),
    Value<String?> remindAt = const Value.absent(),
  }) => NoteRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    title: title ?? this.title,
    body: body ?? this.body,
    plainText: plainText ?? this.plainText,
    folderId: folderId.present ? folderId.value : this.folderId,
    tagIds: tagIds ?? this.tagIds,
    tint: tint ?? this.tint,
    isPinned: isPinned ?? this.isPinned,
    isFavorite: isFavorite ?? this.isFavorite,
    isArchived: isArchived ?? this.isArchived,
    source: source ?? this.source,
    trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
    kind: kind ?? this.kind,
    codeLanguage: codeLanguage.present ? codeLanguage.value : this.codeLanguage,
    fontSize: fontSize.present ? fontSize.value : this.fontSize,
    sortOrder: sortOrder ?? this.sortOrder,
    sourceCaptureId: sourceCaptureId.present ? sourceCaptureId.value : this.sourceCaptureId,
    cardStyle: cardStyle.present ? cardStyle.value : this.cardStyle,
    cardColor: cardColor.present ? cardColor.value : this.cardColor,
    lock: lock ?? this.lock,
    cipher: cipher.present ? cipher.value : this.cipher,
    remindAt: remindAt.present ? remindAt.value : this.remindAt,
  );
  NoteRow copyWithCompanion(NotesCompanion data) {
    return NoteRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      plainText: data.plainText.present ? data.plainText.value : this.plainText,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      tagIds: data.tagIds.present ? data.tagIds.value : this.tagIds,
      tint: data.tint.present ? data.tint.value : this.tint,
      isPinned: data.isPinned.present ? data.isPinned.value : this.isPinned,
      isFavorite: data.isFavorite.present ? data.isFavorite.value : this.isFavorite,
      isArchived: data.isArchived.present ? data.isArchived.value : this.isArchived,
      source: data.source.present ? data.source.value : this.source,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      kind: data.kind.present ? data.kind.value : this.kind,
      codeLanguage: data.codeLanguage.present ? data.codeLanguage.value : this.codeLanguage,
      fontSize: data.fontSize.present ? data.fontSize.value : this.fontSize,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      sourceCaptureId: data.sourceCaptureId.present ? data.sourceCaptureId.value : this.sourceCaptureId,
      cardStyle: data.cardStyle.present ? data.cardStyle.value : this.cardStyle,
      cardColor: data.cardColor.present ? data.cardColor.value : this.cardColor,
      lock: data.lock.present ? data.lock.value : this.lock,
      cipher: data.cipher.present ? data.cipher.value : this.cipher,
      remindAt: data.remindAt.present ? data.remindAt.value : this.remindAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('plainText: $plainText, ')
          ..write('folderId: $folderId, ')
          ..write('tagIds: $tagIds, ')
          ..write('tint: $tint, ')
          ..write('isPinned: $isPinned, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('isArchived: $isArchived, ')
          ..write('source: $source, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('kind: $kind, ')
          ..write('codeLanguage: $codeLanguage, ')
          ..write('fontSize: $fontSize, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('sourceCaptureId: $sourceCaptureId, ')
          ..write('cardStyle: $cardStyle, ')
          ..write('cardColor: $cardColor, ')
          ..write('lock: $lock, ')
          ..write('cipher: $cipher, ')
          ..write('remindAt: $remindAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    title,
    body,
    plainText,
    folderId,
    tagIds,
    tint,
    isPinned,
    isFavorite,
    isArchived,
    source,
    trashedAt,
    kind,
    codeLanguage,
    fontSize,
    sortOrder,
    sourceCaptureId,
    cardStyle,
    cardColor,
    lock,
    cipher,
    remindAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.title == this.title &&
          other.body == this.body &&
          other.plainText == this.plainText &&
          other.folderId == this.folderId &&
          other.tagIds == this.tagIds &&
          other.tint == this.tint &&
          other.isPinned == this.isPinned &&
          other.isFavorite == this.isFavorite &&
          other.isArchived == this.isArchived &&
          other.source == this.source &&
          other.trashedAt == this.trashedAt &&
          other.kind == this.kind &&
          other.codeLanguage == this.codeLanguage &&
          other.fontSize == this.fontSize &&
          other.sortOrder == this.sortOrder &&
          other.sourceCaptureId == this.sourceCaptureId &&
          other.cardStyle == this.cardStyle &&
          other.cardColor == this.cardColor &&
          other.lock == this.lock &&
          other.cipher == this.cipher &&
          other.remindAt == this.remindAt);
}

class NotesCompanion extends UpdateCompanion<NoteRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> title;
  final Value<String> body;
  final Value<String> plainText;
  final Value<String?> folderId;
  final Value<String> tagIds;
  final Value<int> tint;
  final Value<bool> isPinned;
  final Value<bool> isFavorite;
  final Value<bool> isArchived;
  final Value<int> source;
  final Value<DateTime?> trashedAt;
  final Value<int> kind;
  final Value<String?> codeLanguage;
  final Value<double?> fontSize;
  final Value<int> sortOrder;
  final Value<String?> sourceCaptureId;
  final Value<String?> cardStyle;
  final Value<int?> cardColor;
  final Value<int> lock;
  final Value<String?> cipher;
  final Value<String?> remindAt;
  final Value<int> rowid;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.plainText = const Value.absent(),
    this.folderId = const Value.absent(),
    this.tagIds = const Value.absent(),
    this.tint = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.source = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.kind = const Value.absent(),
    this.codeLanguage = const Value.absent(),
    this.fontSize = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.sourceCaptureId = const Value.absent(),
    this.cardStyle = const Value.absent(),
    this.cardColor = const Value.absent(),
    this.lock = const Value.absent(),
    this.cipher = const Value.absent(),
    this.remindAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotesCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.plainText = const Value.absent(),
    this.folderId = const Value.absent(),
    this.tagIds = const Value.absent(),
    this.tint = const Value.absent(),
    this.isPinned = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.source = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.kind = const Value.absent(),
    this.codeLanguage = const Value.absent(),
    this.fontSize = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.sourceCaptureId = const Value.absent(),
    this.cardStyle = const Value.absent(),
    this.cardColor = const Value.absent(),
    this.lock = const Value.absent(),
    this.cipher = const Value.absent(),
    this.remindAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<NoteRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? plainText,
    Expression<String>? folderId,
    Expression<String>? tagIds,
    Expression<int>? tint,
    Expression<bool>? isPinned,
    Expression<bool>? isFavorite,
    Expression<bool>? isArchived,
    Expression<int>? source,
    Expression<DateTime>? trashedAt,
    Expression<int>? kind,
    Expression<String>? codeLanguage,
    Expression<double>? fontSize,
    Expression<int>? sortOrder,
    Expression<String>? sourceCaptureId,
    Expression<String>? cardStyle,
    Expression<int>? cardColor,
    Expression<int>? lock,
    Expression<String>? cipher,
    Expression<String>? remindAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (plainText != null) 'plain_text': plainText,
      if (folderId != null) 'folder_id': folderId,
      if (tagIds != null) 'tag_ids': tagIds,
      if (tint != null) 'tint': tint,
      if (isPinned != null) 'is_pinned': isPinned,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (isArchived != null) 'is_archived': isArchived,
      if (source != null) 'source': source,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (kind != null) 'kind': kind,
      if (codeLanguage != null) 'code_language': codeLanguage,
      if (fontSize != null) 'font_size': fontSize,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (sourceCaptureId != null) 'source_capture_id': sourceCaptureId,
      if (cardStyle != null) 'card_style': cardStyle,
      if (cardColor != null) 'card_color': cardColor,
      if (lock != null) 'lock': lock,
      if (cipher != null) 'cipher': cipher,
      if (remindAt != null) 'remind_at': remindAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotesCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? title,
    Value<String>? body,
    Value<String>? plainText,
    Value<String?>? folderId,
    Value<String>? tagIds,
    Value<int>? tint,
    Value<bool>? isPinned,
    Value<bool>? isFavorite,
    Value<bool>? isArchived,
    Value<int>? source,
    Value<DateTime?>? trashedAt,
    Value<int>? kind,
    Value<String?>? codeLanguage,
    Value<double?>? fontSize,
    Value<int>? sortOrder,
    Value<String?>? sourceCaptureId,
    Value<String?>? cardStyle,
    Value<int?>? cardColor,
    Value<int>? lock,
    Value<String?>? cipher,
    Value<String?>? remindAt,
    Value<int>? rowid,
  }) {
    return NotesCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      title: title ?? this.title,
      body: body ?? this.body,
      plainText: plainText ?? this.plainText,
      folderId: folderId ?? this.folderId,
      tagIds: tagIds ?? this.tagIds,
      tint: tint ?? this.tint,
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      isArchived: isArchived ?? this.isArchived,
      source: source ?? this.source,
      trashedAt: trashedAt ?? this.trashedAt,
      kind: kind ?? this.kind,
      codeLanguage: codeLanguage ?? this.codeLanguage,
      fontSize: fontSize ?? this.fontSize,
      sortOrder: sortOrder ?? this.sortOrder,
      sourceCaptureId: sourceCaptureId ?? this.sourceCaptureId,
      cardStyle: cardStyle ?? this.cardStyle,
      cardColor: cardColor ?? this.cardColor,
      lock: lock ?? this.lock,
      cipher: cipher ?? this.cipher,
      remindAt: remindAt ?? this.remindAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (plainText.present) {
      map['plain_text'] = Variable<String>(plainText.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (tagIds.present) {
      map['tag_ids'] = Variable<String>(tagIds.value);
    }
    if (tint.present) {
      map['tint'] = Variable<int>(tint.value);
    }
    if (isPinned.present) {
      map['is_pinned'] = Variable<bool>(isPinned.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (source.present) {
      map['source'] = Variable<int>(source.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<DateTime>(trashedAt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (codeLanguage.present) {
      map['code_language'] = Variable<String>(codeLanguage.value);
    }
    if (fontSize.present) {
      map['font_size'] = Variable<double>(fontSize.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (sourceCaptureId.present) {
      map['source_capture_id'] = Variable<String>(sourceCaptureId.value);
    }
    if (cardStyle.present) {
      map['card_style'] = Variable<String>(cardStyle.value);
    }
    if (cardColor.present) {
      map['card_color'] = Variable<int>(cardColor.value);
    }
    if (lock.present) {
      map['lock'] = Variable<int>(lock.value);
    }
    if (cipher.present) {
      map['cipher'] = Variable<String>(cipher.value);
    }
    if (remindAt.present) {
      map['remind_at'] = Variable<String>(remindAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('plainText: $plainText, ')
          ..write('folderId: $folderId, ')
          ..write('tagIds: $tagIds, ')
          ..write('tint: $tint, ')
          ..write('isPinned: $isPinned, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('isArchived: $isArchived, ')
          ..write('source: $source, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('kind: $kind, ')
          ..write('codeLanguage: $codeLanguage, ')
          ..write('fontSize: $fontSize, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('sourceCaptureId: $sourceCaptureId, ')
          ..write('cardStyle: $cardStyle, ')
          ..write('cardColor: $cardColor, ')
          ..write('lock: $lock, ')
          ..write('cipher: $cipher, ')
          ..write('remindAt: $remindAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NoteRevisionsTable extends NoteRevisions with TableInfo<$NoteRevisionsTable, NoteRevisionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoteRevisionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _noteIdMeta = const VerificationMeta('noteId');
  @override
  late final GeneratedColumn<String> noteId = GeneratedColumn<String>(
    'note_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _plainTextMeta = const VerificationMeta('plainText');
  @override
  late final GeneratedColumn<String> plainText = GeneratedColumn<String>(
    'plain_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, noteId, title, body, plainText, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'note_revisions';
  @override
  VerificationContext validateIntegrity(Insertable<NoteRevisionRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('note_id')) {
      context.handle(_noteIdMeta, noteId.isAcceptableOrUnknown(data['note_id']!, _noteIdMeta));
    } else if (isInserting) {
      context.missing(_noteIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('plain_text')) {
      context.handle(_plainTextMeta, plainText.isAcceptableOrUnknown(data['plain_text']!, _plainTextMeta));
    } else if (isInserting) {
      context.missing(_plainTextMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteRevisionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteRevisionRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      noteId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}note_id'])!,
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      plainText: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}plain_text'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $NoteRevisionsTable createAlias(String alias) {
    return $NoteRevisionsTable(attachedDatabase, alias);
  }
}

class NoteRevisionRow extends DataClass implements Insertable<NoteRevisionRow> {
  final int id;
  final String noteId;
  final String title;
  final String body;
  final String plainText;
  final DateTime createdAt;
  const NoteRevisionRow({
    required this.id,
    required this.noteId,
    required this.title,
    required this.body,
    required this.plainText,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['note_id'] = Variable<String>(noteId);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    map['plain_text'] = Variable<String>(plainText);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  NoteRevisionsCompanion toCompanion(bool nullToAbsent) {
    return NoteRevisionsCompanion(
      id: Value(id),
      noteId: Value(noteId),
      title: Value(title),
      body: Value(body),
      plainText: Value(plainText),
      createdAt: Value(createdAt),
    );
  }

  factory NoteRevisionRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteRevisionRow(
      id: serializer.fromJson<int>(json['id']),
      noteId: serializer.fromJson<String>(json['noteId']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      plainText: serializer.fromJson<String>(json['plainText']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'noteId': serializer.toJson<String>(noteId),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'plainText': serializer.toJson<String>(plainText),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  NoteRevisionRow copyWith({
    int? id,
    String? noteId,
    String? title,
    String? body,
    String? plainText,
    DateTime? createdAt,
  }) => NoteRevisionRow(
    id: id ?? this.id,
    noteId: noteId ?? this.noteId,
    title: title ?? this.title,
    body: body ?? this.body,
    plainText: plainText ?? this.plainText,
    createdAt: createdAt ?? this.createdAt,
  );
  NoteRevisionRow copyWithCompanion(NoteRevisionsCompanion data) {
    return NoteRevisionRow(
      id: data.id.present ? data.id.value : this.id,
      noteId: data.noteId.present ? data.noteId.value : this.noteId,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      plainText: data.plainText.present ? data.plainText.value : this.plainText,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteRevisionRow(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('plainText: $plainText, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, noteId, title, body, plainText, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteRevisionRow &&
          other.id == this.id &&
          other.noteId == this.noteId &&
          other.title == this.title &&
          other.body == this.body &&
          other.plainText == this.plainText &&
          other.createdAt == this.createdAt);
}

class NoteRevisionsCompanion extends UpdateCompanion<NoteRevisionRow> {
  final Value<int> id;
  final Value<String> noteId;
  final Value<String> title;
  final Value<String> body;
  final Value<String> plainText;
  final Value<DateTime> createdAt;
  const NoteRevisionsCompanion({
    this.id = const Value.absent(),
    this.noteId = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.plainText = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  NoteRevisionsCompanion.insert({
    this.id = const Value.absent(),
    required String noteId,
    required String title,
    required String body,
    required String plainText,
    required DateTime createdAt,
  }) : noteId = Value(noteId),
       title = Value(title),
       body = Value(body),
       plainText = Value(plainText),
       createdAt = Value(createdAt);
  static Insertable<NoteRevisionRow> custom({
    Expression<int>? id,
    Expression<String>? noteId,
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? plainText,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (noteId != null) 'note_id': noteId,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (plainText != null) 'plain_text': plainText,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  NoteRevisionsCompanion copyWith({
    Value<int>? id,
    Value<String>? noteId,
    Value<String>? title,
    Value<String>? body,
    Value<String>? plainText,
    Value<DateTime>? createdAt,
  }) {
    return NoteRevisionsCompanion(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      title: title ?? this.title,
      body: body ?? this.body,
      plainText: plainText ?? this.plainText,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (noteId.present) {
      map['note_id'] = Variable<String>(noteId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (plainText.present) {
      map['plain_text'] = Variable<String>(plainText.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NoteRevisionsCompanion(')
          ..write('id: $id, ')
          ..write('noteId: $noteId, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('plainText: $plainText, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, TaskRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta('priority');
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dueDateMeta = const VerificationMeta('dueDate');
  @override
  late final GeneratedColumn<String> dueDate = GeneratedColumn<String>(
    'due_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueMinuteMeta = const VerificationMeta('dueMinute');
  @override
  late final GeneratedColumn<int> dueMinute = GeneratedColumn<int>(
    'due_minute',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reminderMinutesBeforeMeta = const VerificationMeta('reminderMinutesBefore');
  @override
  late final GeneratedColumn<int> reminderMinutesBefore = GeneratedColumn<int>(
    'reminder_minutes_before',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isDoneMeta = const VerificationMeta('isDone');
  @override
  late final GeneratedColumn<bool> isDone = GeneratedColumn<bool>(
    'is_done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_done" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta('completedAt');
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta('folderId');
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagIdsMeta = const VerificationMeta('tagIds');
  @override
  late final GeneratedColumn<String> tagIds = GeneratedColumn<String>(
    'tag_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta('parentId');
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _recurrenceMeta = const VerificationMeta('recurrence');
  @override
  late final GeneratedColumn<String> recurrence = GeneratedColumn<String>(
    'recurrence',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _plannedForMeta = const VerificationMeta('plannedFor');
  @override
  late final GeneratedColumn<String> plannedFor = GeneratedColumn<String>(
    'planned_for',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceCaptureIdMeta = const VerificationMeta('sourceCaptureId');
  @override
  late final GeneratedColumn<String> sourceCaptureId = GeneratedColumn<String>(
    'source_capture_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trashedAtMeta = const VerificationMeta('trashedAt');
  @override
  late final GeneratedColumn<DateTime> trashedAt = GeneratedColumn<DateTime>(
    'trashed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _urgencyMeta = const VerificationMeta('urgency');
  @override
  late final GeneratedColumn<int> urgency = GeneratedColumn<int>(
    'urgency',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _remindAtMeta = const VerificationMeta('remindAt');
  @override
  late final GeneratedColumn<String> remindAt = GeneratedColumn<String>(
    'remind_at',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isDeadlineMeta = const VerificationMeta('isDeadline');
  @override
  late final GeneratedColumn<bool> isDeadline = GeneratedColumn<bool>(
    'is_deadline',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_deadline" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _whenPhraseMeta = const VerificationMeta('whenPhrase');
  @override
  late final GeneratedColumn<String> whenPhrase = GeneratedColumn<String>(
    'when_phrase',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    title,
    notes,
    priority,
    dueDate,
    dueMinute,
    reminderMinutesBefore,
    isDone,
    completedAt,
    folderId,
    tagIds,
    parentId,
    sortOrder,
    recurrence,
    plannedFor,
    sourceCaptureId,
    trashedAt,
    urgency,
    kind,
    remindAt,
    isDeadline,
    whenPhrase,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(Insertable<TaskRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(_notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('priority')) {
      context.handle(_priorityMeta, priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta));
    }
    if (data.containsKey('due_date')) {
      context.handle(_dueDateMeta, dueDate.isAcceptableOrUnknown(data['due_date']!, _dueDateMeta));
    }
    if (data.containsKey('due_minute')) {
      context.handle(_dueMinuteMeta, dueMinute.isAcceptableOrUnknown(data['due_minute']!, _dueMinuteMeta));
    }
    if (data.containsKey('reminder_minutes_before')) {
      context.handle(
        _reminderMinutesBeforeMeta,
        reminderMinutesBefore.isAcceptableOrUnknown(data['reminder_minutes_before']!, _reminderMinutesBeforeMeta),
      );
    }
    if (data.containsKey('is_done')) {
      context.handle(_isDoneMeta, isDone.isAcceptableOrUnknown(data['is_done']!, _isDoneMeta));
    }
    if (data.containsKey('completed_at')) {
      context.handle(_completedAtMeta, completedAt.isAcceptableOrUnknown(data['completed_at']!, _completedAtMeta));
    }
    if (data.containsKey('folder_id')) {
      context.handle(_folderIdMeta, folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta));
    }
    if (data.containsKey('tag_ids')) {
      context.handle(_tagIdsMeta, tagIds.isAcceptableOrUnknown(data['tag_ids']!, _tagIdsMeta));
    }
    if (data.containsKey('parent_id')) {
      context.handle(_parentIdMeta, parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('recurrence')) {
      context.handle(_recurrenceMeta, recurrence.isAcceptableOrUnknown(data['recurrence']!, _recurrenceMeta));
    }
    if (data.containsKey('planned_for')) {
      context.handle(_plannedForMeta, plannedFor.isAcceptableOrUnknown(data['planned_for']!, _plannedForMeta));
    }
    if (data.containsKey('source_capture_id')) {
      context.handle(
        _sourceCaptureIdMeta,
        sourceCaptureId.isAcceptableOrUnknown(data['source_capture_id']!, _sourceCaptureIdMeta),
      );
    }
    if (data.containsKey('trashed_at')) {
      context.handle(_trashedAtMeta, trashedAt.isAcceptableOrUnknown(data['trashed_at']!, _trashedAtMeta));
    }
    if (data.containsKey('urgency')) {
      context.handle(_urgencyMeta, urgency.isAcceptableOrUnknown(data['urgency']!, _urgencyMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    }
    if (data.containsKey('remind_at')) {
      context.handle(_remindAtMeta, remindAt.isAcceptableOrUnknown(data['remind_at']!, _remindAtMeta));
    }
    if (data.containsKey('is_deadline')) {
      context.handle(_isDeadlineMeta, isDeadline.isAcceptableOrUnknown(data['is_deadline']!, _isDeadlineMeta));
    }
    if (data.containsKey('when_phrase')) {
      context.handle(_whenPhraseMeta, whenPhrase.isAcceptableOrUnknown(data['when_phrase']!, _whenPhraseMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TaskRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TaskRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      notes: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      priority: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}priority'])!,
      dueDate: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}due_date']),
      dueMinute: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}due_minute']),
      reminderMinutesBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_minutes_before'],
      ),
      isDone: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_done'])!,
      completedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}completed_at']),
      folderId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}folder_id']),
      tagIds: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}tag_ids'])!,
      parentId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}parent_id']),
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      recurrence: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}recurrence']),
      plannedFor: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}planned_for']),
      sourceCaptureId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_capture_id'],
      ),
      trashedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}trashed_at']),
      urgency: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}urgency'])!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}kind'])!,
      remindAt: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}remind_at']),
      isDeadline: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_deadline'])!,
      whenPhrase: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}when_phrase']),
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class TaskRow extends DataClass implements Insertable<TaskRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String title;
  final String notes;
  final int priority;

  /// Floating date key yyyy-MM-dd (sortable as text).
  final String? dueDate;
  final int? dueMinute;
  final int? reminderMinutesBefore;
  final bool isDone;
  final DateTime? completedAt;
  final String? folderId;
  final String tagIds;
  final String? parentId;
  final int sortOrder;

  /// Encoded [RecurrenceRule] JSON, null for one-off tasks.
  final String? recurrence;
  final String? plannedFor;
  final String? sourceCaptureId;
  final DateTime? trashedAt;
  final int urgency;

  /// 0 = task, 1 = event (takes place at its date; nothing to tick off).
  final int kind;

  /// Floating yyyy-MM-ddTHH:mm of a reminder asked for at its own time,
  /// apart from the due date ("due Thursday, remind me tomorrow at 8").
  final String? remindAt;

  /// The date is the latest day ("by Friday"), not the day itself.
  final bool isDeadline;

  /// The person's own words for the date, e.g. "بعد ٣ أيام".
  final String? whenPhrase;
  const TaskRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.title,
    required this.notes,
    required this.priority,
    this.dueDate,
    this.dueMinute,
    this.reminderMinutesBefore,
    required this.isDone,
    this.completedAt,
    this.folderId,
    required this.tagIds,
    this.parentId,
    required this.sortOrder,
    this.recurrence,
    this.plannedFor,
    this.sourceCaptureId,
    this.trashedAt,
    required this.urgency,
    required this.kind,
    this.remindAt,
    required this.isDeadline,
    this.whenPhrase,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['title'] = Variable<String>(title);
    map['notes'] = Variable<String>(notes);
    map['priority'] = Variable<int>(priority);
    if (!nullToAbsent || dueDate != null) {
      map['due_date'] = Variable<String>(dueDate);
    }
    if (!nullToAbsent || dueMinute != null) {
      map['due_minute'] = Variable<int>(dueMinute);
    }
    if (!nullToAbsent || reminderMinutesBefore != null) {
      map['reminder_minutes_before'] = Variable<int>(reminderMinutesBefore);
    }
    map['is_done'] = Variable<bool>(isDone);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    if (!nullToAbsent || folderId != null) {
      map['folder_id'] = Variable<String>(folderId);
    }
    map['tag_ids'] = Variable<String>(tagIds);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    if (!nullToAbsent || recurrence != null) {
      map['recurrence'] = Variable<String>(recurrence);
    }
    if (!nullToAbsent || plannedFor != null) {
      map['planned_for'] = Variable<String>(plannedFor);
    }
    if (!nullToAbsent || sourceCaptureId != null) {
      map['source_capture_id'] = Variable<String>(sourceCaptureId);
    }
    if (!nullToAbsent || trashedAt != null) {
      map['trashed_at'] = Variable<DateTime>(trashedAt);
    }
    map['urgency'] = Variable<int>(urgency);
    map['kind'] = Variable<int>(kind);
    if (!nullToAbsent || remindAt != null) {
      map['remind_at'] = Variable<String>(remindAt);
    }
    map['is_deadline'] = Variable<bool>(isDeadline);
    if (!nullToAbsent || whenPhrase != null) {
      map['when_phrase'] = Variable<String>(whenPhrase);
    }
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      title: Value(title),
      notes: Value(notes),
      priority: Value(priority),
      dueDate: dueDate == null && nullToAbsent ? const Value.absent() : Value(dueDate),
      dueMinute: dueMinute == null && nullToAbsent ? const Value.absent() : Value(dueMinute),
      reminderMinutesBefore: reminderMinutesBefore == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderMinutesBefore),
      isDone: Value(isDone),
      completedAt: completedAt == null && nullToAbsent ? const Value.absent() : Value(completedAt),
      folderId: folderId == null && nullToAbsent ? const Value.absent() : Value(folderId),
      tagIds: Value(tagIds),
      parentId: parentId == null && nullToAbsent ? const Value.absent() : Value(parentId),
      sortOrder: Value(sortOrder),
      recurrence: recurrence == null && nullToAbsent ? const Value.absent() : Value(recurrence),
      plannedFor: plannedFor == null && nullToAbsent ? const Value.absent() : Value(plannedFor),
      sourceCaptureId: sourceCaptureId == null && nullToAbsent ? const Value.absent() : Value(sourceCaptureId),
      trashedAt: trashedAt == null && nullToAbsent ? const Value.absent() : Value(trashedAt),
      urgency: Value(urgency),
      kind: Value(kind),
      remindAt: remindAt == null && nullToAbsent ? const Value.absent() : Value(remindAt),
      isDeadline: Value(isDeadline),
      whenPhrase: whenPhrase == null && nullToAbsent ? const Value.absent() : Value(whenPhrase),
    );
  }

  factory TaskRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TaskRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      title: serializer.fromJson<String>(json['title']),
      notes: serializer.fromJson<String>(json['notes']),
      priority: serializer.fromJson<int>(json['priority']),
      dueDate: serializer.fromJson<String?>(json['dueDate']),
      dueMinute: serializer.fromJson<int?>(json['dueMinute']),
      reminderMinutesBefore: serializer.fromJson<int?>(json['reminderMinutesBefore']),
      isDone: serializer.fromJson<bool>(json['isDone']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
      folderId: serializer.fromJson<String?>(json['folderId']),
      tagIds: serializer.fromJson<String>(json['tagIds']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      recurrence: serializer.fromJson<String?>(json['recurrence']),
      plannedFor: serializer.fromJson<String?>(json['plannedFor']),
      sourceCaptureId: serializer.fromJson<String?>(json['sourceCaptureId']),
      trashedAt: serializer.fromJson<DateTime?>(json['trashedAt']),
      urgency: serializer.fromJson<int>(json['urgency']),
      kind: serializer.fromJson<int>(json['kind']),
      remindAt: serializer.fromJson<String?>(json['remindAt']),
      isDeadline: serializer.fromJson<bool>(json['isDeadline']),
      whenPhrase: serializer.fromJson<String?>(json['whenPhrase']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'title': serializer.toJson<String>(title),
      'notes': serializer.toJson<String>(notes),
      'priority': serializer.toJson<int>(priority),
      'dueDate': serializer.toJson<String?>(dueDate),
      'dueMinute': serializer.toJson<int?>(dueMinute),
      'reminderMinutesBefore': serializer.toJson<int?>(reminderMinutesBefore),
      'isDone': serializer.toJson<bool>(isDone),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
      'folderId': serializer.toJson<String?>(folderId),
      'tagIds': serializer.toJson<String>(tagIds),
      'parentId': serializer.toJson<String?>(parentId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'recurrence': serializer.toJson<String?>(recurrence),
      'plannedFor': serializer.toJson<String?>(plannedFor),
      'sourceCaptureId': serializer.toJson<String?>(sourceCaptureId),
      'trashedAt': serializer.toJson<DateTime?>(trashedAt),
      'urgency': serializer.toJson<int>(urgency),
      'kind': serializer.toJson<int>(kind),
      'remindAt': serializer.toJson<String?>(remindAt),
      'isDeadline': serializer.toJson<bool>(isDeadline),
      'whenPhrase': serializer.toJson<String?>(whenPhrase),
    };
  }

  TaskRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? title,
    String? notes,
    int? priority,
    Value<String?> dueDate = const Value.absent(),
    Value<int?> dueMinute = const Value.absent(),
    Value<int?> reminderMinutesBefore = const Value.absent(),
    bool? isDone,
    Value<DateTime?> completedAt = const Value.absent(),
    Value<String?> folderId = const Value.absent(),
    String? tagIds,
    Value<String?> parentId = const Value.absent(),
    int? sortOrder,
    Value<String?> recurrence = const Value.absent(),
    Value<String?> plannedFor = const Value.absent(),
    Value<String?> sourceCaptureId = const Value.absent(),
    Value<DateTime?> trashedAt = const Value.absent(),
    int? urgency,
    int? kind,
    Value<String?> remindAt = const Value.absent(),
    bool? isDeadline,
    Value<String?> whenPhrase = const Value.absent(),
  }) => TaskRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    priority: priority ?? this.priority,
    dueDate: dueDate.present ? dueDate.value : this.dueDate,
    dueMinute: dueMinute.present ? dueMinute.value : this.dueMinute,
    reminderMinutesBefore: reminderMinutesBefore.present ? reminderMinutesBefore.value : this.reminderMinutesBefore,
    isDone: isDone ?? this.isDone,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    folderId: folderId.present ? folderId.value : this.folderId,
    tagIds: tagIds ?? this.tagIds,
    parentId: parentId.present ? parentId.value : this.parentId,
    sortOrder: sortOrder ?? this.sortOrder,
    recurrence: recurrence.present ? recurrence.value : this.recurrence,
    plannedFor: plannedFor.present ? plannedFor.value : this.plannedFor,
    sourceCaptureId: sourceCaptureId.present ? sourceCaptureId.value : this.sourceCaptureId,
    trashedAt: trashedAt.present ? trashedAt.value : this.trashedAt,
    urgency: urgency ?? this.urgency,
    kind: kind ?? this.kind,
    remindAt: remindAt.present ? remindAt.value : this.remindAt,
    isDeadline: isDeadline ?? this.isDeadline,
    whenPhrase: whenPhrase.present ? whenPhrase.value : this.whenPhrase,
  );
  TaskRow copyWithCompanion(TasksCompanion data) {
    return TaskRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      title: data.title.present ? data.title.value : this.title,
      notes: data.notes.present ? data.notes.value : this.notes,
      priority: data.priority.present ? data.priority.value : this.priority,
      dueDate: data.dueDate.present ? data.dueDate.value : this.dueDate,
      dueMinute: data.dueMinute.present ? data.dueMinute.value : this.dueMinute,
      reminderMinutesBefore: data.reminderMinutesBefore.present
          ? data.reminderMinutesBefore.value
          : this.reminderMinutesBefore,
      isDone: data.isDone.present ? data.isDone.value : this.isDone,
      completedAt: data.completedAt.present ? data.completedAt.value : this.completedAt,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      tagIds: data.tagIds.present ? data.tagIds.value : this.tagIds,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      recurrence: data.recurrence.present ? data.recurrence.value : this.recurrence,
      plannedFor: data.plannedFor.present ? data.plannedFor.value : this.plannedFor,
      sourceCaptureId: data.sourceCaptureId.present ? data.sourceCaptureId.value : this.sourceCaptureId,
      trashedAt: data.trashedAt.present ? data.trashedAt.value : this.trashedAt,
      urgency: data.urgency.present ? data.urgency.value : this.urgency,
      kind: data.kind.present ? data.kind.value : this.kind,
      remindAt: data.remindAt.present ? data.remindAt.value : this.remindAt,
      isDeadline: data.isDeadline.present ? data.isDeadline.value : this.isDeadline,
      whenPhrase: data.whenPhrase.present ? data.whenPhrase.value : this.whenPhrase,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TaskRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('priority: $priority, ')
          ..write('dueDate: $dueDate, ')
          ..write('dueMinute: $dueMinute, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('isDone: $isDone, ')
          ..write('completedAt: $completedAt, ')
          ..write('folderId: $folderId, ')
          ..write('tagIds: $tagIds, ')
          ..write('parentId: $parentId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('recurrence: $recurrence, ')
          ..write('plannedFor: $plannedFor, ')
          ..write('sourceCaptureId: $sourceCaptureId, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('urgency: $urgency, ')
          ..write('kind: $kind, ')
          ..write('remindAt: $remindAt, ')
          ..write('isDeadline: $isDeadline, ')
          ..write('whenPhrase: $whenPhrase')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    title,
    notes,
    priority,
    dueDate,
    dueMinute,
    reminderMinutesBefore,
    isDone,
    completedAt,
    folderId,
    tagIds,
    parentId,
    sortOrder,
    recurrence,
    plannedFor,
    sourceCaptureId,
    trashedAt,
    urgency,
    kind,
    remindAt,
    isDeadline,
    whenPhrase,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TaskRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.title == this.title &&
          other.notes == this.notes &&
          other.priority == this.priority &&
          other.dueDate == this.dueDate &&
          other.dueMinute == this.dueMinute &&
          other.reminderMinutesBefore == this.reminderMinutesBefore &&
          other.isDone == this.isDone &&
          other.completedAt == this.completedAt &&
          other.folderId == this.folderId &&
          other.tagIds == this.tagIds &&
          other.parentId == this.parentId &&
          other.sortOrder == this.sortOrder &&
          other.recurrence == this.recurrence &&
          other.plannedFor == this.plannedFor &&
          other.sourceCaptureId == this.sourceCaptureId &&
          other.trashedAt == this.trashedAt &&
          other.urgency == this.urgency &&
          other.kind == this.kind &&
          other.remindAt == this.remindAt &&
          other.isDeadline == this.isDeadline &&
          other.whenPhrase == this.whenPhrase);
}

class TasksCompanion extends UpdateCompanion<TaskRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> title;
  final Value<String> notes;
  final Value<int> priority;
  final Value<String?> dueDate;
  final Value<int?> dueMinute;
  final Value<int?> reminderMinutesBefore;
  final Value<bool> isDone;
  final Value<DateTime?> completedAt;
  final Value<String?> folderId;
  final Value<String> tagIds;
  final Value<String?> parentId;
  final Value<int> sortOrder;
  final Value<String?> recurrence;
  final Value<String?> plannedFor;
  final Value<String?> sourceCaptureId;
  final Value<DateTime?> trashedAt;
  final Value<int> urgency;
  final Value<int> kind;
  final Value<String?> remindAt;
  final Value<bool> isDeadline;
  final Value<String?> whenPhrase;
  final Value<int> rowid;
  const TasksCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.priority = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.dueMinute = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.isDone = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.folderId = const Value.absent(),
    this.tagIds = const Value.absent(),
    this.parentId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.recurrence = const Value.absent(),
    this.plannedFor = const Value.absent(),
    this.sourceCaptureId = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.urgency = const Value.absent(),
    this.kind = const Value.absent(),
    this.remindAt = const Value.absent(),
    this.isDeadline = const Value.absent(),
    this.whenPhrase = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TasksCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String title,
    this.notes = const Value.absent(),
    this.priority = const Value.absent(),
    this.dueDate = const Value.absent(),
    this.dueMinute = const Value.absent(),
    this.reminderMinutesBefore = const Value.absent(),
    this.isDone = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.folderId = const Value.absent(),
    this.tagIds = const Value.absent(),
    this.parentId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.recurrence = const Value.absent(),
    this.plannedFor = const Value.absent(),
    this.sourceCaptureId = const Value.absent(),
    this.trashedAt = const Value.absent(),
    this.urgency = const Value.absent(),
    this.kind = const Value.absent(),
    this.remindAt = const Value.absent(),
    this.isDeadline = const Value.absent(),
    this.whenPhrase = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       title = Value(title);
  static Insertable<TaskRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? title,
    Expression<String>? notes,
    Expression<int>? priority,
    Expression<String>? dueDate,
    Expression<int>? dueMinute,
    Expression<int>? reminderMinutesBefore,
    Expression<bool>? isDone,
    Expression<DateTime>? completedAt,
    Expression<String>? folderId,
    Expression<String>? tagIds,
    Expression<String>? parentId,
    Expression<int>? sortOrder,
    Expression<String>? recurrence,
    Expression<String>? plannedFor,
    Expression<String>? sourceCaptureId,
    Expression<DateTime>? trashedAt,
    Expression<int>? urgency,
    Expression<int>? kind,
    Expression<String>? remindAt,
    Expression<bool>? isDeadline,
    Expression<String>? whenPhrase,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (title != null) 'title': title,
      if (notes != null) 'notes': notes,
      if (priority != null) 'priority': priority,
      if (dueDate != null) 'due_date': dueDate,
      if (dueMinute != null) 'due_minute': dueMinute,
      if (reminderMinutesBefore != null) 'reminder_minutes_before': reminderMinutesBefore,
      if (isDone != null) 'is_done': isDone,
      if (completedAt != null) 'completed_at': completedAt,
      if (folderId != null) 'folder_id': folderId,
      if (tagIds != null) 'tag_ids': tagIds,
      if (parentId != null) 'parent_id': parentId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (recurrence != null) 'recurrence': recurrence,
      if (plannedFor != null) 'planned_for': plannedFor,
      if (sourceCaptureId != null) 'source_capture_id': sourceCaptureId,
      if (trashedAt != null) 'trashed_at': trashedAt,
      if (urgency != null) 'urgency': urgency,
      if (kind != null) 'kind': kind,
      if (remindAt != null) 'remind_at': remindAt,
      if (isDeadline != null) 'is_deadline': isDeadline,
      if (whenPhrase != null) 'when_phrase': whenPhrase,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TasksCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? title,
    Value<String>? notes,
    Value<int>? priority,
    Value<String?>? dueDate,
    Value<int?>? dueMinute,
    Value<int?>? reminderMinutesBefore,
    Value<bool>? isDone,
    Value<DateTime?>? completedAt,
    Value<String?>? folderId,
    Value<String>? tagIds,
    Value<String?>? parentId,
    Value<int>? sortOrder,
    Value<String?>? recurrence,
    Value<String?>? plannedFor,
    Value<String?>? sourceCaptureId,
    Value<DateTime?>? trashedAt,
    Value<int>? urgency,
    Value<int>? kind,
    Value<String?>? remindAt,
    Value<bool>? isDeadline,
    Value<String?>? whenPhrase,
    Value<int>? rowid,
  }) {
    return TasksCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      priority: priority ?? this.priority,
      dueDate: dueDate ?? this.dueDate,
      dueMinute: dueMinute ?? this.dueMinute,
      reminderMinutesBefore: reminderMinutesBefore ?? this.reminderMinutesBefore,
      isDone: isDone ?? this.isDone,
      completedAt: completedAt ?? this.completedAt,
      folderId: folderId ?? this.folderId,
      tagIds: tagIds ?? this.tagIds,
      parentId: parentId ?? this.parentId,
      sortOrder: sortOrder ?? this.sortOrder,
      recurrence: recurrence ?? this.recurrence,
      plannedFor: plannedFor ?? this.plannedFor,
      sourceCaptureId: sourceCaptureId ?? this.sourceCaptureId,
      trashedAt: trashedAt ?? this.trashedAt,
      urgency: urgency ?? this.urgency,
      kind: kind ?? this.kind,
      remindAt: remindAt ?? this.remindAt,
      isDeadline: isDeadline ?? this.isDeadline,
      whenPhrase: whenPhrase ?? this.whenPhrase,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (dueDate.present) {
      map['due_date'] = Variable<String>(dueDate.value);
    }
    if (dueMinute.present) {
      map['due_minute'] = Variable<int>(dueMinute.value);
    }
    if (reminderMinutesBefore.present) {
      map['reminder_minutes_before'] = Variable<int>(reminderMinutesBefore.value);
    }
    if (isDone.present) {
      map['is_done'] = Variable<bool>(isDone.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (tagIds.present) {
      map['tag_ids'] = Variable<String>(tagIds.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (recurrence.present) {
      map['recurrence'] = Variable<String>(recurrence.value);
    }
    if (plannedFor.present) {
      map['planned_for'] = Variable<String>(plannedFor.value);
    }
    if (sourceCaptureId.present) {
      map['source_capture_id'] = Variable<String>(sourceCaptureId.value);
    }
    if (trashedAt.present) {
      map['trashed_at'] = Variable<DateTime>(trashedAt.value);
    }
    if (urgency.present) {
      map['urgency'] = Variable<int>(urgency.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (remindAt.present) {
      map['remind_at'] = Variable<String>(remindAt.value);
    }
    if (isDeadline.present) {
      map['is_deadline'] = Variable<bool>(isDeadline.value);
    }
    if (whenPhrase.present) {
      map['when_phrase'] = Variable<String>(whenPhrase.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('priority: $priority, ')
          ..write('dueDate: $dueDate, ')
          ..write('dueMinute: $dueMinute, ')
          ..write('reminderMinutesBefore: $reminderMinutesBefore, ')
          ..write('isDone: $isDone, ')
          ..write('completedAt: $completedAt, ')
          ..write('folderId: $folderId, ')
          ..write('tagIds: $tagIds, ')
          ..write('parentId: $parentId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('recurrence: $recurrence, ')
          ..write('plannedFor: $plannedFor, ')
          ..write('sourceCaptureId: $sourceCaptureId, ')
          ..write('trashedAt: $trashedAt, ')
          ..write('urgency: $urgency, ')
          ..write('kind: $kind, ')
          ..write('remindAt: $remindAt, ')
          ..write('isDeadline: $isDeadline, ')
          ..write('whenPhrase: $whenPhrase, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TaskCompletionsTable extends TaskCompletions with TableInfo<$TaskCompletionsTable, CompletionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TaskCompletionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurrenceDateMeta = const VerificationMeta('occurrenceDate');
  @override
  late final GeneratedColumn<String> occurrenceDate = GeneratedColumn<String>(
    'occurrence_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta('completedAt');
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, createdAt, updatedAt, deletedAt, rev, taskId, occurrenceDate, completedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'task_completions';
  @override
  VerificationContext validateIntegrity(Insertable<CompletionRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('task_id')) {
      context.handle(_taskIdMeta, taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta));
    } else if (isInserting) {
      context.missing(_taskIdMeta);
    }
    if (data.containsKey('occurrence_date')) {
      context.handle(
        _occurrenceDateMeta,
        occurrenceDate.isAcceptableOrUnknown(data['occurrence_date']!, _occurrenceDateMeta),
      );
    } else if (isInserting) {
      context.missing(_occurrenceDateMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(_completedAtMeta, completedAt.isAcceptableOrUnknown(data['completed_at']!, _completedAtMeta));
    } else if (isInserting) {
      context.missing(_completedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CompletionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CompletionRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      taskId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}task_id'])!,
      occurrenceDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}occurrence_date'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}completed_at'])!,
    );
  }

  @override
  $TaskCompletionsTable createAlias(String alias) {
    return $TaskCompletionsTable(attachedDatabase, alias);
  }
}

class CompletionRow extends DataClass implements Insertable<CompletionRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String taskId;
  final String occurrenceDate;
  final DateTime completedAt;
  const CompletionRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.taskId,
    required this.occurrenceDate,
    required this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['task_id'] = Variable<String>(taskId);
    map['occurrence_date'] = Variable<String>(occurrenceDate);
    map['completed_at'] = Variable<DateTime>(completedAt);
    return map;
  }

  TaskCompletionsCompanion toCompanion(bool nullToAbsent) {
    return TaskCompletionsCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      taskId: Value(taskId),
      occurrenceDate: Value(occurrenceDate),
      completedAt: Value(completedAt),
    );
  }

  factory CompletionRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CompletionRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      taskId: serializer.fromJson<String>(json['taskId']),
      occurrenceDate: serializer.fromJson<String>(json['occurrenceDate']),
      completedAt: serializer.fromJson<DateTime>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'taskId': serializer.toJson<String>(taskId),
      'occurrenceDate': serializer.toJson<String>(occurrenceDate),
      'completedAt': serializer.toJson<DateTime>(completedAt),
    };
  }

  CompletionRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? taskId,
    String? occurrenceDate,
    DateTime? completedAt,
  }) => CompletionRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    taskId: taskId ?? this.taskId,
    occurrenceDate: occurrenceDate ?? this.occurrenceDate,
    completedAt: completedAt ?? this.completedAt,
  );
  CompletionRow copyWithCompanion(TaskCompletionsCompanion data) {
    return CompletionRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      occurrenceDate: data.occurrenceDate.present ? data.occurrenceDate.value : this.occurrenceDate,
      completedAt: data.completedAt.present ? data.completedAt.value : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CompletionRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('taskId: $taskId, ')
          ..write('occurrenceDate: $occurrenceDate, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, createdAt, updatedAt, deletedAt, rev, taskId, occurrenceDate, completedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CompletionRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.taskId == this.taskId &&
          other.occurrenceDate == this.occurrenceDate &&
          other.completedAt == this.completedAt);
}

class TaskCompletionsCompanion extends UpdateCompanion<CompletionRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> taskId;
  final Value<String> occurrenceDate;
  final Value<DateTime> completedAt;
  final Value<int> rowid;
  const TaskCompletionsCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.taskId = const Value.absent(),
    this.occurrenceDate = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TaskCompletionsCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String taskId,
    required String occurrenceDate,
    required DateTime completedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       taskId = Value(taskId),
       occurrenceDate = Value(occurrenceDate),
       completedAt = Value(completedAt);
  static Insertable<CompletionRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? taskId,
    Expression<String>? occurrenceDate,
    Expression<DateTime>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (taskId != null) 'task_id': taskId,
      if (occurrenceDate != null) 'occurrence_date': occurrenceDate,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TaskCompletionsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? taskId,
    Value<String>? occurrenceDate,
    Value<DateTime>? completedAt,
    Value<int>? rowid,
  }) {
    return TaskCompletionsCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      taskId: taskId ?? this.taskId,
      occurrenceDate: occurrenceDate ?? this.occurrenceDate,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (occurrenceDate.present) {
      map['occurrence_date'] = Variable<String>(occurrenceDate.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TaskCompletionsCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('taskId: $taskId, ')
          ..write('occurrenceDate: $occurrenceDate, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AttachmentsTable extends Attachments with TableInfo<$AttachmentsTable, AttachmentRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AttachmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta('fileName');
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta('mimeType');
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta('sizeBytes');
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sha256Meta = const VerificationMeta('sha256');
  @override
  late final GeneratedColumn<String> sha256 = GeneratedColumn<String>(
    'sha256',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _relativePathMeta = const VerificationMeta('relativePath');
  @override
  late final GeneratedColumn<String> relativePath = GeneratedColumn<String>(
    'relative_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerTypeMeta = const VerificationMeta('ownerType');
  @override
  late final GeneratedColumn<int> ownerType = GeneratedColumn<int>(
    'owner_type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta('ownerId');
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remoteKeyMeta = const VerificationMeta('remoteKey');
  @override
  late final GeneratedColumn<String> remoteKey = GeneratedColumn<String>(
    'remote_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gridXMeta = const VerificationMeta('gridX');
  @override
  late final GeneratedColumn<int> gridX = GeneratedColumn<int>(
    'grid_x',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gridYMeta = const VerificationMeta('gridY');
  @override
  late final GeneratedColumn<int> gridY = GeneratedColumn<int>(
    'grid_y',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gridWMeta = const VerificationMeta('gridW');
  @override
  late final GeneratedColumn<int> gridW = GeneratedColumn<int>(
    'grid_w',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _gridHMeta = const VerificationMeta('gridH');
  @override
  late final GeneratedColumn<int> gridH = GeneratedColumn<int>(
    'grid_h',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isEncryptedMeta = const VerificationMeta('isEncrypted');
  @override
  late final GeneratedColumn<bool> isEncrypted = GeneratedColumn<bool>(
    'is_encrypted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_encrypted" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    fileName,
    mimeType,
    sizeBytes,
    sha256,
    relativePath,
    ownerType,
    ownerId,
    remoteKey,
    gridX,
    gridY,
    gridW,
    gridH,
    sortOrder,
    isEncrypted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'attachments';
  @override
  VerificationContext validateIntegrity(Insertable<AttachmentRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('file_name')) {
      context.handle(_fileNameMeta, fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta));
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(_mimeTypeMeta, mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta));
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('size_bytes')) {
      context.handle(_sizeBytesMeta, sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta));
    } else if (isInserting) {
      context.missing(_sizeBytesMeta);
    }
    if (data.containsKey('sha256')) {
      context.handle(_sha256Meta, sha256.isAcceptableOrUnknown(data['sha256']!, _sha256Meta));
    } else if (isInserting) {
      context.missing(_sha256Meta);
    }
    if (data.containsKey('relative_path')) {
      context.handle(_relativePathMeta, relativePath.isAcceptableOrUnknown(data['relative_path']!, _relativePathMeta));
    } else if (isInserting) {
      context.missing(_relativePathMeta);
    }
    if (data.containsKey('owner_type')) {
      context.handle(_ownerTypeMeta, ownerType.isAcceptableOrUnknown(data['owner_type']!, _ownerTypeMeta));
    }
    if (data.containsKey('owner_id')) {
      context.handle(_ownerIdMeta, ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta));
    }
    if (data.containsKey('remote_key')) {
      context.handle(_remoteKeyMeta, remoteKey.isAcceptableOrUnknown(data['remote_key']!, _remoteKeyMeta));
    }
    if (data.containsKey('grid_x')) {
      context.handle(_gridXMeta, gridX.isAcceptableOrUnknown(data['grid_x']!, _gridXMeta));
    }
    if (data.containsKey('grid_y')) {
      context.handle(_gridYMeta, gridY.isAcceptableOrUnknown(data['grid_y']!, _gridYMeta));
    }
    if (data.containsKey('grid_w')) {
      context.handle(_gridWMeta, gridW.isAcceptableOrUnknown(data['grid_w']!, _gridWMeta));
    }
    if (data.containsKey('grid_h')) {
      context.handle(_gridHMeta, gridH.isAcceptableOrUnknown(data['grid_h']!, _gridHMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('is_encrypted')) {
      context.handle(_isEncryptedMeta, isEncrypted.isAcceptableOrUnknown(data['is_encrypted']!, _isEncryptedMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AttachmentRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AttachmentRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      fileName: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}file_name'])!,
      mimeType: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}mime_type'])!,
      sizeBytes: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}size_bytes'])!,
      sha256: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sha256'])!,
      relativePath: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}relative_path'])!,
      ownerType: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}owner_type'])!,
      ownerId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}owner_id']),
      remoteKey: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}remote_key']),
      gridX: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}grid_x']),
      gridY: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}grid_y']),
      gridW: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}grid_w'])!,
      gridH: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}grid_h'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      isEncrypted: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_encrypted'])!,
    );
  }

  @override
  $AttachmentsTable createAlias(String alias) {
    return $AttachmentsTable(attachedDatabase, alias);
  }
}

class AttachmentRow extends DataClass implements Insertable<AttachmentRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String sha256;
  final String relativePath;
  final int ownerType;
  final String? ownerId;

  /// Cloud object key once uploaded via paid media sync.
  final String? remoteKey;
  final int? gridX;
  final int? gridY;
  final int gridW;
  final int gridH;
  final int sortOrder;
  final bool isEncrypted;
  const AttachmentRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.sha256,
    required this.relativePath,
    required this.ownerType,
    this.ownerId,
    this.remoteKey,
    this.gridX,
    this.gridY,
    required this.gridW,
    required this.gridH,
    required this.sortOrder,
    required this.isEncrypted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['file_name'] = Variable<String>(fileName);
    map['mime_type'] = Variable<String>(mimeType);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['sha256'] = Variable<String>(sha256);
    map['relative_path'] = Variable<String>(relativePath);
    map['owner_type'] = Variable<int>(ownerType);
    if (!nullToAbsent || ownerId != null) {
      map['owner_id'] = Variable<String>(ownerId);
    }
    if (!nullToAbsent || remoteKey != null) {
      map['remote_key'] = Variable<String>(remoteKey);
    }
    if (!nullToAbsent || gridX != null) {
      map['grid_x'] = Variable<int>(gridX);
    }
    if (!nullToAbsent || gridY != null) {
      map['grid_y'] = Variable<int>(gridY);
    }
    map['grid_w'] = Variable<int>(gridW);
    map['grid_h'] = Variable<int>(gridH);
    map['sort_order'] = Variable<int>(sortOrder);
    map['is_encrypted'] = Variable<bool>(isEncrypted);
    return map;
  }

  AttachmentsCompanion toCompanion(bool nullToAbsent) {
    return AttachmentsCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      fileName: Value(fileName),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      sha256: Value(sha256),
      relativePath: Value(relativePath),
      ownerType: Value(ownerType),
      ownerId: ownerId == null && nullToAbsent ? const Value.absent() : Value(ownerId),
      remoteKey: remoteKey == null && nullToAbsent ? const Value.absent() : Value(remoteKey),
      gridX: gridX == null && nullToAbsent ? const Value.absent() : Value(gridX),
      gridY: gridY == null && nullToAbsent ? const Value.absent() : Value(gridY),
      gridW: Value(gridW),
      gridH: Value(gridH),
      sortOrder: Value(sortOrder),
      isEncrypted: Value(isEncrypted),
    );
  }

  factory AttachmentRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AttachmentRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      fileName: serializer.fromJson<String>(json['fileName']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      sha256: serializer.fromJson<String>(json['sha256']),
      relativePath: serializer.fromJson<String>(json['relativePath']),
      ownerType: serializer.fromJson<int>(json['ownerType']),
      ownerId: serializer.fromJson<String?>(json['ownerId']),
      remoteKey: serializer.fromJson<String?>(json['remoteKey']),
      gridX: serializer.fromJson<int?>(json['gridX']),
      gridY: serializer.fromJson<int?>(json['gridY']),
      gridW: serializer.fromJson<int>(json['gridW']),
      gridH: serializer.fromJson<int>(json['gridH']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      isEncrypted: serializer.fromJson<bool>(json['isEncrypted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'fileName': serializer.toJson<String>(fileName),
      'mimeType': serializer.toJson<String>(mimeType),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'sha256': serializer.toJson<String>(sha256),
      'relativePath': serializer.toJson<String>(relativePath),
      'ownerType': serializer.toJson<int>(ownerType),
      'ownerId': serializer.toJson<String?>(ownerId),
      'remoteKey': serializer.toJson<String?>(remoteKey),
      'gridX': serializer.toJson<int?>(gridX),
      'gridY': serializer.toJson<int?>(gridY),
      'gridW': serializer.toJson<int>(gridW),
      'gridH': serializer.toJson<int>(gridH),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'isEncrypted': serializer.toJson<bool>(isEncrypted),
    };
  }

  AttachmentRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? fileName,
    String? mimeType,
    int? sizeBytes,
    String? sha256,
    String? relativePath,
    int? ownerType,
    Value<String?> ownerId = const Value.absent(),
    Value<String?> remoteKey = const Value.absent(),
    Value<int?> gridX = const Value.absent(),
    Value<int?> gridY = const Value.absent(),
    int? gridW,
    int? gridH,
    int? sortOrder,
    bool? isEncrypted,
  }) => AttachmentRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType ?? this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    sha256: sha256 ?? this.sha256,
    relativePath: relativePath ?? this.relativePath,
    ownerType: ownerType ?? this.ownerType,
    ownerId: ownerId.present ? ownerId.value : this.ownerId,
    remoteKey: remoteKey.present ? remoteKey.value : this.remoteKey,
    gridX: gridX.present ? gridX.value : this.gridX,
    gridY: gridY.present ? gridY.value : this.gridY,
    gridW: gridW ?? this.gridW,
    gridH: gridH ?? this.gridH,
    sortOrder: sortOrder ?? this.sortOrder,
    isEncrypted: isEncrypted ?? this.isEncrypted,
  );
  AttachmentRow copyWithCompanion(AttachmentsCompanion data) {
    return AttachmentRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      sha256: data.sha256.present ? data.sha256.value : this.sha256,
      relativePath: data.relativePath.present ? data.relativePath.value : this.relativePath,
      ownerType: data.ownerType.present ? data.ownerType.value : this.ownerType,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      remoteKey: data.remoteKey.present ? data.remoteKey.value : this.remoteKey,
      gridX: data.gridX.present ? data.gridX.value : this.gridX,
      gridY: data.gridY.present ? data.gridY.value : this.gridY,
      gridW: data.gridW.present ? data.gridW.value : this.gridW,
      gridH: data.gridH.present ? data.gridH.value : this.gridH,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      isEncrypted: data.isEncrypted.present ? data.isEncrypted.value : this.isEncrypted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('sha256: $sha256, ')
          ..write('relativePath: $relativePath, ')
          ..write('ownerType: $ownerType, ')
          ..write('ownerId: $ownerId, ')
          ..write('remoteKey: $remoteKey, ')
          ..write('gridX: $gridX, ')
          ..write('gridY: $gridY, ')
          ..write('gridW: $gridW, ')
          ..write('gridH: $gridH, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isEncrypted: $isEncrypted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    fileName,
    mimeType,
    sizeBytes,
    sha256,
    relativePath,
    ownerType,
    ownerId,
    remoteKey,
    gridX,
    gridY,
    gridW,
    gridH,
    sortOrder,
    isEncrypted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttachmentRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.fileName == this.fileName &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.sha256 == this.sha256 &&
          other.relativePath == this.relativePath &&
          other.ownerType == this.ownerType &&
          other.ownerId == this.ownerId &&
          other.remoteKey == this.remoteKey &&
          other.gridX == this.gridX &&
          other.gridY == this.gridY &&
          other.gridW == this.gridW &&
          other.gridH == this.gridH &&
          other.sortOrder == this.sortOrder &&
          other.isEncrypted == this.isEncrypted);
}

class AttachmentsCompanion extends UpdateCompanion<AttachmentRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> fileName;
  final Value<String> mimeType;
  final Value<int> sizeBytes;
  final Value<String> sha256;
  final Value<String> relativePath;
  final Value<int> ownerType;
  final Value<String?> ownerId;
  final Value<String?> remoteKey;
  final Value<int?> gridX;
  final Value<int?> gridY;
  final Value<int> gridW;
  final Value<int> gridH;
  final Value<int> sortOrder;
  final Value<bool> isEncrypted;
  final Value<int> rowid;
  const AttachmentsCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.fileName = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.sha256 = const Value.absent(),
    this.relativePath = const Value.absent(),
    this.ownerType = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.remoteKey = const Value.absent(),
    this.gridX = const Value.absent(),
    this.gridY = const Value.absent(),
    this.gridW = const Value.absent(),
    this.gridH = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AttachmentsCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String fileName,
    required String mimeType,
    required int sizeBytes,
    required String sha256,
    required String relativePath,
    this.ownerType = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.remoteKey = const Value.absent(),
    this.gridX = const Value.absent(),
    this.gridY = const Value.absent(),
    this.gridW = const Value.absent(),
    this.gridH = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isEncrypted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       fileName = Value(fileName),
       mimeType = Value(mimeType),
       sizeBytes = Value(sizeBytes),
       sha256 = Value(sha256),
       relativePath = Value(relativePath);
  static Insertable<AttachmentRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? fileName,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<String>? sha256,
    Expression<String>? relativePath,
    Expression<int>? ownerType,
    Expression<String>? ownerId,
    Expression<String>? remoteKey,
    Expression<int>? gridX,
    Expression<int>? gridY,
    Expression<int>? gridW,
    Expression<int>? gridH,
    Expression<int>? sortOrder,
    Expression<bool>? isEncrypted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (fileName != null) 'file_name': fileName,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (sha256 != null) 'sha256': sha256,
      if (relativePath != null) 'relative_path': relativePath,
      if (ownerType != null) 'owner_type': ownerType,
      if (ownerId != null) 'owner_id': ownerId,
      if (remoteKey != null) 'remote_key': remoteKey,
      if (gridX != null) 'grid_x': gridX,
      if (gridY != null) 'grid_y': gridY,
      if (gridW != null) 'grid_w': gridW,
      if (gridH != null) 'grid_h': gridH,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isEncrypted != null) 'is_encrypted': isEncrypted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AttachmentsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? fileName,
    Value<String>? mimeType,
    Value<int>? sizeBytes,
    Value<String>? sha256,
    Value<String>? relativePath,
    Value<int>? ownerType,
    Value<String?>? ownerId,
    Value<String?>? remoteKey,
    Value<int?>? gridX,
    Value<int?>? gridY,
    Value<int>? gridW,
    Value<int>? gridH,
    Value<int>? sortOrder,
    Value<bool>? isEncrypted,
    Value<int>? rowid,
  }) {
    return AttachmentsCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      fileName: fileName ?? this.fileName,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      sha256: sha256 ?? this.sha256,
      relativePath: relativePath ?? this.relativePath,
      ownerType: ownerType ?? this.ownerType,
      ownerId: ownerId ?? this.ownerId,
      remoteKey: remoteKey ?? this.remoteKey,
      gridX: gridX ?? this.gridX,
      gridY: gridY ?? this.gridY,
      gridW: gridW ?? this.gridW,
      gridH: gridH ?? this.gridH,
      sortOrder: sortOrder ?? this.sortOrder,
      isEncrypted: isEncrypted ?? this.isEncrypted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (sha256.present) {
      map['sha256'] = Variable<String>(sha256.value);
    }
    if (relativePath.present) {
      map['relative_path'] = Variable<String>(relativePath.value);
    }
    if (ownerType.present) {
      map['owner_type'] = Variable<int>(ownerType.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (remoteKey.present) {
      map['remote_key'] = Variable<String>(remoteKey.value);
    }
    if (gridX.present) {
      map['grid_x'] = Variable<int>(gridX.value);
    }
    if (gridY.present) {
      map['grid_y'] = Variable<int>(gridY.value);
    }
    if (gridW.present) {
      map['grid_w'] = Variable<int>(gridW.value);
    }
    if (gridH.present) {
      map['grid_h'] = Variable<int>(gridH.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (isEncrypted.present) {
      map['is_encrypted'] = Variable<bool>(isEncrypted.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AttachmentsCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('fileName: $fileName, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('sha256: $sha256, ')
          ..write('relativePath: $relativePath, ')
          ..write('ownerType: $ownerType, ')
          ..write('ownerId: $ownerId, ')
          ..write('remoteKey: $remoteKey, ')
          ..write('gridX: $gridX, ')
          ..write('gridY: $gridY, ')
          ..write('gridW: $gridW, ')
          ..write('gridH: $gridH, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isEncrypted: $isEncrypted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CapturesTable extends Captures with TableInfo<$CapturesTable, CaptureRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CapturesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _audioPathMeta = const VerificationMeta('audioPath');
  @override
  late final GeneratedColumn<String> audioPath = GeneratedColumn<String>(
    'audio_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<int> status = GeneratedColumn<int>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta('durationMs');
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _transcriptMeta = const VerificationMeta('transcript');
  @override
  late final GeneratedColumn<String> transcript = GeneratedColumn<String>(
    'transcript',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _languageMeta = const VerificationMeta('language');
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
    'language',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resultJsonMeta = const VerificationMeta('resultJson');
  @override
  late final GeneratedColumn<String> resultJson = GeneratedColumn<String>(
    'result_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta('attempts');
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalTranscriptMeta = const VerificationMeta('originalTranscript');
  @override
  late final GeneratedColumn<String> originalTranscript = GeneratedColumn<String>(
    'original_transcript',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _qualityMeta = const VerificationMeta('quality');
  @override
  late final GeneratedColumn<String> quality = GeneratedColumn<String>(
    'quality',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    audioPath,
    status,
    durationMs,
    transcript,
    language,
    resultJson,
    error,
    attempts,
    createdAt,
    updatedAt,
    originalTranscript,
    quality,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'captures';
  @override
  VerificationContext validateIntegrity(Insertable<CaptureRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('audio_path')) {
      context.handle(_audioPathMeta, audioPath.isAcceptableOrUnknown(data['audio_path']!, _audioPathMeta));
    } else if (isInserting) {
      context.missing(_audioPathMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta, status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(_durationMsMeta, durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta));
    }
    if (data.containsKey('transcript')) {
      context.handle(_transcriptMeta, transcript.isAcceptableOrUnknown(data['transcript']!, _transcriptMeta));
    }
    if (data.containsKey('language')) {
      context.handle(_languageMeta, language.isAcceptableOrUnknown(data['language']!, _languageMeta));
    }
    if (data.containsKey('result_json')) {
      context.handle(_resultJsonMeta, resultJson.isAcceptableOrUnknown(data['result_json']!, _resultJsonMeta));
    }
    if (data.containsKey('error')) {
      context.handle(_errorMeta, error.isAcceptableOrUnknown(data['error']!, _errorMeta));
    }
    if (data.containsKey('attempts')) {
      context.handle(_attemptsMeta, attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('original_transcript')) {
      context.handle(
        _originalTranscriptMeta,
        originalTranscript.isAcceptableOrUnknown(data['original_transcript']!, _originalTranscriptMeta),
      );
    }
    if (data.containsKey('quality')) {
      context.handle(_qualityMeta, quality.isAcceptableOrUnknown(data['quality']!, _qualityMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CaptureRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CaptureRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      audioPath: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}audio_path'])!,
      status: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}status'])!,
      durationMs: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}duration_ms'])!,
      transcript: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}transcript']),
      language: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}language']),
      resultJson: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}result_json']),
      error: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}error']),
      attempts: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}attempts'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      originalTranscript: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_transcript'],
      ),
      quality: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}quality']),
    );
  }

  @override
  $CapturesTable createAlias(String alias) {
    return $CapturesTable(attachedDatabase, alias);
  }
}

class CaptureRow extends DataClass implements Insertable<CaptureRow> {
  final String id;
  final String audioPath;
  final int status;
  final int durationMs;
  final String? transcript;
  final String? language;
  final String? resultJson;
  final String? error;
  final int attempts;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? originalTranscript;
  final String? quality;
  const CaptureRow({
    required this.id,
    required this.audioPath,
    required this.status,
    required this.durationMs,
    this.transcript,
    this.language,
    this.resultJson,
    this.error,
    required this.attempts,
    required this.createdAt,
    required this.updatedAt,
    this.originalTranscript,
    this.quality,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['audio_path'] = Variable<String>(audioPath);
    map['status'] = Variable<int>(status);
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || transcript != null) {
      map['transcript'] = Variable<String>(transcript);
    }
    if (!nullToAbsent || language != null) {
      map['language'] = Variable<String>(language);
    }
    if (!nullToAbsent || resultJson != null) {
      map['result_json'] = Variable<String>(resultJson);
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['attempts'] = Variable<int>(attempts);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || originalTranscript != null) {
      map['original_transcript'] = Variable<String>(originalTranscript);
    }
    if (!nullToAbsent || quality != null) {
      map['quality'] = Variable<String>(quality);
    }
    return map;
  }

  CapturesCompanion toCompanion(bool nullToAbsent) {
    return CapturesCompanion(
      id: Value(id),
      audioPath: Value(audioPath),
      status: Value(status),
      durationMs: Value(durationMs),
      transcript: transcript == null && nullToAbsent ? const Value.absent() : Value(transcript),
      language: language == null && nullToAbsent ? const Value.absent() : Value(language),
      resultJson: resultJson == null && nullToAbsent ? const Value.absent() : Value(resultJson),
      error: error == null && nullToAbsent ? const Value.absent() : Value(error),
      attempts: Value(attempts),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      originalTranscript: originalTranscript == null && nullToAbsent ? const Value.absent() : Value(originalTranscript),
      quality: quality == null && nullToAbsent ? const Value.absent() : Value(quality),
    );
  }

  factory CaptureRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CaptureRow(
      id: serializer.fromJson<String>(json['id']),
      audioPath: serializer.fromJson<String>(json['audioPath']),
      status: serializer.fromJson<int>(json['status']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      transcript: serializer.fromJson<String?>(json['transcript']),
      language: serializer.fromJson<String?>(json['language']),
      resultJson: serializer.fromJson<String?>(json['resultJson']),
      error: serializer.fromJson<String?>(json['error']),
      attempts: serializer.fromJson<int>(json['attempts']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      originalTranscript: serializer.fromJson<String?>(json['originalTranscript']),
      quality: serializer.fromJson<String?>(json['quality']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'audioPath': serializer.toJson<String>(audioPath),
      'status': serializer.toJson<int>(status),
      'durationMs': serializer.toJson<int>(durationMs),
      'transcript': serializer.toJson<String?>(transcript),
      'language': serializer.toJson<String?>(language),
      'resultJson': serializer.toJson<String?>(resultJson),
      'error': serializer.toJson<String?>(error),
      'attempts': serializer.toJson<int>(attempts),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'originalTranscript': serializer.toJson<String?>(originalTranscript),
      'quality': serializer.toJson<String?>(quality),
    };
  }

  CaptureRow copyWith({
    String? id,
    String? audioPath,
    int? status,
    int? durationMs,
    Value<String?> transcript = const Value.absent(),
    Value<String?> language = const Value.absent(),
    Value<String?> resultJson = const Value.absent(),
    Value<String?> error = const Value.absent(),
    int? attempts,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<String?> originalTranscript = const Value.absent(),
    Value<String?> quality = const Value.absent(),
  }) => CaptureRow(
    id: id ?? this.id,
    audioPath: audioPath ?? this.audioPath,
    status: status ?? this.status,
    durationMs: durationMs ?? this.durationMs,
    transcript: transcript.present ? transcript.value : this.transcript,
    language: language.present ? language.value : this.language,
    resultJson: resultJson.present ? resultJson.value : this.resultJson,
    error: error.present ? error.value : this.error,
    attempts: attempts ?? this.attempts,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    originalTranscript: originalTranscript.present ? originalTranscript.value : this.originalTranscript,
    quality: quality.present ? quality.value : this.quality,
  );
  CaptureRow copyWithCompanion(CapturesCompanion data) {
    return CaptureRow(
      id: data.id.present ? data.id.value : this.id,
      audioPath: data.audioPath.present ? data.audioPath.value : this.audioPath,
      status: data.status.present ? data.status.value : this.status,
      durationMs: data.durationMs.present ? data.durationMs.value : this.durationMs,
      transcript: data.transcript.present ? data.transcript.value : this.transcript,
      language: data.language.present ? data.language.value : this.language,
      resultJson: data.resultJson.present ? data.resultJson.value : this.resultJson,
      error: data.error.present ? data.error.value : this.error,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      originalTranscript: data.originalTranscript.present ? data.originalTranscript.value : this.originalTranscript,
      quality: data.quality.present ? data.quality.value : this.quality,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CaptureRow(')
          ..write('id: $id, ')
          ..write('audioPath: $audioPath, ')
          ..write('status: $status, ')
          ..write('durationMs: $durationMs, ')
          ..write('transcript: $transcript, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('error: $error, ')
          ..write('attempts: $attempts, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('originalTranscript: $originalTranscript, ')
          ..write('quality: $quality')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    audioPath,
    status,
    durationMs,
    transcript,
    language,
    resultJson,
    error,
    attempts,
    createdAt,
    updatedAt,
    originalTranscript,
    quality,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CaptureRow &&
          other.id == this.id &&
          other.audioPath == this.audioPath &&
          other.status == this.status &&
          other.durationMs == this.durationMs &&
          other.transcript == this.transcript &&
          other.language == this.language &&
          other.resultJson == this.resultJson &&
          other.error == this.error &&
          other.attempts == this.attempts &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.originalTranscript == this.originalTranscript &&
          other.quality == this.quality);
}

class CapturesCompanion extends UpdateCompanion<CaptureRow> {
  final Value<String> id;
  final Value<String> audioPath;
  final Value<int> status;
  final Value<int> durationMs;
  final Value<String?> transcript;
  final Value<String?> language;
  final Value<String?> resultJson;
  final Value<String?> error;
  final Value<int> attempts;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<String?> originalTranscript;
  final Value<String?> quality;
  final Value<int> rowid;
  const CapturesCompanion({
    this.id = const Value.absent(),
    this.audioPath = const Value.absent(),
    this.status = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.transcript = const Value.absent(),
    this.language = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.error = const Value.absent(),
    this.attempts = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.originalTranscript = const Value.absent(),
    this.quality = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CapturesCompanion.insert({
    required String id,
    required String audioPath,
    required int status,
    this.durationMs = const Value.absent(),
    this.transcript = const Value.absent(),
    this.language = const Value.absent(),
    this.resultJson = const Value.absent(),
    this.error = const Value.absent(),
    this.attempts = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.originalTranscript = const Value.absent(),
    this.quality = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       audioPath = Value(audioPath),
       status = Value(status),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<CaptureRow> custom({
    Expression<String>? id,
    Expression<String>? audioPath,
    Expression<int>? status,
    Expression<int>? durationMs,
    Expression<String>? transcript,
    Expression<String>? language,
    Expression<String>? resultJson,
    Expression<String>? error,
    Expression<int>? attempts,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<String>? originalTranscript,
    Expression<String>? quality,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (audioPath != null) 'audio_path': audioPath,
      if (status != null) 'status': status,
      if (durationMs != null) 'duration_ms': durationMs,
      if (transcript != null) 'transcript': transcript,
      if (language != null) 'language': language,
      if (resultJson != null) 'result_json': resultJson,
      if (error != null) 'error': error,
      if (attempts != null) 'attempts': attempts,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (originalTranscript != null) 'original_transcript': originalTranscript,
      if (quality != null) 'quality': quality,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CapturesCompanion copyWith({
    Value<String>? id,
    Value<String>? audioPath,
    Value<int>? status,
    Value<int>? durationMs,
    Value<String?>? transcript,
    Value<String?>? language,
    Value<String?>? resultJson,
    Value<String?>? error,
    Value<int>? attempts,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<String?>? originalTranscript,
    Value<String?>? quality,
    Value<int>? rowid,
  }) {
    return CapturesCompanion(
      id: id ?? this.id,
      audioPath: audioPath ?? this.audioPath,
      status: status ?? this.status,
      durationMs: durationMs ?? this.durationMs,
      transcript: transcript ?? this.transcript,
      language: language ?? this.language,
      resultJson: resultJson ?? this.resultJson,
      error: error ?? this.error,
      attempts: attempts ?? this.attempts,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      originalTranscript: originalTranscript ?? this.originalTranscript,
      quality: quality ?? this.quality,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (audioPath.present) {
      map['audio_path'] = Variable<String>(audioPath.value);
    }
    if (status.present) {
      map['status'] = Variable<int>(status.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (transcript.present) {
      map['transcript'] = Variable<String>(transcript.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (resultJson.present) {
      map['result_json'] = Variable<String>(resultJson.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (originalTranscript.present) {
      map['original_transcript'] = Variable<String>(originalTranscript.value);
    }
    if (quality.present) {
      map['quality'] = Variable<String>(quality.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CapturesCompanion(')
          ..write('id: $id, ')
          ..write('audioPath: $audioPath, ')
          ..write('status: $status, ')
          ..write('durationMs: $durationMs, ')
          ..write('transcript: $transcript, ')
          ..write('language: $language, ')
          ..write('resultJson: $resultJson, ')
          ..write('error: $error, ')
          ..write('attempts: $attempts, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('originalTranscript: $originalTranscript, ')
          ..write('quality: $quality, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxTable extends SyncOutbox with TableInfo<$SyncOutboxTable, OutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _entityMeta = const VerificationMeta('entity');
  @override
  late final GeneratedColumn<String> entity = GeneratedColumn<String>(
    'entity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta('entityId');
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enqueuedAtMeta = const VerificationMeta('enqueuedAt');
  @override
  late final GeneratedColumn<DateTime> enqueuedAt = GeneratedColumn<DateTime>(
    'enqueued_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta('attempts');
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextAttemptAtMeta = const VerificationMeta('nextAttemptAt');
  @override
  late final GeneratedColumn<DateTime> nextAttemptAt = GeneratedColumn<DateTime>(
    'next_attempt_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta('lastError');
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, entity, entityId, enqueuedAt, attempts, nextAttemptAt, lastError];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(Insertable<OutboxRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('entity')) {
      context.handle(_entityMeta, entity.isAcceptableOrUnknown(data['entity']!, _entityMeta));
    } else if (isInserting) {
      context.missing(_entityMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(_entityIdMeta, entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta));
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('enqueued_at')) {
      context.handle(_enqueuedAtMeta, enqueuedAt.isAcceptableOrUnknown(data['enqueued_at']!, _enqueuedAtMeta));
    } else if (isInserting) {
      context.missing(_enqueuedAtMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(_attemptsMeta, attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta));
    }
    if (data.containsKey('next_attempt_at')) {
      context.handle(
        _nextAttemptAtMeta,
        nextAttemptAt.isAcceptableOrUnknown(data['next_attempt_at']!, _nextAttemptAtMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(_lastErrorMeta, lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      entity: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}entity'])!,
      entityId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}entity_id'])!,
      enqueuedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}enqueued_at'])!,
      attempts: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}attempts'])!,
      nextAttemptAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_attempt_at'],
      ),
      lastError: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}last_error']),
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }
}

class OutboxRow extends DataClass implements Insertable<OutboxRow> {
  final int id;
  final String entity;
  final String entityId;
  final DateTime enqueuedAt;
  final int attempts;
  final DateTime? nextAttemptAt;
  final String? lastError;
  const OutboxRow({
    required this.id,
    required this.entity,
    required this.entityId,
    required this.enqueuedAt,
    required this.attempts,
    this.nextAttemptAt,
    this.lastError,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['entity'] = Variable<String>(entity);
    map['entity_id'] = Variable<String>(entityId);
    map['enqueued_at'] = Variable<DateTime>(enqueuedAt);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || nextAttemptAt != null) {
      map['next_attempt_at'] = Variable<DateTime>(nextAttemptAt);
    }
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      id: Value(id),
      entity: Value(entity),
      entityId: Value(entityId),
      enqueuedAt: Value(enqueuedAt),
      attempts: Value(attempts),
      nextAttemptAt: nextAttemptAt == null && nullToAbsent ? const Value.absent() : Value(nextAttemptAt),
      lastError: lastError == null && nullToAbsent ? const Value.absent() : Value(lastError),
    );
  }

  factory OutboxRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxRow(
      id: serializer.fromJson<int>(json['id']),
      entity: serializer.fromJson<String>(json['entity']),
      entityId: serializer.fromJson<String>(json['entityId']),
      enqueuedAt: serializer.fromJson<DateTime>(json['enqueuedAt']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextAttemptAt: serializer.fromJson<DateTime?>(json['nextAttemptAt']),
      lastError: serializer.fromJson<String?>(json['lastError']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'entity': serializer.toJson<String>(entity),
      'entityId': serializer.toJson<String>(entityId),
      'enqueuedAt': serializer.toJson<DateTime>(enqueuedAt),
      'attempts': serializer.toJson<int>(attempts),
      'nextAttemptAt': serializer.toJson<DateTime?>(nextAttemptAt),
      'lastError': serializer.toJson<String?>(lastError),
    };
  }

  OutboxRow copyWith({
    int? id,
    String? entity,
    String? entityId,
    DateTime? enqueuedAt,
    int? attempts,
    Value<DateTime?> nextAttemptAt = const Value.absent(),
    Value<String?> lastError = const Value.absent(),
  }) => OutboxRow(
    id: id ?? this.id,
    entity: entity ?? this.entity,
    entityId: entityId ?? this.entityId,
    enqueuedAt: enqueuedAt ?? this.enqueuedAt,
    attempts: attempts ?? this.attempts,
    nextAttemptAt: nextAttemptAt.present ? nextAttemptAt.value : this.nextAttemptAt,
    lastError: lastError.present ? lastError.value : this.lastError,
  );
  OutboxRow copyWithCompanion(SyncOutboxCompanion data) {
    return OutboxRow(
      id: data.id.present ? data.id.value : this.id,
      entity: data.entity.present ? data.entity.value : this.entity,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      enqueuedAt: data.enqueuedAt.present ? data.enqueuedAt.value : this.enqueuedAt,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextAttemptAt: data.nextAttemptAt.present ? data.nextAttemptAt.value : this.nextAttemptAt,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxRow(')
          ..write('id: $id, ')
          ..write('entity: $entity, ')
          ..write('entityId: $entityId, ')
          ..write('enqueuedAt: $enqueuedAt, ')
          ..write('attempts: $attempts, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('lastError: $lastError')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, entity, entityId, enqueuedAt, attempts, nextAttemptAt, lastError);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxRow &&
          other.id == this.id &&
          other.entity == this.entity &&
          other.entityId == this.entityId &&
          other.enqueuedAt == this.enqueuedAt &&
          other.attempts == this.attempts &&
          other.nextAttemptAt == this.nextAttemptAt &&
          other.lastError == this.lastError);
}

class SyncOutboxCompanion extends UpdateCompanion<OutboxRow> {
  final Value<int> id;
  final Value<String> entity;
  final Value<String> entityId;
  final Value<DateTime> enqueuedAt;
  final Value<int> attempts;
  final Value<DateTime?> nextAttemptAt;
  final Value<String?> lastError;
  const SyncOutboxCompanion({
    this.id = const Value.absent(),
    this.entity = const Value.absent(),
    this.entityId = const Value.absent(),
    this.enqueuedAt = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextAttemptAt = const Value.absent(),
    this.lastError = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    this.id = const Value.absent(),
    required String entity,
    required String entityId,
    required DateTime enqueuedAt,
    this.attempts = const Value.absent(),
    this.nextAttemptAt = const Value.absent(),
    this.lastError = const Value.absent(),
  }) : entity = Value(entity),
       entityId = Value(entityId),
       enqueuedAt = Value(enqueuedAt);
  static Insertable<OutboxRow> custom({
    Expression<int>? id,
    Expression<String>? entity,
    Expression<String>? entityId,
    Expression<DateTime>? enqueuedAt,
    Expression<int>? attempts,
    Expression<DateTime>? nextAttemptAt,
    Expression<String>? lastError,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entity != null) 'entity': entity,
      if (entityId != null) 'entity_id': entityId,
      if (enqueuedAt != null) 'enqueued_at': enqueuedAt,
      if (attempts != null) 'attempts': attempts,
      if (nextAttemptAt != null) 'next_attempt_at': nextAttemptAt,
      if (lastError != null) 'last_error': lastError,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<int>? id,
    Value<String>? entity,
    Value<String>? entityId,
    Value<DateTime>? enqueuedAt,
    Value<int>? attempts,
    Value<DateTime?>? nextAttemptAt,
    Value<String?>? lastError,
  }) {
    return SyncOutboxCompanion(
      id: id ?? this.id,
      entity: entity ?? this.entity,
      entityId: entityId ?? this.entityId,
      enqueuedAt: enqueuedAt ?? this.enqueuedAt,
      attempts: attempts ?? this.attempts,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
      lastError: lastError ?? this.lastError,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (entity.present) {
      map['entity'] = Variable<String>(entity.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (enqueuedAt.present) {
      map['enqueued_at'] = Variable<DateTime>(enqueuedAt.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextAttemptAt.present) {
      map['next_attempt_at'] = Variable<DateTime>(nextAttemptAt.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('id: $id, ')
          ..write('entity: $entity, ')
          ..write('entityId: $entityId, ')
          ..write('enqueuedAt: $enqueuedAt, ')
          ..write('attempts: $attempts, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('lastError: $lastError')
          ..write(')'))
        .toString();
  }
}

class $ScheduledNotificationsTable extends ScheduledNotifications
    with TableInfo<$ScheduledNotificationsTable, ScheduledNotificationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduledNotificationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta('entityId');
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fireAtMeta = const VerificationMeta('fireAt');
  @override
  late final GeneratedColumn<DateTime> fireAt = GeneratedColumn<DateTime>(
    'fire_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta('payload');
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, kind, entityId, fireAt, title, body, payload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scheduled_notifications';
  @override
  VerificationContext validateIntegrity(Insertable<ScheduledNotificationRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(_entityIdMeta, entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta));
    }
    if (data.containsKey('fire_at')) {
      context.handle(_fireAtMeta, fireAt.isAcceptableOrUnknown(data['fire_at']!, _fireAtMeta));
    } else if (isInserting) {
      context.missing(_fireAtMeta);
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('body')) {
      context.handle(_bodyMeta, body.isAcceptableOrUnknown(data['body']!, _bodyMeta));
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(_payloadMeta, payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScheduledNotificationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduledNotificationRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      entityId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}entity_id']),
      fireAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}fire_at'])!,
      title: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      body: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}body'])!,
      payload: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}payload']),
    );
  }

  @override
  $ScheduledNotificationsTable createAlias(String alias) {
    return $ScheduledNotificationsTable(attachedDatabase, alias);
  }
}

class ScheduledNotificationRow extends DataClass implements Insertable<ScheduledNotificationRow> {
  final int id;
  final String kind;
  final String? entityId;
  final DateTime fireAt;
  final String title;
  final String body;
  final String? payload;
  const ScheduledNotificationRow({
    required this.id,
    required this.kind,
    this.entityId,
    required this.fireAt,
    required this.title,
    required this.body,
    this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || entityId != null) {
      map['entity_id'] = Variable<String>(entityId);
    }
    map['fire_at'] = Variable<DateTime>(fireAt);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || payload != null) {
      map['payload'] = Variable<String>(payload);
    }
    return map;
  }

  ScheduledNotificationsCompanion toCompanion(bool nullToAbsent) {
    return ScheduledNotificationsCompanion(
      id: Value(id),
      kind: Value(kind),
      entityId: entityId == null && nullToAbsent ? const Value.absent() : Value(entityId),
      fireAt: Value(fireAt),
      title: Value(title),
      body: Value(body),
      payload: payload == null && nullToAbsent ? const Value.absent() : Value(payload),
    );
  }

  factory ScheduledNotificationRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduledNotificationRow(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      entityId: serializer.fromJson<String?>(json['entityId']),
      fireAt: serializer.fromJson<DateTime>(json['fireAt']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      payload: serializer.fromJson<String?>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'entityId': serializer.toJson<String?>(entityId),
      'fireAt': serializer.toJson<DateTime>(fireAt),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'payload': serializer.toJson<String?>(payload),
    };
  }

  ScheduledNotificationRow copyWith({
    int? id,
    String? kind,
    Value<String?> entityId = const Value.absent(),
    DateTime? fireAt,
    String? title,
    String? body,
    Value<String?> payload = const Value.absent(),
  }) => ScheduledNotificationRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    entityId: entityId.present ? entityId.value : this.entityId,
    fireAt: fireAt ?? this.fireAt,
    title: title ?? this.title,
    body: body ?? this.body,
    payload: payload.present ? payload.value : this.payload,
  );
  ScheduledNotificationRow copyWithCompanion(ScheduledNotificationsCompanion data) {
    return ScheduledNotificationRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      fireAt: data.fireAt.present ? data.fireAt.value : this.fireAt,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduledNotificationRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('entityId: $entityId, ')
          ..write('fireAt: $fireAt, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, entityId, fireAt, title, body, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduledNotificationRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.entityId == this.entityId &&
          other.fireAt == this.fireAt &&
          other.title == this.title &&
          other.body == this.body &&
          other.payload == this.payload);
}

class ScheduledNotificationsCompanion extends UpdateCompanion<ScheduledNotificationRow> {
  final Value<int> id;
  final Value<String> kind;
  final Value<String?> entityId;
  final Value<DateTime> fireAt;
  final Value<String> title;
  final Value<String> body;
  final Value<String?> payload;
  const ScheduledNotificationsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.entityId = const Value.absent(),
    this.fireAt = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.payload = const Value.absent(),
  });
  ScheduledNotificationsCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    this.entityId = const Value.absent(),
    required DateTime fireAt,
    required String title,
    required String body,
    this.payload = const Value.absent(),
  }) : kind = Value(kind),
       fireAt = Value(fireAt),
       title = Value(title),
       body = Value(body);
  static Insertable<ScheduledNotificationRow> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<String>? entityId,
    Expression<DateTime>? fireAt,
    Expression<String>? title,
    Expression<String>? body,
    Expression<String>? payload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (entityId != null) 'entity_id': entityId,
      if (fireAt != null) 'fire_at': fireAt,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (payload != null) 'payload': payload,
    });
  }

  ScheduledNotificationsCompanion copyWith({
    Value<int>? id,
    Value<String>? kind,
    Value<String?>? entityId,
    Value<DateTime>? fireAt,
    Value<String>? title,
    Value<String>? body,
    Value<String?>? payload,
  }) {
    return ScheduledNotificationsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      entityId: entityId ?? this.entityId,
      fireAt: fireAt ?? this.fireAt,
      title: title ?? this.title,
      body: body ?? this.body,
      payload: payload ?? this.payload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (fireAt.present) {
      map['fire_at'] = Variable<DateTime>(fireAt.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScheduledNotificationsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('entityId: $entityId, ')
          ..write('fireAt: $fireAt, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }
}

class $ModelInstallsTable extends ModelInstalls with TableInfo<$ModelInstallsTable, ModelInstallRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ModelInstallsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _modelIdMeta = const VerificationMeta('modelId');
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
    'model_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta('fileName');
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
    'bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [modelId, status, fileName, bytes, taskId, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'model_installs';
  @override
  VerificationContext validateIntegrity(Insertable<ModelInstallRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('model_id')) {
      context.handle(_modelIdMeta, modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta));
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta, status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(_fileNameMeta, fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta));
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(_bytesMeta, bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta));
    }
    if (data.containsKey('task_id')) {
      context.handle(_taskIdMeta, taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {modelId};
  @override
  ModelInstallRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ModelInstallRow(
      modelId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}model_id'])!,
      status: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      fileName: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}file_name'])!,
      bytes: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}bytes'])!,
      taskId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}task_id']),
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $ModelInstallsTable createAlias(String alias) {
    return $ModelInstallsTable(attachedDatabase, alias);
  }
}

class ModelInstallRow extends DataClass implements Insertable<ModelInstallRow> {
  final String modelId;
  final String status;
  final String fileName;
  final int bytes;
  final String? taskId;
  final DateTime updatedAt;
  const ModelInstallRow({
    required this.modelId,
    required this.status,
    required this.fileName,
    required this.bytes,
    this.taskId,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['model_id'] = Variable<String>(modelId);
    map['status'] = Variable<String>(status);
    map['file_name'] = Variable<String>(fileName);
    map['bytes'] = Variable<int>(bytes);
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ModelInstallsCompanion toCompanion(bool nullToAbsent) {
    return ModelInstallsCompanion(
      modelId: Value(modelId),
      status: Value(status),
      fileName: Value(fileName),
      bytes: Value(bytes),
      taskId: taskId == null && nullToAbsent ? const Value.absent() : Value(taskId),
      updatedAt: Value(updatedAt),
    );
  }

  factory ModelInstallRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ModelInstallRow(
      modelId: serializer.fromJson<String>(json['modelId']),
      status: serializer.fromJson<String>(json['status']),
      fileName: serializer.fromJson<String>(json['fileName']),
      bytes: serializer.fromJson<int>(json['bytes']),
      taskId: serializer.fromJson<String?>(json['taskId']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'modelId': serializer.toJson<String>(modelId),
      'status': serializer.toJson<String>(status),
      'fileName': serializer.toJson<String>(fileName),
      'bytes': serializer.toJson<int>(bytes),
      'taskId': serializer.toJson<String?>(taskId),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ModelInstallRow copyWith({
    String? modelId,
    String? status,
    String? fileName,
    int? bytes,
    Value<String?> taskId = const Value.absent(),
    DateTime? updatedAt,
  }) => ModelInstallRow(
    modelId: modelId ?? this.modelId,
    status: status ?? this.status,
    fileName: fileName ?? this.fileName,
    bytes: bytes ?? this.bytes,
    taskId: taskId.present ? taskId.value : this.taskId,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ModelInstallRow copyWithCompanion(ModelInstallsCompanion data) {
    return ModelInstallRow(
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      status: data.status.present ? data.status.value : this.status,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ModelInstallRow(')
          ..write('modelId: $modelId, ')
          ..write('status: $status, ')
          ..write('fileName: $fileName, ')
          ..write('bytes: $bytes, ')
          ..write('taskId: $taskId, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(modelId, status, fileName, bytes, taskId, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ModelInstallRow &&
          other.modelId == this.modelId &&
          other.status == this.status &&
          other.fileName == this.fileName &&
          other.bytes == this.bytes &&
          other.taskId == this.taskId &&
          other.updatedAt == this.updatedAt);
}

class ModelInstallsCompanion extends UpdateCompanion<ModelInstallRow> {
  final Value<String> modelId;
  final Value<String> status;
  final Value<String> fileName;
  final Value<int> bytes;
  final Value<String?> taskId;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ModelInstallsCompanion({
    this.modelId = const Value.absent(),
    this.status = const Value.absent(),
    this.fileName = const Value.absent(),
    this.bytes = const Value.absent(),
    this.taskId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ModelInstallsCompanion.insert({
    required String modelId,
    required String status,
    required String fileName,
    this.bytes = const Value.absent(),
    this.taskId = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : modelId = Value(modelId),
       status = Value(status),
       fileName = Value(fileName),
       updatedAt = Value(updatedAt);
  static Insertable<ModelInstallRow> custom({
    Expression<String>? modelId,
    Expression<String>? status,
    Expression<String>? fileName,
    Expression<int>? bytes,
    Expression<String>? taskId,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (modelId != null) 'model_id': modelId,
      if (status != null) 'status': status,
      if (fileName != null) 'file_name': fileName,
      if (bytes != null) 'bytes': bytes,
      if (taskId != null) 'task_id': taskId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ModelInstallsCompanion copyWith({
    Value<String>? modelId,
    Value<String>? status,
    Value<String>? fileName,
    Value<int>? bytes,
    Value<String?>? taskId,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ModelInstallsCompanion(
      modelId: modelId ?? this.modelId,
      status: status ?? this.status,
      fileName: fileName ?? this.fileName,
      bytes: bytes ?? this.bytes,
      taskId: taskId ?? this.taskId,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ModelInstallsCompanion(')
          ..write('modelId: $modelId, ')
          ..write('status: $status, ')
          ..write('fileName: $fileName, ')
          ..write('bytes: $bytes, ')
          ..write('taskId: $taskId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KeyValuesTable extends KeyValues with TableInfo<$KeyValuesTable, KvRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyValuesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_values';
  @override
  VerificationContext validateIntegrity(Insertable<KvRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  KvRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KvRow(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $KeyValuesTable createAlias(String alias) {
    return $KeyValuesTable(attachedDatabase, alias);
  }
}

class KvRow extends DataClass implements Insertable<KvRow> {
  final String key;
  final String value;
  const KvRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  KeyValuesCompanion toCompanion(bool nullToAbsent) {
    return KeyValuesCompanion(key: Value(key), value: Value(value));
  }

  factory KvRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KvRow(key: serializer.fromJson<String>(json['key']), value: serializer.fromJson<String>(json['value']));
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'key': serializer.toJson<String>(key), 'value': serializer.toJson<String>(value)};
  }

  KvRow copyWith({String? key, String? value}) => KvRow(key: key ?? this.key, value: value ?? this.value);
  KvRow copyWithCompanion(KeyValuesCompanion data) {
    return KvRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KvRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is KvRow && other.key == this.key && other.value == this.value);
}

class KeyValuesCompanion extends UpdateCompanion<KvRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const KeyValuesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyValuesCompanion.insert({required String key, required String value, this.rowid = const Value.absent()})
    : key = Value(key),
      value = Value(value);
  static Insertable<KvRow> custom({Expression<String>? key, Expression<String>? value, Expression<int>? rowid}) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyValuesCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return KeyValuesCompanion(key: key ?? this.key, value: value ?? this.value, rowid: rowid ?? this.rowid);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyValuesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DecksTable extends Decks with TableInfo<$DecksTable, DeckRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DecksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 120),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('style'),
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta('folderId');
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagIdsMeta = const VerificationMeta('tagIds');
  @override
  late final GeneratedColumn<String> tagIds = GeneratedColumn<String>(
    'tag_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _isArchivedMeta = const VerificationMeta('isArchived');
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_archived" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _newPerDayMeta = const VerificationMeta('newPerDay');
  @override
  late final GeneratedColumn<int> newPerDay = GeneratedColumn<int>(
    'new_per_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(20),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    name,
    description,
    color,
    icon,
    folderId,
    tagIds,
    isArchived,
    sortOrder,
    newPerDay,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'decks';
  @override
  VerificationContext validateIntegrity(Insertable<DeckRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(_descriptionMeta, description.isAcceptableOrUnknown(data['description']!, _descriptionMeta));
    }
    if (data.containsKey('color')) {
      context.handle(_colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(_iconMeta, icon.isAcceptableOrUnknown(data['icon']!, _iconMeta));
    }
    if (data.containsKey('folder_id')) {
      context.handle(_folderIdMeta, folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta));
    }
    if (data.containsKey('tag_ids')) {
      context.handle(_tagIdsMeta, tagIds.isAcceptableOrUnknown(data['tag_ids']!, _tagIdsMeta));
    }
    if (data.containsKey('is_archived')) {
      context.handle(_isArchivedMeta, isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('new_per_day')) {
      context.handle(_newPerDayMeta, newPerDay.isAcceptableOrUnknown(data['new_per_day']!, _newPerDayMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DeckRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DeckRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      description: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      color: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}color'])!,
      icon: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}icon'])!,
      folderId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}folder_id']),
      tagIds: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}tag_ids'])!,
      isArchived: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_archived'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      newPerDay: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}new_per_day'])!,
    );
  }

  @override
  $DecksTable createAlias(String alias) {
    return $DecksTable(attachedDatabase, alias);
  }
}

class DeckRow extends DataClass implements Insertable<DeckRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String name;
  final String description;
  final int color;
  final String icon;
  final String? folderId;
  final String tagIds;
  final bool isArchived;
  final int sortOrder;
  final int newPerDay;
  const DeckRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.name,
    required this.description,
    required this.color,
    required this.icon,
    this.folderId,
    required this.tagIds,
    required this.isArchived,
    required this.sortOrder,
    required this.newPerDay,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['name'] = Variable<String>(name);
    map['description'] = Variable<String>(description);
    map['color'] = Variable<int>(color);
    map['icon'] = Variable<String>(icon);
    if (!nullToAbsent || folderId != null) {
      map['folder_id'] = Variable<String>(folderId);
    }
    map['tag_ids'] = Variable<String>(tagIds);
    map['is_archived'] = Variable<bool>(isArchived);
    map['sort_order'] = Variable<int>(sortOrder);
    map['new_per_day'] = Variable<int>(newPerDay);
    return map;
  }

  DecksCompanion toCompanion(bool nullToAbsent) {
    return DecksCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      name: Value(name),
      description: Value(description),
      color: Value(color),
      icon: Value(icon),
      folderId: folderId == null && nullToAbsent ? const Value.absent() : Value(folderId),
      tagIds: Value(tagIds),
      isArchived: Value(isArchived),
      sortOrder: Value(sortOrder),
      newPerDay: Value(newPerDay),
    );
  }

  factory DeckRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DeckRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String>(json['description']),
      color: serializer.fromJson<int>(json['color']),
      icon: serializer.fromJson<String>(json['icon']),
      folderId: serializer.fromJson<String?>(json['folderId']),
      tagIds: serializer.fromJson<String>(json['tagIds']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      newPerDay: serializer.fromJson<int>(json['newPerDay']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String>(description),
      'color': serializer.toJson<int>(color),
      'icon': serializer.toJson<String>(icon),
      'folderId': serializer.toJson<String?>(folderId),
      'tagIds': serializer.toJson<String>(tagIds),
      'isArchived': serializer.toJson<bool>(isArchived),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'newPerDay': serializer.toJson<int>(newPerDay),
    };
  }

  DeckRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? name,
    String? description,
    int? color,
    String? icon,
    Value<String?> folderId = const Value.absent(),
    String? tagIds,
    bool? isArchived,
    int? sortOrder,
    int? newPerDay,
  }) => DeckRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    name: name ?? this.name,
    description: description ?? this.description,
    color: color ?? this.color,
    icon: icon ?? this.icon,
    folderId: folderId.present ? folderId.value : this.folderId,
    tagIds: tagIds ?? this.tagIds,
    isArchived: isArchived ?? this.isArchived,
    sortOrder: sortOrder ?? this.sortOrder,
    newPerDay: newPerDay ?? this.newPerDay,
  );
  DeckRow copyWithCompanion(DecksCompanion data) {
    return DeckRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present ? data.description.value : this.description,
      color: data.color.present ? data.color.value : this.color,
      icon: data.icon.present ? data.icon.value : this.icon,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      tagIds: data.tagIds.present ? data.tagIds.value : this.tagIds,
      isArchived: data.isArchived.present ? data.isArchived.value : this.isArchived,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      newPerDay: data.newPerDay.present ? data.newPerDay.value : this.newPerDay,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DeckRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('color: $color, ')
          ..write('icon: $icon, ')
          ..write('folderId: $folderId, ')
          ..write('tagIds: $tagIds, ')
          ..write('isArchived: $isArchived, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('newPerDay: $newPerDay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    name,
    description,
    color,
    icon,
    folderId,
    tagIds,
    isArchived,
    sortOrder,
    newPerDay,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DeckRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.name == this.name &&
          other.description == this.description &&
          other.color == this.color &&
          other.icon == this.icon &&
          other.folderId == this.folderId &&
          other.tagIds == this.tagIds &&
          other.isArchived == this.isArchived &&
          other.sortOrder == this.sortOrder &&
          other.newPerDay == this.newPerDay);
}

class DecksCompanion extends UpdateCompanion<DeckRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> name;
  final Value<String> description;
  final Value<int> color;
  final Value<String> icon;
  final Value<String?> folderId;
  final Value<String> tagIds;
  final Value<bool> isArchived;
  final Value<int> sortOrder;
  final Value<int> newPerDay;
  final Value<int> rowid;
  const DecksCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.color = const Value.absent(),
    this.icon = const Value.absent(),
    this.folderId = const Value.absent(),
    this.tagIds = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.newPerDay = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DecksCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String name,
    this.description = const Value.absent(),
    required int color,
    this.icon = const Value.absent(),
    this.folderId = const Value.absent(),
    this.tagIds = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.newPerDay = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       name = Value(name),
       color = Value(color);
  static Insertable<DeckRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? name,
    Expression<String>? description,
    Expression<int>? color,
    Expression<String>? icon,
    Expression<String>? folderId,
    Expression<String>? tagIds,
    Expression<bool>? isArchived,
    Expression<int>? sortOrder,
    Expression<int>? newPerDay,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (color != null) 'color': color,
      if (icon != null) 'icon': icon,
      if (folderId != null) 'folder_id': folderId,
      if (tagIds != null) 'tag_ids': tagIds,
      if (isArchived != null) 'is_archived': isArchived,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (newPerDay != null) 'new_per_day': newPerDay,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DecksCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? name,
    Value<String>? description,
    Value<int>? color,
    Value<String>? icon,
    Value<String?>? folderId,
    Value<String>? tagIds,
    Value<bool>? isArchived,
    Value<int>? sortOrder,
    Value<int>? newPerDay,
    Value<int>? rowid,
  }) {
    return DecksCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      name: name ?? this.name,
      description: description ?? this.description,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      folderId: folderId ?? this.folderId,
      tagIds: tagIds ?? this.tagIds,
      isArchived: isArchived ?? this.isArchived,
      sortOrder: sortOrder ?? this.sortOrder,
      newPerDay: newPerDay ?? this.newPerDay,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (tagIds.present) {
      map['tag_ids'] = Variable<String>(tagIds.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (newPerDay.present) {
      map['new_per_day'] = Variable<int>(newPerDay.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DecksCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('color: $color, ')
          ..write('icon: $icon, ')
          ..write('folderId: $folderId, ')
          ..write('tagIds: $tagIds, ')
          ..write('isArchived: $isArchived, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('newPerDay: $newPerDay, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CardsTable extends Cards with TableInfo<$CardsTable, CardRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _deckIdMeta = const VerificationMeta('deckId');
  @override
  late final GeneratedColumn<String> deckId = GeneratedColumn<String>(
    'deck_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _frontMeta = const VerificationMeta('front');
  @override
  late final GeneratedColumn<String> front = GeneratedColumn<String>(
    'front',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _backMeta = const VerificationMeta('back');
  @override
  late final GeneratedColumn<String> back = GeneratedColumn<String>(
    'back',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tagIdsMeta = const VerificationMeta('tagIds');
  @override
  late final GeneratedColumn<String> tagIds = GeneratedColumn<String>(
    'tag_ids',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isSuspendedMeta = const VerificationMeta('isSuspended');
  @override
  late final GeneratedColumn<bool> isSuspended = GeneratedColumn<bool>(
    'is_suspended',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_suspended" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _fsrsStateMeta = const VerificationMeta('fsrsState');
  @override
  late final GeneratedColumn<int> fsrsState = GeneratedColumn<int>(
    'fsrs_state',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _stepMeta = const VerificationMeta('step');
  @override
  late final GeneratedColumn<int> step = GeneratedColumn<int>(
    'step',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stabilityMeta = const VerificationMeta('stability');
  @override
  late final GeneratedColumn<double> stability = GeneratedColumn<double>(
    'stability',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _difficultyMeta = const VerificationMeta('difficulty');
  @override
  late final GeneratedColumn<double> difficulty = GeneratedColumn<double>(
    'difficulty',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueMeta = const VerificationMeta('due');
  @override
  late final GeneratedColumn<DateTime> due = GeneratedColumn<DateTime>(
    'due',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastReviewMeta = const VerificationMeta('lastReview');
  @override
  late final GeneratedColumn<DateTime> lastReview = GeneratedColumn<DateTime>(
    'last_review',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repsMeta = const VerificationMeta('reps');
  @override
  late final GeneratedColumn<int> reps = GeneratedColumn<int>(
    'reps',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lapsesMeta = const VerificationMeta('lapses');
  @override
  late final GeneratedColumn<int> lapses = GeneratedColumn<int>(
    'lapses',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _correctMeta = const VerificationMeta('correct');
  @override
  late final GeneratedColumn<int> correct = GeneratedColumn<int>(
    'correct',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _incorrectMeta = const VerificationMeta('incorrect');
  @override
  late final GeneratedColumn<int> incorrect = GeneratedColumn<int>(
    'incorrect',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    deckId,
    front,
    back,
    tagIds,
    sortOrder,
    isSuspended,
    fsrsState,
    step,
    stability,
    difficulty,
    due,
    lastReview,
    reps,
    lapses,
    correct,
    incorrect,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cards';
  @override
  VerificationContext validateIntegrity(Insertable<CardRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('deck_id')) {
      context.handle(_deckIdMeta, deckId.isAcceptableOrUnknown(data['deck_id']!, _deckIdMeta));
    } else if (isInserting) {
      context.missing(_deckIdMeta);
    }
    if (data.containsKey('front')) {
      context.handle(_frontMeta, front.isAcceptableOrUnknown(data['front']!, _frontMeta));
    } else if (isInserting) {
      context.missing(_frontMeta);
    }
    if (data.containsKey('back')) {
      context.handle(_backMeta, back.isAcceptableOrUnknown(data['back']!, _backMeta));
    } else if (isInserting) {
      context.missing(_backMeta);
    }
    if (data.containsKey('tag_ids')) {
      context.handle(_tagIdsMeta, tagIds.isAcceptableOrUnknown(data['tag_ids']!, _tagIdsMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('is_suspended')) {
      context.handle(_isSuspendedMeta, isSuspended.isAcceptableOrUnknown(data['is_suspended']!, _isSuspendedMeta));
    }
    if (data.containsKey('fsrs_state')) {
      context.handle(_fsrsStateMeta, fsrsState.isAcceptableOrUnknown(data['fsrs_state']!, _fsrsStateMeta));
    }
    if (data.containsKey('step')) {
      context.handle(_stepMeta, step.isAcceptableOrUnknown(data['step']!, _stepMeta));
    }
    if (data.containsKey('stability')) {
      context.handle(_stabilityMeta, stability.isAcceptableOrUnknown(data['stability']!, _stabilityMeta));
    }
    if (data.containsKey('difficulty')) {
      context.handle(_difficultyMeta, difficulty.isAcceptableOrUnknown(data['difficulty']!, _difficultyMeta));
    }
    if (data.containsKey('due')) {
      context.handle(_dueMeta, due.isAcceptableOrUnknown(data['due']!, _dueMeta));
    } else if (isInserting) {
      context.missing(_dueMeta);
    }
    if (data.containsKey('last_review')) {
      context.handle(_lastReviewMeta, lastReview.isAcceptableOrUnknown(data['last_review']!, _lastReviewMeta));
    }
    if (data.containsKey('reps')) {
      context.handle(_repsMeta, reps.isAcceptableOrUnknown(data['reps']!, _repsMeta));
    }
    if (data.containsKey('lapses')) {
      context.handle(_lapsesMeta, lapses.isAcceptableOrUnknown(data['lapses']!, _lapsesMeta));
    }
    if (data.containsKey('correct')) {
      context.handle(_correctMeta, correct.isAcceptableOrUnknown(data['correct']!, _correctMeta));
    }
    if (data.containsKey('incorrect')) {
      context.handle(_incorrectMeta, incorrect.isAcceptableOrUnknown(data['incorrect']!, _incorrectMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CardRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      deckId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}deck_id'])!,
      front: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}front'])!,
      back: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}back'])!,
      tagIds: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}tag_ids'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      isSuspended: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_suspended'])!,
      fsrsState: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}fsrs_state'])!,
      step: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}step']),
      stability: attachedDatabase.typeMapping.read(DriftSqlType.double, data['${effectivePrefix}stability']),
      difficulty: attachedDatabase.typeMapping.read(DriftSqlType.double, data['${effectivePrefix}difficulty']),
      due: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}due'])!,
      lastReview: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}last_review']),
      reps: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}reps'])!,
      lapses: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}lapses'])!,
      correct: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}correct'])!,
      incorrect: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}incorrect'])!,
    );
  }

  @override
  $CardsTable createAlias(String alias) {
    return $CardsTable(attachedDatabase, alias);
  }
}

class CardRow extends DataClass implements Insertable<CardRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String deckId;
  final String front;
  final String back;
  final String tagIds;
  final int sortOrder;
  final bool isSuspended;

  /// FSRS: 1 learning, 2 review, 3 relearning. New = never reviewed.
  final int fsrsState;
  final int? step;
  final double? stability;
  final double? difficulty;
  final DateTime due;
  final DateTime? lastReview;
  final int reps;
  final int lapses;
  final int correct;
  final int incorrect;
  const CardRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.deckId,
    required this.front,
    required this.back,
    required this.tagIds,
    required this.sortOrder,
    required this.isSuspended,
    required this.fsrsState,
    this.step,
    this.stability,
    this.difficulty,
    required this.due,
    this.lastReview,
    required this.reps,
    required this.lapses,
    required this.correct,
    required this.incorrect,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['deck_id'] = Variable<String>(deckId);
    map['front'] = Variable<String>(front);
    map['back'] = Variable<String>(back);
    map['tag_ids'] = Variable<String>(tagIds);
    map['sort_order'] = Variable<int>(sortOrder);
    map['is_suspended'] = Variable<bool>(isSuspended);
    map['fsrs_state'] = Variable<int>(fsrsState);
    if (!nullToAbsent || step != null) {
      map['step'] = Variable<int>(step);
    }
    if (!nullToAbsent || stability != null) {
      map['stability'] = Variable<double>(stability);
    }
    if (!nullToAbsent || difficulty != null) {
      map['difficulty'] = Variable<double>(difficulty);
    }
    map['due'] = Variable<DateTime>(due);
    if (!nullToAbsent || lastReview != null) {
      map['last_review'] = Variable<DateTime>(lastReview);
    }
    map['reps'] = Variable<int>(reps);
    map['lapses'] = Variable<int>(lapses);
    map['correct'] = Variable<int>(correct);
    map['incorrect'] = Variable<int>(incorrect);
    return map;
  }

  CardsCompanion toCompanion(bool nullToAbsent) {
    return CardsCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      deckId: Value(deckId),
      front: Value(front),
      back: Value(back),
      tagIds: Value(tagIds),
      sortOrder: Value(sortOrder),
      isSuspended: Value(isSuspended),
      fsrsState: Value(fsrsState),
      step: step == null && nullToAbsent ? const Value.absent() : Value(step),
      stability: stability == null && nullToAbsent ? const Value.absent() : Value(stability),
      difficulty: difficulty == null && nullToAbsent ? const Value.absent() : Value(difficulty),
      due: Value(due),
      lastReview: lastReview == null && nullToAbsent ? const Value.absent() : Value(lastReview),
      reps: Value(reps),
      lapses: Value(lapses),
      correct: Value(correct),
      incorrect: Value(incorrect),
    );
  }

  factory CardRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      deckId: serializer.fromJson<String>(json['deckId']),
      front: serializer.fromJson<String>(json['front']),
      back: serializer.fromJson<String>(json['back']),
      tagIds: serializer.fromJson<String>(json['tagIds']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      isSuspended: serializer.fromJson<bool>(json['isSuspended']),
      fsrsState: serializer.fromJson<int>(json['fsrsState']),
      step: serializer.fromJson<int?>(json['step']),
      stability: serializer.fromJson<double?>(json['stability']),
      difficulty: serializer.fromJson<double?>(json['difficulty']),
      due: serializer.fromJson<DateTime>(json['due']),
      lastReview: serializer.fromJson<DateTime?>(json['lastReview']),
      reps: serializer.fromJson<int>(json['reps']),
      lapses: serializer.fromJson<int>(json['lapses']),
      correct: serializer.fromJson<int>(json['correct']),
      incorrect: serializer.fromJson<int>(json['incorrect']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'deckId': serializer.toJson<String>(deckId),
      'front': serializer.toJson<String>(front),
      'back': serializer.toJson<String>(back),
      'tagIds': serializer.toJson<String>(tagIds),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'isSuspended': serializer.toJson<bool>(isSuspended),
      'fsrsState': serializer.toJson<int>(fsrsState),
      'step': serializer.toJson<int?>(step),
      'stability': serializer.toJson<double?>(stability),
      'difficulty': serializer.toJson<double?>(difficulty),
      'due': serializer.toJson<DateTime>(due),
      'lastReview': serializer.toJson<DateTime?>(lastReview),
      'reps': serializer.toJson<int>(reps),
      'lapses': serializer.toJson<int>(lapses),
      'correct': serializer.toJson<int>(correct),
      'incorrect': serializer.toJson<int>(incorrect),
    };
  }

  CardRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? deckId,
    String? front,
    String? back,
    String? tagIds,
    int? sortOrder,
    bool? isSuspended,
    int? fsrsState,
    Value<int?> step = const Value.absent(),
    Value<double?> stability = const Value.absent(),
    Value<double?> difficulty = const Value.absent(),
    DateTime? due,
    Value<DateTime?> lastReview = const Value.absent(),
    int? reps,
    int? lapses,
    int? correct,
    int? incorrect,
  }) => CardRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    deckId: deckId ?? this.deckId,
    front: front ?? this.front,
    back: back ?? this.back,
    tagIds: tagIds ?? this.tagIds,
    sortOrder: sortOrder ?? this.sortOrder,
    isSuspended: isSuspended ?? this.isSuspended,
    fsrsState: fsrsState ?? this.fsrsState,
    step: step.present ? step.value : this.step,
    stability: stability.present ? stability.value : this.stability,
    difficulty: difficulty.present ? difficulty.value : this.difficulty,
    due: due ?? this.due,
    lastReview: lastReview.present ? lastReview.value : this.lastReview,
    reps: reps ?? this.reps,
    lapses: lapses ?? this.lapses,
    correct: correct ?? this.correct,
    incorrect: incorrect ?? this.incorrect,
  );
  CardRow copyWithCompanion(CardsCompanion data) {
    return CardRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      deckId: data.deckId.present ? data.deckId.value : this.deckId,
      front: data.front.present ? data.front.value : this.front,
      back: data.back.present ? data.back.value : this.back,
      tagIds: data.tagIds.present ? data.tagIds.value : this.tagIds,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      isSuspended: data.isSuspended.present ? data.isSuspended.value : this.isSuspended,
      fsrsState: data.fsrsState.present ? data.fsrsState.value : this.fsrsState,
      step: data.step.present ? data.step.value : this.step,
      stability: data.stability.present ? data.stability.value : this.stability,
      difficulty: data.difficulty.present ? data.difficulty.value : this.difficulty,
      due: data.due.present ? data.due.value : this.due,
      lastReview: data.lastReview.present ? data.lastReview.value : this.lastReview,
      reps: data.reps.present ? data.reps.value : this.reps,
      lapses: data.lapses.present ? data.lapses.value : this.lapses,
      correct: data.correct.present ? data.correct.value : this.correct,
      incorrect: data.incorrect.present ? data.incorrect.value : this.incorrect,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('deckId: $deckId, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('tagIds: $tagIds, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isSuspended: $isSuspended, ')
          ..write('fsrsState: $fsrsState, ')
          ..write('step: $step, ')
          ..write('stability: $stability, ')
          ..write('difficulty: $difficulty, ')
          ..write('due: $due, ')
          ..write('lastReview: $lastReview, ')
          ..write('reps: $reps, ')
          ..write('lapses: $lapses, ')
          ..write('correct: $correct, ')
          ..write('incorrect: $incorrect')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    deckId,
    front,
    back,
    tagIds,
    sortOrder,
    isSuspended,
    fsrsState,
    step,
    stability,
    difficulty,
    due,
    lastReview,
    reps,
    lapses,
    correct,
    incorrect,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.deckId == this.deckId &&
          other.front == this.front &&
          other.back == this.back &&
          other.tagIds == this.tagIds &&
          other.sortOrder == this.sortOrder &&
          other.isSuspended == this.isSuspended &&
          other.fsrsState == this.fsrsState &&
          other.step == this.step &&
          other.stability == this.stability &&
          other.difficulty == this.difficulty &&
          other.due == this.due &&
          other.lastReview == this.lastReview &&
          other.reps == this.reps &&
          other.lapses == this.lapses &&
          other.correct == this.correct &&
          other.incorrect == this.incorrect);
}

class CardsCompanion extends UpdateCompanion<CardRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> deckId;
  final Value<String> front;
  final Value<String> back;
  final Value<String> tagIds;
  final Value<int> sortOrder;
  final Value<bool> isSuspended;
  final Value<int> fsrsState;
  final Value<int?> step;
  final Value<double?> stability;
  final Value<double?> difficulty;
  final Value<DateTime> due;
  final Value<DateTime?> lastReview;
  final Value<int> reps;
  final Value<int> lapses;
  final Value<int> correct;
  final Value<int> incorrect;
  final Value<int> rowid;
  const CardsCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.deckId = const Value.absent(),
    this.front = const Value.absent(),
    this.back = const Value.absent(),
    this.tagIds = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isSuspended = const Value.absent(),
    this.fsrsState = const Value.absent(),
    this.step = const Value.absent(),
    this.stability = const Value.absent(),
    this.difficulty = const Value.absent(),
    this.due = const Value.absent(),
    this.lastReview = const Value.absent(),
    this.reps = const Value.absent(),
    this.lapses = const Value.absent(),
    this.correct = const Value.absent(),
    this.incorrect = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CardsCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String deckId,
    required String front,
    required String back,
    this.tagIds = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.isSuspended = const Value.absent(),
    this.fsrsState = const Value.absent(),
    this.step = const Value.absent(),
    this.stability = const Value.absent(),
    this.difficulty = const Value.absent(),
    required DateTime due,
    this.lastReview = const Value.absent(),
    this.reps = const Value.absent(),
    this.lapses = const Value.absent(),
    this.correct = const Value.absent(),
    this.incorrect = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       deckId = Value(deckId),
       front = Value(front),
       back = Value(back),
       due = Value(due);
  static Insertable<CardRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? deckId,
    Expression<String>? front,
    Expression<String>? back,
    Expression<String>? tagIds,
    Expression<int>? sortOrder,
    Expression<bool>? isSuspended,
    Expression<int>? fsrsState,
    Expression<int>? step,
    Expression<double>? stability,
    Expression<double>? difficulty,
    Expression<DateTime>? due,
    Expression<DateTime>? lastReview,
    Expression<int>? reps,
    Expression<int>? lapses,
    Expression<int>? correct,
    Expression<int>? incorrect,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (deckId != null) 'deck_id': deckId,
      if (front != null) 'front': front,
      if (back != null) 'back': back,
      if (tagIds != null) 'tag_ids': tagIds,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (isSuspended != null) 'is_suspended': isSuspended,
      if (fsrsState != null) 'fsrs_state': fsrsState,
      if (step != null) 'step': step,
      if (stability != null) 'stability': stability,
      if (difficulty != null) 'difficulty': difficulty,
      if (due != null) 'due': due,
      if (lastReview != null) 'last_review': lastReview,
      if (reps != null) 'reps': reps,
      if (lapses != null) 'lapses': lapses,
      if (correct != null) 'correct': correct,
      if (incorrect != null) 'incorrect': incorrect,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CardsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? deckId,
    Value<String>? front,
    Value<String>? back,
    Value<String>? tagIds,
    Value<int>? sortOrder,
    Value<bool>? isSuspended,
    Value<int>? fsrsState,
    Value<int?>? step,
    Value<double?>? stability,
    Value<double?>? difficulty,
    Value<DateTime>? due,
    Value<DateTime?>? lastReview,
    Value<int>? reps,
    Value<int>? lapses,
    Value<int>? correct,
    Value<int>? incorrect,
    Value<int>? rowid,
  }) {
    return CardsCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      deckId: deckId ?? this.deckId,
      front: front ?? this.front,
      back: back ?? this.back,
      tagIds: tagIds ?? this.tagIds,
      sortOrder: sortOrder ?? this.sortOrder,
      isSuspended: isSuspended ?? this.isSuspended,
      fsrsState: fsrsState ?? this.fsrsState,
      step: step ?? this.step,
      stability: stability ?? this.stability,
      difficulty: difficulty ?? this.difficulty,
      due: due ?? this.due,
      lastReview: lastReview ?? this.lastReview,
      reps: reps ?? this.reps,
      lapses: lapses ?? this.lapses,
      correct: correct ?? this.correct,
      incorrect: incorrect ?? this.incorrect,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (deckId.present) {
      map['deck_id'] = Variable<String>(deckId.value);
    }
    if (front.present) {
      map['front'] = Variable<String>(front.value);
    }
    if (back.present) {
      map['back'] = Variable<String>(back.value);
    }
    if (tagIds.present) {
      map['tag_ids'] = Variable<String>(tagIds.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (isSuspended.present) {
      map['is_suspended'] = Variable<bool>(isSuspended.value);
    }
    if (fsrsState.present) {
      map['fsrs_state'] = Variable<int>(fsrsState.value);
    }
    if (step.present) {
      map['step'] = Variable<int>(step.value);
    }
    if (stability.present) {
      map['stability'] = Variable<double>(stability.value);
    }
    if (difficulty.present) {
      map['difficulty'] = Variable<double>(difficulty.value);
    }
    if (due.present) {
      map['due'] = Variable<DateTime>(due.value);
    }
    if (lastReview.present) {
      map['last_review'] = Variable<DateTime>(lastReview.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (lapses.present) {
      map['lapses'] = Variable<int>(lapses.value);
    }
    if (correct.present) {
      map['correct'] = Variable<int>(correct.value);
    }
    if (incorrect.present) {
      map['incorrect'] = Variable<int>(incorrect.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardsCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('deckId: $deckId, ')
          ..write('front: $front, ')
          ..write('back: $back, ')
          ..write('tagIds: $tagIds, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('isSuspended: $isSuspended, ')
          ..write('fsrsState: $fsrsState, ')
          ..write('step: $step, ')
          ..write('stability: $stability, ')
          ..write('difficulty: $difficulty, ')
          ..write('due: $due, ')
          ..write('lastReview: $lastReview, ')
          ..write('reps: $reps, ')
          ..write('lapses: $lapses, ')
          ..write('correct: $correct, ')
          ..write('incorrect: $incorrect, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CardReviewsTable extends CardReviews with TableInfo<$CardReviewsTable, CardReviewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardReviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _cardIdMeta = const VerificationMeta('cardId');
  @override
  late final GeneratedColumn<String> cardId = GeneratedColumn<String>(
    'card_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deckIdMeta = const VerificationMeta('deckId');
  @override
  late final GeneratedColumn<String> deckId = GeneratedColumn<String>(
    'deck_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<int> rating = GeneratedColumn<int>(
    'rating',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateBeforeMeta = const VerificationMeta('stateBefore');
  @override
  late final GeneratedColumn<int> stateBefore = GeneratedColumn<int>(
    'state_before',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewedAtMeta = const VerificationMeta('reviewedAt');
  @override
  late final GeneratedColumn<DateTime> reviewedAt = GeneratedColumn<DateTime>(
    'reviewed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueAfterMeta = const VerificationMeta('dueAfter');
  @override
  late final GeneratedColumn<DateTime> dueAfter = GeneratedColumn<DateTime>(
    'due_after',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta('durationMs');
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    cardId,
    deckId,
    rating,
    stateBefore,
    reviewedAt,
    dueAfter,
    durationMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'card_reviews';
  @override
  VerificationContext validateIntegrity(Insertable<CardReviewRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('card_id')) {
      context.handle(_cardIdMeta, cardId.isAcceptableOrUnknown(data['card_id']!, _cardIdMeta));
    } else if (isInserting) {
      context.missing(_cardIdMeta);
    }
    if (data.containsKey('deck_id')) {
      context.handle(_deckIdMeta, deckId.isAcceptableOrUnknown(data['deck_id']!, _deckIdMeta));
    } else if (isInserting) {
      context.missing(_deckIdMeta);
    }
    if (data.containsKey('rating')) {
      context.handle(_ratingMeta, rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta));
    } else if (isInserting) {
      context.missing(_ratingMeta);
    }
    if (data.containsKey('state_before')) {
      context.handle(_stateBeforeMeta, stateBefore.isAcceptableOrUnknown(data['state_before']!, _stateBeforeMeta));
    } else if (isInserting) {
      context.missing(_stateBeforeMeta);
    }
    if (data.containsKey('reviewed_at')) {
      context.handle(_reviewedAtMeta, reviewedAt.isAcceptableOrUnknown(data['reviewed_at']!, _reviewedAtMeta));
    } else if (isInserting) {
      context.missing(_reviewedAtMeta);
    }
    if (data.containsKey('due_after')) {
      context.handle(_dueAfterMeta, dueAfter.isAcceptableOrUnknown(data['due_after']!, _dueAfterMeta));
    } else if (isInserting) {
      context.missing(_dueAfterMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(_durationMsMeta, durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CardReviewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardReviewRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      cardId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}card_id'])!,
      deckId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}deck_id'])!,
      rating: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rating'])!,
      stateBefore: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}state_before'])!,
      reviewedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}reviewed_at'])!,
      dueAfter: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}due_after'])!,
      durationMs: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}duration_ms']),
    );
  }

  @override
  $CardReviewsTable createAlias(String alias) {
    return $CardReviewsTable(attachedDatabase, alias);
  }
}

class CardReviewRow extends DataClass implements Insertable<CardReviewRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String cardId;
  final String deckId;
  final int rating;
  final int stateBefore;
  final DateTime reviewedAt;
  final DateTime dueAfter;
  final int? durationMs;
  const CardReviewRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.cardId,
    required this.deckId,
    required this.rating,
    required this.stateBefore,
    required this.reviewedAt,
    required this.dueAfter,
    this.durationMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['card_id'] = Variable<String>(cardId);
    map['deck_id'] = Variable<String>(deckId);
    map['rating'] = Variable<int>(rating);
    map['state_before'] = Variable<int>(stateBefore);
    map['reviewed_at'] = Variable<DateTime>(reviewedAt);
    map['due_after'] = Variable<DateTime>(dueAfter);
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    return map;
  }

  CardReviewsCompanion toCompanion(bool nullToAbsent) {
    return CardReviewsCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      cardId: Value(cardId),
      deckId: Value(deckId),
      rating: Value(rating),
      stateBefore: Value(stateBefore),
      reviewedAt: Value(reviewedAt),
      dueAfter: Value(dueAfter),
      durationMs: durationMs == null && nullToAbsent ? const Value.absent() : Value(durationMs),
    );
  }

  factory CardReviewRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardReviewRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      cardId: serializer.fromJson<String>(json['cardId']),
      deckId: serializer.fromJson<String>(json['deckId']),
      rating: serializer.fromJson<int>(json['rating']),
      stateBefore: serializer.fromJson<int>(json['stateBefore']),
      reviewedAt: serializer.fromJson<DateTime>(json['reviewedAt']),
      dueAfter: serializer.fromJson<DateTime>(json['dueAfter']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'cardId': serializer.toJson<String>(cardId),
      'deckId': serializer.toJson<String>(deckId),
      'rating': serializer.toJson<int>(rating),
      'stateBefore': serializer.toJson<int>(stateBefore),
      'reviewedAt': serializer.toJson<DateTime>(reviewedAt),
      'dueAfter': serializer.toJson<DateTime>(dueAfter),
      'durationMs': serializer.toJson<int?>(durationMs),
    };
  }

  CardReviewRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? cardId,
    String? deckId,
    int? rating,
    int? stateBefore,
    DateTime? reviewedAt,
    DateTime? dueAfter,
    Value<int?> durationMs = const Value.absent(),
  }) => CardReviewRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    cardId: cardId ?? this.cardId,
    deckId: deckId ?? this.deckId,
    rating: rating ?? this.rating,
    stateBefore: stateBefore ?? this.stateBefore,
    reviewedAt: reviewedAt ?? this.reviewedAt,
    dueAfter: dueAfter ?? this.dueAfter,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
  );
  CardReviewRow copyWithCompanion(CardReviewsCompanion data) {
    return CardReviewRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      cardId: data.cardId.present ? data.cardId.value : this.cardId,
      deckId: data.deckId.present ? data.deckId.value : this.deckId,
      rating: data.rating.present ? data.rating.value : this.rating,
      stateBefore: data.stateBefore.present ? data.stateBefore.value : this.stateBefore,
      reviewedAt: data.reviewedAt.present ? data.reviewedAt.value : this.reviewedAt,
      dueAfter: data.dueAfter.present ? data.dueAfter.value : this.dueAfter,
      durationMs: data.durationMs.present ? data.durationMs.value : this.durationMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardReviewRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('cardId: $cardId, ')
          ..write('deckId: $deckId, ')
          ..write('rating: $rating, ')
          ..write('stateBefore: $stateBefore, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('dueAfter: $dueAfter, ')
          ..write('durationMs: $durationMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    cardId,
    deckId,
    rating,
    stateBefore,
    reviewedAt,
    dueAfter,
    durationMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardReviewRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.cardId == this.cardId &&
          other.deckId == this.deckId &&
          other.rating == this.rating &&
          other.stateBefore == this.stateBefore &&
          other.reviewedAt == this.reviewedAt &&
          other.dueAfter == this.dueAfter &&
          other.durationMs == this.durationMs);
}

class CardReviewsCompanion extends UpdateCompanion<CardReviewRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> cardId;
  final Value<String> deckId;
  final Value<int> rating;
  final Value<int> stateBefore;
  final Value<DateTime> reviewedAt;
  final Value<DateTime> dueAfter;
  final Value<int?> durationMs;
  final Value<int> rowid;
  const CardReviewsCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.cardId = const Value.absent(),
    this.deckId = const Value.absent(),
    this.rating = const Value.absent(),
    this.stateBefore = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.dueAfter = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CardReviewsCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String cardId,
    required String deckId,
    required int rating,
    required int stateBefore,
    required DateTime reviewedAt,
    required DateTime dueAfter,
    this.durationMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       cardId = Value(cardId),
       deckId = Value(deckId),
       rating = Value(rating),
       stateBefore = Value(stateBefore),
       reviewedAt = Value(reviewedAt),
       dueAfter = Value(dueAfter);
  static Insertable<CardReviewRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? cardId,
    Expression<String>? deckId,
    Expression<int>? rating,
    Expression<int>? stateBefore,
    Expression<DateTime>? reviewedAt,
    Expression<DateTime>? dueAfter,
    Expression<int>? durationMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (cardId != null) 'card_id': cardId,
      if (deckId != null) 'deck_id': deckId,
      if (rating != null) 'rating': rating,
      if (stateBefore != null) 'state_before': stateBefore,
      if (reviewedAt != null) 'reviewed_at': reviewedAt,
      if (dueAfter != null) 'due_after': dueAfter,
      if (durationMs != null) 'duration_ms': durationMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CardReviewsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? cardId,
    Value<String>? deckId,
    Value<int>? rating,
    Value<int>? stateBefore,
    Value<DateTime>? reviewedAt,
    Value<DateTime>? dueAfter,
    Value<int?>? durationMs,
    Value<int>? rowid,
  }) {
    return CardReviewsCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      cardId: cardId ?? this.cardId,
      deckId: deckId ?? this.deckId,
      rating: rating ?? this.rating,
      stateBefore: stateBefore ?? this.stateBefore,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      dueAfter: dueAfter ?? this.dueAfter,
      durationMs: durationMs ?? this.durationMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (cardId.present) {
      map['card_id'] = Variable<String>(cardId.value);
    }
    if (deckId.present) {
      map['deck_id'] = Variable<String>(deckId.value);
    }
    if (rating.present) {
      map['rating'] = Variable<int>(rating.value);
    }
    if (stateBefore.present) {
      map['state_before'] = Variable<int>(stateBefore.value);
    }
    if (reviewedAt.present) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt.value);
    }
    if (dueAfter.present) {
      map['due_after'] = Variable<DateTime>(dueAfter.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardReviewsCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('cardId: $cardId, ')
          ..write('deckId: $deckId, ')
          ..write('rating: $rating, ')
          ..write('stateBefore: $stateBefore, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('dueAfter: $dueAfter, ')
          ..write('durationMs: $durationMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AlarmsTable extends Alarms with TableInfo<$AlarmsTable, AlarmRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlarmsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _minuteMeta = const VerificationMeta('minute');
  @override
  late final GeneratedColumn<int> minute = GeneratedColumn<int>(
    'minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weekdaysMeta = const VerificationMeta('weekdays');
  @override
  late final GeneratedColumn<String> weekdays = GeneratedColumn<String>(
    'weekdays',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _soundMeta = const VerificationMeta('sound');
  @override
  late final GeneratedColumn<String> sound = GeneratedColumn<String>(
    'sound',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('dawn'),
  );
  static const VerificationMeta _vibrateMeta = const VerificationMeta('vibrate');
  @override
  late final GeneratedColumn<bool> vibrate = GeneratedColumn<bool>(
    'vibrate',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("vibrate" IN (0, 1))'),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _snoozeMinutesMeta = const VerificationMeta('snoozeMinutes');
  @override
  late final GeneratedColumn<int> snoozeMinutes = GeneratedColumn<int>(
    'snooze_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(10),
  );
  static const VerificationMeta _gradualVolumeMeta = const VerificationMeta('gradualVolume');
  @override
  late final GeneratedColumn<bool> gradualVolume = GeneratedColumn<bool>(
    'gradual_volume',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("gradual_volume" IN (0, 1))'),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    label,
    minute,
    weekdays,
    enabled,
    sound,
    vibrate,
    snoozeMinutes,
    gradualVolume,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'alarms';
  @override
  VerificationContext validateIntegrity(Insertable<AlarmRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('label')) {
      context.handle(_labelMeta, label.isAcceptableOrUnknown(data['label']!, _labelMeta));
    }
    if (data.containsKey('minute')) {
      context.handle(_minuteMeta, minute.isAcceptableOrUnknown(data['minute']!, _minuteMeta));
    } else if (isInserting) {
      context.missing(_minuteMeta);
    }
    if (data.containsKey('weekdays')) {
      context.handle(_weekdaysMeta, weekdays.isAcceptableOrUnknown(data['weekdays']!, _weekdaysMeta));
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta, enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    if (data.containsKey('sound')) {
      context.handle(_soundMeta, sound.isAcceptableOrUnknown(data['sound']!, _soundMeta));
    }
    if (data.containsKey('vibrate')) {
      context.handle(_vibrateMeta, vibrate.isAcceptableOrUnknown(data['vibrate']!, _vibrateMeta));
    }
    if (data.containsKey('snooze_minutes')) {
      context.handle(
        _snoozeMinutesMeta,
        snoozeMinutes.isAcceptableOrUnknown(data['snooze_minutes']!, _snoozeMinutesMeta),
      );
    }
    if (data.containsKey('gradual_volume')) {
      context.handle(
        _gradualVolumeMeta,
        gradualVolume.isAcceptableOrUnknown(data['gradual_volume']!, _gradualVolumeMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AlarmRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlarmRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      label: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}label'])!,
      minute: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}minute'])!,
      weekdays: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}weekdays'])!,
      enabled: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
      sound: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}sound'])!,
      vibrate: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}vibrate'])!,
      snoozeMinutes: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}snooze_minutes'])!,
      gradualVolume: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}gradual_volume'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $AlarmsTable createAlias(String alias) {
    return $AlarmsTable(attachedDatabase, alias);
  }
}

class AlarmRow extends DataClass implements Insertable<AlarmRow> {
  final int id;
  final String label;
  final int minute;

  /// JSON list of ISO weekdays; empty = one-shot.
  final String weekdays;
  final bool enabled;
  final String sound;
  final bool vibrate;
  final int snoozeMinutes;
  final bool gradualVolume;
  final DateTime createdAt;
  const AlarmRow({
    required this.id,
    required this.label,
    required this.minute,
    required this.weekdays,
    required this.enabled,
    required this.sound,
    required this.vibrate,
    required this.snoozeMinutes,
    required this.gradualVolume,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['label'] = Variable<String>(label);
    map['minute'] = Variable<int>(minute);
    map['weekdays'] = Variable<String>(weekdays);
    map['enabled'] = Variable<bool>(enabled);
    map['sound'] = Variable<String>(sound);
    map['vibrate'] = Variable<bool>(vibrate);
    map['snooze_minutes'] = Variable<int>(snoozeMinutes);
    map['gradual_volume'] = Variable<bool>(gradualVolume);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  AlarmsCompanion toCompanion(bool nullToAbsent) {
    return AlarmsCompanion(
      id: Value(id),
      label: Value(label),
      minute: Value(minute),
      weekdays: Value(weekdays),
      enabled: Value(enabled),
      sound: Value(sound),
      vibrate: Value(vibrate),
      snoozeMinutes: Value(snoozeMinutes),
      gradualVolume: Value(gradualVolume),
      createdAt: Value(createdAt),
    );
  }

  factory AlarmRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlarmRow(
      id: serializer.fromJson<int>(json['id']),
      label: serializer.fromJson<String>(json['label']),
      minute: serializer.fromJson<int>(json['minute']),
      weekdays: serializer.fromJson<String>(json['weekdays']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      sound: serializer.fromJson<String>(json['sound']),
      vibrate: serializer.fromJson<bool>(json['vibrate']),
      snoozeMinutes: serializer.fromJson<int>(json['snoozeMinutes']),
      gradualVolume: serializer.fromJson<bool>(json['gradualVolume']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'label': serializer.toJson<String>(label),
      'minute': serializer.toJson<int>(minute),
      'weekdays': serializer.toJson<String>(weekdays),
      'enabled': serializer.toJson<bool>(enabled),
      'sound': serializer.toJson<String>(sound),
      'vibrate': serializer.toJson<bool>(vibrate),
      'snoozeMinutes': serializer.toJson<int>(snoozeMinutes),
      'gradualVolume': serializer.toJson<bool>(gradualVolume),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  AlarmRow copyWith({
    int? id,
    String? label,
    int? minute,
    String? weekdays,
    bool? enabled,
    String? sound,
    bool? vibrate,
    int? snoozeMinutes,
    bool? gradualVolume,
    DateTime? createdAt,
  }) => AlarmRow(
    id: id ?? this.id,
    label: label ?? this.label,
    minute: minute ?? this.minute,
    weekdays: weekdays ?? this.weekdays,
    enabled: enabled ?? this.enabled,
    sound: sound ?? this.sound,
    vibrate: vibrate ?? this.vibrate,
    snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
    gradualVolume: gradualVolume ?? this.gradualVolume,
    createdAt: createdAt ?? this.createdAt,
  );
  AlarmRow copyWithCompanion(AlarmsCompanion data) {
    return AlarmRow(
      id: data.id.present ? data.id.value : this.id,
      label: data.label.present ? data.label.value : this.label,
      minute: data.minute.present ? data.minute.value : this.minute,
      weekdays: data.weekdays.present ? data.weekdays.value : this.weekdays,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      sound: data.sound.present ? data.sound.value : this.sound,
      vibrate: data.vibrate.present ? data.vibrate.value : this.vibrate,
      snoozeMinutes: data.snoozeMinutes.present ? data.snoozeMinutes.value : this.snoozeMinutes,
      gradualVolume: data.gradualVolume.present ? data.gradualVolume.value : this.gradualVolume,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlarmRow(')
          ..write('id: $id, ')
          ..write('label: $label, ')
          ..write('minute: $minute, ')
          ..write('weekdays: $weekdays, ')
          ..write('enabled: $enabled, ')
          ..write('sound: $sound, ')
          ..write('vibrate: $vibrate, ')
          ..write('snoozeMinutes: $snoozeMinutes, ')
          ..write('gradualVolume: $gradualVolume, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, label, minute, weekdays, enabled, sound, vibrate, snoozeMinutes, gradualVolume, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlarmRow &&
          other.id == this.id &&
          other.label == this.label &&
          other.minute == this.minute &&
          other.weekdays == this.weekdays &&
          other.enabled == this.enabled &&
          other.sound == this.sound &&
          other.vibrate == this.vibrate &&
          other.snoozeMinutes == this.snoozeMinutes &&
          other.gradualVolume == this.gradualVolume &&
          other.createdAt == this.createdAt);
}

class AlarmsCompanion extends UpdateCompanion<AlarmRow> {
  final Value<int> id;
  final Value<String> label;
  final Value<int> minute;
  final Value<String> weekdays;
  final Value<bool> enabled;
  final Value<String> sound;
  final Value<bool> vibrate;
  final Value<int> snoozeMinutes;
  final Value<bool> gradualVolume;
  final Value<DateTime> createdAt;
  const AlarmsCompanion({
    this.id = const Value.absent(),
    this.label = const Value.absent(),
    this.minute = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.enabled = const Value.absent(),
    this.sound = const Value.absent(),
    this.vibrate = const Value.absent(),
    this.snoozeMinutes = const Value.absent(),
    this.gradualVolume = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  AlarmsCompanion.insert({
    this.id = const Value.absent(),
    this.label = const Value.absent(),
    required int minute,
    this.weekdays = const Value.absent(),
    this.enabled = const Value.absent(),
    this.sound = const Value.absent(),
    this.vibrate = const Value.absent(),
    this.snoozeMinutes = const Value.absent(),
    this.gradualVolume = const Value.absent(),
    required DateTime createdAt,
  }) : minute = Value(minute),
       createdAt = Value(createdAt);
  static Insertable<AlarmRow> custom({
    Expression<int>? id,
    Expression<String>? label,
    Expression<int>? minute,
    Expression<String>? weekdays,
    Expression<bool>? enabled,
    Expression<String>? sound,
    Expression<bool>? vibrate,
    Expression<int>? snoozeMinutes,
    Expression<bool>? gradualVolume,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (label != null) 'label': label,
      if (minute != null) 'minute': minute,
      if (weekdays != null) 'weekdays': weekdays,
      if (enabled != null) 'enabled': enabled,
      if (sound != null) 'sound': sound,
      if (vibrate != null) 'vibrate': vibrate,
      if (snoozeMinutes != null) 'snooze_minutes': snoozeMinutes,
      if (gradualVolume != null) 'gradual_volume': gradualVolume,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  AlarmsCompanion copyWith({
    Value<int>? id,
    Value<String>? label,
    Value<int>? minute,
    Value<String>? weekdays,
    Value<bool>? enabled,
    Value<String>? sound,
    Value<bool>? vibrate,
    Value<int>? snoozeMinutes,
    Value<bool>? gradualVolume,
    Value<DateTime>? createdAt,
  }) {
    return AlarmsCompanion(
      id: id ?? this.id,
      label: label ?? this.label,
      minute: minute ?? this.minute,
      weekdays: weekdays ?? this.weekdays,
      enabled: enabled ?? this.enabled,
      sound: sound ?? this.sound,
      vibrate: vibrate ?? this.vibrate,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      gradualVolume: gradualVolume ?? this.gradualVolume,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (minute.present) {
      map['minute'] = Variable<int>(minute.value);
    }
    if (weekdays.present) {
      map['weekdays'] = Variable<String>(weekdays.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (sound.present) {
      map['sound'] = Variable<String>(sound.value);
    }
    if (vibrate.present) {
      map['vibrate'] = Variable<bool>(vibrate.value);
    }
    if (snoozeMinutes.present) {
      map['snooze_minutes'] = Variable<int>(snoozeMinutes.value);
    }
    if (gradualVolume.present) {
      map['gradual_volume'] = Variable<bool>(gradualVolume.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlarmsCompanion(')
          ..write('id: $id, ')
          ..write('label: $label, ')
          ..write('minute: $minute, ')
          ..write('weekdays: $weekdays, ')
          ..write('enabled: $enabled, ')
          ..write('sound: $sound, ')
          ..write('vibrate: $vibrate, ')
          ..write('snoozeMinutes: $snoozeMinutes, ')
          ..write('gradualVolume: $gradualVolume, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $PomodoroSessionsTable extends PomodoroSessions with TableInfo<$PomodoroSessionsTable, PomodoroSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PomodoroSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<int> kind = GeneratedColumn<int>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta('endedAt');
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _plannedSecondsMeta = const VerificationMeta('plannedSeconds');
  @override
  late final GeneratedColumn<int> plannedSeconds = GeneratedColumn<int>(
    'planned_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actualSecondsMeta = const VerificationMeta('actualSeconds');
  @override
  late final GeneratedColumn<int> actualSeconds = GeneratedColumn<int>(
    'actual_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedMeta = const VerificationMeta('completed');
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("completed" IN (0, 1))'),
  );
  static const VerificationMeta _taskIdMeta = const VerificationMeta('taskId');
  @override
  late final GeneratedColumn<String> taskId = GeneratedColumn<String>(
    'task_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    startedAt,
    endedAt,
    plannedSeconds,
    actualSeconds,
    completed,
    taskId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pomodoro_sessions';
  @override
  VerificationContext validateIntegrity(Insertable<PomodoroSessionRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta, startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(_endedAtMeta, endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta));
    } else if (isInserting) {
      context.missing(_endedAtMeta);
    }
    if (data.containsKey('planned_seconds')) {
      context.handle(
        _plannedSecondsMeta,
        plannedSeconds.isAcceptableOrUnknown(data['planned_seconds']!, _plannedSecondsMeta),
      );
    } else if (isInserting) {
      context.missing(_plannedSecondsMeta);
    }
    if (data.containsKey('actual_seconds')) {
      context.handle(
        _actualSecondsMeta,
        actualSeconds.isAcceptableOrUnknown(data['actual_seconds']!, _actualSecondsMeta),
      );
    } else if (isInserting) {
      context.missing(_actualSecondsMeta);
    }
    if (data.containsKey('completed')) {
      context.handle(_completedMeta, completed.isAcceptableOrUnknown(data['completed']!, _completedMeta));
    } else if (isInserting) {
      context.missing(_completedMeta);
    }
    if (data.containsKey('task_id')) {
      context.handle(_taskIdMeta, taskId.isAcceptableOrUnknown(data['task_id']!, _taskIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PomodoroSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PomodoroSessionRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}kind'])!,
      startedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
      endedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}ended_at'])!,
      plannedSeconds: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}planned_seconds'])!,
      actualSeconds: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}actual_seconds'])!,
      completed: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}completed'])!,
      taskId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}task_id']),
    );
  }

  @override
  $PomodoroSessionsTable createAlias(String alias) {
    return $PomodoroSessionsTable(attachedDatabase, alias);
  }
}

class PomodoroSessionRow extends DataClass implements Insertable<PomodoroSessionRow> {
  final int id;

  /// 0 focus, 1 short break, 2 long break.
  final int kind;
  final DateTime startedAt;
  final DateTime endedAt;
  final int plannedSeconds;
  final int actualSeconds;
  final bool completed;
  final String? taskId;
  const PomodoroSessionRow({
    required this.id,
    required this.kind,
    required this.startedAt,
    required this.endedAt,
    required this.plannedSeconds,
    required this.actualSeconds,
    required this.completed,
    this.taskId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<int>(kind);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['ended_at'] = Variable<DateTime>(endedAt);
    map['planned_seconds'] = Variable<int>(plannedSeconds);
    map['actual_seconds'] = Variable<int>(actualSeconds);
    map['completed'] = Variable<bool>(completed);
    if (!nullToAbsent || taskId != null) {
      map['task_id'] = Variable<String>(taskId);
    }
    return map;
  }

  PomodoroSessionsCompanion toCompanion(bool nullToAbsent) {
    return PomodoroSessionsCompanion(
      id: Value(id),
      kind: Value(kind),
      startedAt: Value(startedAt),
      endedAt: Value(endedAt),
      plannedSeconds: Value(plannedSeconds),
      actualSeconds: Value(actualSeconds),
      completed: Value(completed),
      taskId: taskId == null && nullToAbsent ? const Value.absent() : Value(taskId),
    );
  }

  factory PomodoroSessionRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PomodoroSessionRow(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<int>(json['kind']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime>(json['endedAt']),
      plannedSeconds: serializer.fromJson<int>(json['plannedSeconds']),
      actualSeconds: serializer.fromJson<int>(json['actualSeconds']),
      completed: serializer.fromJson<bool>(json['completed']),
      taskId: serializer.fromJson<String?>(json['taskId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<int>(kind),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime>(endedAt),
      'plannedSeconds': serializer.toJson<int>(plannedSeconds),
      'actualSeconds': serializer.toJson<int>(actualSeconds),
      'completed': serializer.toJson<bool>(completed),
      'taskId': serializer.toJson<String?>(taskId),
    };
  }

  PomodoroSessionRow copyWith({
    int? id,
    int? kind,
    DateTime? startedAt,
    DateTime? endedAt,
    int? plannedSeconds,
    int? actualSeconds,
    bool? completed,
    Value<String?> taskId = const Value.absent(),
  }) => PomodoroSessionRow(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt ?? this.endedAt,
    plannedSeconds: plannedSeconds ?? this.plannedSeconds,
    actualSeconds: actualSeconds ?? this.actualSeconds,
    completed: completed ?? this.completed,
    taskId: taskId.present ? taskId.value : this.taskId,
  );
  PomodoroSessionRow copyWithCompanion(PomodoroSessionsCompanion data) {
    return PomodoroSessionRow(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      plannedSeconds: data.plannedSeconds.present ? data.plannedSeconds.value : this.plannedSeconds,
      actualSeconds: data.actualSeconds.present ? data.actualSeconds.value : this.actualSeconds,
      completed: data.completed.present ? data.completed.value : this.completed,
      taskId: data.taskId.present ? data.taskId.value : this.taskId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PomodoroSessionRow(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('plannedSeconds: $plannedSeconds, ')
          ..write('actualSeconds: $actualSeconds, ')
          ..write('completed: $completed, ')
          ..write('taskId: $taskId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, kind, startedAt, endedAt, plannedSeconds, actualSeconds, completed, taskId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PomodoroSessionRow &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.plannedSeconds == this.plannedSeconds &&
          other.actualSeconds == this.actualSeconds &&
          other.completed == this.completed &&
          other.taskId == this.taskId);
}

class PomodoroSessionsCompanion extends UpdateCompanion<PomodoroSessionRow> {
  final Value<int> id;
  final Value<int> kind;
  final Value<DateTime> startedAt;
  final Value<DateTime> endedAt;
  final Value<int> plannedSeconds;
  final Value<int> actualSeconds;
  final Value<bool> completed;
  final Value<String?> taskId;
  const PomodoroSessionsCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.plannedSeconds = const Value.absent(),
    this.actualSeconds = const Value.absent(),
    this.completed = const Value.absent(),
    this.taskId = const Value.absent(),
  });
  PomodoroSessionsCompanion.insert({
    this.id = const Value.absent(),
    required int kind,
    required DateTime startedAt,
    required DateTime endedAt,
    required int plannedSeconds,
    required int actualSeconds,
    required bool completed,
    this.taskId = const Value.absent(),
  }) : kind = Value(kind),
       startedAt = Value(startedAt),
       endedAt = Value(endedAt),
       plannedSeconds = Value(plannedSeconds),
       actualSeconds = Value(actualSeconds),
       completed = Value(completed);
  static Insertable<PomodoroSessionRow> custom({
    Expression<int>? id,
    Expression<int>? kind,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<int>? plannedSeconds,
    Expression<int>? actualSeconds,
    Expression<bool>? completed,
    Expression<String>? taskId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (plannedSeconds != null) 'planned_seconds': plannedSeconds,
      if (actualSeconds != null) 'actual_seconds': actualSeconds,
      if (completed != null) 'completed': completed,
      if (taskId != null) 'task_id': taskId,
    });
  }

  PomodoroSessionsCompanion copyWith({
    Value<int>? id,
    Value<int>? kind,
    Value<DateTime>? startedAt,
    Value<DateTime>? endedAt,
    Value<int>? plannedSeconds,
    Value<int>? actualSeconds,
    Value<bool>? completed,
    Value<String?>? taskId,
  }) {
    return PomodoroSessionsCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      plannedSeconds: plannedSeconds ?? this.plannedSeconds,
      actualSeconds: actualSeconds ?? this.actualSeconds,
      completed: completed ?? this.completed,
      taskId: taskId ?? this.taskId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<int>(kind.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (plannedSeconds.present) {
      map['planned_seconds'] = Variable<int>(plannedSeconds.value);
    }
    if (actualSeconds.present) {
      map['actual_seconds'] = Variable<int>(actualSeconds.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (taskId.present) {
      map['task_id'] = Variable<String>(taskId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PomodoroSessionsCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('plannedSeconds: $plannedSeconds, ')
          ..write('actualSeconds: $actualSeconds, ')
          ..write('completed: $completed, ')
          ..write('taskId: $taskId')
          ..write(')'))
        .toString();
  }
}

class $CountersTable extends Counters with TableInfo<$CountersTable, CounterRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CountersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _revMeta = const VerificationMeta('rev');
  @override
  late final GeneratedColumn<int> rev = GeneratedColumn<int>(
    'rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 80),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('touch_app'),
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<int> target = GeneratedColumn<int>(
    'target',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
    'count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _stepMeta = const VerificationMeta('step');
  @override
  late final GeneratedColumn<int> step = GeneratedColumn<int>(
    'step',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta('completedAt');
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    name,
    description,
    icon,
    color,
    target,
    count,
    step,
    sortOrder,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'counters';
  @override
  VerificationContext validateIntegrity(Insertable<CounterRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta, updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta, deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('rev')) {
      context.handle(_revMeta, rev.isAcceptableOrUnknown(data['rev']!, _revMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(_descriptionMeta, description.isAcceptableOrUnknown(data['description']!, _descriptionMeta));
    }
    if (data.containsKey('icon')) {
      context.handle(_iconMeta, icon.isAcceptableOrUnknown(data['icon']!, _iconMeta));
    }
    if (data.containsKey('color')) {
      context.handle(_colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('target')) {
      context.handle(_targetMeta, target.isAcceptableOrUnknown(data['target']!, _targetMeta));
    }
    if (data.containsKey('count')) {
      context.handle(_countMeta, count.isAcceptableOrUnknown(data['count']!, _countMeta));
    }
    if (data.containsKey('step')) {
      context.handle(_stepMeta, step.isAcceptableOrUnknown(data['step']!, _stepMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta, sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    if (data.containsKey('completed_at')) {
      context.handle(_completedAtMeta, completedAt.isAcceptableOrUnknown(data['completed_at']!, _completedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CounterRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CounterRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      updatedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}updated_at'])!,
      deletedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      rev: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}rev'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      description: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      icon: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}icon'])!,
      color: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}color'])!,
      target: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}target']),
      count: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}count'])!,
      step: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}step'])!,
      sortOrder: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
      completedAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}completed_at']),
    );
  }

  @override
  $CountersTable createAlias(String alias) {
    return $CountersTable(attachedDatabase, alias);
  }
}

class CounterRow extends DataClass implements Insertable<CounterRow> {
  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int rev;
  final String name;
  final String description;
  final String icon;
  final int color;
  final int? target;
  final int count;
  final int step;
  final int sortOrder;
  final DateTime? completedAt;
  const CounterRow({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.rev,
    required this.name,
    required this.description,
    required this.icon,
    required this.color,
    this.target,
    required this.count,
    required this.step,
    required this.sortOrder,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    map['rev'] = Variable<int>(rev);
    map['name'] = Variable<String>(name);
    map['description'] = Variable<String>(description);
    map['icon'] = Variable<String>(icon);
    map['color'] = Variable<int>(color);
    if (!nullToAbsent || target != null) {
      map['target'] = Variable<int>(target);
    }
    map['count'] = Variable<int>(count);
    map['step'] = Variable<int>(step);
    map['sort_order'] = Variable<int>(sortOrder);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  CountersCompanion toCompanion(bool nullToAbsent) {
    return CountersCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      deletedAt: deletedAt == null && nullToAbsent ? const Value.absent() : Value(deletedAt),
      rev: Value(rev),
      name: Value(name),
      description: Value(description),
      icon: Value(icon),
      color: Value(color),
      target: target == null && nullToAbsent ? const Value.absent() : Value(target),
      count: Value(count),
      step: Value(step),
      sortOrder: Value(sortOrder),
      completedAt: completedAt == null && nullToAbsent ? const Value.absent() : Value(completedAt),
    );
  }

  factory CounterRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CounterRow(
      id: serializer.fromJson<String>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      rev: serializer.fromJson<int>(json['rev']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String>(json['description']),
      icon: serializer.fromJson<String>(json['icon']),
      color: serializer.fromJson<int>(json['color']),
      target: serializer.fromJson<int?>(json['target']),
      count: serializer.fromJson<int>(json['count']),
      step: serializer.fromJson<int>(json['step']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'rev': serializer.toJson<int>(rev),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String>(description),
      'icon': serializer.toJson<String>(icon),
      'color': serializer.toJson<int>(color),
      'target': serializer.toJson<int?>(target),
      'count': serializer.toJson<int>(count),
      'step': serializer.toJson<int>(step),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  CounterRow copyWith({
    String? id,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<DateTime?> deletedAt = const Value.absent(),
    int? rev,
    String? name,
    String? description,
    String? icon,
    int? color,
    Value<int?> target = const Value.absent(),
    int? count,
    int? step,
    int? sortOrder,
    Value<DateTime?> completedAt = const Value.absent(),
  }) => CounterRow(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    rev: rev ?? this.rev,
    name: name ?? this.name,
    description: description ?? this.description,
    icon: icon ?? this.icon,
    color: color ?? this.color,
    target: target.present ? target.value : this.target,
    count: count ?? this.count,
    step: step ?? this.step,
    sortOrder: sortOrder ?? this.sortOrder,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  CounterRow copyWithCompanion(CountersCompanion data) {
    return CounterRow(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      rev: data.rev.present ? data.rev.value : this.rev,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present ? data.description.value : this.description,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      target: data.target.present ? data.target.value : this.target,
      count: data.count.present ? data.count.value : this.count,
      step: data.step.present ? data.step.value : this.step,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      completedAt: data.completedAt.present ? data.completedAt.value : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CounterRow(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('target: $target, ')
          ..write('count: $count, ')
          ..write('step: $step, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    deletedAt,
    rev,
    name,
    description,
    icon,
    color,
    target,
    count,
    step,
    sortOrder,
    completedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CounterRow &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.deletedAt == this.deletedAt &&
          other.rev == this.rev &&
          other.name == this.name &&
          other.description == this.description &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.target == this.target &&
          other.count == this.count &&
          other.step == this.step &&
          other.sortOrder == this.sortOrder &&
          other.completedAt == this.completedAt);
}

class CountersCompanion extends UpdateCompanion<CounterRow> {
  final Value<String> id;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<DateTime?> deletedAt;
  final Value<int> rev;
  final Value<String> name;
  final Value<String> description;
  final Value<String> icon;
  final Value<int> color;
  final Value<int?> target;
  final Value<int> count;
  final Value<int> step;
  final Value<int> sortOrder;
  final Value<DateTime?> completedAt;
  final Value<int> rowid;
  const CountersCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.target = const Value.absent(),
    this.count = const Value.absent(),
    this.step = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CountersCompanion.insert({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.deletedAt = const Value.absent(),
    this.rev = const Value.absent(),
    required String name,
    this.description = const Value.absent(),
    this.icon = const Value.absent(),
    required int color,
    this.target = const Value.absent(),
    this.count = const Value.absent(),
    this.step = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt),
       name = Value(name),
       color = Value(color);
  static Insertable<CounterRow> custom({
    Expression<String>? id,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? deletedAt,
    Expression<int>? rev,
    Expression<String>? name,
    Expression<String>? description,
    Expression<String>? icon,
    Expression<int>? color,
    Expression<int>? target,
    Expression<int>? count,
    Expression<int>? step,
    Expression<int>? sortOrder,
    Expression<DateTime>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rev != null) 'rev': rev,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (target != null) 'target': target,
      if (count != null) 'count': count,
      if (step != null) 'step': step,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CountersCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<DateTime?>? deletedAt,
    Value<int>? rev,
    Value<String>? name,
    Value<String>? description,
    Value<String>? icon,
    Value<int>? color,
    Value<int?>? target,
    Value<int>? count,
    Value<int>? step,
    Value<int>? sortOrder,
    Value<DateTime?>? completedAt,
    Value<int>? rowid,
  }) {
    return CountersCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rev: rev ?? this.rev,
      name: name ?? this.name,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      target: target ?? this.target,
      count: count ?? this.count,
      step: step ?? this.step,
      sortOrder: sortOrder ?? this.sortOrder,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (rev.present) {
      map['rev'] = Variable<int>(rev.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (target.present) {
      map['target'] = Variable<int>(target.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (step.present) {
      map['step'] = Variable<int>(step.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CountersCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rev: $rev, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('target: $target, ')
          ..write('count: $count, ')
          ..write('step: $step, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CounterEventsTable extends CounterEvents with TableInfo<$CounterEventsTable, CounterEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CounterEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _counterIdMeta = const VerificationMeta('counterId');
  @override
  late final GeneratedColumn<String> counterId = GeneratedColumn<String>(
    'counter_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deltaMeta = const VerificationMeta('delta');
  @override
  late final GeneratedColumn<int> delta = GeneratedColumn<int>(
    'delta',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueAfterMeta = const VerificationMeta('valueAfter');
  @override
  late final GeneratedColumn<int> valueAfter = GeneratedColumn<int>(
    'value_after',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, counterId, delta, valueAfter, at];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'counter_events';
  @override
  VerificationContext validateIntegrity(Insertable<CounterEventRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('counter_id')) {
      context.handle(_counterIdMeta, counterId.isAcceptableOrUnknown(data['counter_id']!, _counterIdMeta));
    } else if (isInserting) {
      context.missing(_counterIdMeta);
    }
    if (data.containsKey('delta')) {
      context.handle(_deltaMeta, delta.isAcceptableOrUnknown(data['delta']!, _deltaMeta));
    } else if (isInserting) {
      context.missing(_deltaMeta);
    }
    if (data.containsKey('value_after')) {
      context.handle(_valueAfterMeta, valueAfter.isAcceptableOrUnknown(data['value_after']!, _valueAfterMeta));
    } else if (isInserting) {
      context.missing(_valueAfterMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CounterEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CounterEventRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      counterId: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}counter_id'])!,
      delta: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}delta'])!,
      valueAfter: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}value_after'])!,
      at: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}at'])!,
    );
  }

  @override
  $CounterEventsTable createAlias(String alias) {
    return $CounterEventsTable(attachedDatabase, alias);
  }
}

class CounterEventRow extends DataClass implements Insertable<CounterEventRow> {
  final int id;
  final String counterId;
  final int delta;
  final int valueAfter;
  final DateTime at;
  const CounterEventRow({
    required this.id,
    required this.counterId,
    required this.delta,
    required this.valueAfter,
    required this.at,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['counter_id'] = Variable<String>(counterId);
    map['delta'] = Variable<int>(delta);
    map['value_after'] = Variable<int>(valueAfter);
    map['at'] = Variable<DateTime>(at);
    return map;
  }

  CounterEventsCompanion toCompanion(bool nullToAbsent) {
    return CounterEventsCompanion(
      id: Value(id),
      counterId: Value(counterId),
      delta: Value(delta),
      valueAfter: Value(valueAfter),
      at: Value(at),
    );
  }

  factory CounterEventRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CounterEventRow(
      id: serializer.fromJson<int>(json['id']),
      counterId: serializer.fromJson<String>(json['counterId']),
      delta: serializer.fromJson<int>(json['delta']),
      valueAfter: serializer.fromJson<int>(json['valueAfter']),
      at: serializer.fromJson<DateTime>(json['at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'counterId': serializer.toJson<String>(counterId),
      'delta': serializer.toJson<int>(delta),
      'valueAfter': serializer.toJson<int>(valueAfter),
      'at': serializer.toJson<DateTime>(at),
    };
  }

  CounterEventRow copyWith({int? id, String? counterId, int? delta, int? valueAfter, DateTime? at}) => CounterEventRow(
    id: id ?? this.id,
    counterId: counterId ?? this.counterId,
    delta: delta ?? this.delta,
    valueAfter: valueAfter ?? this.valueAfter,
    at: at ?? this.at,
  );
  CounterEventRow copyWithCompanion(CounterEventsCompanion data) {
    return CounterEventRow(
      id: data.id.present ? data.id.value : this.id,
      counterId: data.counterId.present ? data.counterId.value : this.counterId,
      delta: data.delta.present ? data.delta.value : this.delta,
      valueAfter: data.valueAfter.present ? data.valueAfter.value : this.valueAfter,
      at: data.at.present ? data.at.value : this.at,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CounterEventRow(')
          ..write('id: $id, ')
          ..write('counterId: $counterId, ')
          ..write('delta: $delta, ')
          ..write('valueAfter: $valueAfter, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, counterId, delta, valueAfter, at);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CounterEventRow &&
          other.id == this.id &&
          other.counterId == this.counterId &&
          other.delta == this.delta &&
          other.valueAfter == this.valueAfter &&
          other.at == this.at);
}

class CounterEventsCompanion extends UpdateCompanion<CounterEventRow> {
  final Value<int> id;
  final Value<String> counterId;
  final Value<int> delta;
  final Value<int> valueAfter;
  final Value<DateTime> at;
  const CounterEventsCompanion({
    this.id = const Value.absent(),
    this.counterId = const Value.absent(),
    this.delta = const Value.absent(),
    this.valueAfter = const Value.absent(),
    this.at = const Value.absent(),
  });
  CounterEventsCompanion.insert({
    this.id = const Value.absent(),
    required String counterId,
    required int delta,
    required int valueAfter,
    required DateTime at,
  }) : counterId = Value(counterId),
       delta = Value(delta),
       valueAfter = Value(valueAfter),
       at = Value(at);
  static Insertable<CounterEventRow> custom({
    Expression<int>? id,
    Expression<String>? counterId,
    Expression<int>? delta,
    Expression<int>? valueAfter,
    Expression<DateTime>? at,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (counterId != null) 'counter_id': counterId,
      if (delta != null) 'delta': delta,
      if (valueAfter != null) 'value_after': valueAfter,
      if (at != null) 'at': at,
    });
  }

  CounterEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? counterId,
    Value<int>? delta,
    Value<int>? valueAfter,
    Value<DateTime>? at,
  }) {
    return CounterEventsCompanion(
      id: id ?? this.id,
      counterId: counterId ?? this.counterId,
      delta: delta ?? this.delta,
      valueAfter: valueAfter ?? this.valueAfter,
      at: at ?? this.at,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (counterId.present) {
      map['counter_id'] = Variable<String>(counterId.value);
    }
    if (delta.present) {
      map['delta'] = Variable<int>(delta.value);
    }
    if (valueAfter.present) {
      map['value_after'] = Variable<int>(valueAfter.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CounterEventsCompanion(')
          ..write('id: $id, ')
          ..write('counterId: $counterId, ')
          ..write('delta: $delta, ')
          ..write('valueAfter: $valueAfter, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }
}

class $GlossaryEntriesTable extends GlossaryEntries with TableInfo<$GlossaryEntriesTable, GlossaryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GlossaryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _arabicMeta = const VerificationMeta('arabic');
  @override
  late final GeneratedColumn<String> arabic = GeneratedColumn<String>(
    'arabic',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _englishMeta = const VerificationMeta('english');
  @override
  late final GeneratedColumn<String> english = GeneratedColumn<String>(
    'english',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, arabic, english, note, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'glossary_entries';
  @override
  VerificationContext validateIntegrity(Insertable<GlossaryRow> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('arabic')) {
      context.handle(_arabicMeta, arabic.isAcceptableOrUnknown(data['arabic']!, _arabicMeta));
    } else if (isInserting) {
      context.missing(_arabicMeta);
    }
    if (data.containsKey('english')) {
      context.handle(_englishMeta, english.isAcceptableOrUnknown(data['english']!, _englishMeta));
    } else if (isInserting) {
      context.missing(_englishMeta);
    }
    if (data.containsKey('note')) {
      context.handle(_noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta, createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GlossaryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GlossaryRow(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      arabic: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}arabic'])!,
      english: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}english'])!,
      note: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}note'])!,
      createdAt: attachedDatabase.typeMapping.read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $GlossaryEntriesTable createAlias(String alias) {
    return $GlossaryEntriesTable(attachedDatabase, alias);
  }
}

class GlossaryRow extends DataClass implements Insertable<GlossaryRow> {
  final int id;
  final String arabic;
  final String english;
  final String note;
  final DateTime createdAt;
  const GlossaryRow({
    required this.id,
    required this.arabic,
    required this.english,
    required this.note,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['arabic'] = Variable<String>(arabic);
    map['english'] = Variable<String>(english);
    map['note'] = Variable<String>(note);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  GlossaryEntriesCompanion toCompanion(bool nullToAbsent) {
    return GlossaryEntriesCompanion(
      id: Value(id),
      arabic: Value(arabic),
      english: Value(english),
      note: Value(note),
      createdAt: Value(createdAt),
    );
  }

  factory GlossaryRow.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GlossaryRow(
      id: serializer.fromJson<int>(json['id']),
      arabic: serializer.fromJson<String>(json['arabic']),
      english: serializer.fromJson<String>(json['english']),
      note: serializer.fromJson<String>(json['note']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'arabic': serializer.toJson<String>(arabic),
      'english': serializer.toJson<String>(english),
      'note': serializer.toJson<String>(note),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  GlossaryRow copyWith({int? id, String? arabic, String? english, String? note, DateTime? createdAt}) => GlossaryRow(
    id: id ?? this.id,
    arabic: arabic ?? this.arabic,
    english: english ?? this.english,
    note: note ?? this.note,
    createdAt: createdAt ?? this.createdAt,
  );
  GlossaryRow copyWithCompanion(GlossaryEntriesCompanion data) {
    return GlossaryRow(
      id: data.id.present ? data.id.value : this.id,
      arabic: data.arabic.present ? data.arabic.value : this.arabic,
      english: data.english.present ? data.english.value : this.english,
      note: data.note.present ? data.note.value : this.note,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GlossaryRow(')
          ..write('id: $id, ')
          ..write('arabic: $arabic, ')
          ..write('english: $english, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, arabic, english, note, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GlossaryRow &&
          other.id == this.id &&
          other.arabic == this.arabic &&
          other.english == this.english &&
          other.note == this.note &&
          other.createdAt == this.createdAt);
}

class GlossaryEntriesCompanion extends UpdateCompanion<GlossaryRow> {
  final Value<int> id;
  final Value<String> arabic;
  final Value<String> english;
  final Value<String> note;
  final Value<DateTime> createdAt;
  const GlossaryEntriesCompanion({
    this.id = const Value.absent(),
    this.arabic = const Value.absent(),
    this.english = const Value.absent(),
    this.note = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  GlossaryEntriesCompanion.insert({
    this.id = const Value.absent(),
    required String arabic,
    required String english,
    this.note = const Value.absent(),
    required DateTime createdAt,
  }) : arabic = Value(arabic),
       english = Value(english),
       createdAt = Value(createdAt);
  static Insertable<GlossaryRow> custom({
    Expression<int>? id,
    Expression<String>? arabic,
    Expression<String>? english,
    Expression<String>? note,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (arabic != null) 'arabic': arabic,
      if (english != null) 'english': english,
      if (note != null) 'note': note,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  GlossaryEntriesCompanion copyWith({
    Value<int>? id,
    Value<String>? arabic,
    Value<String>? english,
    Value<String>? note,
    Value<DateTime>? createdAt,
  }) {
    return GlossaryEntriesCompanion(
      id: id ?? this.id,
      arabic: arabic ?? this.arabic,
      english: english ?? this.english,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (arabic.present) {
      map['arabic'] = Variable<String>(arabic.value);
    }
    if (english.present) {
      map['english'] = Variable<String>(english.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GlossaryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('arabic: $arabic, ')
          ..write('english: $english, ')
          ..write('note: $note, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $FoldersTable folders = $FoldersTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $NoteRevisionsTable noteRevisions = $NoteRevisionsTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $TaskCompletionsTable taskCompletions = $TaskCompletionsTable(this);
  late final $AttachmentsTable attachments = $AttachmentsTable(this);
  late final $CapturesTable captures = $CapturesTable(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  late final $ScheduledNotificationsTable scheduledNotifications = $ScheduledNotificationsTable(this);
  late final $ModelInstallsTable modelInstalls = $ModelInstallsTable(this);
  late final $KeyValuesTable keyValues = $KeyValuesTable(this);
  late final $DecksTable decks = $DecksTable(this);
  late final $CardsTable cards = $CardsTable(this);
  late final $CardReviewsTable cardReviews = $CardReviewsTable(this);
  late final $AlarmsTable alarms = $AlarmsTable(this);
  late final $PomodoroSessionsTable pomodoroSessions = $PomodoroSessionsTable(this);
  late final $CountersTable counters = $CountersTable(this);
  late final $CounterEventsTable counterEvents = $CounterEventsTable(this);
  late final $GlossaryEntriesTable glossaryEntries = $GlossaryEntriesTable(this);
  late final Index idxNotesList = Index(
    'idx_notes_list',
    'CREATE INDEX idx_notes_list ON notes (deleted_at, is_archived, is_pinned, updated_at)',
  );
  late final Index idxNotesFolder = Index('idx_notes_folder', 'CREATE INDEX idx_notes_folder ON notes (folder_id)');
  late final Index idxNotesRemind = Index('idx_notes_remind', 'CREATE INDEX idx_notes_remind ON notes (remind_at)');
  late final Index idxRevNote = Index(
    'idx_rev_note',
    'CREATE INDEX idx_rev_note ON note_revisions (note_id, created_at)',
  );
  late final Index idxTasksDue = Index(
    'idx_tasks_due',
    'CREATE INDEX idx_tasks_due ON tasks (deleted_at, is_done, due_date)',
  );
  late final Index idxTasksParent = Index('idx_tasks_parent', 'CREATE INDEX idx_tasks_parent ON tasks (parent_id)');
  late final Index idxTasksPlanned = Index(
    'idx_tasks_planned',
    'CREATE INDEX idx_tasks_planned ON tasks (planned_for)',
  );
  late final Index idxCompletionTaskDate = Index(
    'idx_completion_task_date',
    'CREATE UNIQUE INDEX idx_completion_task_date ON task_completions (task_id, occurrence_date)',
  );
  late final Index idxAttachOwner = Index(
    'idx_attach_owner',
    'CREATE INDEX idx_attach_owner ON attachments (owner_type, owner_id)',
  );
  late final Index idxCaptureStatus = Index(
    'idx_capture_status',
    'CREATE INDEX idx_capture_status ON captures (status)',
  );
  late final Index idxOutboxEntity = Index(
    'idx_outbox_entity',
    'CREATE UNIQUE INDEX idx_outbox_entity ON sync_outbox (entity, entity_id)',
  );
  late final Index idxCardsDeck = Index('idx_cards_deck', 'CREATE INDEX idx_cards_deck ON cards (deck_id, sort_order)');
  late final Index idxCardsDue = Index(
    'idx_cards_due',
    'CREATE INDEX idx_cards_due ON cards (deleted_at, is_suspended, due)',
  );
  late final Index idxReviewsCard = Index(
    'idx_reviews_card',
    'CREATE INDEX idx_reviews_card ON card_reviews (card_id, reviewed_at)',
  );
  late final Index idxPomodoroStarted = Index(
    'idx_pomodoro_started',
    'CREATE INDEX idx_pomodoro_started ON pomodoro_sessions (started_at)',
  );
  late final Index idxCounterEvents = Index(
    'idx_counter_events',
    'CREATE INDEX idx_counter_events ON counter_events (counter_id, at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    folders,
    tags,
    notes,
    noteRevisions,
    tasks,
    taskCompletions,
    attachments,
    captures,
    syncOutbox,
    scheduledNotifications,
    modelInstalls,
    keyValues,
    decks,
    cards,
    cardReviews,
    alarms,
    pomodoroSessions,
    counters,
    counterEvents,
    glossaryEntries,
    idxNotesList,
    idxNotesFolder,
    idxNotesRemind,
    idxRevNote,
    idxTasksDue,
    idxTasksParent,
    idxTasksPlanned,
    idxCompletionTaskDate,
    idxAttachOwner,
    idxCaptureStatus,
    idxOutboxEntity,
    idxCardsDeck,
    idxCardsDue,
    idxReviewsCard,
    idxPomodoroStarted,
    idxCounterEvents,
  ];
}

typedef $$FoldersTableCreateCompanionBuilder = FoldersCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String name,
  required int color,
  Value<String> icon,
  Value<int> kind,
  Value<int> sortOrder,
  Value<int> lock,
  Value<int> rowid,
});
typedef $$FoldersTableUpdateCompanionBuilder = FoldersCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> name,
  Value<int> color,
  Value<String> icon,
  Value<int> kind,
  Value<int> sortOrder,
  Value<int> lock,
  Value<int> rowid,
});

class $$FoldersTableFilterComposer extends Composer<_$AppDatabase, $FoldersTable> {
  $$FoldersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get color => $composableBuilder(column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get icon => $composableBuilder(column: $table.icon, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lock => $composableBuilder(column: $table.lock, builder: (column) => ColumnFilters(column));
}

class $$FoldersTableOrderingComposer extends Composer<_$AppDatabase, $FoldersTable> {
  $$FoldersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lock =>
      $composableBuilder(column: $table.lock, builder: (column) => ColumnOrderings(column));
}

class $$FoldersTableAnnotationComposer extends Composer<_$AppDatabase, $FoldersTable> {
  $$FoldersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get name => $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get color => $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get icon => $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get lock => $composableBuilder(column: $table.lock, builder: (column) => column);
}

class $$FoldersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FoldersTable,
          FolderRow,
          $$FoldersTableFilterComposer,
          $$FoldersTableOrderingComposer,
          $$FoldersTableAnnotationComposer,
          $$FoldersTableCreateCompanionBuilder,
          $$FoldersTableUpdateCompanionBuilder,
          (FolderRow, BaseReferences<_$AppDatabase, $FoldersTable, FolderRow>),
          FolderRow,
          PrefetchHooks Function()
        > {
  $$FoldersTableTableManager(_$AppDatabase db, $FoldersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$FoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$FoldersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$FoldersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> lock = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FoldersCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                color: color,
                icon: icon,
                kind: kind,
                sortOrder: sortOrder,
                lock: lock,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String name,
                required int color,
                Value<String> icon = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> lock = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FoldersCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                color: color,
                icon: icon,
                kind: kind,
                sortOrder: sortOrder,
                lock: lock,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FoldersTable, FolderRow>(table),
                  BaseReferences<_$AppDatabase, $FoldersTable, FolderRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FoldersTable,
      FolderRow,
      $$FoldersTableFilterComposer,
      $$FoldersTableOrderingComposer,
      $$FoldersTableAnnotationComposer,
      $$FoldersTableCreateCompanionBuilder,
      $$FoldersTableUpdateCompanionBuilder,
      (FolderRow, BaseReferences<_$AppDatabase, $FoldersTable, FolderRow>),
      FolderRow,
      PrefetchHooks Function()
    >;
typedef $$TagsTableCreateCompanionBuilder = TagsCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String name,
  required int color,
  Value<int> sortOrder,
  Value<int> rowid,
});
typedef $$TagsTableUpdateCompanionBuilder = TagsCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> name,
  Value<int> color,
  Value<int> sortOrder,
  Value<int> rowid,
});

class $$TagsTableFilterComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get color => $composableBuilder(column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));
}

class $$TagsTableOrderingComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$TagsTableAnnotationComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get name => $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get color => $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TagsTable,
          TagRow,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (TagRow, BaseReferences<_$AppDatabase, $TagsTable, TagRow>),
          TagRow,
          PrefetchHooks Function()
        > {
  $$TagsTableTableManager(_$AppDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$TagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                color: color,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String name,
                required int color,
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TagsCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                color: color,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TagsTable, TagRow>(table),
                  BaseReferences<_$AppDatabase, $TagsTable, TagRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TagsTable,
      TagRow,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (TagRow, BaseReferences<_$AppDatabase, $TagsTable, TagRow>),
      TagRow,
      PrefetchHooks Function()
    >;
typedef $$NotesTableCreateCompanionBuilder = NotesCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> title,
  Value<String> body,
  Value<String> plainText,
  Value<String?> folderId,
  Value<String> tagIds,
  Value<int> tint,
  Value<bool> isPinned,
  Value<bool> isFavorite,
  Value<bool> isArchived,
  Value<int> source,
  Value<DateTime?> trashedAt,
  Value<int> kind,
  Value<String?> codeLanguage,
  Value<double?> fontSize,
  Value<int> sortOrder,
  Value<String?> sourceCaptureId,
  Value<String?> cardStyle,
  Value<int?> cardColor,
  Value<int> lock,
  Value<String?> cipher,
  Value<String?> remindAt,
  Value<int> rowid,
});
typedef $$NotesTableUpdateCompanionBuilder = NotesCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> title,
  Value<String> body,
  Value<String> plainText,
  Value<String?> folderId,
  Value<String> tagIds,
  Value<int> tint,
  Value<bool> isPinned,
  Value<bool> isFavorite,
  Value<bool> isArchived,
  Value<int> source,
  Value<DateTime?> trashedAt,
  Value<int> kind,
  Value<String?> codeLanguage,
  Value<double?> fontSize,
  Value<int> sortOrder,
  Value<String?> sourceCaptureId,
  Value<String?> cardStyle,
  Value<int?> cardColor,
  Value<int> lock,
  Value<String?> cipher,
  Value<String?> remindAt,
  Value<int> rowid,
});

class $$NotesTableFilterComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get plainText =>
      $composableBuilder(column: $table.plainText, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get tint => $composableBuilder(column: $table.tint, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isFavorite =>
      $composableBuilder(column: $table.isFavorite, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isArchived =>
      $composableBuilder(column: $table.isArchived, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get source =>
      $composableBuilder(column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get codeLanguage =>
      $composableBuilder(column: $table.codeLanguage, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get fontSize =>
      $composableBuilder(column: $table.fontSize, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceCaptureId =>
      $composableBuilder(column: $table.sourceCaptureId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cardStyle =>
      $composableBuilder(column: $table.cardStyle, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get cardColor =>
      $composableBuilder(column: $table.cardColor, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lock => $composableBuilder(column: $table.lock, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cipher =>
      $composableBuilder(column: $table.cipher, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remindAt =>
      $composableBuilder(column: $table.remindAt, builder: (column) => ColumnFilters(column));
}

class $$NotesTableOrderingComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get plainText =>
      $composableBuilder(column: $table.plainText, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get tint =>
      $composableBuilder(column: $table.tint, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isPinned =>
      $composableBuilder(column: $table.isPinned, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isFavorite =>
      $composableBuilder(column: $table.isFavorite, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isArchived =>
      $composableBuilder(column: $table.isArchived, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get source =>
      $composableBuilder(column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get codeLanguage =>
      $composableBuilder(column: $table.codeLanguage, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get fontSize =>
      $composableBuilder(column: $table.fontSize, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceCaptureId =>
      $composableBuilder(column: $table.sourceCaptureId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cardStyle =>
      $composableBuilder(column: $table.cardStyle, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get cardColor =>
      $composableBuilder(column: $table.cardColor, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lock =>
      $composableBuilder(column: $table.lock, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cipher =>
      $composableBuilder(column: $table.cipher, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remindAt =>
      $composableBuilder(column: $table.remindAt, builder: (column) => ColumnOrderings(column));
}

class $$NotesTableAnnotationComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body => $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get plainText => $composableBuilder(column: $table.plainText, builder: (column) => column);

  GeneratedColumn<String> get folderId => $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get tagIds => $composableBuilder(column: $table.tagIds, builder: (column) => column);

  GeneratedColumn<int> get tint => $composableBuilder(column: $table.tint, builder: (column) => column);

  GeneratedColumn<bool> get isPinned => $composableBuilder(column: $table.isPinned, builder: (column) => column);

  GeneratedColumn<bool> get isFavorite => $composableBuilder(column: $table.isFavorite, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(column: $table.isArchived, builder: (column) => column);

  GeneratedColumn<int> get source => $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<DateTime> get trashedAt => $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get codeLanguage =>
      $composableBuilder(column: $table.codeLanguage, builder: (column) => column);

  GeneratedColumn<double> get fontSize => $composableBuilder(column: $table.fontSize, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get sourceCaptureId =>
      $composableBuilder(column: $table.sourceCaptureId, builder: (column) => column);

  GeneratedColumn<String> get cardStyle => $composableBuilder(column: $table.cardStyle, builder: (column) => column);

  GeneratedColumn<int> get cardColor => $composableBuilder(column: $table.cardColor, builder: (column) => column);

  GeneratedColumn<int> get lock => $composableBuilder(column: $table.lock, builder: (column) => column);

  GeneratedColumn<String> get cipher => $composableBuilder(column: $table.cipher, builder: (column) => column);

  GeneratedColumn<String> get remindAt => $composableBuilder(column: $table.remindAt, builder: (column) => column);
}

class $$NotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotesTable,
          NoteRow,
          $$NotesTableFilterComposer,
          $$NotesTableOrderingComposer,
          $$NotesTableAnnotationComposer,
          $$NotesTableCreateCompanionBuilder,
          $$NotesTableUpdateCompanionBuilder,
          (NoteRow, BaseReferences<_$AppDatabase, $NotesTable, NoteRow>),
          NoteRow,
          PrefetchHooks Function()
        > {
  $$NotesTableTableManager(_$AppDatabase db, $NotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String> plainText = const Value.absent(),
                Value<String?> folderId = const Value.absent(),
                Value<String> tagIds = const Value.absent(),
                Value<int> tint = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> source = const Value.absent(),
                Value<DateTime?> trashedAt = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<String?> codeLanguage = const Value.absent(),
                Value<double?> fontSize = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> sourceCaptureId = const Value.absent(),
                Value<String?> cardStyle = const Value.absent(),
                Value<int?> cardColor = const Value.absent(),
                Value<int> lock = const Value.absent(),
                Value<String?> cipher = const Value.absent(),
                Value<String?> remindAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                title: title,
                body: body,
                plainText: plainText,
                folderId: folderId,
                tagIds: tagIds,
                tint: tint,
                isPinned: isPinned,
                isFavorite: isFavorite,
                isArchived: isArchived,
                source: source,
                trashedAt: trashedAt,
                kind: kind,
                codeLanguage: codeLanguage,
                fontSize: fontSize,
                sortOrder: sortOrder,
                sourceCaptureId: sourceCaptureId,
                cardStyle: cardStyle,
                cardColor: cardColor,
                lock: lock,
                cipher: cipher,
                remindAt: remindAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String> plainText = const Value.absent(),
                Value<String?> folderId = const Value.absent(),
                Value<String> tagIds = const Value.absent(),
                Value<int> tint = const Value.absent(),
                Value<bool> isPinned = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> source = const Value.absent(),
                Value<DateTime?> trashedAt = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<String?> codeLanguage = const Value.absent(),
                Value<double?> fontSize = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> sourceCaptureId = const Value.absent(),
                Value<String?> cardStyle = const Value.absent(),
                Value<int?> cardColor = const Value.absent(),
                Value<int> lock = const Value.absent(),
                Value<String?> cipher = const Value.absent(),
                Value<String?> remindAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                title: title,
                body: body,
                plainText: plainText,
                folderId: folderId,
                tagIds: tagIds,
                tint: tint,
                isPinned: isPinned,
                isFavorite: isFavorite,
                isArchived: isArchived,
                source: source,
                trashedAt: trashedAt,
                kind: kind,
                codeLanguage: codeLanguage,
                fontSize: fontSize,
                sortOrder: sortOrder,
                sourceCaptureId: sourceCaptureId,
                cardStyle: cardStyle,
                cardColor: cardColor,
                lock: lock,
                cipher: cipher,
                remindAt: remindAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NotesTable, NoteRow>(table),
                  BaseReferences<_$AppDatabase, $NotesTable, NoteRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotesTable,
      NoteRow,
      $$NotesTableFilterComposer,
      $$NotesTableOrderingComposer,
      $$NotesTableAnnotationComposer,
      $$NotesTableCreateCompanionBuilder,
      $$NotesTableUpdateCompanionBuilder,
      (NoteRow, BaseReferences<_$AppDatabase, $NotesTable, NoteRow>),
      NoteRow,
      PrefetchHooks Function()
    >;
typedef $$NoteRevisionsTableCreateCompanionBuilder = NoteRevisionsCompanion Function({
  Value<int> id,
  required String noteId,
  required String title,
  required String body,
  required String plainText,
  required DateTime createdAt,
});
typedef $$NoteRevisionsTableUpdateCompanionBuilder = NoteRevisionsCompanion Function({
  Value<int> id,
  Value<String> noteId,
  Value<String> title,
  Value<String> body,
  Value<String> plainText,
  Value<DateTime> createdAt,
});

class $$NoteRevisionsTableFilterComposer extends Composer<_$AppDatabase, $NoteRevisionsTable> {
  $$NoteRevisionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get plainText =>
      $composableBuilder(column: $table.plainText, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$NoteRevisionsTableOrderingComposer extends Composer<_$AppDatabase, $NoteRevisionsTable> {
  $$NoteRevisionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get noteId =>
      $composableBuilder(column: $table.noteId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get plainText =>
      $composableBuilder(column: $table.plainText, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$NoteRevisionsTableAnnotationComposer extends Composer<_$AppDatabase, $NoteRevisionsTable> {
  $$NoteRevisionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get noteId => $composableBuilder(column: $table.noteId, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body => $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get plainText => $composableBuilder(column: $table.plainText, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$NoteRevisionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NoteRevisionsTable,
          NoteRevisionRow,
          $$NoteRevisionsTableFilterComposer,
          $$NoteRevisionsTableOrderingComposer,
          $$NoteRevisionsTableAnnotationComposer,
          $$NoteRevisionsTableCreateCompanionBuilder,
          $$NoteRevisionsTableUpdateCompanionBuilder,
          (NoteRevisionRow, BaseReferences<_$AppDatabase, $NoteRevisionsTable, NoteRevisionRow>),
          NoteRevisionRow,
          PrefetchHooks Function()
        > {
  $$NoteRevisionsTableTableManager(_$AppDatabase db, $NoteRevisionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$NoteRevisionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$NoteRevisionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$NoteRevisionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> noteId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String> plainText = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => NoteRevisionsCompanion(
                id: id,
                noteId: noteId,
                title: title,
                body: body,
                plainText: plainText,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String noteId,
                required String title,
                required String body,
                required String plainText,
                required DateTime createdAt,
              }) => NoteRevisionsCompanion.insert(
                id: id,
                noteId: noteId,
                title: title,
                body: body,
                plainText: plainText,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NoteRevisionsTable, NoteRevisionRow>(table),
                  BaseReferences<_$AppDatabase, $NoteRevisionsTable, NoteRevisionRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NoteRevisionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NoteRevisionsTable,
      NoteRevisionRow,
      $$NoteRevisionsTableFilterComposer,
      $$NoteRevisionsTableOrderingComposer,
      $$NoteRevisionsTableAnnotationComposer,
      $$NoteRevisionsTableCreateCompanionBuilder,
      $$NoteRevisionsTableUpdateCompanionBuilder,
      (NoteRevisionRow, BaseReferences<_$AppDatabase, $NoteRevisionsTable, NoteRevisionRow>),
      NoteRevisionRow,
      PrefetchHooks Function()
    >;
typedef $$TasksTableCreateCompanionBuilder = TasksCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String title,
  Value<String> notes,
  Value<int> priority,
  Value<String?> dueDate,
  Value<int?> dueMinute,
  Value<int?> reminderMinutesBefore,
  Value<bool> isDone,
  Value<DateTime?> completedAt,
  Value<String?> folderId,
  Value<String> tagIds,
  Value<String?> parentId,
  Value<int> sortOrder,
  Value<String?> recurrence,
  Value<String?> plannedFor,
  Value<String?> sourceCaptureId,
  Value<DateTime?> trashedAt,
  Value<int> urgency,
  Value<int> kind,
  Value<String?> remindAt,
  Value<bool> isDeadline,
  Value<String?> whenPhrase,
  Value<int> rowid,
});
typedef $$TasksTableUpdateCompanionBuilder = TasksCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> title,
  Value<String> notes,
  Value<int> priority,
  Value<String?> dueDate,
  Value<int?> dueMinute,
  Value<int?> reminderMinutesBefore,
  Value<bool> isDone,
  Value<DateTime?> completedAt,
  Value<String?> folderId,
  Value<String> tagIds,
  Value<String?> parentId,
  Value<int> sortOrder,
  Value<String?> recurrence,
  Value<String?> plannedFor,
  Value<String?> sourceCaptureId,
  Value<DateTime?> trashedAt,
  Value<int> urgency,
  Value<int> kind,
  Value<String?> remindAt,
  Value<bool> isDeadline,
  Value<String?> whenPhrase,
  Value<int> rowid,
});

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dueMinute =>
      $composableBuilder(column: $table.dueMinute, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reminderMinutesBefore =>
      $composableBuilder(column: $table.reminderMinutesBefore, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDone =>
      $composableBuilder(column: $table.isDone, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recurrence =>
      $composableBuilder(column: $table.recurrence, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get plannedFor =>
      $composableBuilder(column: $table.plannedFor, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceCaptureId =>
      $composableBuilder(column: $table.sourceCaptureId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get urgency =>
      $composableBuilder(column: $table.urgency, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remindAt =>
      $composableBuilder(column: $table.remindAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isDeadline =>
      $composableBuilder(column: $table.isDeadline, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get whenPhrase =>
      $composableBuilder(column: $table.whenPhrase, builder: (column) => ColumnFilters(column));
}

class $$TasksTableOrderingComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get dueDate =>
      $composableBuilder(column: $table.dueDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dueMinute =>
      $composableBuilder(column: $table.dueMinute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reminderMinutesBefore =>
      $composableBuilder(column: $table.reminderMinutesBefore, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDone =>
      $composableBuilder(column: $table.isDone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recurrence =>
      $composableBuilder(column: $table.recurrence, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get plannedFor =>
      $composableBuilder(column: $table.plannedFor, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceCaptureId =>
      $composableBuilder(column: $table.sourceCaptureId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get trashedAt =>
      $composableBuilder(column: $table.trashedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get urgency =>
      $composableBuilder(column: $table.urgency, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remindAt =>
      $composableBuilder(column: $table.remindAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isDeadline =>
      $composableBuilder(column: $table.isDeadline, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get whenPhrase =>
      $composableBuilder(column: $table.whenPhrase, builder: (column) => ColumnOrderings(column));
}

class $$TasksTableAnnotationComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get notes => $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get priority => $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<String> get dueDate => $composableBuilder(column: $table.dueDate, builder: (column) => column);

  GeneratedColumn<int> get dueMinute => $composableBuilder(column: $table.dueMinute, builder: (column) => column);

  GeneratedColumn<int> get reminderMinutesBefore =>
      $composableBuilder(column: $table.reminderMinutesBefore, builder: (column) => column);

  GeneratedColumn<bool> get isDone => $composableBuilder(column: $table.isDone, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => column);

  GeneratedColumn<String> get folderId => $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get tagIds => $composableBuilder(column: $table.tagIds, builder: (column) => column);

  GeneratedColumn<String> get parentId => $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get recurrence => $composableBuilder(column: $table.recurrence, builder: (column) => column);

  GeneratedColumn<String> get plannedFor => $composableBuilder(column: $table.plannedFor, builder: (column) => column);

  GeneratedColumn<String> get sourceCaptureId =>
      $composableBuilder(column: $table.sourceCaptureId, builder: (column) => column);

  GeneratedColumn<DateTime> get trashedAt => $composableBuilder(column: $table.trashedAt, builder: (column) => column);

  GeneratedColumn<int> get urgency => $composableBuilder(column: $table.urgency, builder: (column) => column);

  GeneratedColumn<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get remindAt => $composableBuilder(column: $table.remindAt, builder: (column) => column);

  GeneratedColumn<bool> get isDeadline => $composableBuilder(column: $table.isDeadline, builder: (column) => column);

  GeneratedColumn<String> get whenPhrase => $composableBuilder(column: $table.whenPhrase, builder: (column) => column);
}

class $$TasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasksTable,
          TaskRow,
          $$TasksTableFilterComposer,
          $$TasksTableOrderingComposer,
          $$TasksTableAnnotationComposer,
          $$TasksTableCreateCompanionBuilder,
          $$TasksTableUpdateCompanionBuilder,
          (TaskRow, BaseReferences<_$AppDatabase, $TasksTable, TaskRow>),
          TaskRow,
          PrefetchHooks Function()
        > {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<String?> dueDate = const Value.absent(),
                Value<int?> dueMinute = const Value.absent(),
                Value<int?> reminderMinutesBefore = const Value.absent(),
                Value<bool> isDone = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<String?> folderId = const Value.absent(),
                Value<String> tagIds = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> recurrence = const Value.absent(),
                Value<String?> plannedFor = const Value.absent(),
                Value<String?> sourceCaptureId = const Value.absent(),
                Value<DateTime?> trashedAt = const Value.absent(),
                Value<int> urgency = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<String?> remindAt = const Value.absent(),
                Value<bool> isDeadline = const Value.absent(),
                Value<String?> whenPhrase = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                title: title,
                notes: notes,
                priority: priority,
                dueDate: dueDate,
                dueMinute: dueMinute,
                reminderMinutesBefore: reminderMinutesBefore,
                isDone: isDone,
                completedAt: completedAt,
                folderId: folderId,
                tagIds: tagIds,
                parentId: parentId,
                sortOrder: sortOrder,
                recurrence: recurrence,
                plannedFor: plannedFor,
                sourceCaptureId: sourceCaptureId,
                trashedAt: trashedAt,
                urgency: urgency,
                kind: kind,
                remindAt: remindAt,
                isDeadline: isDeadline,
                whenPhrase: whenPhrase,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String title,
                Value<String> notes = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<String?> dueDate = const Value.absent(),
                Value<int?> dueMinute = const Value.absent(),
                Value<int?> reminderMinutesBefore = const Value.absent(),
                Value<bool> isDone = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<String?> folderId = const Value.absent(),
                Value<String> tagIds = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String?> recurrence = const Value.absent(),
                Value<String?> plannedFor = const Value.absent(),
                Value<String?> sourceCaptureId = const Value.absent(),
                Value<DateTime?> trashedAt = const Value.absent(),
                Value<int> urgency = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<String?> remindAt = const Value.absent(),
                Value<bool> isDeadline = const Value.absent(),
                Value<String?> whenPhrase = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TasksCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                title: title,
                notes: notes,
                priority: priority,
                dueDate: dueDate,
                dueMinute: dueMinute,
                reminderMinutesBefore: reminderMinutesBefore,
                isDone: isDone,
                completedAt: completedAt,
                folderId: folderId,
                tagIds: tagIds,
                parentId: parentId,
                sortOrder: sortOrder,
                recurrence: recurrence,
                plannedFor: plannedFor,
                sourceCaptureId: sourceCaptureId,
                trashedAt: trashedAt,
                urgency: urgency,
                kind: kind,
                remindAt: remindAt,
                isDeadline: isDeadline,
                whenPhrase: whenPhrase,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasksTable, TaskRow>(table),
                  BaseReferences<_$AppDatabase, $TasksTable, TaskRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasksTable,
      TaskRow,
      $$TasksTableFilterComposer,
      $$TasksTableOrderingComposer,
      $$TasksTableAnnotationComposer,
      $$TasksTableCreateCompanionBuilder,
      $$TasksTableUpdateCompanionBuilder,
      (TaskRow, BaseReferences<_$AppDatabase, $TasksTable, TaskRow>),
      TaskRow,
      PrefetchHooks Function()
    >;
typedef $$TaskCompletionsTableCreateCompanionBuilder = TaskCompletionsCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String taskId,
  required String occurrenceDate,
  required DateTime completedAt,
  Value<int> rowid,
});
typedef $$TaskCompletionsTableUpdateCompanionBuilder = TaskCompletionsCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> taskId,
  Value<String> occurrenceDate,
  Value<DateTime> completedAt,
  Value<int> rowid,
});

class $$TaskCompletionsTableFilterComposer extends Composer<_$AppDatabase, $TaskCompletionsTable> {
  $$TaskCompletionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get occurrenceDate =>
      $composableBuilder(column: $table.occurrenceDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnFilters(column));
}

class $$TaskCompletionsTableOrderingComposer extends Composer<_$AppDatabase, $TaskCompletionsTable> {
  $$TaskCompletionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get occurrenceDate =>
      $composableBuilder(column: $table.occurrenceDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnOrderings(column));
}

class $$TaskCompletionsTableAnnotationComposer extends Composer<_$AppDatabase, $TaskCompletionsTable> {
  $$TaskCompletionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get taskId => $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<String> get occurrenceDate =>
      $composableBuilder(column: $table.occurrenceDate, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => column);
}

class $$TaskCompletionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TaskCompletionsTable,
          CompletionRow,
          $$TaskCompletionsTableFilterComposer,
          $$TaskCompletionsTableOrderingComposer,
          $$TaskCompletionsTableAnnotationComposer,
          $$TaskCompletionsTableCreateCompanionBuilder,
          $$TaskCompletionsTableUpdateCompanionBuilder,
          (CompletionRow, BaseReferences<_$AppDatabase, $TaskCompletionsTable, CompletionRow>),
          CompletionRow,
          PrefetchHooks Function()
        > {
  $$TaskCompletionsTableTableManager(_$AppDatabase db, $TaskCompletionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$TaskCompletionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$TaskCompletionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$TaskCompletionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> taskId = const Value.absent(),
                Value<String> occurrenceDate = const Value.absent(),
                Value<DateTime> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TaskCompletionsCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                taskId: taskId,
                occurrenceDate: occurrenceDate,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String taskId,
                required String occurrenceDate,
                required DateTime completedAt,
                Value<int> rowid = const Value.absent(),
              }) => TaskCompletionsCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                taskId: taskId,
                occurrenceDate: occurrenceDate,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TaskCompletionsTable, CompletionRow>(table),
                  BaseReferences<_$AppDatabase, $TaskCompletionsTable, CompletionRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TaskCompletionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TaskCompletionsTable,
      CompletionRow,
      $$TaskCompletionsTableFilterComposer,
      $$TaskCompletionsTableOrderingComposer,
      $$TaskCompletionsTableAnnotationComposer,
      $$TaskCompletionsTableCreateCompanionBuilder,
      $$TaskCompletionsTableUpdateCompanionBuilder,
      (CompletionRow, BaseReferences<_$AppDatabase, $TaskCompletionsTable, CompletionRow>),
      CompletionRow,
      PrefetchHooks Function()
    >;
typedef $$AttachmentsTableCreateCompanionBuilder = AttachmentsCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String fileName,
  required String mimeType,
  required int sizeBytes,
  required String sha256,
  required String relativePath,
  Value<int> ownerType,
  Value<String?> ownerId,
  Value<String?> remoteKey,
  Value<int?> gridX,
  Value<int?> gridY,
  Value<int> gridW,
  Value<int> gridH,
  Value<int> sortOrder,
  Value<bool> isEncrypted,
  Value<int> rowid,
});
typedef $$AttachmentsTableUpdateCompanionBuilder = AttachmentsCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> fileName,
  Value<String> mimeType,
  Value<int> sizeBytes,
  Value<String> sha256,
  Value<String> relativePath,
  Value<int> ownerType,
  Value<String?> ownerId,
  Value<String?> remoteKey,
  Value<int?> gridX,
  Value<int?> gridY,
  Value<int> gridW,
  Value<int> gridH,
  Value<int> sortOrder,
  Value<bool> isEncrypted,
  Value<int> rowid,
});

class $$AttachmentsTableFilterComposer extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get relativePath =>
      $composableBuilder(column: $table.relativePath, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get ownerType =>
      $composableBuilder(column: $table.ownerType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remoteKey =>
      $composableBuilder(column: $table.remoteKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get gridX => $composableBuilder(column: $table.gridX, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get gridY => $composableBuilder(column: $table.gridY, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get gridW => $composableBuilder(column: $table.gridW, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get gridH => $composableBuilder(column: $table.gridH, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isEncrypted =>
      $composableBuilder(column: $table.isEncrypted, builder: (column) => ColumnFilters(column));
}

class $$AttachmentsTableOrderingComposer extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sha256 =>
      $composableBuilder(column: $table.sha256, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get relativePath =>
      $composableBuilder(column: $table.relativePath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get ownerType =>
      $composableBuilder(column: $table.ownerType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remoteKey =>
      $composableBuilder(column: $table.remoteKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get gridX =>
      $composableBuilder(column: $table.gridX, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get gridY =>
      $composableBuilder(column: $table.gridY, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get gridW =>
      $composableBuilder(column: $table.gridW, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get gridH =>
      $composableBuilder(column: $table.gridH, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isEncrypted =>
      $composableBuilder(column: $table.isEncrypted, builder: (column) => ColumnOrderings(column));
}

class $$AttachmentsTableAnnotationComposer extends Composer<_$AppDatabase, $AttachmentsTable> {
  $$AttachmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get fileName => $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get mimeType => $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes => $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get sha256 => $composableBuilder(column: $table.sha256, builder: (column) => column);

  GeneratedColumn<String> get relativePath =>
      $composableBuilder(column: $table.relativePath, builder: (column) => column);

  GeneratedColumn<int> get ownerType => $composableBuilder(column: $table.ownerType, builder: (column) => column);

  GeneratedColumn<String> get ownerId => $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get remoteKey => $composableBuilder(column: $table.remoteKey, builder: (column) => column);

  GeneratedColumn<int> get gridX => $composableBuilder(column: $table.gridX, builder: (column) => column);

  GeneratedColumn<int> get gridY => $composableBuilder(column: $table.gridY, builder: (column) => column);

  GeneratedColumn<int> get gridW => $composableBuilder(column: $table.gridW, builder: (column) => column);

  GeneratedColumn<int> get gridH => $composableBuilder(column: $table.gridH, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get isEncrypted => $composableBuilder(column: $table.isEncrypted, builder: (column) => column);
}

class $$AttachmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AttachmentsTable,
          AttachmentRow,
          $$AttachmentsTableFilterComposer,
          $$AttachmentsTableOrderingComposer,
          $$AttachmentsTableAnnotationComposer,
          $$AttachmentsTableCreateCompanionBuilder,
          $$AttachmentsTableUpdateCompanionBuilder,
          (AttachmentRow, BaseReferences<_$AppDatabase, $AttachmentsTable, AttachmentRow>),
          AttachmentRow,
          PrefetchHooks Function()
        > {
  $$AttachmentsTableTableManager(_$AppDatabase db, $AttachmentsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$AttachmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$AttachmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$AttachmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<String> sha256 = const Value.absent(),
                Value<String> relativePath = const Value.absent(),
                Value<int> ownerType = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> remoteKey = const Value.absent(),
                Value<int?> gridX = const Value.absent(),
                Value<int?> gridY = const Value.absent(),
                Value<int> gridW = const Value.absent(),
                Value<int> gridH = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<bool> isEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentsCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                sha256: sha256,
                relativePath: relativePath,
                ownerType: ownerType,
                ownerId: ownerId,
                remoteKey: remoteKey,
                gridX: gridX,
                gridY: gridY,
                gridW: gridW,
                gridH: gridH,
                sortOrder: sortOrder,
                isEncrypted: isEncrypted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String fileName,
                required String mimeType,
                required int sizeBytes,
                required String sha256,
                required String relativePath,
                Value<int> ownerType = const Value.absent(),
                Value<String?> ownerId = const Value.absent(),
                Value<String?> remoteKey = const Value.absent(),
                Value<int?> gridX = const Value.absent(),
                Value<int?> gridY = const Value.absent(),
                Value<int> gridW = const Value.absent(),
                Value<int> gridH = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<bool> isEncrypted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AttachmentsCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                fileName: fileName,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                sha256: sha256,
                relativePath: relativePath,
                ownerType: ownerType,
                ownerId: ownerId,
                remoteKey: remoteKey,
                gridX: gridX,
                gridY: gridY,
                gridW: gridW,
                gridH: gridH,
                sortOrder: sortOrder,
                isEncrypted: isEncrypted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AttachmentsTable, AttachmentRow>(table),
                  BaseReferences<_$AppDatabase, $AttachmentsTable, AttachmentRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AttachmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AttachmentsTable,
      AttachmentRow,
      $$AttachmentsTableFilterComposer,
      $$AttachmentsTableOrderingComposer,
      $$AttachmentsTableAnnotationComposer,
      $$AttachmentsTableCreateCompanionBuilder,
      $$AttachmentsTableUpdateCompanionBuilder,
      (AttachmentRow, BaseReferences<_$AppDatabase, $AttachmentsTable, AttachmentRow>),
      AttachmentRow,
      PrefetchHooks Function()
    >;
typedef $$CapturesTableCreateCompanionBuilder = CapturesCompanion Function({
  required String id,
  required String audioPath,
  required int status,
  Value<int> durationMs,
  Value<String?> transcript,
  Value<String?> language,
  Value<String?> resultJson,
  Value<String?> error,
  Value<int> attempts,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<String?> originalTranscript,
  Value<String?> quality,
  Value<int> rowid,
});
typedef $$CapturesTableUpdateCompanionBuilder = CapturesCompanion Function({
  Value<String> id,
  Value<String> audioPath,
  Value<int> status,
  Value<int> durationMs,
  Value<String?> transcript,
  Value<String?> language,
  Value<String?> resultJson,
  Value<String?> error,
  Value<int> attempts,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<String?> originalTranscript,
  Value<String?> quality,
  Value<int> rowid,
});

class $$CapturesTableFilterComposer extends Composer<_$AppDatabase, $CapturesTable> {
  $$CapturesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get audioPath =>
      $composableBuilder(column: $table.audioPath, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get transcript =>
      $composableBuilder(column: $table.transcript, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resultJson =>
      $composableBuilder(column: $table.resultJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get originalTranscript =>
      $composableBuilder(column: $table.originalTranscript, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get quality =>
      $composableBuilder(column: $table.quality, builder: (column) => ColumnFilters(column));
}

class $$CapturesTableOrderingComposer extends Composer<_$AppDatabase, $CapturesTable> {
  $$CapturesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get audioPath =>
      $composableBuilder(column: $table.audioPath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get transcript =>
      $composableBuilder(column: $table.transcript, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resultJson =>
      $composableBuilder(column: $table.resultJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get originalTranscript =>
      $composableBuilder(column: $table.originalTranscript, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get quality =>
      $composableBuilder(column: $table.quality, builder: (column) => ColumnOrderings(column));
}

class $$CapturesTableAnnotationComposer extends Composer<_$AppDatabase, $CapturesTable> {
  $$CapturesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get audioPath => $composableBuilder(column: $table.audioPath, builder: (column) => column);

  GeneratedColumn<int> get status => $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(column: $table.durationMs, builder: (column) => column);

  GeneratedColumn<String> get transcript => $composableBuilder(column: $table.transcript, builder: (column) => column);

  GeneratedColumn<String> get language => $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<String> get resultJson => $composableBuilder(column: $table.resultJson, builder: (column) => column);

  GeneratedColumn<String> get error => $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get attempts => $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get originalTranscript =>
      $composableBuilder(column: $table.originalTranscript, builder: (column) => column);

  GeneratedColumn<String> get quality => $composableBuilder(column: $table.quality, builder: (column) => column);
}

class $$CapturesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CapturesTable,
          CaptureRow,
          $$CapturesTableFilterComposer,
          $$CapturesTableOrderingComposer,
          $$CapturesTableAnnotationComposer,
          $$CapturesTableCreateCompanionBuilder,
          $$CapturesTableUpdateCompanionBuilder,
          (CaptureRow, BaseReferences<_$AppDatabase, $CapturesTable, CaptureRow>),
          CaptureRow,
          PrefetchHooks Function()
        > {
  $$CapturesTableTableManager(_$AppDatabase db, $CapturesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CapturesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CapturesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CapturesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> audioPath = const Value.absent(),
                Value<int> status = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String?> transcript = const Value.absent(),
                Value<String?> language = const Value.absent(),
                Value<String?> resultJson = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String?> originalTranscript = const Value.absent(),
                Value<String?> quality = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CapturesCompanion(
                id: id,
                audioPath: audioPath,
                status: status,
                durationMs: durationMs,
                transcript: transcript,
                language: language,
                resultJson: resultJson,
                error: error,
                attempts: attempts,
                createdAt: createdAt,
                updatedAt: updatedAt,
                originalTranscript: originalTranscript,
                quality: quality,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String audioPath,
                required int status,
                Value<int> durationMs = const Value.absent(),
                Value<String?> transcript = const Value.absent(),
                Value<String?> language = const Value.absent(),
                Value<String?> resultJson = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<String?> originalTranscript = const Value.absent(),
                Value<String?> quality = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CapturesCompanion.insert(
                id: id,
                audioPath: audioPath,
                status: status,
                durationMs: durationMs,
                transcript: transcript,
                language: language,
                resultJson: resultJson,
                error: error,
                attempts: attempts,
                createdAt: createdAt,
                updatedAt: updatedAt,
                originalTranscript: originalTranscript,
                quality: quality,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CapturesTable, CaptureRow>(table),
                  BaseReferences<_$AppDatabase, $CapturesTable, CaptureRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CapturesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CapturesTable,
      CaptureRow,
      $$CapturesTableFilterComposer,
      $$CapturesTableOrderingComposer,
      $$CapturesTableAnnotationComposer,
      $$CapturesTableCreateCompanionBuilder,
      $$CapturesTableUpdateCompanionBuilder,
      (CaptureRow, BaseReferences<_$AppDatabase, $CapturesTable, CaptureRow>),
      CaptureRow,
      PrefetchHooks Function()
    >;
typedef $$SyncOutboxTableCreateCompanionBuilder = SyncOutboxCompanion Function({
  Value<int> id,
  required String entity,
  required String entityId,
  required DateTime enqueuedAt,
  Value<int> attempts,
  Value<DateTime?> nextAttemptAt,
  Value<String?> lastError,
});
typedef $$SyncOutboxTableUpdateCompanionBuilder = SyncOutboxCompanion Function({
  Value<int> id,
  Value<String> entity,
  Value<String> entityId,
  Value<DateTime> enqueuedAt,
  Value<int> attempts,
  Value<DateTime?> nextAttemptAt,
  Value<String?> lastError,
});

class $$SyncOutboxTableFilterComposer extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entity =>
      $composableBuilder(column: $table.entity, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get enqueuedAt =>
      $composableBuilder(column: $table.enqueuedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get nextAttemptAt =>
      $composableBuilder(column: $table.nextAttemptAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => ColumnFilters(column));
}

class $$SyncOutboxTableOrderingComposer extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entity =>
      $composableBuilder(column: $table.entity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get enqueuedAt =>
      $composableBuilder(column: $table.enqueuedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get nextAttemptAt =>
      $composableBuilder(column: $table.nextAttemptAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => ColumnOrderings(column));
}

class $$SyncOutboxTableAnnotationComposer extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entity => $composableBuilder(column: $table.entity, builder: (column) => column);

  GeneratedColumn<String> get entityId => $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<DateTime> get enqueuedAt =>
      $composableBuilder(column: $table.enqueuedAt, builder: (column) => column);

  GeneratedColumn<int> get attempts => $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get nextAttemptAt =>
      $composableBuilder(column: $table.nextAttemptAt, builder: (column) => column);

  GeneratedColumn<String> get lastError => $composableBuilder(column: $table.lastError, builder: (column) => column);
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          OutboxRow,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (OutboxRow, BaseReferences<_$AppDatabase, $SyncOutboxTable, OutboxRow>),
          OutboxRow,
          PrefetchHooks Function()
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> entity = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<DateTime> enqueuedAt = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> nextAttemptAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
              }) => SyncOutboxCompanion(
                id: id,
                entity: entity,
                entityId: entityId,
                enqueuedAt: enqueuedAt,
                attempts: attempts,
                nextAttemptAt: nextAttemptAt,
                lastError: lastError,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String entity,
                required String entityId,
                required DateTime enqueuedAt,
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> nextAttemptAt = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                id: id,
                entity: entity,
                entityId: entityId,
                enqueuedAt: enqueuedAt,
                attempts: attempts,
                nextAttemptAt: nextAttemptAt,
                lastError: lastError,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, OutboxRow>(table),
                  BaseReferences<_$AppDatabase, $SyncOutboxTable, OutboxRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      OutboxRow,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (OutboxRow, BaseReferences<_$AppDatabase, $SyncOutboxTable, OutboxRow>),
      OutboxRow,
      PrefetchHooks Function()
    >;
typedef $$ScheduledNotificationsTableCreateCompanionBuilder = ScheduledNotificationsCompanion Function({
  Value<int> id,
  required String kind,
  Value<String?> entityId,
  required DateTime fireAt,
  required String title,
  required String body,
  Value<String?> payload,
});
typedef $$ScheduledNotificationsTableUpdateCompanionBuilder = ScheduledNotificationsCompanion Function({
  Value<int> id,
  Value<String> kind,
  Value<String?> entityId,
  Value<DateTime> fireAt,
  Value<String> title,
  Value<String> body,
  Value<String?> payload,
});

class $$ScheduledNotificationsTableFilterComposer extends Composer<_$AppDatabase, $ScheduledNotificationsTable> {
  $$ScheduledNotificationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind => $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get fireAt =>
      $composableBuilder(column: $table.fireAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get body => $composableBuilder(column: $table.body, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => ColumnFilters(column));
}

class $$ScheduledNotificationsTableOrderingComposer extends Composer<_$AppDatabase, $ScheduledNotificationsTable> {
  $$ScheduledNotificationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get fireAt =>
      $composableBuilder(column: $table.fireAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => ColumnOrderings(column));
}

class $$ScheduledNotificationsTableAnnotationComposer extends Composer<_$AppDatabase, $ScheduledNotificationsTable> {
  $$ScheduledNotificationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind => $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get entityId => $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<DateTime> get fireAt => $composableBuilder(column: $table.fireAt, builder: (column) => column);

  GeneratedColumn<String> get title => $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body => $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<String> get payload => $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$ScheduledNotificationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScheduledNotificationsTable,
          ScheduledNotificationRow,
          $$ScheduledNotificationsTableFilterComposer,
          $$ScheduledNotificationsTableOrderingComposer,
          $$ScheduledNotificationsTableAnnotationComposer,
          $$ScheduledNotificationsTableCreateCompanionBuilder,
          $$ScheduledNotificationsTableUpdateCompanionBuilder,
          (
            ScheduledNotificationRow,
            BaseReferences<_$AppDatabase, $ScheduledNotificationsTable, ScheduledNotificationRow>,
          ),
          ScheduledNotificationRow,
          PrefetchHooks Function()
        > {
  $$ScheduledNotificationsTableTableManager(_$AppDatabase db, $ScheduledNotificationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$ScheduledNotificationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$ScheduledNotificationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$ScheduledNotificationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> entityId = const Value.absent(),
                Value<DateTime> fireAt = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<String?> payload = const Value.absent(),
              }) => ScheduledNotificationsCompanion(
                id: id,
                kind: kind,
                entityId: entityId,
                fireAt: fireAt,
                title: title,
                body: body,
                payload: payload,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String kind,
                Value<String?> entityId = const Value.absent(),
                required DateTime fireAt,
                required String title,
                required String body,
                Value<String?> payload = const Value.absent(),
              }) => ScheduledNotificationsCompanion.insert(
                id: id,
                kind: kind,
                entityId: entityId,
                fireAt: fireAt,
                title: title,
                body: body,
                payload: payload,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScheduledNotificationsTable, ScheduledNotificationRow>(table),
                  BaseReferences<_$AppDatabase, $ScheduledNotificationsTable, ScheduledNotificationRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ScheduledNotificationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScheduledNotificationsTable,
      ScheduledNotificationRow,
      $$ScheduledNotificationsTableFilterComposer,
      $$ScheduledNotificationsTableOrderingComposer,
      $$ScheduledNotificationsTableAnnotationComposer,
      $$ScheduledNotificationsTableCreateCompanionBuilder,
      $$ScheduledNotificationsTableUpdateCompanionBuilder,
      (ScheduledNotificationRow, BaseReferences<_$AppDatabase, $ScheduledNotificationsTable, ScheduledNotificationRow>),
      ScheduledNotificationRow,
      PrefetchHooks Function()
    >;
typedef $$ModelInstallsTableCreateCompanionBuilder = ModelInstallsCompanion Function({
  required String modelId,
  required String status,
  required String fileName,
  Value<int> bytes,
  Value<String?> taskId,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$ModelInstallsTableUpdateCompanionBuilder = ModelInstallsCompanion Function({
  Value<String> modelId,
  Value<String> status,
  Value<String> fileName,
  Value<int> bytes,
  Value<String?> taskId,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ModelInstallsTableFilterComposer extends Composer<_$AppDatabase, $ModelInstallsTable> {
  $$ModelInstallsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bytes => $composableBuilder(column: $table.bytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$ModelInstallsTableOrderingComposer extends Composer<_$AppDatabase, $ModelInstallsTable> {
  $$ModelInstallsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$ModelInstallsTableAnnotationComposer extends Composer<_$AppDatabase, $ModelInstallsTable> {
  $$ModelInstallsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get modelId => $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<String> get status => $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get fileName => $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<int> get bytes => $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get taskId => $composableBuilder(column: $table.taskId, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ModelInstallsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ModelInstallsTable,
          ModelInstallRow,
          $$ModelInstallsTableFilterComposer,
          $$ModelInstallsTableOrderingComposer,
          $$ModelInstallsTableAnnotationComposer,
          $$ModelInstallsTableCreateCompanionBuilder,
          $$ModelInstallsTableUpdateCompanionBuilder,
          (ModelInstallRow, BaseReferences<_$AppDatabase, $ModelInstallsTable, ModelInstallRow>),
          ModelInstallRow,
          PrefetchHooks Function()
        > {
  $$ModelInstallsTableTableManager(_$AppDatabase db, $ModelInstallsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$ModelInstallsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$ModelInstallsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$ModelInstallsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> modelId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<int> bytes = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ModelInstallsCompanion(
                modelId: modelId,
                status: status,
                fileName: fileName,
                bytes: bytes,
                taskId: taskId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String modelId,
                required String status,
                required String fileName,
                Value<int> bytes = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ModelInstallsCompanion.insert(
                modelId: modelId,
                status: status,
                fileName: fileName,
                bytes: bytes,
                taskId: taskId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ModelInstallsTable, ModelInstallRow>(table),
                  BaseReferences<_$AppDatabase, $ModelInstallsTable, ModelInstallRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ModelInstallsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ModelInstallsTable,
      ModelInstallRow,
      $$ModelInstallsTableFilterComposer,
      $$ModelInstallsTableOrderingComposer,
      $$ModelInstallsTableAnnotationComposer,
      $$ModelInstallsTableCreateCompanionBuilder,
      $$ModelInstallsTableUpdateCompanionBuilder,
      (ModelInstallRow, BaseReferences<_$AppDatabase, $ModelInstallsTable, ModelInstallRow>),
      ModelInstallRow,
      PrefetchHooks Function()
    >;
typedef $$KeyValuesTableCreateCompanionBuilder = KeyValuesCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$KeyValuesTableUpdateCompanionBuilder = KeyValuesCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$KeyValuesTableFilterComposer extends Composer<_$AppDatabase, $KeyValuesTable> {
  $$KeyValuesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$KeyValuesTableOrderingComposer extends Composer<_$AppDatabase, $KeyValuesTable> {
  $$KeyValuesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$KeyValuesTableAnnotationComposer extends Composer<_$AppDatabase, $KeyValuesTable> {
  $$KeyValuesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key => $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value => $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$KeyValuesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KeyValuesTable,
          KvRow,
          $$KeyValuesTableFilterComposer,
          $$KeyValuesTableOrderingComposer,
          $$KeyValuesTableAnnotationComposer,
          $$KeyValuesTableCreateCompanionBuilder,
          $$KeyValuesTableUpdateCompanionBuilder,
          (KvRow, BaseReferences<_$AppDatabase, $KeyValuesTable, KvRow>),
          KvRow,
          PrefetchHooks Function()
        > {
  $$KeyValuesTableTableManager(_$AppDatabase db, $KeyValuesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$KeyValuesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$KeyValuesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$KeyValuesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => KeyValuesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => KeyValuesCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyValuesTable, KvRow>(table),
                  BaseReferences<_$AppDatabase, $KeyValuesTable, KvRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KeyValuesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KeyValuesTable,
      KvRow,
      $$KeyValuesTableFilterComposer,
      $$KeyValuesTableOrderingComposer,
      $$KeyValuesTableAnnotationComposer,
      $$KeyValuesTableCreateCompanionBuilder,
      $$KeyValuesTableUpdateCompanionBuilder,
      (KvRow, BaseReferences<_$AppDatabase, $KeyValuesTable, KvRow>),
      KvRow,
      PrefetchHooks Function()
    >;
typedef $$DecksTableCreateCompanionBuilder = DecksCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String name,
  Value<String> description,
  required int color,
  Value<String> icon,
  Value<String?> folderId,
  Value<String> tagIds,
  Value<bool> isArchived,
  Value<int> sortOrder,
  Value<int> newPerDay,
  Value<int> rowid,
});
typedef $$DecksTableUpdateCompanionBuilder = DecksCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> name,
  Value<String> description,
  Value<int> color,
  Value<String> icon,
  Value<String?> folderId,
  Value<String> tagIds,
  Value<bool> isArchived,
  Value<int> sortOrder,
  Value<int> newPerDay,
  Value<int> rowid,
});

class $$DecksTableFilterComposer extends Composer<_$AppDatabase, $DecksTable> {
  $$DecksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get color => $composableBuilder(column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get icon => $composableBuilder(column: $table.icon, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isArchived =>
      $composableBuilder(column: $table.isArchived, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get newPerDay =>
      $composableBuilder(column: $table.newPerDay, builder: (column) => ColumnFilters(column));
}

class $$DecksTableOrderingComposer extends Composer<_$AppDatabase, $DecksTable> {
  $$DecksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isArchived =>
      $composableBuilder(column: $table.isArchived, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get newPerDay =>
      $composableBuilder(column: $table.newPerDay, builder: (column) => ColumnOrderings(column));
}

class $$DecksTableAnnotationComposer extends Composer<_$AppDatabase, $DecksTable> {
  $$DecksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get name => $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => column);

  GeneratedColumn<int> get color => $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get icon => $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get folderId => $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get tagIds => $composableBuilder(column: $table.tagIds, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(column: $table.isArchived, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get newPerDay => $composableBuilder(column: $table.newPerDay, builder: (column) => column);
}

class $$DecksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DecksTable,
          DeckRow,
          $$DecksTableFilterComposer,
          $$DecksTableOrderingComposer,
          $$DecksTableAnnotationComposer,
          $$DecksTableCreateCompanionBuilder,
          $$DecksTableUpdateCompanionBuilder,
          (DeckRow, BaseReferences<_$AppDatabase, $DecksTable, DeckRow>),
          DeckRow,
          PrefetchHooks Function()
        > {
  $$DecksTableTableManager(_$AppDatabase db, $DecksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$DecksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$DecksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$DecksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<String?> folderId = const Value.absent(),
                Value<String> tagIds = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> newPerDay = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DecksCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                description: description,
                color: color,
                icon: icon,
                folderId: folderId,
                tagIds: tagIds,
                isArchived: isArchived,
                sortOrder: sortOrder,
                newPerDay: newPerDay,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String name,
                Value<String> description = const Value.absent(),
                required int color,
                Value<String> icon = const Value.absent(),
                Value<String?> folderId = const Value.absent(),
                Value<String> tagIds = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> newPerDay = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DecksCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                description: description,
                color: color,
                icon: icon,
                folderId: folderId,
                tagIds: tagIds,
                isArchived: isArchived,
                sortOrder: sortOrder,
                newPerDay: newPerDay,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DecksTable, DeckRow>(table),
                  BaseReferences<_$AppDatabase, $DecksTable, DeckRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DecksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DecksTable,
      DeckRow,
      $$DecksTableFilterComposer,
      $$DecksTableOrderingComposer,
      $$DecksTableAnnotationComposer,
      $$DecksTableCreateCompanionBuilder,
      $$DecksTableUpdateCompanionBuilder,
      (DeckRow, BaseReferences<_$AppDatabase, $DecksTable, DeckRow>),
      DeckRow,
      PrefetchHooks Function()
    >;
typedef $$CardsTableCreateCompanionBuilder = CardsCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String deckId,
  required String front,
  required String back,
  Value<String> tagIds,
  Value<int> sortOrder,
  Value<bool> isSuspended,
  Value<int> fsrsState,
  Value<int?> step,
  Value<double?> stability,
  Value<double?> difficulty,
  required DateTime due,
  Value<DateTime?> lastReview,
  Value<int> reps,
  Value<int> lapses,
  Value<int> correct,
  Value<int> incorrect,
  Value<int> rowid,
});
typedef $$CardsTableUpdateCompanionBuilder = CardsCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> deckId,
  Value<String> front,
  Value<String> back,
  Value<String> tagIds,
  Value<int> sortOrder,
  Value<bool> isSuspended,
  Value<int> fsrsState,
  Value<int?> step,
  Value<double?> stability,
  Value<double?> difficulty,
  Value<DateTime> due,
  Value<DateTime?> lastReview,
  Value<int> reps,
  Value<int> lapses,
  Value<int> correct,
  Value<int> incorrect,
  Value<int> rowid,
});

class $$CardsTableFilterComposer extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deckId =>
      $composableBuilder(column: $table.deckId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get front =>
      $composableBuilder(column: $table.front, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get back => $composableBuilder(column: $table.back, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isSuspended =>
      $composableBuilder(column: $table.isSuspended, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fsrsState =>
      $composableBuilder(column: $table.fsrsState, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get step => $composableBuilder(column: $table.step, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get stability =>
      $composableBuilder(column: $table.stability, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get difficulty =>
      $composableBuilder(column: $table.difficulty, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get due => $composableBuilder(column: $table.due, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastReview =>
      $composableBuilder(column: $table.lastReview, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get reps => $composableBuilder(column: $table.reps, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lapses =>
      $composableBuilder(column: $table.lapses, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get correct =>
      $composableBuilder(column: $table.correct, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get incorrect =>
      $composableBuilder(column: $table.incorrect, builder: (column) => ColumnFilters(column));
}

class $$CardsTableOrderingComposer extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deckId =>
      $composableBuilder(column: $table.deckId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get front =>
      $composableBuilder(column: $table.front, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get back =>
      $composableBuilder(column: $table.back, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tagIds =>
      $composableBuilder(column: $table.tagIds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isSuspended =>
      $composableBuilder(column: $table.isSuspended, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fsrsState =>
      $composableBuilder(column: $table.fsrsState, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get step =>
      $composableBuilder(column: $table.step, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get stability =>
      $composableBuilder(column: $table.stability, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get difficulty =>
      $composableBuilder(column: $table.difficulty, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get due =>
      $composableBuilder(column: $table.due, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastReview =>
      $composableBuilder(column: $table.lastReview, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lapses =>
      $composableBuilder(column: $table.lapses, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get correct =>
      $composableBuilder(column: $table.correct, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get incorrect =>
      $composableBuilder(column: $table.incorrect, builder: (column) => ColumnOrderings(column));
}

class $$CardsTableAnnotationComposer extends Composer<_$AppDatabase, $CardsTable> {
  $$CardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get deckId => $composableBuilder(column: $table.deckId, builder: (column) => column);

  GeneratedColumn<String> get front => $composableBuilder(column: $table.front, builder: (column) => column);

  GeneratedColumn<String> get back => $composableBuilder(column: $table.back, builder: (column) => column);

  GeneratedColumn<String> get tagIds => $composableBuilder(column: $table.tagIds, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<bool> get isSuspended => $composableBuilder(column: $table.isSuspended, builder: (column) => column);

  GeneratedColumn<int> get fsrsState => $composableBuilder(column: $table.fsrsState, builder: (column) => column);

  GeneratedColumn<int> get step => $composableBuilder(column: $table.step, builder: (column) => column);

  GeneratedColumn<double> get stability => $composableBuilder(column: $table.stability, builder: (column) => column);

  GeneratedColumn<double> get difficulty => $composableBuilder(column: $table.difficulty, builder: (column) => column);

  GeneratedColumn<DateTime> get due => $composableBuilder(column: $table.due, builder: (column) => column);

  GeneratedColumn<DateTime> get lastReview =>
      $composableBuilder(column: $table.lastReview, builder: (column) => column);

  GeneratedColumn<int> get reps => $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<int> get lapses => $composableBuilder(column: $table.lapses, builder: (column) => column);

  GeneratedColumn<int> get correct => $composableBuilder(column: $table.correct, builder: (column) => column);

  GeneratedColumn<int> get incorrect => $composableBuilder(column: $table.incorrect, builder: (column) => column);
}

class $$CardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CardsTable,
          CardRow,
          $$CardsTableFilterComposer,
          $$CardsTableOrderingComposer,
          $$CardsTableAnnotationComposer,
          $$CardsTableCreateCompanionBuilder,
          $$CardsTableUpdateCompanionBuilder,
          (CardRow, BaseReferences<_$AppDatabase, $CardsTable, CardRow>),
          CardRow,
          PrefetchHooks Function()
        > {
  $$CardsTableTableManager(_$AppDatabase db, $CardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> deckId = const Value.absent(),
                Value<String> front = const Value.absent(),
                Value<String> back = const Value.absent(),
                Value<String> tagIds = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<bool> isSuspended = const Value.absent(),
                Value<int> fsrsState = const Value.absent(),
                Value<int?> step = const Value.absent(),
                Value<double?> stability = const Value.absent(),
                Value<double?> difficulty = const Value.absent(),
                Value<DateTime> due = const Value.absent(),
                Value<DateTime?> lastReview = const Value.absent(),
                Value<int> reps = const Value.absent(),
                Value<int> lapses = const Value.absent(),
                Value<int> correct = const Value.absent(),
                Value<int> incorrect = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardsCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                deckId: deckId,
                front: front,
                back: back,
                tagIds: tagIds,
                sortOrder: sortOrder,
                isSuspended: isSuspended,
                fsrsState: fsrsState,
                step: step,
                stability: stability,
                difficulty: difficulty,
                due: due,
                lastReview: lastReview,
                reps: reps,
                lapses: lapses,
                correct: correct,
                incorrect: incorrect,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String deckId,
                required String front,
                required String back,
                Value<String> tagIds = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<bool> isSuspended = const Value.absent(),
                Value<int> fsrsState = const Value.absent(),
                Value<int?> step = const Value.absent(),
                Value<double?> stability = const Value.absent(),
                Value<double?> difficulty = const Value.absent(),
                required DateTime due,
                Value<DateTime?> lastReview = const Value.absent(),
                Value<int> reps = const Value.absent(),
                Value<int> lapses = const Value.absent(),
                Value<int> correct = const Value.absent(),
                Value<int> incorrect = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardsCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                deckId: deckId,
                front: front,
                back: back,
                tagIds: tagIds,
                sortOrder: sortOrder,
                isSuspended: isSuspended,
                fsrsState: fsrsState,
                step: step,
                stability: stability,
                difficulty: difficulty,
                due: due,
                lastReview: lastReview,
                reps: reps,
                lapses: lapses,
                correct: correct,
                incorrect: incorrect,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CardsTable, CardRow>(table),
                  BaseReferences<_$AppDatabase, $CardsTable, CardRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CardsTable,
      CardRow,
      $$CardsTableFilterComposer,
      $$CardsTableOrderingComposer,
      $$CardsTableAnnotationComposer,
      $$CardsTableCreateCompanionBuilder,
      $$CardsTableUpdateCompanionBuilder,
      (CardRow, BaseReferences<_$AppDatabase, $CardsTable, CardRow>),
      CardRow,
      PrefetchHooks Function()
    >;
typedef $$CardReviewsTableCreateCompanionBuilder = CardReviewsCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String cardId,
  required String deckId,
  required int rating,
  required int stateBefore,
  required DateTime reviewedAt,
  required DateTime dueAfter,
  Value<int?> durationMs,
  Value<int> rowid,
});
typedef $$CardReviewsTableUpdateCompanionBuilder = CardReviewsCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> cardId,
  Value<String> deckId,
  Value<int> rating,
  Value<int> stateBefore,
  Value<DateTime> reviewedAt,
  Value<DateTime> dueAfter,
  Value<int?> durationMs,
  Value<int> rowid,
});

class $$CardReviewsTableFilterComposer extends Composer<_$AppDatabase, $CardReviewsTable> {
  $$CardReviewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get deckId =>
      $composableBuilder(column: $table.deckId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get stateBefore =>
      $composableBuilder(column: $table.stateBefore, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get reviewedAt =>
      $composableBuilder(column: $table.reviewedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get dueAfter =>
      $composableBuilder(column: $table.dueAfter, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnFilters(column));
}

class $$CardReviewsTableOrderingComposer extends Composer<_$AppDatabase, $CardReviewsTable> {
  $$CardReviewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cardId =>
      $composableBuilder(column: $table.cardId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get deckId =>
      $composableBuilder(column: $table.deckId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get stateBefore =>
      $composableBuilder(column: $table.stateBefore, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get reviewedAt =>
      $composableBuilder(column: $table.reviewedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get dueAfter =>
      $composableBuilder(column: $table.dueAfter, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMs =>
      $composableBuilder(column: $table.durationMs, builder: (column) => ColumnOrderings(column));
}

class $$CardReviewsTableAnnotationComposer extends Composer<_$AppDatabase, $CardReviewsTable> {
  $$CardReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get cardId => $composableBuilder(column: $table.cardId, builder: (column) => column);

  GeneratedColumn<String> get deckId => $composableBuilder(column: $table.deckId, builder: (column) => column);

  GeneratedColumn<int> get rating => $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<int> get stateBefore => $composableBuilder(column: $table.stateBefore, builder: (column) => column);

  GeneratedColumn<DateTime> get reviewedAt =>
      $composableBuilder(column: $table.reviewedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get dueAfter => $composableBuilder(column: $table.dueAfter, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(column: $table.durationMs, builder: (column) => column);
}

class $$CardReviewsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CardReviewsTable,
          CardReviewRow,
          $$CardReviewsTableFilterComposer,
          $$CardReviewsTableOrderingComposer,
          $$CardReviewsTableAnnotationComposer,
          $$CardReviewsTableCreateCompanionBuilder,
          $$CardReviewsTableUpdateCompanionBuilder,
          (CardReviewRow, BaseReferences<_$AppDatabase, $CardReviewsTable, CardReviewRow>),
          CardReviewRow,
          PrefetchHooks Function()
        > {
  $$CardReviewsTableTableManager(_$AppDatabase db, $CardReviewsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CardReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CardReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CardReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> cardId = const Value.absent(),
                Value<String> deckId = const Value.absent(),
                Value<int> rating = const Value.absent(),
                Value<int> stateBefore = const Value.absent(),
                Value<DateTime> reviewedAt = const Value.absent(),
                Value<DateTime> dueAfter = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardReviewsCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                cardId: cardId,
                deckId: deckId,
                rating: rating,
                stateBefore: stateBefore,
                reviewedAt: reviewedAt,
                dueAfter: dueAfter,
                durationMs: durationMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String cardId,
                required String deckId,
                required int rating,
                required int stateBefore,
                required DateTime reviewedAt,
                required DateTime dueAfter,
                Value<int?> durationMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CardReviewsCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                cardId: cardId,
                deckId: deckId,
                rating: rating,
                stateBefore: stateBefore,
                reviewedAt: reviewedAt,
                dueAfter: dueAfter,
                durationMs: durationMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CardReviewsTable, CardReviewRow>(table),
                  BaseReferences<_$AppDatabase, $CardReviewsTable, CardReviewRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CardReviewsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CardReviewsTable,
      CardReviewRow,
      $$CardReviewsTableFilterComposer,
      $$CardReviewsTableOrderingComposer,
      $$CardReviewsTableAnnotationComposer,
      $$CardReviewsTableCreateCompanionBuilder,
      $$CardReviewsTableUpdateCompanionBuilder,
      (CardReviewRow, BaseReferences<_$AppDatabase, $CardReviewsTable, CardReviewRow>),
      CardReviewRow,
      PrefetchHooks Function()
    >;
typedef $$AlarmsTableCreateCompanionBuilder = AlarmsCompanion Function({
  Value<int> id,
  Value<String> label,
  required int minute,
  Value<String> weekdays,
  Value<bool> enabled,
  Value<String> sound,
  Value<bool> vibrate,
  Value<int> snoozeMinutes,
  Value<bool> gradualVolume,
  required DateTime createdAt,
});
typedef $$AlarmsTableUpdateCompanionBuilder = AlarmsCompanion Function({
  Value<int> id,
  Value<String> label,
  Value<int> minute,
  Value<String> weekdays,
  Value<bool> enabled,
  Value<String> sound,
  Value<bool> vibrate,
  Value<int> snoozeMinutes,
  Value<bool> gradualVolume,
  Value<DateTime> createdAt,
});

class $$AlarmsTableFilterComposer extends Composer<_$AppDatabase, $AlarmsTable> {
  $$AlarmsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get minute =>
      $composableBuilder(column: $table.minute, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get weekdays =>
      $composableBuilder(column: $table.weekdays, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sound =>
      $composableBuilder(column: $table.sound, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get vibrate =>
      $composableBuilder(column: $table.vibrate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get snoozeMinutes =>
      $composableBuilder(column: $table.snoozeMinutes, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get gradualVolume =>
      $composableBuilder(column: $table.gradualVolume, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$AlarmsTableOrderingComposer extends Composer<_$AppDatabase, $AlarmsTable> {
  $$AlarmsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get minute =>
      $composableBuilder(column: $table.minute, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get weekdays =>
      $composableBuilder(column: $table.weekdays, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sound =>
      $composableBuilder(column: $table.sound, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get vibrate =>
      $composableBuilder(column: $table.vibrate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get snoozeMinutes =>
      $composableBuilder(column: $table.snoozeMinutes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get gradualVolume =>
      $composableBuilder(column: $table.gradualVolume, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$AlarmsTableAnnotationComposer extends Composer<_$AppDatabase, $AlarmsTable> {
  $$AlarmsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get label => $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get minute => $composableBuilder(column: $table.minute, builder: (column) => column);

  GeneratedColumn<String> get weekdays => $composableBuilder(column: $table.weekdays, builder: (column) => column);

  GeneratedColumn<bool> get enabled => $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get sound => $composableBuilder(column: $table.sound, builder: (column) => column);

  GeneratedColumn<bool> get vibrate => $composableBuilder(column: $table.vibrate, builder: (column) => column);

  GeneratedColumn<int> get snoozeMinutes =>
      $composableBuilder(column: $table.snoozeMinutes, builder: (column) => column);

  GeneratedColumn<bool> get gradualVolume =>
      $composableBuilder(column: $table.gradualVolume, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$AlarmsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AlarmsTable,
          AlarmRow,
          $$AlarmsTableFilterComposer,
          $$AlarmsTableOrderingComposer,
          $$AlarmsTableAnnotationComposer,
          $$AlarmsTableCreateCompanionBuilder,
          $$AlarmsTableUpdateCompanionBuilder,
          (AlarmRow, BaseReferences<_$AppDatabase, $AlarmsTable, AlarmRow>),
          AlarmRow,
          PrefetchHooks Function()
        > {
  $$AlarmsTableTableManager(_$AppDatabase db, $AlarmsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$AlarmsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$AlarmsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$AlarmsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> minute = const Value.absent(),
                Value<String> weekdays = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String> sound = const Value.absent(),
                Value<bool> vibrate = const Value.absent(),
                Value<int> snoozeMinutes = const Value.absent(),
                Value<bool> gradualVolume = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => AlarmsCompanion(
                id: id,
                label: label,
                minute: minute,
                weekdays: weekdays,
                enabled: enabled,
                sound: sound,
                vibrate: vibrate,
                snoozeMinutes: snoozeMinutes,
                gradualVolume: gradualVolume,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> label = const Value.absent(),
                required int minute,
                Value<String> weekdays = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String> sound = const Value.absent(),
                Value<bool> vibrate = const Value.absent(),
                Value<int> snoozeMinutes = const Value.absent(),
                Value<bool> gradualVolume = const Value.absent(),
                required DateTime createdAt,
              }) => AlarmsCompanion.insert(
                id: id,
                label: label,
                minute: minute,
                weekdays: weekdays,
                enabled: enabled,
                sound: sound,
                vibrate: vibrate,
                snoozeMinutes: snoozeMinutes,
                gradualVolume: gradualVolume,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlarmsTable, AlarmRow>(table),
                  BaseReferences<_$AppDatabase, $AlarmsTable, AlarmRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlarmsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AlarmsTable,
      AlarmRow,
      $$AlarmsTableFilterComposer,
      $$AlarmsTableOrderingComposer,
      $$AlarmsTableAnnotationComposer,
      $$AlarmsTableCreateCompanionBuilder,
      $$AlarmsTableUpdateCompanionBuilder,
      (AlarmRow, BaseReferences<_$AppDatabase, $AlarmsTable, AlarmRow>),
      AlarmRow,
      PrefetchHooks Function()
    >;
typedef $$PomodoroSessionsTableCreateCompanionBuilder = PomodoroSessionsCompanion Function({
  Value<int> id,
  required int kind,
  required DateTime startedAt,
  required DateTime endedAt,
  required int plannedSeconds,
  required int actualSeconds,
  required bool completed,
  Value<String?> taskId,
});
typedef $$PomodoroSessionsTableUpdateCompanionBuilder = PomodoroSessionsCompanion Function({
  Value<int> id,
  Value<int> kind,
  Value<DateTime> startedAt,
  Value<DateTime> endedAt,
  Value<int> plannedSeconds,
  Value<int> actualSeconds,
  Value<bool> completed,
  Value<String?> taskId,
});

class $$PomodoroSessionsTableFilterComposer extends Composer<_$AppDatabase, $PomodoroSessionsTable> {
  $$PomodoroSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get plannedSeconds =>
      $composableBuilder(column: $table.plannedSeconds, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get actualSeconds =>
      $composableBuilder(column: $table.actualSeconds, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => ColumnFilters(column));
}

class $$PomodoroSessionsTableOrderingComposer extends Composer<_$AppDatabase, $PomodoroSessionsTable> {
  $$PomodoroSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get plannedSeconds =>
      $composableBuilder(column: $table.plannedSeconds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get actualSeconds =>
      $composableBuilder(column: $table.actualSeconds, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get taskId =>
      $composableBuilder(column: $table.taskId, builder: (column) => ColumnOrderings(column));
}

class $$PomodoroSessionsTableAnnotationComposer extends Composer<_$AppDatabase, $PomodoroSessionsTable> {
  $$PomodoroSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get kind => $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt => $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt => $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<int> get plannedSeconds =>
      $composableBuilder(column: $table.plannedSeconds, builder: (column) => column);

  GeneratedColumn<int> get actualSeconds =>
      $composableBuilder(column: $table.actualSeconds, builder: (column) => column);

  GeneratedColumn<bool> get completed => $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<String> get taskId => $composableBuilder(column: $table.taskId, builder: (column) => column);
}

class $$PomodoroSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PomodoroSessionsTable,
          PomodoroSessionRow,
          $$PomodoroSessionsTableFilterComposer,
          $$PomodoroSessionsTableOrderingComposer,
          $$PomodoroSessionsTableAnnotationComposer,
          $$PomodoroSessionsTableCreateCompanionBuilder,
          $$PomodoroSessionsTableUpdateCompanionBuilder,
          (PomodoroSessionRow, BaseReferences<_$AppDatabase, $PomodoroSessionsTable, PomodoroSessionRow>),
          PomodoroSessionRow,
          PrefetchHooks Function()
        > {
  $$PomodoroSessionsTableTableManager(_$AppDatabase db, $PomodoroSessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$PomodoroSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$PomodoroSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$PomodoroSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> kind = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> endedAt = const Value.absent(),
                Value<int> plannedSeconds = const Value.absent(),
                Value<int> actualSeconds = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<String?> taskId = const Value.absent(),
              }) => PomodoroSessionsCompanion(
                id: id,
                kind: kind,
                startedAt: startedAt,
                endedAt: endedAt,
                plannedSeconds: plannedSeconds,
                actualSeconds: actualSeconds,
                completed: completed,
                taskId: taskId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int kind,
                required DateTime startedAt,
                required DateTime endedAt,
                required int plannedSeconds,
                required int actualSeconds,
                required bool completed,
                Value<String?> taskId = const Value.absent(),
              }) => PomodoroSessionsCompanion.insert(
                id: id,
                kind: kind,
                startedAt: startedAt,
                endedAt: endedAt,
                plannedSeconds: plannedSeconds,
                actualSeconds: actualSeconds,
                completed: completed,
                taskId: taskId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PomodoroSessionsTable, PomodoroSessionRow>(table),
                  BaseReferences<_$AppDatabase, $PomodoroSessionsTable, PomodoroSessionRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PomodoroSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PomodoroSessionsTable,
      PomodoroSessionRow,
      $$PomodoroSessionsTableFilterComposer,
      $$PomodoroSessionsTableOrderingComposer,
      $$PomodoroSessionsTableAnnotationComposer,
      $$PomodoroSessionsTableCreateCompanionBuilder,
      $$PomodoroSessionsTableUpdateCompanionBuilder,
      (PomodoroSessionRow, BaseReferences<_$AppDatabase, $PomodoroSessionsTable, PomodoroSessionRow>),
      PomodoroSessionRow,
      PrefetchHooks Function()
    >;
typedef $$CountersTableCreateCompanionBuilder = CountersCompanion Function({
  required String id,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  required String name,
  Value<String> description,
  Value<String> icon,
  required int color,
  Value<int?> target,
  Value<int> count,
  Value<int> step,
  Value<int> sortOrder,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});
typedef $$CountersTableUpdateCompanionBuilder = CountersCompanion Function({
  Value<String> id,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<DateTime?> deletedAt,
  Value<int> rev,
  Value<String> name,
  Value<String> description,
  Value<String> icon,
  Value<int> color,
  Value<int?> target,
  Value<int> count,
  Value<int> step,
  Value<int> sortOrder,
  Value<DateTime?> completedAt,
  Value<int> rowid,
});

class $$CountersTableFilterComposer extends Composer<_$AppDatabase, $CountersTable> {
  $$CountersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get icon => $composableBuilder(column: $table.icon, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get color => $composableBuilder(column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get target =>
      $composableBuilder(column: $table.target, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get count => $composableBuilder(column: $table.count, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get step => $composableBuilder(column: $table.step, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnFilters(column));
}

class $$CountersTableOrderingComposer extends Composer<_$AppDatabase, $CountersTable> {
  $$CountersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get target =>
      $composableBuilder(column: $table.target, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get step =>
      $composableBuilder(column: $table.step, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => ColumnOrderings(column));
}

class $$CountersTableAnnotationComposer extends Composer<_$AppDatabase, $CountersTable> {
  $$CountersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt => $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt => $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get rev => $composableBuilder(column: $table.rev, builder: (column) => column);

  GeneratedColumn<String> get name => $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description =>
      $composableBuilder(column: $table.description, builder: (column) => column);

  GeneratedColumn<String> get icon => $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<int> get color => $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<int> get target => $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<int> get count => $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<int> get step => $composableBuilder(column: $table.step, builder: (column) => column);

  GeneratedColumn<int> get sortOrder => $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt =>
      $composableBuilder(column: $table.completedAt, builder: (column) => column);
}

class $$CountersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CountersTable,
          CounterRow,
          $$CountersTableFilterComposer,
          $$CountersTableOrderingComposer,
          $$CountersTableAnnotationComposer,
          $$CountersTableCreateCompanionBuilder,
          $$CountersTableUpdateCompanionBuilder,
          (CounterRow, BaseReferences<_$AppDatabase, $CountersTable, CounterRow>),
          CounterRow,
          PrefetchHooks Function()
        > {
  $$CountersTableTableManager(_$AppDatabase db, $CountersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CountersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CountersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CountersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<int> color = const Value.absent(),
                Value<int?> target = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountersCompanion(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                description: description,
                icon: icon,
                color: color,
                target: target,
                count: count,
                step: step,
                sortOrder: sortOrder,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<DateTime?> deletedAt = const Value.absent(),
                Value<int> rev = const Value.absent(),
                required String name,
                Value<String> description = const Value.absent(),
                Value<String> icon = const Value.absent(),
                required int color,
                Value<int?> target = const Value.absent(),
                Value<int> count = const Value.absent(),
                Value<int> step = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CountersCompanion.insert(
                id: id,
                createdAt: createdAt,
                updatedAt: updatedAt,
                deletedAt: deletedAt,
                rev: rev,
                name: name,
                description: description,
                icon: icon,
                color: color,
                target: target,
                count: count,
                step: step,
                sortOrder: sortOrder,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CountersTable, CounterRow>(table),
                  BaseReferences<_$AppDatabase, $CountersTable, CounterRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CountersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CountersTable,
      CounterRow,
      $$CountersTableFilterComposer,
      $$CountersTableOrderingComposer,
      $$CountersTableAnnotationComposer,
      $$CountersTableCreateCompanionBuilder,
      $$CountersTableUpdateCompanionBuilder,
      (CounterRow, BaseReferences<_$AppDatabase, $CountersTable, CounterRow>),
      CounterRow,
      PrefetchHooks Function()
    >;
typedef $$CounterEventsTableCreateCompanionBuilder = CounterEventsCompanion Function({
  Value<int> id,
  required String counterId,
  required int delta,
  required int valueAfter,
  required DateTime at,
});
typedef $$CounterEventsTableUpdateCompanionBuilder = CounterEventsCompanion Function({
  Value<int> id,
  Value<String> counterId,
  Value<int> delta,
  Value<int> valueAfter,
  Value<DateTime> at,
});

class $$CounterEventsTableFilterComposer extends Composer<_$AppDatabase, $CounterEventsTable> {
  $$CounterEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get counterId =>
      $composableBuilder(column: $table.counterId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get delta => $composableBuilder(column: $table.delta, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get valueAfter =>
      $composableBuilder(column: $table.valueAfter, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get at => $composableBuilder(column: $table.at, builder: (column) => ColumnFilters(column));
}

class $$CounterEventsTableOrderingComposer extends Composer<_$AppDatabase, $CounterEventsTable> {
  $$CounterEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get counterId =>
      $composableBuilder(column: $table.counterId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get delta =>
      $composableBuilder(column: $table.delta, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get valueAfter =>
      $composableBuilder(column: $table.valueAfter, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnOrderings(column));
}

class $$CounterEventsTableAnnotationComposer extends Composer<_$AppDatabase, $CounterEventsTable> {
  $$CounterEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get counterId => $composableBuilder(column: $table.counterId, builder: (column) => column);

  GeneratedColumn<int> get delta => $composableBuilder(column: $table.delta, builder: (column) => column);

  GeneratedColumn<int> get valueAfter => $composableBuilder(column: $table.valueAfter, builder: (column) => column);

  GeneratedColumn<DateTime> get at => $composableBuilder(column: $table.at, builder: (column) => column);
}

class $$CounterEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CounterEventsTable,
          CounterEventRow,
          $$CounterEventsTableFilterComposer,
          $$CounterEventsTableOrderingComposer,
          $$CounterEventsTableAnnotationComposer,
          $$CounterEventsTableCreateCompanionBuilder,
          $$CounterEventsTableUpdateCompanionBuilder,
          (CounterEventRow, BaseReferences<_$AppDatabase, $CounterEventsTable, CounterEventRow>),
          CounterEventRow,
          PrefetchHooks Function()
        > {
  $$CounterEventsTableTableManager(_$AppDatabase db, $CounterEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CounterEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CounterEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$CounterEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> counterId = const Value.absent(),
            Value<int> delta = const Value.absent(),
            Value<int> valueAfter = const Value.absent(),
            Value<DateTime> at = const Value.absent(),
          }) => CounterEventsCompanion(id: id, counterId: counterId, delta: delta, valueAfter: valueAfter, at: at),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String counterId,
                required int delta,
                required int valueAfter,
                required DateTime at,
              }) => CounterEventsCompanion.insert(
                id: id,
                counterId: counterId,
                delta: delta,
                valueAfter: valueAfter,
                at: at,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CounterEventsTable, CounterEventRow>(table),
                  BaseReferences<_$AppDatabase, $CounterEventsTable, CounterEventRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CounterEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CounterEventsTable,
      CounterEventRow,
      $$CounterEventsTableFilterComposer,
      $$CounterEventsTableOrderingComposer,
      $$CounterEventsTableAnnotationComposer,
      $$CounterEventsTableCreateCompanionBuilder,
      $$CounterEventsTableUpdateCompanionBuilder,
      (CounterEventRow, BaseReferences<_$AppDatabase, $CounterEventsTable, CounterEventRow>),
      CounterEventRow,
      PrefetchHooks Function()
    >;
typedef $$GlossaryEntriesTableCreateCompanionBuilder = GlossaryEntriesCompanion Function({
  Value<int> id,
  required String arabic,
  required String english,
  Value<String> note,
  required DateTime createdAt,
});
typedef $$GlossaryEntriesTableUpdateCompanionBuilder = GlossaryEntriesCompanion Function({
  Value<int> id,
  Value<String> arabic,
  Value<String> english,
  Value<String> note,
  Value<DateTime> createdAt,
});

class $$GlossaryEntriesTableFilterComposer extends Composer<_$AppDatabase, $GlossaryEntriesTable> {
  $$GlossaryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get arabic =>
      $composableBuilder(column: $table.arabic, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get english =>
      $composableBuilder(column: $table.english, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$GlossaryEntriesTableOrderingComposer extends Composer<_$AppDatabase, $GlossaryEntriesTable> {
  $$GlossaryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get arabic =>
      $composableBuilder(column: $table.arabic, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get english =>
      $composableBuilder(column: $table.english, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$GlossaryEntriesTableAnnotationComposer extends Composer<_$AppDatabase, $GlossaryEntriesTable> {
  $$GlossaryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get arabic => $composableBuilder(column: $table.arabic, builder: (column) => column);

  GeneratedColumn<String> get english => $composableBuilder(column: $table.english, builder: (column) => column);

  GeneratedColumn<String> get note => $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt => $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$GlossaryEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GlossaryEntriesTable,
          GlossaryRow,
          $$GlossaryEntriesTableFilterComposer,
          $$GlossaryEntriesTableOrderingComposer,
          $$GlossaryEntriesTableAnnotationComposer,
          $$GlossaryEntriesTableCreateCompanionBuilder,
          $$GlossaryEntriesTableUpdateCompanionBuilder,
          (GlossaryRow, BaseReferences<_$AppDatabase, $GlossaryEntriesTable, GlossaryRow>),
          GlossaryRow,
          PrefetchHooks Function()
        > {
  $$GlossaryEntriesTableTableManager(_$AppDatabase db, $GlossaryEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$GlossaryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$GlossaryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$GlossaryEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> arabic = const Value.absent(),
            Value<String> english = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) => GlossaryEntriesCompanion(id: id, arabic: arabic, english: english, note: note, createdAt: createdAt),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String arabic,
                required String english,
                Value<String> note = const Value.absent(),
                required DateTime createdAt,
              }) => GlossaryEntriesCompanion.insert(
                id: id,
                arabic: arabic,
                english: english,
                note: note,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GlossaryEntriesTable, GlossaryRow>(table),
                  BaseReferences<_$AppDatabase, $GlossaryEntriesTable, GlossaryRow>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GlossaryEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GlossaryEntriesTable,
      GlossaryRow,
      $$GlossaryEntriesTableFilterComposer,
      $$GlossaryEntriesTableOrderingComposer,
      $$GlossaryEntriesTableAnnotationComposer,
      $$GlossaryEntriesTableCreateCompanionBuilder,
      $$GlossaryEntriesTableUpdateCompanionBuilder,
      (GlossaryRow, BaseReferences<_$AppDatabase, $GlossaryEntriesTable, GlossaryRow>),
      GlossaryRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$FoldersTableTableManager get folders => $$FoldersTableTableManager(_db, _db.folders);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$NotesTableTableManager get notes => $$NotesTableTableManager(_db, _db.notes);
  $$NoteRevisionsTableTableManager get noteRevisions => $$NoteRevisionsTableTableManager(_db, _db.noteRevisions);
  $$TasksTableTableManager get tasks => $$TasksTableTableManager(_db, _db.tasks);
  $$TaskCompletionsTableTableManager get taskCompletions =>
      $$TaskCompletionsTableTableManager(_db, _db.taskCompletions);
  $$AttachmentsTableTableManager get attachments => $$AttachmentsTableTableManager(_db, _db.attachments);
  $$CapturesTableTableManager get captures => $$CapturesTableTableManager(_db, _db.captures);
  $$SyncOutboxTableTableManager get syncOutbox => $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
  $$ScheduledNotificationsTableTableManager get scheduledNotifications =>
      $$ScheduledNotificationsTableTableManager(_db, _db.scheduledNotifications);
  $$ModelInstallsTableTableManager get modelInstalls => $$ModelInstallsTableTableManager(_db, _db.modelInstalls);
  $$KeyValuesTableTableManager get keyValues => $$KeyValuesTableTableManager(_db, _db.keyValues);
  $$DecksTableTableManager get decks => $$DecksTableTableManager(_db, _db.decks);
  $$CardsTableTableManager get cards => $$CardsTableTableManager(_db, _db.cards);
  $$CardReviewsTableTableManager get cardReviews => $$CardReviewsTableTableManager(_db, _db.cardReviews);
  $$AlarmsTableTableManager get alarms => $$AlarmsTableTableManager(_db, _db.alarms);
  $$PomodoroSessionsTableTableManager get pomodoroSessions =>
      $$PomodoroSessionsTableTableManager(_db, _db.pomodoroSessions);
  $$CountersTableTableManager get counters => $$CountersTableTableManager(_db, _db.counters);
  $$CounterEventsTableTableManager get counterEvents => $$CounterEventsTableTableManager(_db, _db.counterEvents);
  $$GlossaryEntriesTableTableManager get glossaryEntries =>
      $$GlossaryEntriesTableTableManager(_db, _db.glossaryEntries);
}
