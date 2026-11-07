// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ExercisesTable extends Exercises
    with TableInfo<$ExercisesTable, Exercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _primaryMusclesMeta = const VerificationMeta(
    'primaryMuscles',
  );
  @override
  late final GeneratedColumn<String> primaryMuscles = GeneratedColumn<String>(
    'primary_muscles',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _secondaryMusclesMeta = const VerificationMeta(
    'secondaryMuscles',
  );
  @override
  late final GeneratedColumn<String> secondaryMuscles = GeneratedColumn<String>(
    'secondary_muscles',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _equipmentMeta = const VerificationMeta(
    'equipment',
  );
  @override
  late final GeneratedColumn<String> equipment = GeneratedColumn<String>(
    'equipment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<String> level = GeneratedColumn<String>(
    'level',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mechanicMeta = const VerificationMeta(
    'mechanic',
  );
  @override
  late final GeneratedColumn<String> mechanic = GeneratedColumn<String>(
    'mechanic',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _instructionsMeta = const VerificationMeta(
    'instructions',
  );
  @override
  late final GeneratedColumn<String> instructions = GeneratedColumn<String>(
    'instructions',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _imagesMeta = const VerificationMeta('images');
  @override
  late final GeneratedColumn<String> images = GeneratedColumn<String>(
    'images',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _isCustomMeta = const VerificationMeta(
    'isCustom',
  );
  @override
  late final GeneratedColumn<bool> isCustom = GeneratedColumn<bool>(
    'is_custom',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_custom" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isFavoriteMeta = const VerificationMeta(
    'isFavorite',
  );
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
    'is_favorite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_favorite" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _extraImagesMeta = const VerificationMeta(
    'extraImages',
  );
  @override
  late final GeneratedColumn<String> extraImages = GeneratedColumn<String>(
    'extra_images',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _creditMeta = const VerificationMeta('credit');
  @override
  late final GeneratedColumn<String> credit = GeneratedColumn<String>(
    'credit',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _edbV1IdMeta = const VerificationMeta(
    'edbV1Id',
  );
  @override
  late final GeneratedColumn<String> edbV1Id = GeneratedColumn<String>(
    'edb_v1_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    primaryMuscles,
    secondaryMuscles,
    equipment,
    level,
    mechanic,
    category,
    instructions,
    images,
    isCustom,
    isFavorite,
    notes,
    extraImages,
    source,
    credit,
    edbV1Id,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<Exercise> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('primary_muscles')) {
      context.handle(
        _primaryMusclesMeta,
        primaryMuscles.isAcceptableOrUnknown(
          data['primary_muscles']!,
          _primaryMusclesMeta,
        ),
      );
    }
    if (data.containsKey('secondary_muscles')) {
      context.handle(
        _secondaryMusclesMeta,
        secondaryMuscles.isAcceptableOrUnknown(
          data['secondary_muscles']!,
          _secondaryMusclesMeta,
        ),
      );
    }
    if (data.containsKey('equipment')) {
      context.handle(
        _equipmentMeta,
        equipment.isAcceptableOrUnknown(data['equipment']!, _equipmentMeta),
      );
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    }
    if (data.containsKey('mechanic')) {
      context.handle(
        _mechanicMeta,
        mechanic.isAcceptableOrUnknown(data['mechanic']!, _mechanicMeta),
      );
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('instructions')) {
      context.handle(
        _instructionsMeta,
        instructions.isAcceptableOrUnknown(
          data['instructions']!,
          _instructionsMeta,
        ),
      );
    }
    if (data.containsKey('images')) {
      context.handle(
        _imagesMeta,
        images.isAcceptableOrUnknown(data['images']!, _imagesMeta),
      );
    }
    if (data.containsKey('is_custom')) {
      context.handle(
        _isCustomMeta,
        isCustom.isAcceptableOrUnknown(data['is_custom']!, _isCustomMeta),
      );
    }
    if (data.containsKey('is_favorite')) {
      context.handle(
        _isFavoriteMeta,
        isFavorite.isAcceptableOrUnknown(data['is_favorite']!, _isFavoriteMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('extra_images')) {
      context.handle(
        _extraImagesMeta,
        extraImages.isAcceptableOrUnknown(
          data['extra_images']!,
          _extraImagesMeta,
        ),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('credit')) {
      context.handle(
        _creditMeta,
        credit.isAcceptableOrUnknown(data['credit']!, _creditMeta),
      );
    }
    if (data.containsKey('edb_v1_id')) {
      context.handle(
        _edbV1IdMeta,
        edbV1Id.isAcceptableOrUnknown(data['edb_v1_id']!, _edbV1IdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Exercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Exercise(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      primaryMuscles: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_muscles'],
      )!,
      secondaryMuscles: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}secondary_muscles'],
      )!,
      equipment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment'],
      ),
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}level'],
      ),
      mechanic: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mechanic'],
      ),
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      ),
      instructions: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}instructions'],
      )!,
      images: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}images'],
      )!,
      isCustom: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_custom'],
      )!,
      isFavorite: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_favorite'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      extraImages: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extra_images'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      ),
      credit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credit'],
      ),
      edbV1Id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edb_v1_id'],
      ),
    );
  }

  @override
  $ExercisesTable createAlias(String alias) {
    return $ExercisesTable(attachedDatabase, alias);
  }
}

class Exercise extends DataClass implements Insertable<Exercise> {
  final String id;
  final String name;
  final String primaryMuscles;
  final String secondaryMuscles;
  final String? equipment;
  final String? level;
  final String? mechanic;
  final String? category;
  final String instructions;
  final String images;
  final bool isCustom;
  final bool isFavorite;
  final String? notes;

  /// v7: full image URLs from other free sources (wger), after the free-exercise-db [images].
  final String extraImages;

  /// v7: fedb (free-exercise-db) | wger | edb_v1 | custom.
  final String? source;

  /// v7: JSON licence/author credits of the merged sources.
  final String? credit;

  /// v7: this exercise's own ExerciseDB V1 GIF id (V1 entries, or a merged duplicate).
  final String? edbV1Id;
  const Exercise({
    required this.id,
    required this.name,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    this.equipment,
    this.level,
    this.mechanic,
    this.category,
    required this.instructions,
    required this.images,
    required this.isCustom,
    required this.isFavorite,
    this.notes,
    required this.extraImages,
    this.source,
    this.credit,
    this.edbV1Id,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['primary_muscles'] = Variable<String>(primaryMuscles);
    map['secondary_muscles'] = Variable<String>(secondaryMuscles);
    if (!nullToAbsent || equipment != null) {
      map['equipment'] = Variable<String>(equipment);
    }
    if (!nullToAbsent || level != null) {
      map['level'] = Variable<String>(level);
    }
    if (!nullToAbsent || mechanic != null) {
      map['mechanic'] = Variable<String>(mechanic);
    }
    if (!nullToAbsent || category != null) {
      map['category'] = Variable<String>(category);
    }
    map['instructions'] = Variable<String>(instructions);
    map['images'] = Variable<String>(images);
    map['is_custom'] = Variable<bool>(isCustom);
    map['is_favorite'] = Variable<bool>(isFavorite);
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['extra_images'] = Variable<String>(extraImages);
    if (!nullToAbsent || source != null) {
      map['source'] = Variable<String>(source);
    }
    if (!nullToAbsent || credit != null) {
      map['credit'] = Variable<String>(credit);
    }
    if (!nullToAbsent || edbV1Id != null) {
      map['edb_v1_id'] = Variable<String>(edbV1Id);
    }
    return map;
  }

  ExercisesCompanion toCompanion(bool nullToAbsent) {
    return ExercisesCompanion(
      id: Value(id),
      name: Value(name),
      primaryMuscles: Value(primaryMuscles),
      secondaryMuscles: Value(secondaryMuscles),
      equipment: equipment == null && nullToAbsent
          ? const Value.absent()
          : Value(equipment),
      level: level == null && nullToAbsent
          ? const Value.absent()
          : Value(level),
      mechanic: mechanic == null && nullToAbsent
          ? const Value.absent()
          : Value(mechanic),
      category: category == null && nullToAbsent
          ? const Value.absent()
          : Value(category),
      instructions: Value(instructions),
      images: Value(images),
      isCustom: Value(isCustom),
      isFavorite: Value(isFavorite),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      extraImages: Value(extraImages),
      source: source == null && nullToAbsent
          ? const Value.absent()
          : Value(source),
      credit: credit == null && nullToAbsent
          ? const Value.absent()
          : Value(credit),
      edbV1Id: edbV1Id == null && nullToAbsent
          ? const Value.absent()
          : Value(edbV1Id),
    );
  }

  factory Exercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Exercise(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      primaryMuscles: serializer.fromJson<String>(json['primaryMuscles']),
      secondaryMuscles: serializer.fromJson<String>(json['secondaryMuscles']),
      equipment: serializer.fromJson<String?>(json['equipment']),
      level: serializer.fromJson<String?>(json['level']),
      mechanic: serializer.fromJson<String?>(json['mechanic']),
      category: serializer.fromJson<String?>(json['category']),
      instructions: serializer.fromJson<String>(json['instructions']),
      images: serializer.fromJson<String>(json['images']),
      isCustom: serializer.fromJson<bool>(json['isCustom']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      notes: serializer.fromJson<String?>(json['notes']),
      extraImages: serializer.fromJson<String>(json['extraImages']),
      source: serializer.fromJson<String?>(json['source']),
      credit: serializer.fromJson<String?>(json['credit']),
      edbV1Id: serializer.fromJson<String?>(json['edbV1Id']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'primaryMuscles': serializer.toJson<String>(primaryMuscles),
      'secondaryMuscles': serializer.toJson<String>(secondaryMuscles),
      'equipment': serializer.toJson<String?>(equipment),
      'level': serializer.toJson<String?>(level),
      'mechanic': serializer.toJson<String?>(mechanic),
      'category': serializer.toJson<String?>(category),
      'instructions': serializer.toJson<String>(instructions),
      'images': serializer.toJson<String>(images),
      'isCustom': serializer.toJson<bool>(isCustom),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'notes': serializer.toJson<String?>(notes),
      'extraImages': serializer.toJson<String>(extraImages),
      'source': serializer.toJson<String?>(source),
      'credit': serializer.toJson<String?>(credit),
      'edbV1Id': serializer.toJson<String?>(edbV1Id),
    };
  }

  Exercise copyWith({
    String? id,
    String? name,
    String? primaryMuscles,
    String? secondaryMuscles,
    Value<String?> equipment = const Value.absent(),
    Value<String?> level = const Value.absent(),
    Value<String?> mechanic = const Value.absent(),
    Value<String?> category = const Value.absent(),
    String? instructions,
    String? images,
    bool? isCustom,
    bool? isFavorite,
    Value<String?> notes = const Value.absent(),
    String? extraImages,
    Value<String?> source = const Value.absent(),
    Value<String?> credit = const Value.absent(),
    Value<String?> edbV1Id = const Value.absent(),
  }) => Exercise(
    id: id ?? this.id,
    name: name ?? this.name,
    primaryMuscles: primaryMuscles ?? this.primaryMuscles,
    secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
    equipment: equipment.present ? equipment.value : this.equipment,
    level: level.present ? level.value : this.level,
    mechanic: mechanic.present ? mechanic.value : this.mechanic,
    category: category.present ? category.value : this.category,
    instructions: instructions ?? this.instructions,
    images: images ?? this.images,
    isCustom: isCustom ?? this.isCustom,
    isFavorite: isFavorite ?? this.isFavorite,
    notes: notes.present ? notes.value : this.notes,
    extraImages: extraImages ?? this.extraImages,
    source: source.present ? source.value : this.source,
    credit: credit.present ? credit.value : this.credit,
    edbV1Id: edbV1Id.present ? edbV1Id.value : this.edbV1Id,
  );
  Exercise copyWithCompanion(ExercisesCompanion data) {
    return Exercise(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      primaryMuscles: data.primaryMuscles.present
          ? data.primaryMuscles.value
          : this.primaryMuscles,
      secondaryMuscles: data.secondaryMuscles.present
          ? data.secondaryMuscles.value
          : this.secondaryMuscles,
      equipment: data.equipment.present ? data.equipment.value : this.equipment,
      level: data.level.present ? data.level.value : this.level,
      mechanic: data.mechanic.present ? data.mechanic.value : this.mechanic,
      category: data.category.present ? data.category.value : this.category,
      instructions: data.instructions.present
          ? data.instructions.value
          : this.instructions,
      images: data.images.present ? data.images.value : this.images,
      isCustom: data.isCustom.present ? data.isCustom.value : this.isCustom,
      isFavorite: data.isFavorite.present
          ? data.isFavorite.value
          : this.isFavorite,
      notes: data.notes.present ? data.notes.value : this.notes,
      extraImages: data.extraImages.present
          ? data.extraImages.value
          : this.extraImages,
      source: data.source.present ? data.source.value : this.source,
      credit: data.credit.present ? data.credit.value : this.credit,
      edbV1Id: data.edbV1Id.present ? data.edbV1Id.value : this.edbV1Id,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Exercise(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('primaryMuscles: $primaryMuscles, ')
          ..write('secondaryMuscles: $secondaryMuscles, ')
          ..write('equipment: $equipment, ')
          ..write('level: $level, ')
          ..write('mechanic: $mechanic, ')
          ..write('category: $category, ')
          ..write('instructions: $instructions, ')
          ..write('images: $images, ')
          ..write('isCustom: $isCustom, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('notes: $notes, ')
          ..write('extraImages: $extraImages, ')
          ..write('source: $source, ')
          ..write('credit: $credit, ')
          ..write('edbV1Id: $edbV1Id')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    primaryMuscles,
    secondaryMuscles,
    equipment,
    level,
    mechanic,
    category,
    instructions,
    images,
    isCustom,
    isFavorite,
    notes,
    extraImages,
    source,
    credit,
    edbV1Id,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Exercise &&
          other.id == this.id &&
          other.name == this.name &&
          other.primaryMuscles == this.primaryMuscles &&
          other.secondaryMuscles == this.secondaryMuscles &&
          other.equipment == this.equipment &&
          other.level == this.level &&
          other.mechanic == this.mechanic &&
          other.category == this.category &&
          other.instructions == this.instructions &&
          other.images == this.images &&
          other.isCustom == this.isCustom &&
          other.isFavorite == this.isFavorite &&
          other.notes == this.notes &&
          other.extraImages == this.extraImages &&
          other.source == this.source &&
          other.credit == this.credit &&
          other.edbV1Id == this.edbV1Id);
}

class ExercisesCompanion extends UpdateCompanion<Exercise> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> primaryMuscles;
  final Value<String> secondaryMuscles;
  final Value<String?> equipment;
  final Value<String?> level;
  final Value<String?> mechanic;
  final Value<String?> category;
  final Value<String> instructions;
  final Value<String> images;
  final Value<bool> isCustom;
  final Value<bool> isFavorite;
  final Value<String?> notes;
  final Value<String> extraImages;
  final Value<String?> source;
  final Value<String?> credit;
  final Value<String?> edbV1Id;
  final Value<int> rowid;
  const ExercisesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.primaryMuscles = const Value.absent(),
    this.secondaryMuscles = const Value.absent(),
    this.equipment = const Value.absent(),
    this.level = const Value.absent(),
    this.mechanic = const Value.absent(),
    this.category = const Value.absent(),
    this.instructions = const Value.absent(),
    this.images = const Value.absent(),
    this.isCustom = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.notes = const Value.absent(),
    this.extraImages = const Value.absent(),
    this.source = const Value.absent(),
    this.credit = const Value.absent(),
    this.edbV1Id = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExercisesCompanion.insert({
    required String id,
    required String name,
    this.primaryMuscles = const Value.absent(),
    this.secondaryMuscles = const Value.absent(),
    this.equipment = const Value.absent(),
    this.level = const Value.absent(),
    this.mechanic = const Value.absent(),
    this.category = const Value.absent(),
    this.instructions = const Value.absent(),
    this.images = const Value.absent(),
    this.isCustom = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.notes = const Value.absent(),
    this.extraImages = const Value.absent(),
    this.source = const Value.absent(),
    this.credit = const Value.absent(),
    this.edbV1Id = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<Exercise> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? primaryMuscles,
    Expression<String>? secondaryMuscles,
    Expression<String>? equipment,
    Expression<String>? level,
    Expression<String>? mechanic,
    Expression<String>? category,
    Expression<String>? instructions,
    Expression<String>? images,
    Expression<bool>? isCustom,
    Expression<bool>? isFavorite,
    Expression<String>? notes,
    Expression<String>? extraImages,
    Expression<String>? source,
    Expression<String>? credit,
    Expression<String>? edbV1Id,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (primaryMuscles != null) 'primary_muscles': primaryMuscles,
      if (secondaryMuscles != null) 'secondary_muscles': secondaryMuscles,
      if (equipment != null) 'equipment': equipment,
      if (level != null) 'level': level,
      if (mechanic != null) 'mechanic': mechanic,
      if (category != null) 'category': category,
      if (instructions != null) 'instructions': instructions,
      if (images != null) 'images': images,
      if (isCustom != null) 'is_custom': isCustom,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (notes != null) 'notes': notes,
      if (extraImages != null) 'extra_images': extraImages,
      if (source != null) 'source': source,
      if (credit != null) 'credit': credit,
      if (edbV1Id != null) 'edb_v1_id': edbV1Id,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExercisesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? primaryMuscles,
    Value<String>? secondaryMuscles,
    Value<String?>? equipment,
    Value<String?>? level,
    Value<String?>? mechanic,
    Value<String?>? category,
    Value<String>? instructions,
    Value<String>? images,
    Value<bool>? isCustom,
    Value<bool>? isFavorite,
    Value<String?>? notes,
    Value<String>? extraImages,
    Value<String?>? source,
    Value<String?>? credit,
    Value<String?>? edbV1Id,
    Value<int>? rowid,
  }) {
    return ExercisesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      primaryMuscles: primaryMuscles ?? this.primaryMuscles,
      secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
      equipment: equipment ?? this.equipment,
      level: level ?? this.level,
      mechanic: mechanic ?? this.mechanic,
      category: category ?? this.category,
      instructions: instructions ?? this.instructions,
      images: images ?? this.images,
      isCustom: isCustom ?? this.isCustom,
      isFavorite: isFavorite ?? this.isFavorite,
      notes: notes ?? this.notes,
      extraImages: extraImages ?? this.extraImages,
      source: source ?? this.source,
      credit: credit ?? this.credit,
      edbV1Id: edbV1Id ?? this.edbV1Id,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (primaryMuscles.present) {
      map['primary_muscles'] = Variable<String>(primaryMuscles.value);
    }
    if (secondaryMuscles.present) {
      map['secondary_muscles'] = Variable<String>(secondaryMuscles.value);
    }
    if (equipment.present) {
      map['equipment'] = Variable<String>(equipment.value);
    }
    if (level.present) {
      map['level'] = Variable<String>(level.value);
    }
    if (mechanic.present) {
      map['mechanic'] = Variable<String>(mechanic.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (instructions.present) {
      map['instructions'] = Variable<String>(instructions.value);
    }
    if (images.present) {
      map['images'] = Variable<String>(images.value);
    }
    if (isCustom.present) {
      map['is_custom'] = Variable<bool>(isCustom.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (extraImages.present) {
      map['extra_images'] = Variable<String>(extraImages.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (credit.present) {
      map['credit'] = Variable<String>(credit.value);
    }
    if (edbV1Id.present) {
      map['edb_v1_id'] = Variable<String>(edbV1Id.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExercisesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('primaryMuscles: $primaryMuscles, ')
          ..write('secondaryMuscles: $secondaryMuscles, ')
          ..write('equipment: $equipment, ')
          ..write('level: $level, ')
          ..write('mechanic: $mechanic, ')
          ..write('category: $category, ')
          ..write('instructions: $instructions, ')
          ..write('images: $images, ')
          ..write('isCustom: $isCustom, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('notes: $notes, ')
          ..write('extraImages: $extraImages, ')
          ..write('source: $source, ')
          ..write('credit: $credit, ')
          ..write('edbV1Id: $edbV1Id, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RoutinesTable extends Routines with TableInfo<$RoutinesTable, Routine> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _programDayMeta = const VerificationMeta(
    'programDay',
  );
  @override
  late final GeneratedColumn<String> programDay = GeneratedColumn<String>(
    'program_day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    position,
    createdAt,
    programDay,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routines';
  @override
  VerificationContext validateIntegrity(
    Insertable<Routine> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('program_day')) {
      context.handle(
        _programDayMeta,
        programDay.isAcceptableOrUnknown(data['program_day']!, _programDayMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Routine map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Routine(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      programDay: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}program_day'],
      ),
    );
  }

  @override
  $RoutinesTable createAlias(String alias) {
    return $RoutinesTable(attachedDatabase, alias);
  }
}

class Routine extends DataClass implements Insertable<Routine> {
  final int id;
  final String name;
  final int position;
  final DateTime createdAt;

  /// v3: program day this routine runs (e.g. "upper"), if it follows a program.
  final String? programDay;
  const Routine({
    required this.id,
    required this.name,
    required this.position,
    required this.createdAt,
    this.programDay,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['position'] = Variable<int>(position);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || programDay != null) {
      map['program_day'] = Variable<String>(programDay);
    }
    return map;
  }

  RoutinesCompanion toCompanion(bool nullToAbsent) {
    return RoutinesCompanion(
      id: Value(id),
      name: Value(name),
      position: Value(position),
      createdAt: Value(createdAt),
      programDay: programDay == null && nullToAbsent
          ? const Value.absent()
          : Value(programDay),
    );
  }

  factory Routine.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Routine(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      position: serializer.fromJson<int>(json['position']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      programDay: serializer.fromJson<String?>(json['programDay']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'position': serializer.toJson<int>(position),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'programDay': serializer.toJson<String?>(programDay),
    };
  }

  Routine copyWith({
    int? id,
    String? name,
    int? position,
    DateTime? createdAt,
    Value<String?> programDay = const Value.absent(),
  }) => Routine(
    id: id ?? this.id,
    name: name ?? this.name,
    position: position ?? this.position,
    createdAt: createdAt ?? this.createdAt,
    programDay: programDay.present ? programDay.value : this.programDay,
  );
  Routine copyWithCompanion(RoutinesCompanion data) {
    return Routine(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      position: data.position.present ? data.position.value : this.position,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      programDay: data.programDay.present
          ? data.programDay.value
          : this.programDay,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Routine(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position, ')
          ..write('createdAt: $createdAt, ')
          ..write('programDay: $programDay')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, position, createdAt, programDay);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Routine &&
          other.id == this.id &&
          other.name == this.name &&
          other.position == this.position &&
          other.createdAt == this.createdAt &&
          other.programDay == this.programDay);
}

class RoutinesCompanion extends UpdateCompanion<Routine> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> position;
  final Value<DateTime> createdAt;
  final Value<String?> programDay;
  const RoutinesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.position = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.programDay = const Value.absent(),
  });
  RoutinesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.position = const Value.absent(),
    required DateTime createdAt,
    this.programDay = const Value.absent(),
  }) : name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<Routine> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? position,
    Expression<DateTime>? createdAt,
    Expression<String>? programDay,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (position != null) 'position': position,
      if (createdAt != null) 'created_at': createdAt,
      if (programDay != null) 'program_day': programDay,
    });
  }

  RoutinesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? position,
    Value<DateTime>? createdAt,
    Value<String?>? programDay,
  }) {
    return RoutinesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      position: position ?? this.position,
      createdAt: createdAt ?? this.createdAt,
      programDay: programDay ?? this.programDay,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (programDay.present) {
      map['program_day'] = Variable<String>(programDay.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutinesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('position: $position, ')
          ..write('createdAt: $createdAt, ')
          ..write('programDay: $programDay')
          ..write(')'))
        .toString();
  }
}

class $RoutineExercisesTable extends RoutineExercises
    with TableInfo<$RoutineExercisesTable, RoutineExercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RoutineExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _routineIdMeta = const VerificationMeta(
    'routineId',
  );
  @override
  late final GeneratedColumn<int> routineId = GeneratedColumn<int>(
    'routine_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES routines (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id)',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repMinMeta = const VerificationMeta('repMin');
  @override
  late final GeneratedColumn<int> repMin = GeneratedColumn<int>(
    'rep_min',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repMaxMeta = const VerificationMeta('repMax');
  @override
  late final GeneratedColumn<int> repMax = GeneratedColumn<int>(
    'rep_max',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetSetsMeta = const VerificationMeta(
    'targetSets',
  );
  @override
  late final GeneratedColumn<int> targetSets = GeneratedColumn<int>(
    'target_sets',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _restSecondsMeta = const VerificationMeta(
    'restSeconds',
  );
  @override
  late final GeneratedColumn<int> restSeconds = GeneratedColumn<int>(
    'rest_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetRirMeta = const VerificationMeta(
    'targetRir',
  );
  @override
  late final GeneratedColumn<int> targetRir = GeneratedColumn<int>(
    'target_rir',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _programSlotsMeta = const VerificationMeta(
    'programSlots',
  );
  @override
  late final GeneratedColumn<String> programSlots = GeneratedColumn<String>(
    'program_slots',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _programRelationMeta = const VerificationMeta(
    'programRelation',
  );
  @override
  late final GeneratedColumn<String> programRelation = GeneratedColumn<String>(
    'program_relation',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _programExerciseMeta = const VerificationMeta(
    'programExercise',
  );
  @override
  late final GeneratedColumn<String> programExercise = GeneratedColumn<String>(
    'program_exercise',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _overrideRepMinMeta = const VerificationMeta(
    'overrideRepMin',
  );
  @override
  late final GeneratedColumn<int> overrideRepMin = GeneratedColumn<int>(
    'override_rep_min',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _overrideRepMaxMeta = const VerificationMeta(
    'overrideRepMax',
  );
  @override
  late final GeneratedColumn<int> overrideRepMax = GeneratedColumn<int>(
    'override_rep_max',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _supersetGroupMeta = const VerificationMeta(
    'supersetGroup',
  );
  @override
  late final GeneratedColumn<int> supersetGroup = GeneratedColumn<int>(
    'superset_group',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    routineId,
    exerciseId,
    position,
    repMin,
    repMax,
    targetSets,
    restSeconds,
    targetRir,
    programSlots,
    programRelation,
    programExercise,
    displayName,
    overrideRepMin,
    overrideRepMax,
    supersetGroup,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'routine_exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<RoutineExercise> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('routine_id')) {
      context.handle(
        _routineIdMeta,
        routineId.isAcceptableOrUnknown(data['routine_id']!, _routineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_routineIdMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('rep_min')) {
      context.handle(
        _repMinMeta,
        repMin.isAcceptableOrUnknown(data['rep_min']!, _repMinMeta),
      );
    } else if (isInserting) {
      context.missing(_repMinMeta);
    }
    if (data.containsKey('rep_max')) {
      context.handle(
        _repMaxMeta,
        repMax.isAcceptableOrUnknown(data['rep_max']!, _repMaxMeta),
      );
    } else if (isInserting) {
      context.missing(_repMaxMeta);
    }
    if (data.containsKey('target_sets')) {
      context.handle(
        _targetSetsMeta,
        targetSets.isAcceptableOrUnknown(data['target_sets']!, _targetSetsMeta),
      );
    } else if (isInserting) {
      context.missing(_targetSetsMeta);
    }
    if (data.containsKey('rest_seconds')) {
      context.handle(
        _restSecondsMeta,
        restSeconds.isAcceptableOrUnknown(
          data['rest_seconds']!,
          _restSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_restSecondsMeta);
    }
    if (data.containsKey('target_rir')) {
      context.handle(
        _targetRirMeta,
        targetRir.isAcceptableOrUnknown(data['target_rir']!, _targetRirMeta),
      );
    }
    if (data.containsKey('program_slots')) {
      context.handle(
        _programSlotsMeta,
        programSlots.isAcceptableOrUnknown(
          data['program_slots']!,
          _programSlotsMeta,
        ),
      );
    }
    if (data.containsKey('program_relation')) {
      context.handle(
        _programRelationMeta,
        programRelation.isAcceptableOrUnknown(
          data['program_relation']!,
          _programRelationMeta,
        ),
      );
    }
    if (data.containsKey('program_exercise')) {
      context.handle(
        _programExerciseMeta,
        programExercise.isAcceptableOrUnknown(
          data['program_exercise']!,
          _programExerciseMeta,
        ),
      );
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    }
    if (data.containsKey('override_rep_min')) {
      context.handle(
        _overrideRepMinMeta,
        overrideRepMin.isAcceptableOrUnknown(
          data['override_rep_min']!,
          _overrideRepMinMeta,
        ),
      );
    }
    if (data.containsKey('override_rep_max')) {
      context.handle(
        _overrideRepMaxMeta,
        overrideRepMax.isAcceptableOrUnknown(
          data['override_rep_max']!,
          _overrideRepMaxMeta,
        ),
      );
    }
    if (data.containsKey('superset_group')) {
      context.handle(
        _supersetGroupMeta,
        supersetGroup.isAcceptableOrUnknown(
          data['superset_group']!,
          _supersetGroupMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RoutineExercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RoutineExercise(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      routineId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}routine_id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      repMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_min'],
      )!,
      repMax: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_max'],
      )!,
      targetSets: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_sets'],
      )!,
      restSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_seconds'],
      )!,
      targetRir: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_rir'],
      )!,
      programSlots: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}program_slots'],
      ),
      programRelation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}program_relation'],
      ),
      programExercise: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}program_exercise'],
      ),
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      ),
      overrideRepMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}override_rep_min'],
      ),
      overrideRepMax: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}override_rep_max'],
      ),
      supersetGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}superset_group'],
      ),
    );
  }

  @override
  $RoutineExercisesTable createAlias(String alias) {
    return $RoutineExercisesTable(attachedDatabase, alias);
  }
}

class RoutineExercise extends DataClass implements Insertable<RoutineExercise> {
  final int id;
  final int routineId;
  final String exerciseId;
  final int position;
  final int repMin;
  final int repMax;
  final int targetSets;
  final int restSeconds;
  final int targetRir;

  /// v3: program slot ids (JSON list) this row takes its prescription from, in order.
  final String? programSlots;

  /// v3: program | substitution | swap | extra.
  final String? programRelation;

  /// v3: the program's exercise name this row stands in for.
  final String? programExercise;

  /// v3: the owner's name for the exercise (e.g. "Chest Press" for Leverage_Chest_Press).
  final String? displayName;

  /// v8: rep range set in the routine editor (or "Update routine"), overriding the program's per-set
  /// ranges for this routine. Null = follow the program.
  final int? overrideRepMin;
  final int? overrideRepMax;

  /// v8: superset group within the routine (A1/A2…).
  final int? supersetGroup;
  const RoutineExercise({
    required this.id,
    required this.routineId,
    required this.exerciseId,
    required this.position,
    required this.repMin,
    required this.repMax,
    required this.targetSets,
    required this.restSeconds,
    required this.targetRir,
    this.programSlots,
    this.programRelation,
    this.programExercise,
    this.displayName,
    this.overrideRepMin,
    this.overrideRepMax,
    this.supersetGroup,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['routine_id'] = Variable<int>(routineId);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['position'] = Variable<int>(position);
    map['rep_min'] = Variable<int>(repMin);
    map['rep_max'] = Variable<int>(repMax);
    map['target_sets'] = Variable<int>(targetSets);
    map['rest_seconds'] = Variable<int>(restSeconds);
    map['target_rir'] = Variable<int>(targetRir);
    if (!nullToAbsent || programSlots != null) {
      map['program_slots'] = Variable<String>(programSlots);
    }
    if (!nullToAbsent || programRelation != null) {
      map['program_relation'] = Variable<String>(programRelation);
    }
    if (!nullToAbsent || programExercise != null) {
      map['program_exercise'] = Variable<String>(programExercise);
    }
    if (!nullToAbsent || displayName != null) {
      map['display_name'] = Variable<String>(displayName);
    }
    if (!nullToAbsent || overrideRepMin != null) {
      map['override_rep_min'] = Variable<int>(overrideRepMin);
    }
    if (!nullToAbsent || overrideRepMax != null) {
      map['override_rep_max'] = Variable<int>(overrideRepMax);
    }
    if (!nullToAbsent || supersetGroup != null) {
      map['superset_group'] = Variable<int>(supersetGroup);
    }
    return map;
  }

  RoutineExercisesCompanion toCompanion(bool nullToAbsent) {
    return RoutineExercisesCompanion(
      id: Value(id),
      routineId: Value(routineId),
      exerciseId: Value(exerciseId),
      position: Value(position),
      repMin: Value(repMin),
      repMax: Value(repMax),
      targetSets: Value(targetSets),
      restSeconds: Value(restSeconds),
      targetRir: Value(targetRir),
      programSlots: programSlots == null && nullToAbsent
          ? const Value.absent()
          : Value(programSlots),
      programRelation: programRelation == null && nullToAbsent
          ? const Value.absent()
          : Value(programRelation),
      programExercise: programExercise == null && nullToAbsent
          ? const Value.absent()
          : Value(programExercise),
      displayName: displayName == null && nullToAbsent
          ? const Value.absent()
          : Value(displayName),
      overrideRepMin: overrideRepMin == null && nullToAbsent
          ? const Value.absent()
          : Value(overrideRepMin),
      overrideRepMax: overrideRepMax == null && nullToAbsent
          ? const Value.absent()
          : Value(overrideRepMax),
      supersetGroup: supersetGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(supersetGroup),
    );
  }

  factory RoutineExercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RoutineExercise(
      id: serializer.fromJson<int>(json['id']),
      routineId: serializer.fromJson<int>(json['routineId']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      position: serializer.fromJson<int>(json['position']),
      repMin: serializer.fromJson<int>(json['repMin']),
      repMax: serializer.fromJson<int>(json['repMax']),
      targetSets: serializer.fromJson<int>(json['targetSets']),
      restSeconds: serializer.fromJson<int>(json['restSeconds']),
      targetRir: serializer.fromJson<int>(json['targetRir']),
      programSlots: serializer.fromJson<String?>(json['programSlots']),
      programRelation: serializer.fromJson<String?>(json['programRelation']),
      programExercise: serializer.fromJson<String?>(json['programExercise']),
      displayName: serializer.fromJson<String?>(json['displayName']),
      overrideRepMin: serializer.fromJson<int?>(json['overrideRepMin']),
      overrideRepMax: serializer.fromJson<int?>(json['overrideRepMax']),
      supersetGroup: serializer.fromJson<int?>(json['supersetGroup']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'routineId': serializer.toJson<int>(routineId),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'position': serializer.toJson<int>(position),
      'repMin': serializer.toJson<int>(repMin),
      'repMax': serializer.toJson<int>(repMax),
      'targetSets': serializer.toJson<int>(targetSets),
      'restSeconds': serializer.toJson<int>(restSeconds),
      'targetRir': serializer.toJson<int>(targetRir),
      'programSlots': serializer.toJson<String?>(programSlots),
      'programRelation': serializer.toJson<String?>(programRelation),
      'programExercise': serializer.toJson<String?>(programExercise),
      'displayName': serializer.toJson<String?>(displayName),
      'overrideRepMin': serializer.toJson<int?>(overrideRepMin),
      'overrideRepMax': serializer.toJson<int?>(overrideRepMax),
      'supersetGroup': serializer.toJson<int?>(supersetGroup),
    };
  }

  RoutineExercise copyWith({
    int? id,
    int? routineId,
    String? exerciseId,
    int? position,
    int? repMin,
    int? repMax,
    int? targetSets,
    int? restSeconds,
    int? targetRir,
    Value<String?> programSlots = const Value.absent(),
    Value<String?> programRelation = const Value.absent(),
    Value<String?> programExercise = const Value.absent(),
    Value<String?> displayName = const Value.absent(),
    Value<int?> overrideRepMin = const Value.absent(),
    Value<int?> overrideRepMax = const Value.absent(),
    Value<int?> supersetGroup = const Value.absent(),
  }) => RoutineExercise(
    id: id ?? this.id,
    routineId: routineId ?? this.routineId,
    exerciseId: exerciseId ?? this.exerciseId,
    position: position ?? this.position,
    repMin: repMin ?? this.repMin,
    repMax: repMax ?? this.repMax,
    targetSets: targetSets ?? this.targetSets,
    restSeconds: restSeconds ?? this.restSeconds,
    targetRir: targetRir ?? this.targetRir,
    programSlots: programSlots.present ? programSlots.value : this.programSlots,
    programRelation: programRelation.present
        ? programRelation.value
        : this.programRelation,
    programExercise: programExercise.present
        ? programExercise.value
        : this.programExercise,
    displayName: displayName.present ? displayName.value : this.displayName,
    overrideRepMin: overrideRepMin.present
        ? overrideRepMin.value
        : this.overrideRepMin,
    overrideRepMax: overrideRepMax.present
        ? overrideRepMax.value
        : this.overrideRepMax,
    supersetGroup: supersetGroup.present
        ? supersetGroup.value
        : this.supersetGroup,
  );
  RoutineExercise copyWithCompanion(RoutineExercisesCompanion data) {
    return RoutineExercise(
      id: data.id.present ? data.id.value : this.id,
      routineId: data.routineId.present ? data.routineId.value : this.routineId,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      position: data.position.present ? data.position.value : this.position,
      repMin: data.repMin.present ? data.repMin.value : this.repMin,
      repMax: data.repMax.present ? data.repMax.value : this.repMax,
      targetSets: data.targetSets.present
          ? data.targetSets.value
          : this.targetSets,
      restSeconds: data.restSeconds.present
          ? data.restSeconds.value
          : this.restSeconds,
      targetRir: data.targetRir.present ? data.targetRir.value : this.targetRir,
      programSlots: data.programSlots.present
          ? data.programSlots.value
          : this.programSlots,
      programRelation: data.programRelation.present
          ? data.programRelation.value
          : this.programRelation,
      programExercise: data.programExercise.present
          ? data.programExercise.value
          : this.programExercise,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      overrideRepMin: data.overrideRepMin.present
          ? data.overrideRepMin.value
          : this.overrideRepMin,
      overrideRepMax: data.overrideRepMax.present
          ? data.overrideRepMax.value
          : this.overrideRepMax,
      supersetGroup: data.supersetGroup.present
          ? data.supersetGroup.value
          : this.supersetGroup,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RoutineExercise(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('position: $position, ')
          ..write('repMin: $repMin, ')
          ..write('repMax: $repMax, ')
          ..write('targetSets: $targetSets, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('targetRir: $targetRir, ')
          ..write('programSlots: $programSlots, ')
          ..write('programRelation: $programRelation, ')
          ..write('programExercise: $programExercise, ')
          ..write('displayName: $displayName, ')
          ..write('overrideRepMin: $overrideRepMin, ')
          ..write('overrideRepMax: $overrideRepMax, ')
          ..write('supersetGroup: $supersetGroup')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    routineId,
    exerciseId,
    position,
    repMin,
    repMax,
    targetSets,
    restSeconds,
    targetRir,
    programSlots,
    programRelation,
    programExercise,
    displayName,
    overrideRepMin,
    overrideRepMax,
    supersetGroup,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RoutineExercise &&
          other.id == this.id &&
          other.routineId == this.routineId &&
          other.exerciseId == this.exerciseId &&
          other.position == this.position &&
          other.repMin == this.repMin &&
          other.repMax == this.repMax &&
          other.targetSets == this.targetSets &&
          other.restSeconds == this.restSeconds &&
          other.targetRir == this.targetRir &&
          other.programSlots == this.programSlots &&
          other.programRelation == this.programRelation &&
          other.programExercise == this.programExercise &&
          other.displayName == this.displayName &&
          other.overrideRepMin == this.overrideRepMin &&
          other.overrideRepMax == this.overrideRepMax &&
          other.supersetGroup == this.supersetGroup);
}

class RoutineExercisesCompanion extends UpdateCompanion<RoutineExercise> {
  final Value<int> id;
  final Value<int> routineId;
  final Value<String> exerciseId;
  final Value<int> position;
  final Value<int> repMin;
  final Value<int> repMax;
  final Value<int> targetSets;
  final Value<int> restSeconds;
  final Value<int> targetRir;
  final Value<String?> programSlots;
  final Value<String?> programRelation;
  final Value<String?> programExercise;
  final Value<String?> displayName;
  final Value<int?> overrideRepMin;
  final Value<int?> overrideRepMax;
  final Value<int?> supersetGroup;
  const RoutineExercisesCompanion({
    this.id = const Value.absent(),
    this.routineId = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.position = const Value.absent(),
    this.repMin = const Value.absent(),
    this.repMax = const Value.absent(),
    this.targetSets = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.targetRir = const Value.absent(),
    this.programSlots = const Value.absent(),
    this.programRelation = const Value.absent(),
    this.programExercise = const Value.absent(),
    this.displayName = const Value.absent(),
    this.overrideRepMin = const Value.absent(),
    this.overrideRepMax = const Value.absent(),
    this.supersetGroup = const Value.absent(),
  });
  RoutineExercisesCompanion.insert({
    this.id = const Value.absent(),
    required int routineId,
    required String exerciseId,
    required int position,
    required int repMin,
    required int repMax,
    required int targetSets,
    required int restSeconds,
    this.targetRir = const Value.absent(),
    this.programSlots = const Value.absent(),
    this.programRelation = const Value.absent(),
    this.programExercise = const Value.absent(),
    this.displayName = const Value.absent(),
    this.overrideRepMin = const Value.absent(),
    this.overrideRepMax = const Value.absent(),
    this.supersetGroup = const Value.absent(),
  }) : routineId = Value(routineId),
       exerciseId = Value(exerciseId),
       position = Value(position),
       repMin = Value(repMin),
       repMax = Value(repMax),
       targetSets = Value(targetSets),
       restSeconds = Value(restSeconds);
  static Insertable<RoutineExercise> custom({
    Expression<int>? id,
    Expression<int>? routineId,
    Expression<String>? exerciseId,
    Expression<int>? position,
    Expression<int>? repMin,
    Expression<int>? repMax,
    Expression<int>? targetSets,
    Expression<int>? restSeconds,
    Expression<int>? targetRir,
    Expression<String>? programSlots,
    Expression<String>? programRelation,
    Expression<String>? programExercise,
    Expression<String>? displayName,
    Expression<int>? overrideRepMin,
    Expression<int>? overrideRepMax,
    Expression<int>? supersetGroup,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routineId != null) 'routine_id': routineId,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (position != null) 'position': position,
      if (repMin != null) 'rep_min': repMin,
      if (repMax != null) 'rep_max': repMax,
      if (targetSets != null) 'target_sets': targetSets,
      if (restSeconds != null) 'rest_seconds': restSeconds,
      if (targetRir != null) 'target_rir': targetRir,
      if (programSlots != null) 'program_slots': programSlots,
      if (programRelation != null) 'program_relation': programRelation,
      if (programExercise != null) 'program_exercise': programExercise,
      if (displayName != null) 'display_name': displayName,
      if (overrideRepMin != null) 'override_rep_min': overrideRepMin,
      if (overrideRepMax != null) 'override_rep_max': overrideRepMax,
      if (supersetGroup != null) 'superset_group': supersetGroup,
    });
  }

  RoutineExercisesCompanion copyWith({
    Value<int>? id,
    Value<int>? routineId,
    Value<String>? exerciseId,
    Value<int>? position,
    Value<int>? repMin,
    Value<int>? repMax,
    Value<int>? targetSets,
    Value<int>? restSeconds,
    Value<int>? targetRir,
    Value<String?>? programSlots,
    Value<String?>? programRelation,
    Value<String?>? programExercise,
    Value<String?>? displayName,
    Value<int?>? overrideRepMin,
    Value<int?>? overrideRepMax,
    Value<int?>? supersetGroup,
  }) {
    return RoutineExercisesCompanion(
      id: id ?? this.id,
      routineId: routineId ?? this.routineId,
      exerciseId: exerciseId ?? this.exerciseId,
      position: position ?? this.position,
      repMin: repMin ?? this.repMin,
      repMax: repMax ?? this.repMax,
      targetSets: targetSets ?? this.targetSets,
      restSeconds: restSeconds ?? this.restSeconds,
      targetRir: targetRir ?? this.targetRir,
      programSlots: programSlots ?? this.programSlots,
      programRelation: programRelation ?? this.programRelation,
      programExercise: programExercise ?? this.programExercise,
      displayName: displayName ?? this.displayName,
      overrideRepMin: overrideRepMin ?? this.overrideRepMin,
      overrideRepMax: overrideRepMax ?? this.overrideRepMax,
      supersetGroup: supersetGroup ?? this.supersetGroup,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (routineId.present) {
      map['routine_id'] = Variable<int>(routineId.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (repMin.present) {
      map['rep_min'] = Variable<int>(repMin.value);
    }
    if (repMax.present) {
      map['rep_max'] = Variable<int>(repMax.value);
    }
    if (targetSets.present) {
      map['target_sets'] = Variable<int>(targetSets.value);
    }
    if (restSeconds.present) {
      map['rest_seconds'] = Variable<int>(restSeconds.value);
    }
    if (targetRir.present) {
      map['target_rir'] = Variable<int>(targetRir.value);
    }
    if (programSlots.present) {
      map['program_slots'] = Variable<String>(programSlots.value);
    }
    if (programRelation.present) {
      map['program_relation'] = Variable<String>(programRelation.value);
    }
    if (programExercise.present) {
      map['program_exercise'] = Variable<String>(programExercise.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (overrideRepMin.present) {
      map['override_rep_min'] = Variable<int>(overrideRepMin.value);
    }
    if (overrideRepMax.present) {
      map['override_rep_max'] = Variable<int>(overrideRepMax.value);
    }
    if (supersetGroup.present) {
      map['superset_group'] = Variable<int>(supersetGroup.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RoutineExercisesCompanion(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('position: $position, ')
          ..write('repMin: $repMin, ')
          ..write('repMax: $repMax, ')
          ..write('targetSets: $targetSets, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('targetRir: $targetRir, ')
          ..write('programSlots: $programSlots, ')
          ..write('programRelation: $programRelation, ')
          ..write('programExercise: $programExercise, ')
          ..write('displayName: $displayName, ')
          ..write('overrideRepMin: $overrideRepMin, ')
          ..write('overrideRepMax: $overrideRepMax, ')
          ..write('supersetGroup: $supersetGroup')
          ..write(')'))
        .toString();
  }
}

class $SessionsTable extends Sessions with TableInfo<$SessionsTable, Session> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _routineIdMeta = const VerificationMeta(
    'routineId',
  );
  @override
  late final GeneratedColumn<int> routineId = GeneratedColumn<int>(
    'routine_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _readinessScoreMeta = const VerificationMeta(
    'readinessScore',
  );
  @override
  late final GeneratedColumn<int> readinessScore = GeneratedColumn<int>(
    'readiness_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readinessBandMeta = const VerificationMeta(
    'readinessBand',
  );
  @override
  late final GeneratedColumn<String> readinessBand = GeneratedColumn<String>(
    'readiness_band',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _healthSyncedMeta = const VerificationMeta(
    'healthSynced',
  );
  @override
  late final GeneratedColumn<bool> healthSynced = GeneratedColumn<bool>(
    'health_synced',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("health_synced" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _xpEarnedMeta = const VerificationMeta(
    'xpEarned',
  );
  @override
  late final GeneratedColumn<int> xpEarned = GeneratedColumn<int>(
    'xp_earned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('app'),
  );
  static const VerificationMeta _externalIdMeta = const VerificationMeta(
    'externalId',
  );
  @override
  late final GeneratedColumn<String> externalId = GeneratedColumn<String>(
    'external_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    routineId,
    name,
    startedAt,
    endedAt,
    notes,
    status,
    readinessScore,
    readinessBand,
    healthSynced,
    xpEarned,
    source,
    externalId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Session> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('routine_id')) {
      context.handle(
        _routineIdMeta,
        routineId.isAcceptableOrUnknown(data['routine_id']!, _routineIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('readiness_score')) {
      context.handle(
        _readinessScoreMeta,
        readinessScore.isAcceptableOrUnknown(
          data['readiness_score']!,
          _readinessScoreMeta,
        ),
      );
    }
    if (data.containsKey('readiness_band')) {
      context.handle(
        _readinessBandMeta,
        readinessBand.isAcceptableOrUnknown(
          data['readiness_band']!,
          _readinessBandMeta,
        ),
      );
    }
    if (data.containsKey('health_synced')) {
      context.handle(
        _healthSyncedMeta,
        healthSynced.isAcceptableOrUnknown(
          data['health_synced']!,
          _healthSyncedMeta,
        ),
      );
    }
    if (data.containsKey('xp_earned')) {
      context.handle(
        _xpEarnedMeta,
        xpEarned.isAcceptableOrUnknown(data['xp_earned']!, _xpEarnedMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('external_id')) {
      context.handle(
        _externalIdMeta,
        externalId.isAcceptableOrUnknown(data['external_id']!, _externalIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Session map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Session(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      routineId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}routine_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      readinessScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}readiness_score'],
      ),
      readinessBand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}readiness_band'],
      ),
      healthSynced: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}health_synced'],
      )!,
      xpEarned: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}xp_earned'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      externalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_id'],
      ),
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class Session extends DataClass implements Insertable<Session> {
  final int id;
  final int? routineId;
  final String name;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String notes;
  final String status;
  final int? readinessScore;
  final String? readinessBand;
  final bool healthSynced;
  final int xpEarned;

  /// v4: app | liftoff. Imported sessions count for history, PRs and ranks but not for
  /// discipline/override stats or XP.
  final String source;

  /// v4: the source's id for the session (Liftoff: its Date string), unique, so re-imports skip it.
  final String? externalId;
  const Session({
    required this.id,
    this.routineId,
    required this.name,
    required this.startedAt,
    this.endedAt,
    required this.notes,
    required this.status,
    this.readinessScore,
    this.readinessBand,
    required this.healthSynced,
    required this.xpEarned,
    required this.source,
    this.externalId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || routineId != null) {
      map['routine_id'] = Variable<int>(routineId);
    }
    map['name'] = Variable<String>(name);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['notes'] = Variable<String>(notes);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || readinessScore != null) {
      map['readiness_score'] = Variable<int>(readinessScore);
    }
    if (!nullToAbsent || readinessBand != null) {
      map['readiness_band'] = Variable<String>(readinessBand);
    }
    map['health_synced'] = Variable<bool>(healthSynced);
    map['xp_earned'] = Variable<int>(xpEarned);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || externalId != null) {
      map['external_id'] = Variable<String>(externalId);
    }
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      routineId: routineId == null && nullToAbsent
          ? const Value.absent()
          : Value(routineId),
      name: Value(name),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      notes: Value(notes),
      status: Value(status),
      readinessScore: readinessScore == null && nullToAbsent
          ? const Value.absent()
          : Value(readinessScore),
      readinessBand: readinessBand == null && nullToAbsent
          ? const Value.absent()
          : Value(readinessBand),
      healthSynced: Value(healthSynced),
      xpEarned: Value(xpEarned),
      source: Value(source),
      externalId: externalId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalId),
    );
  }

  factory Session.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Session(
      id: serializer.fromJson<int>(json['id']),
      routineId: serializer.fromJson<int?>(json['routineId']),
      name: serializer.fromJson<String>(json['name']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      notes: serializer.fromJson<String>(json['notes']),
      status: serializer.fromJson<String>(json['status']),
      readinessScore: serializer.fromJson<int?>(json['readinessScore']),
      readinessBand: serializer.fromJson<String?>(json['readinessBand']),
      healthSynced: serializer.fromJson<bool>(json['healthSynced']),
      xpEarned: serializer.fromJson<int>(json['xpEarned']),
      source: serializer.fromJson<String>(json['source']),
      externalId: serializer.fromJson<String?>(json['externalId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'routineId': serializer.toJson<int?>(routineId),
      'name': serializer.toJson<String>(name),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'notes': serializer.toJson<String>(notes),
      'status': serializer.toJson<String>(status),
      'readinessScore': serializer.toJson<int?>(readinessScore),
      'readinessBand': serializer.toJson<String?>(readinessBand),
      'healthSynced': serializer.toJson<bool>(healthSynced),
      'xpEarned': serializer.toJson<int>(xpEarned),
      'source': serializer.toJson<String>(source),
      'externalId': serializer.toJson<String?>(externalId),
    };
  }

  Session copyWith({
    int? id,
    Value<int?> routineId = const Value.absent(),
    String? name,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    String? notes,
    String? status,
    Value<int?> readinessScore = const Value.absent(),
    Value<String?> readinessBand = const Value.absent(),
    bool? healthSynced,
    int? xpEarned,
    String? source,
    Value<String?> externalId = const Value.absent(),
  }) => Session(
    id: id ?? this.id,
    routineId: routineId.present ? routineId.value : this.routineId,
    name: name ?? this.name,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    notes: notes ?? this.notes,
    status: status ?? this.status,
    readinessScore: readinessScore.present
        ? readinessScore.value
        : this.readinessScore,
    readinessBand: readinessBand.present
        ? readinessBand.value
        : this.readinessBand,
    healthSynced: healthSynced ?? this.healthSynced,
    xpEarned: xpEarned ?? this.xpEarned,
    source: source ?? this.source,
    externalId: externalId.present ? externalId.value : this.externalId,
  );
  Session copyWithCompanion(SessionsCompanion data) {
    return Session(
      id: data.id.present ? data.id.value : this.id,
      routineId: data.routineId.present ? data.routineId.value : this.routineId,
      name: data.name.present ? data.name.value : this.name,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      notes: data.notes.present ? data.notes.value : this.notes,
      status: data.status.present ? data.status.value : this.status,
      readinessScore: data.readinessScore.present
          ? data.readinessScore.value
          : this.readinessScore,
      readinessBand: data.readinessBand.present
          ? data.readinessBand.value
          : this.readinessBand,
      healthSynced: data.healthSynced.present
          ? data.healthSynced.value
          : this.healthSynced,
      xpEarned: data.xpEarned.present ? data.xpEarned.value : this.xpEarned,
      source: data.source.present ? data.source.value : this.source,
      externalId: data.externalId.present
          ? data.externalId.value
          : this.externalId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Session(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('name: $name, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('readinessScore: $readinessScore, ')
          ..write('readinessBand: $readinessBand, ')
          ..write('healthSynced: $healthSynced, ')
          ..write('xpEarned: $xpEarned, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    routineId,
    name,
    startedAt,
    endedAt,
    notes,
    status,
    readinessScore,
    readinessBand,
    healthSynced,
    xpEarned,
    source,
    externalId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Session &&
          other.id == this.id &&
          other.routineId == this.routineId &&
          other.name == this.name &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.notes == this.notes &&
          other.status == this.status &&
          other.readinessScore == this.readinessScore &&
          other.readinessBand == this.readinessBand &&
          other.healthSynced == this.healthSynced &&
          other.xpEarned == this.xpEarned &&
          other.source == this.source &&
          other.externalId == this.externalId);
}

class SessionsCompanion extends UpdateCompanion<Session> {
  final Value<int> id;
  final Value<int?> routineId;
  final Value<String> name;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String> notes;
  final Value<String> status;
  final Value<int?> readinessScore;
  final Value<String?> readinessBand;
  final Value<bool> healthSynced;
  final Value<int> xpEarned;
  final Value<String> source;
  final Value<String?> externalId;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.routineId = const Value.absent(),
    this.name = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.readinessScore = const Value.absent(),
    this.readinessBand = const Value.absent(),
    this.healthSynced = const Value.absent(),
    this.xpEarned = const Value.absent(),
    this.source = const Value.absent(),
    this.externalId = const Value.absent(),
  });
  SessionsCompanion.insert({
    this.id = const Value.absent(),
    this.routineId = const Value.absent(),
    required String name,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.notes = const Value.absent(),
    this.status = const Value.absent(),
    this.readinessScore = const Value.absent(),
    this.readinessBand = const Value.absent(),
    this.healthSynced = const Value.absent(),
    this.xpEarned = const Value.absent(),
    this.source = const Value.absent(),
    this.externalId = const Value.absent(),
  }) : name = Value(name),
       startedAt = Value(startedAt);
  static Insertable<Session> custom({
    Expression<int>? id,
    Expression<int>? routineId,
    Expression<String>? name,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? notes,
    Expression<String>? status,
    Expression<int>? readinessScore,
    Expression<String>? readinessBand,
    Expression<bool>? healthSynced,
    Expression<int>? xpEarned,
    Expression<String>? source,
    Expression<String>? externalId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (routineId != null) 'routine_id': routineId,
      if (name != null) 'name': name,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (notes != null) 'notes': notes,
      if (status != null) 'status': status,
      if (readinessScore != null) 'readiness_score': readinessScore,
      if (readinessBand != null) 'readiness_band': readinessBand,
      if (healthSynced != null) 'health_synced': healthSynced,
      if (xpEarned != null) 'xp_earned': xpEarned,
      if (source != null) 'source': source,
      if (externalId != null) 'external_id': externalId,
    });
  }

  SessionsCompanion copyWith({
    Value<int>? id,
    Value<int?>? routineId,
    Value<String>? name,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<String>? notes,
    Value<String>? status,
    Value<int?>? readinessScore,
    Value<String?>? readinessBand,
    Value<bool>? healthSynced,
    Value<int>? xpEarned,
    Value<String>? source,
    Value<String?>? externalId,
  }) {
    return SessionsCompanion(
      id: id ?? this.id,
      routineId: routineId ?? this.routineId,
      name: name ?? this.name,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      readinessScore: readinessScore ?? this.readinessScore,
      readinessBand: readinessBand ?? this.readinessBand,
      healthSynced: healthSynced ?? this.healthSynced,
      xpEarned: xpEarned ?? this.xpEarned,
      source: source ?? this.source,
      externalId: externalId ?? this.externalId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (routineId.present) {
      map['routine_id'] = Variable<int>(routineId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (readinessScore.present) {
      map['readiness_score'] = Variable<int>(readinessScore.value);
    }
    if (readinessBand.present) {
      map['readiness_band'] = Variable<String>(readinessBand.value);
    }
    if (healthSynced.present) {
      map['health_synced'] = Variable<bool>(healthSynced.value);
    }
    if (xpEarned.present) {
      map['xp_earned'] = Variable<int>(xpEarned.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (externalId.present) {
      map['external_id'] = Variable<String>(externalId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('routineId: $routineId, ')
          ..write('name: $name, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('notes: $notes, ')
          ..write('status: $status, ')
          ..write('readinessScore: $readinessScore, ')
          ..write('readinessBand: $readinessBand, ')
          ..write('healthSynced: $healthSynced, ')
          ..write('xpEarned: $xpEarned, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId')
          ..write(')'))
        .toString();
  }
}

class $SessionExercisesTable extends SessionExercises
    with TableInfo<$SessionExercisesTable, SessionExercise> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionExercisesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES exercises (id)',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  static const VerificationMeta _repMinMeta = const VerificationMeta('repMin');
  @override
  late final GeneratedColumn<int> repMin = GeneratedColumn<int>(
    'rep_min',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repMaxMeta = const VerificationMeta('repMax');
  @override
  late final GeneratedColumn<int> repMax = GeneratedColumn<int>(
    'rep_max',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetSetsMeta = const VerificationMeta(
    'targetSets',
  );
  @override
  late final GeneratedColumn<int> targetSets = GeneratedColumn<int>(
    'target_sets',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _restSecondsMeta = const VerificationMeta(
    'restSeconds',
  );
  @override
  late final GeneratedColumn<int> restSeconds = GeneratedColumn<int>(
    'rest_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetRirMeta = const VerificationMeta(
    'targetRir',
  );
  @override
  late final GeneratedColumn<int> targetRir = GeneratedColumn<int>(
    'target_rir',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _suggestionKindMeta = const VerificationMeta(
    'suggestionKind',
  );
  @override
  late final GeneratedColumn<String> suggestionKind = GeneratedColumn<String>(
    'suggestion_kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('none'),
  );
  static const VerificationMeta _suggestedWeightMeta = const VerificationMeta(
    'suggestedWeight',
  );
  @override
  late final GeneratedColumn<double> suggestedWeight = GeneratedColumn<double>(
    'suggested_weight',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _suggestedRepsMeta = const VerificationMeta(
    'suggestedReps',
  );
  @override
  late final GeneratedColumn<int> suggestedReps = GeneratedColumn<int>(
    'suggested_reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _suggestedSetsMeta = const VerificationMeta(
    'suggestedSets',
  );
  @override
  late final GeneratedColumn<int> suggestedSets = GeneratedColumn<int>(
    'suggested_sets',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _suggestionJsonMeta = const VerificationMeta(
    'suggestionJson',
  );
  @override
  late final GeneratedColumn<String> suggestionJson = GeneratedColumn<String>(
    'suggestion_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _programSlotsMeta = const VerificationMeta(
    'programSlots',
  );
  @override
  late final GeneratedColumn<String> programSlots = GeneratedColumn<String>(
    'program_slots',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _programWeekMeta = const VerificationMeta(
    'programWeek',
  );
  @override
  late final GeneratedColumn<int> programWeek = GeneratedColumn<int>(
    'program_week',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restEnabledMeta = const VerificationMeta(
    'restEnabled',
  );
  @override
  late final GeneratedColumn<bool> restEnabled = GeneratedColumn<bool>(
    'rest_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("rest_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _supersetGroupMeta = const VerificationMeta(
    'supersetGroup',
  );
  @override
  late final GeneratedColumn<int> supersetGroup = GeneratedColumn<int>(
    'superset_group',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _routineExerciseIdMeta = const VerificationMeta(
    'routineExerciseId',
  );
  @override
  late final GeneratedColumn<int> routineExerciseId = GeneratedColumn<int>(
    'routine_exercise_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetsEditedMeta = const VerificationMeta(
    'targetsEdited',
  );
  @override
  late final GeneratedColumn<bool> targetsEdited = GeneratedColumn<bool>(
    'targets_edited',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("targets_edited" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    exerciseId,
    position,
    notes,
    repMin,
    repMax,
    targetSets,
    restSeconds,
    targetRir,
    suggestionKind,
    suggestedWeight,
    suggestedReps,
    suggestedSets,
    suggestionJson,
    programSlots,
    programWeek,
    displayName,
    restEnabled,
    supersetGroup,
    routineExerciseId,
    targetsEdited,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_exercises';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionExercise> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('rep_min')) {
      context.handle(
        _repMinMeta,
        repMin.isAcceptableOrUnknown(data['rep_min']!, _repMinMeta),
      );
    } else if (isInserting) {
      context.missing(_repMinMeta);
    }
    if (data.containsKey('rep_max')) {
      context.handle(
        _repMaxMeta,
        repMax.isAcceptableOrUnknown(data['rep_max']!, _repMaxMeta),
      );
    } else if (isInserting) {
      context.missing(_repMaxMeta);
    }
    if (data.containsKey('target_sets')) {
      context.handle(
        _targetSetsMeta,
        targetSets.isAcceptableOrUnknown(data['target_sets']!, _targetSetsMeta),
      );
    } else if (isInserting) {
      context.missing(_targetSetsMeta);
    }
    if (data.containsKey('rest_seconds')) {
      context.handle(
        _restSecondsMeta,
        restSeconds.isAcceptableOrUnknown(
          data['rest_seconds']!,
          _restSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_restSecondsMeta);
    }
    if (data.containsKey('target_rir')) {
      context.handle(
        _targetRirMeta,
        targetRir.isAcceptableOrUnknown(data['target_rir']!, _targetRirMeta),
      );
    }
    if (data.containsKey('suggestion_kind')) {
      context.handle(
        _suggestionKindMeta,
        suggestionKind.isAcceptableOrUnknown(
          data['suggestion_kind']!,
          _suggestionKindMeta,
        ),
      );
    }
    if (data.containsKey('suggested_weight')) {
      context.handle(
        _suggestedWeightMeta,
        suggestedWeight.isAcceptableOrUnknown(
          data['suggested_weight']!,
          _suggestedWeightMeta,
        ),
      );
    }
    if (data.containsKey('suggested_reps')) {
      context.handle(
        _suggestedRepsMeta,
        suggestedReps.isAcceptableOrUnknown(
          data['suggested_reps']!,
          _suggestedRepsMeta,
        ),
      );
    }
    if (data.containsKey('suggested_sets')) {
      context.handle(
        _suggestedSetsMeta,
        suggestedSets.isAcceptableOrUnknown(
          data['suggested_sets']!,
          _suggestedSetsMeta,
        ),
      );
    }
    if (data.containsKey('suggestion_json')) {
      context.handle(
        _suggestionJsonMeta,
        suggestionJson.isAcceptableOrUnknown(
          data['suggestion_json']!,
          _suggestionJsonMeta,
        ),
      );
    }
    if (data.containsKey('program_slots')) {
      context.handle(
        _programSlotsMeta,
        programSlots.isAcceptableOrUnknown(
          data['program_slots']!,
          _programSlotsMeta,
        ),
      );
    }
    if (data.containsKey('program_week')) {
      context.handle(
        _programWeekMeta,
        programWeek.isAcceptableOrUnknown(
          data['program_week']!,
          _programWeekMeta,
        ),
      );
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    }
    if (data.containsKey('rest_enabled')) {
      context.handle(
        _restEnabledMeta,
        restEnabled.isAcceptableOrUnknown(
          data['rest_enabled']!,
          _restEnabledMeta,
        ),
      );
    }
    if (data.containsKey('superset_group')) {
      context.handle(
        _supersetGroupMeta,
        supersetGroup.isAcceptableOrUnknown(
          data['superset_group']!,
          _supersetGroupMeta,
        ),
      );
    }
    if (data.containsKey('routine_exercise_id')) {
      context.handle(
        _routineExerciseIdMeta,
        routineExerciseId.isAcceptableOrUnknown(
          data['routine_exercise_id']!,
          _routineExerciseIdMeta,
        ),
      );
    }
    if (data.containsKey('targets_edited')) {
      context.handle(
        _targetsEditedMeta,
        targetsEdited.isAcceptableOrUnknown(
          data['targets_edited']!,
          _targetsEditedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionExercise map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionExercise(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      repMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_min'],
      )!,
      repMax: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rep_max'],
      )!,
      targetSets: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_sets'],
      )!,
      restSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_seconds'],
      )!,
      targetRir: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_rir'],
      )!,
      suggestionKind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}suggestion_kind'],
      )!,
      suggestedWeight: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}suggested_weight'],
      ),
      suggestedReps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}suggested_reps'],
      ),
      suggestedSets: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}suggested_sets'],
      ),
      suggestionJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}suggestion_json'],
      ),
      programSlots: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}program_slots'],
      ),
      programWeek: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}program_week'],
      ),
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      ),
      restEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}rest_enabled'],
      )!,
      supersetGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}superset_group'],
      ),
      routineExerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}routine_exercise_id'],
      ),
      targetsEdited: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}targets_edited'],
      )!,
    );
  }

  @override
  $SessionExercisesTable createAlias(String alias) {
    return $SessionExercisesTable(attachedDatabase, alias);
  }
}

class SessionExercise extends DataClass implements Insertable<SessionExercise> {
  final int id;
  final int sessionId;
  final String exerciseId;
  final int position;
  final String notes;
  final int repMin;
  final int repMax;
  final int targetSets;
  final int restSeconds;
  final int targetRir;
  final String suggestionKind;
  final double? suggestedWeight;
  final int? suggestedReps;
  final int? suggestedSets;
  final String? suggestionJson;

  /// v3: program slots and the program week this session used.
  final String? programSlots;
  final int? programWeek;

  /// v3: the owner's name for the exercise, copied from the routine.
  final String? displayName;

  /// v5: rest timer on/off for this exercise in this workout.
  final bool restEnabled;

  /// v5: exercises sharing a group number form a superset (A1/A2…).
  final int? supersetGroup;

  /// v8: the routine row this came from (null when added mid-workout), for "Update routine".
  final int? routineExerciseId;

  /// v8: target reps were changed mid-workout ([repMin]–[repMax] then holds the new range).
  final bool targetsEdited;
  const SessionExercise({
    required this.id,
    required this.sessionId,
    required this.exerciseId,
    required this.position,
    required this.notes,
    required this.repMin,
    required this.repMax,
    required this.targetSets,
    required this.restSeconds,
    required this.targetRir,
    required this.suggestionKind,
    this.suggestedWeight,
    this.suggestedReps,
    this.suggestedSets,
    this.suggestionJson,
    this.programSlots,
    this.programWeek,
    this.displayName,
    required this.restEnabled,
    this.supersetGroup,
    this.routineExerciseId,
    required this.targetsEdited,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['position'] = Variable<int>(position);
    map['notes'] = Variable<String>(notes);
    map['rep_min'] = Variable<int>(repMin);
    map['rep_max'] = Variable<int>(repMax);
    map['target_sets'] = Variable<int>(targetSets);
    map['rest_seconds'] = Variable<int>(restSeconds);
    map['target_rir'] = Variable<int>(targetRir);
    map['suggestion_kind'] = Variable<String>(suggestionKind);
    if (!nullToAbsent || suggestedWeight != null) {
      map['suggested_weight'] = Variable<double>(suggestedWeight);
    }
    if (!nullToAbsent || suggestedReps != null) {
      map['suggested_reps'] = Variable<int>(suggestedReps);
    }
    if (!nullToAbsent || suggestedSets != null) {
      map['suggested_sets'] = Variable<int>(suggestedSets);
    }
    if (!nullToAbsent || suggestionJson != null) {
      map['suggestion_json'] = Variable<String>(suggestionJson);
    }
    if (!nullToAbsent || programSlots != null) {
      map['program_slots'] = Variable<String>(programSlots);
    }
    if (!nullToAbsent || programWeek != null) {
      map['program_week'] = Variable<int>(programWeek);
    }
    if (!nullToAbsent || displayName != null) {
      map['display_name'] = Variable<String>(displayName);
    }
    map['rest_enabled'] = Variable<bool>(restEnabled);
    if (!nullToAbsent || supersetGroup != null) {
      map['superset_group'] = Variable<int>(supersetGroup);
    }
    if (!nullToAbsent || routineExerciseId != null) {
      map['routine_exercise_id'] = Variable<int>(routineExerciseId);
    }
    map['targets_edited'] = Variable<bool>(targetsEdited);
    return map;
  }

  SessionExercisesCompanion toCompanion(bool nullToAbsent) {
    return SessionExercisesCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      exerciseId: Value(exerciseId),
      position: Value(position),
      notes: Value(notes),
      repMin: Value(repMin),
      repMax: Value(repMax),
      targetSets: Value(targetSets),
      restSeconds: Value(restSeconds),
      targetRir: Value(targetRir),
      suggestionKind: Value(suggestionKind),
      suggestedWeight: suggestedWeight == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedWeight),
      suggestedReps: suggestedReps == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedReps),
      suggestedSets: suggestedSets == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedSets),
      suggestionJson: suggestionJson == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestionJson),
      programSlots: programSlots == null && nullToAbsent
          ? const Value.absent()
          : Value(programSlots),
      programWeek: programWeek == null && nullToAbsent
          ? const Value.absent()
          : Value(programWeek),
      displayName: displayName == null && nullToAbsent
          ? const Value.absent()
          : Value(displayName),
      restEnabled: Value(restEnabled),
      supersetGroup: supersetGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(supersetGroup),
      routineExerciseId: routineExerciseId == null && nullToAbsent
          ? const Value.absent()
          : Value(routineExerciseId),
      targetsEdited: Value(targetsEdited),
    );
  }

  factory SessionExercise.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionExercise(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      position: serializer.fromJson<int>(json['position']),
      notes: serializer.fromJson<String>(json['notes']),
      repMin: serializer.fromJson<int>(json['repMin']),
      repMax: serializer.fromJson<int>(json['repMax']),
      targetSets: serializer.fromJson<int>(json['targetSets']),
      restSeconds: serializer.fromJson<int>(json['restSeconds']),
      targetRir: serializer.fromJson<int>(json['targetRir']),
      suggestionKind: serializer.fromJson<String>(json['suggestionKind']),
      suggestedWeight: serializer.fromJson<double?>(json['suggestedWeight']),
      suggestedReps: serializer.fromJson<int?>(json['suggestedReps']),
      suggestedSets: serializer.fromJson<int?>(json['suggestedSets']),
      suggestionJson: serializer.fromJson<String?>(json['suggestionJson']),
      programSlots: serializer.fromJson<String?>(json['programSlots']),
      programWeek: serializer.fromJson<int?>(json['programWeek']),
      displayName: serializer.fromJson<String?>(json['displayName']),
      restEnabled: serializer.fromJson<bool>(json['restEnabled']),
      supersetGroup: serializer.fromJson<int?>(json['supersetGroup']),
      routineExerciseId: serializer.fromJson<int?>(json['routineExerciseId']),
      targetsEdited: serializer.fromJson<bool>(json['targetsEdited']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'position': serializer.toJson<int>(position),
      'notes': serializer.toJson<String>(notes),
      'repMin': serializer.toJson<int>(repMin),
      'repMax': serializer.toJson<int>(repMax),
      'targetSets': serializer.toJson<int>(targetSets),
      'restSeconds': serializer.toJson<int>(restSeconds),
      'targetRir': serializer.toJson<int>(targetRir),
      'suggestionKind': serializer.toJson<String>(suggestionKind),
      'suggestedWeight': serializer.toJson<double?>(suggestedWeight),
      'suggestedReps': serializer.toJson<int?>(suggestedReps),
      'suggestedSets': serializer.toJson<int?>(suggestedSets),
      'suggestionJson': serializer.toJson<String?>(suggestionJson),
      'programSlots': serializer.toJson<String?>(programSlots),
      'programWeek': serializer.toJson<int?>(programWeek),
      'displayName': serializer.toJson<String?>(displayName),
      'restEnabled': serializer.toJson<bool>(restEnabled),
      'supersetGroup': serializer.toJson<int?>(supersetGroup),
      'routineExerciseId': serializer.toJson<int?>(routineExerciseId),
      'targetsEdited': serializer.toJson<bool>(targetsEdited),
    };
  }

  SessionExercise copyWith({
    int? id,
    int? sessionId,
    String? exerciseId,
    int? position,
    String? notes,
    int? repMin,
    int? repMax,
    int? targetSets,
    int? restSeconds,
    int? targetRir,
    String? suggestionKind,
    Value<double?> suggestedWeight = const Value.absent(),
    Value<int?> suggestedReps = const Value.absent(),
    Value<int?> suggestedSets = const Value.absent(),
    Value<String?> suggestionJson = const Value.absent(),
    Value<String?> programSlots = const Value.absent(),
    Value<int?> programWeek = const Value.absent(),
    Value<String?> displayName = const Value.absent(),
    bool? restEnabled,
    Value<int?> supersetGroup = const Value.absent(),
    Value<int?> routineExerciseId = const Value.absent(),
    bool? targetsEdited,
  }) => SessionExercise(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    exerciseId: exerciseId ?? this.exerciseId,
    position: position ?? this.position,
    notes: notes ?? this.notes,
    repMin: repMin ?? this.repMin,
    repMax: repMax ?? this.repMax,
    targetSets: targetSets ?? this.targetSets,
    restSeconds: restSeconds ?? this.restSeconds,
    targetRir: targetRir ?? this.targetRir,
    suggestionKind: suggestionKind ?? this.suggestionKind,
    suggestedWeight: suggestedWeight.present
        ? suggestedWeight.value
        : this.suggestedWeight,
    suggestedReps: suggestedReps.present
        ? suggestedReps.value
        : this.suggestedReps,
    suggestedSets: suggestedSets.present
        ? suggestedSets.value
        : this.suggestedSets,
    suggestionJson: suggestionJson.present
        ? suggestionJson.value
        : this.suggestionJson,
    programSlots: programSlots.present ? programSlots.value : this.programSlots,
    programWeek: programWeek.present ? programWeek.value : this.programWeek,
    displayName: displayName.present ? displayName.value : this.displayName,
    restEnabled: restEnabled ?? this.restEnabled,
    supersetGroup: supersetGroup.present
        ? supersetGroup.value
        : this.supersetGroup,
    routineExerciseId: routineExerciseId.present
        ? routineExerciseId.value
        : this.routineExerciseId,
    targetsEdited: targetsEdited ?? this.targetsEdited,
  );
  SessionExercise copyWithCompanion(SessionExercisesCompanion data) {
    return SessionExercise(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      position: data.position.present ? data.position.value : this.position,
      notes: data.notes.present ? data.notes.value : this.notes,
      repMin: data.repMin.present ? data.repMin.value : this.repMin,
      repMax: data.repMax.present ? data.repMax.value : this.repMax,
      targetSets: data.targetSets.present
          ? data.targetSets.value
          : this.targetSets,
      restSeconds: data.restSeconds.present
          ? data.restSeconds.value
          : this.restSeconds,
      targetRir: data.targetRir.present ? data.targetRir.value : this.targetRir,
      suggestionKind: data.suggestionKind.present
          ? data.suggestionKind.value
          : this.suggestionKind,
      suggestedWeight: data.suggestedWeight.present
          ? data.suggestedWeight.value
          : this.suggestedWeight,
      suggestedReps: data.suggestedReps.present
          ? data.suggestedReps.value
          : this.suggestedReps,
      suggestedSets: data.suggestedSets.present
          ? data.suggestedSets.value
          : this.suggestedSets,
      suggestionJson: data.suggestionJson.present
          ? data.suggestionJson.value
          : this.suggestionJson,
      programSlots: data.programSlots.present
          ? data.programSlots.value
          : this.programSlots,
      programWeek: data.programWeek.present
          ? data.programWeek.value
          : this.programWeek,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      restEnabled: data.restEnabled.present
          ? data.restEnabled.value
          : this.restEnabled,
      supersetGroup: data.supersetGroup.present
          ? data.supersetGroup.value
          : this.supersetGroup,
      routineExerciseId: data.routineExerciseId.present
          ? data.routineExerciseId.value
          : this.routineExerciseId,
      targetsEdited: data.targetsEdited.present
          ? data.targetsEdited.value
          : this.targetsEdited,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionExercise(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('position: $position, ')
          ..write('notes: $notes, ')
          ..write('repMin: $repMin, ')
          ..write('repMax: $repMax, ')
          ..write('targetSets: $targetSets, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('targetRir: $targetRir, ')
          ..write('suggestionKind: $suggestionKind, ')
          ..write('suggestedWeight: $suggestedWeight, ')
          ..write('suggestedReps: $suggestedReps, ')
          ..write('suggestedSets: $suggestedSets, ')
          ..write('suggestionJson: $suggestionJson, ')
          ..write('programSlots: $programSlots, ')
          ..write('programWeek: $programWeek, ')
          ..write('displayName: $displayName, ')
          ..write('restEnabled: $restEnabled, ')
          ..write('supersetGroup: $supersetGroup, ')
          ..write('routineExerciseId: $routineExerciseId, ')
          ..write('targetsEdited: $targetsEdited')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sessionId,
    exerciseId,
    position,
    notes,
    repMin,
    repMax,
    targetSets,
    restSeconds,
    targetRir,
    suggestionKind,
    suggestedWeight,
    suggestedReps,
    suggestedSets,
    suggestionJson,
    programSlots,
    programWeek,
    displayName,
    restEnabled,
    supersetGroup,
    routineExerciseId,
    targetsEdited,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionExercise &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.exerciseId == this.exerciseId &&
          other.position == this.position &&
          other.notes == this.notes &&
          other.repMin == this.repMin &&
          other.repMax == this.repMax &&
          other.targetSets == this.targetSets &&
          other.restSeconds == this.restSeconds &&
          other.targetRir == this.targetRir &&
          other.suggestionKind == this.suggestionKind &&
          other.suggestedWeight == this.suggestedWeight &&
          other.suggestedReps == this.suggestedReps &&
          other.suggestedSets == this.suggestedSets &&
          other.suggestionJson == this.suggestionJson &&
          other.programSlots == this.programSlots &&
          other.programWeek == this.programWeek &&
          other.displayName == this.displayName &&
          other.restEnabled == this.restEnabled &&
          other.supersetGroup == this.supersetGroup &&
          other.routineExerciseId == this.routineExerciseId &&
          other.targetsEdited == this.targetsEdited);
}

class SessionExercisesCompanion extends UpdateCompanion<SessionExercise> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<String> exerciseId;
  final Value<int> position;
  final Value<String> notes;
  final Value<int> repMin;
  final Value<int> repMax;
  final Value<int> targetSets;
  final Value<int> restSeconds;
  final Value<int> targetRir;
  final Value<String> suggestionKind;
  final Value<double?> suggestedWeight;
  final Value<int?> suggestedReps;
  final Value<int?> suggestedSets;
  final Value<String?> suggestionJson;
  final Value<String?> programSlots;
  final Value<int?> programWeek;
  final Value<String?> displayName;
  final Value<bool> restEnabled;
  final Value<int?> supersetGroup;
  final Value<int?> routineExerciseId;
  final Value<bool> targetsEdited;
  const SessionExercisesCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.position = const Value.absent(),
    this.notes = const Value.absent(),
    this.repMin = const Value.absent(),
    this.repMax = const Value.absent(),
    this.targetSets = const Value.absent(),
    this.restSeconds = const Value.absent(),
    this.targetRir = const Value.absent(),
    this.suggestionKind = const Value.absent(),
    this.suggestedWeight = const Value.absent(),
    this.suggestedReps = const Value.absent(),
    this.suggestedSets = const Value.absent(),
    this.suggestionJson = const Value.absent(),
    this.programSlots = const Value.absent(),
    this.programWeek = const Value.absent(),
    this.displayName = const Value.absent(),
    this.restEnabled = const Value.absent(),
    this.supersetGroup = const Value.absent(),
    this.routineExerciseId = const Value.absent(),
    this.targetsEdited = const Value.absent(),
  });
  SessionExercisesCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required String exerciseId,
    required int position,
    this.notes = const Value.absent(),
    required int repMin,
    required int repMax,
    required int targetSets,
    required int restSeconds,
    this.targetRir = const Value.absent(),
    this.suggestionKind = const Value.absent(),
    this.suggestedWeight = const Value.absent(),
    this.suggestedReps = const Value.absent(),
    this.suggestedSets = const Value.absent(),
    this.suggestionJson = const Value.absent(),
    this.programSlots = const Value.absent(),
    this.programWeek = const Value.absent(),
    this.displayName = const Value.absent(),
    this.restEnabled = const Value.absent(),
    this.supersetGroup = const Value.absent(),
    this.routineExerciseId = const Value.absent(),
    this.targetsEdited = const Value.absent(),
  }) : sessionId = Value(sessionId),
       exerciseId = Value(exerciseId),
       position = Value(position),
       repMin = Value(repMin),
       repMax = Value(repMax),
       targetSets = Value(targetSets),
       restSeconds = Value(restSeconds);
  static Insertable<SessionExercise> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<String>? exerciseId,
    Expression<int>? position,
    Expression<String>? notes,
    Expression<int>? repMin,
    Expression<int>? repMax,
    Expression<int>? targetSets,
    Expression<int>? restSeconds,
    Expression<int>? targetRir,
    Expression<String>? suggestionKind,
    Expression<double>? suggestedWeight,
    Expression<int>? suggestedReps,
    Expression<int>? suggestedSets,
    Expression<String>? suggestionJson,
    Expression<String>? programSlots,
    Expression<int>? programWeek,
    Expression<String>? displayName,
    Expression<bool>? restEnabled,
    Expression<int>? supersetGroup,
    Expression<int>? routineExerciseId,
    Expression<bool>? targetsEdited,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (position != null) 'position': position,
      if (notes != null) 'notes': notes,
      if (repMin != null) 'rep_min': repMin,
      if (repMax != null) 'rep_max': repMax,
      if (targetSets != null) 'target_sets': targetSets,
      if (restSeconds != null) 'rest_seconds': restSeconds,
      if (targetRir != null) 'target_rir': targetRir,
      if (suggestionKind != null) 'suggestion_kind': suggestionKind,
      if (suggestedWeight != null) 'suggested_weight': suggestedWeight,
      if (suggestedReps != null) 'suggested_reps': suggestedReps,
      if (suggestedSets != null) 'suggested_sets': suggestedSets,
      if (suggestionJson != null) 'suggestion_json': suggestionJson,
      if (programSlots != null) 'program_slots': programSlots,
      if (programWeek != null) 'program_week': programWeek,
      if (displayName != null) 'display_name': displayName,
      if (restEnabled != null) 'rest_enabled': restEnabled,
      if (supersetGroup != null) 'superset_group': supersetGroup,
      if (routineExerciseId != null) 'routine_exercise_id': routineExerciseId,
      if (targetsEdited != null) 'targets_edited': targetsEdited,
    });
  }

  SessionExercisesCompanion copyWith({
    Value<int>? id,
    Value<int>? sessionId,
    Value<String>? exerciseId,
    Value<int>? position,
    Value<String>? notes,
    Value<int>? repMin,
    Value<int>? repMax,
    Value<int>? targetSets,
    Value<int>? restSeconds,
    Value<int>? targetRir,
    Value<String>? suggestionKind,
    Value<double?>? suggestedWeight,
    Value<int?>? suggestedReps,
    Value<int?>? suggestedSets,
    Value<String?>? suggestionJson,
    Value<String?>? programSlots,
    Value<int?>? programWeek,
    Value<String?>? displayName,
    Value<bool>? restEnabled,
    Value<int?>? supersetGroup,
    Value<int?>? routineExerciseId,
    Value<bool>? targetsEdited,
  }) {
    return SessionExercisesCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      exerciseId: exerciseId ?? this.exerciseId,
      position: position ?? this.position,
      notes: notes ?? this.notes,
      repMin: repMin ?? this.repMin,
      repMax: repMax ?? this.repMax,
      targetSets: targetSets ?? this.targetSets,
      restSeconds: restSeconds ?? this.restSeconds,
      targetRir: targetRir ?? this.targetRir,
      suggestionKind: suggestionKind ?? this.suggestionKind,
      suggestedWeight: suggestedWeight ?? this.suggestedWeight,
      suggestedReps: suggestedReps ?? this.suggestedReps,
      suggestedSets: suggestedSets ?? this.suggestedSets,
      suggestionJson: suggestionJson ?? this.suggestionJson,
      programSlots: programSlots ?? this.programSlots,
      programWeek: programWeek ?? this.programWeek,
      displayName: displayName ?? this.displayName,
      restEnabled: restEnabled ?? this.restEnabled,
      supersetGroup: supersetGroup ?? this.supersetGroup,
      routineExerciseId: routineExerciseId ?? this.routineExerciseId,
      targetsEdited: targetsEdited ?? this.targetsEdited,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (repMin.present) {
      map['rep_min'] = Variable<int>(repMin.value);
    }
    if (repMax.present) {
      map['rep_max'] = Variable<int>(repMax.value);
    }
    if (targetSets.present) {
      map['target_sets'] = Variable<int>(targetSets.value);
    }
    if (restSeconds.present) {
      map['rest_seconds'] = Variable<int>(restSeconds.value);
    }
    if (targetRir.present) {
      map['target_rir'] = Variable<int>(targetRir.value);
    }
    if (suggestionKind.present) {
      map['suggestion_kind'] = Variable<String>(suggestionKind.value);
    }
    if (suggestedWeight.present) {
      map['suggested_weight'] = Variable<double>(suggestedWeight.value);
    }
    if (suggestedReps.present) {
      map['suggested_reps'] = Variable<int>(suggestedReps.value);
    }
    if (suggestedSets.present) {
      map['suggested_sets'] = Variable<int>(suggestedSets.value);
    }
    if (suggestionJson.present) {
      map['suggestion_json'] = Variable<String>(suggestionJson.value);
    }
    if (programSlots.present) {
      map['program_slots'] = Variable<String>(programSlots.value);
    }
    if (programWeek.present) {
      map['program_week'] = Variable<int>(programWeek.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (restEnabled.present) {
      map['rest_enabled'] = Variable<bool>(restEnabled.value);
    }
    if (supersetGroup.present) {
      map['superset_group'] = Variable<int>(supersetGroup.value);
    }
    if (routineExerciseId.present) {
      map['routine_exercise_id'] = Variable<int>(routineExerciseId.value);
    }
    if (targetsEdited.present) {
      map['targets_edited'] = Variable<bool>(targetsEdited.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionExercisesCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('position: $position, ')
          ..write('notes: $notes, ')
          ..write('repMin: $repMin, ')
          ..write('repMax: $repMax, ')
          ..write('targetSets: $targetSets, ')
          ..write('restSeconds: $restSeconds, ')
          ..write('targetRir: $targetRir, ')
          ..write('suggestionKind: $suggestionKind, ')
          ..write('suggestedWeight: $suggestedWeight, ')
          ..write('suggestedReps: $suggestedReps, ')
          ..write('suggestedSets: $suggestedSets, ')
          ..write('suggestionJson: $suggestionJson, ')
          ..write('programSlots: $programSlots, ')
          ..write('programWeek: $programWeek, ')
          ..write('displayName: $displayName, ')
          ..write('restEnabled: $restEnabled, ')
          ..write('supersetGroup: $supersetGroup, ')
          ..write('routineExerciseId: $routineExerciseId, ')
          ..write('targetsEdited: $targetsEdited')
          ..write(')'))
        .toString();
  }
}

class $WorkoutSetsTable extends WorkoutSets
    with TableInfo<$WorkoutSetsTable, WorkoutSet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkoutSetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionExerciseIdMeta = const VerificationMeta(
    'sessionExerciseId',
  );
  @override
  late final GeneratedColumn<int> sessionExerciseId = GeneratedColumn<int>(
    'session_exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES session_exercises (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isWarmupMeta = const VerificationMeta(
    'isWarmup',
  );
  @override
  late final GeneratedColumn<bool> isWarmup = GeneratedColumn<bool>(
    'is_warmup',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_warmup" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<double> weight = GeneratedColumn<double>(
    'weight',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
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
  static const VerificationMeta _rpeMeta = const VerificationMeta('rpe');
  @override
  late final GeneratedColumn<double> rpe = GeneratedColumn<double>(
    'rpe',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _suggestedWeightMeta = const VerificationMeta(
    'suggestedWeight',
  );
  @override
  late final GeneratedColumn<double> suggestedWeight = GeneratedColumn<double>(
    'suggested_weight',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _suggestedRepsMeta = const VerificationMeta(
    'suggestedReps',
  );
  @override
  late final GeneratedColumn<int> suggestedReps = GeneratedColumn<int>(
    'suggested_reps',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isOverrideMeta = const VerificationMeta(
    'isOverride',
  );
  @override
  late final GeneratedColumn<bool> isOverride = GeneratedColumn<bool>(
    'is_override',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_override" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _overrideReasonMeta = const VerificationMeta(
    'overrideReason',
  );
  @override
  late final GeneratedColumn<String> overrideReason = GeneratedColumn<String>(
    'override_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetRepMinMeta = const VerificationMeta(
    'targetRepMin',
  );
  @override
  late final GeneratedColumn<int> targetRepMin = GeneratedColumn<int>(
    'target_rep_min',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetRepMaxMeta = const VerificationMeta(
    'targetRepMax',
  );
  @override
  late final GeneratedColumn<int> targetRepMax = GeneratedColumn<int>(
    'target_rep_max',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _targetRirMeta = const VerificationMeta(
    'targetRir',
  );
  @override
  late final GeneratedColumn<int> targetRir = GeneratedColumn<int>(
    'target_rir',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _techniqueMeta = const VerificationMeta(
    'technique',
  );
  @override
  late final GeneratedColumn<String> technique = GeneratedColumn<String>(
    'technique',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _setTypeMeta = const VerificationMeta(
    'setType',
  );
  @override
  late final GeneratedColumn<String> setType = GeneratedColumn<String>(
    'set_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _partialsMeta = const VerificationMeta(
    'partials',
  );
  @override
  late final GeneratedColumn<bool> partials = GeneratedColumn<bool>(
    'partials',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("partials" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _adjustedFromMeta = const VerificationMeta(
    'adjustedFrom',
  );
  @override
  late final GeneratedColumn<double> adjustedFrom = GeneratedColumn<double>(
    'adjusted_from',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _adjustReasonMeta = const VerificationMeta(
    'adjustReason',
  );
  @override
  late final GeneratedColumn<String> adjustReason = GeneratedColumn<String>(
    'adjust_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restSecondsMeta = const VerificationMeta(
    'restSeconds',
  );
  @override
  late final GeneratedColumn<int> restSeconds = GeneratedColumn<int>(
    'rest_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionExerciseId,
    position,
    isWarmup,
    weight,
    reps,
    rpe,
    completed,
    completedAt,
    suggestedWeight,
    suggestedReps,
    isOverride,
    overrideReason,
    targetRepMin,
    targetRepMax,
    targetRir,
    technique,
    setType,
    partials,
    adjustedFrom,
    adjustReason,
    restSeconds,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workout_sets';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkoutSet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_exercise_id')) {
      context.handle(
        _sessionExerciseIdMeta,
        sessionExerciseId.isAcceptableOrUnknown(
          data['session_exercise_id']!,
          _sessionExerciseIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sessionExerciseIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('is_warmup')) {
      context.handle(
        _isWarmupMeta,
        isWarmup.isAcceptableOrUnknown(data['is_warmup']!, _isWarmupMeta),
      );
    }
    if (data.containsKey('weight')) {
      context.handle(
        _weightMeta,
        weight.isAcceptableOrUnknown(data['weight']!, _weightMeta),
      );
    }
    if (data.containsKey('reps')) {
      context.handle(
        _repsMeta,
        reps.isAcceptableOrUnknown(data['reps']!, _repsMeta),
      );
    }
    if (data.containsKey('rpe')) {
      context.handle(
        _rpeMeta,
        rpe.isAcceptableOrUnknown(data['rpe']!, _rpeMeta),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    if (data.containsKey('suggested_weight')) {
      context.handle(
        _suggestedWeightMeta,
        suggestedWeight.isAcceptableOrUnknown(
          data['suggested_weight']!,
          _suggestedWeightMeta,
        ),
      );
    }
    if (data.containsKey('suggested_reps')) {
      context.handle(
        _suggestedRepsMeta,
        suggestedReps.isAcceptableOrUnknown(
          data['suggested_reps']!,
          _suggestedRepsMeta,
        ),
      );
    }
    if (data.containsKey('is_override')) {
      context.handle(
        _isOverrideMeta,
        isOverride.isAcceptableOrUnknown(data['is_override']!, _isOverrideMeta),
      );
    }
    if (data.containsKey('override_reason')) {
      context.handle(
        _overrideReasonMeta,
        overrideReason.isAcceptableOrUnknown(
          data['override_reason']!,
          _overrideReasonMeta,
        ),
      );
    }
    if (data.containsKey('target_rep_min')) {
      context.handle(
        _targetRepMinMeta,
        targetRepMin.isAcceptableOrUnknown(
          data['target_rep_min']!,
          _targetRepMinMeta,
        ),
      );
    }
    if (data.containsKey('target_rep_max')) {
      context.handle(
        _targetRepMaxMeta,
        targetRepMax.isAcceptableOrUnknown(
          data['target_rep_max']!,
          _targetRepMaxMeta,
        ),
      );
    }
    if (data.containsKey('target_rir')) {
      context.handle(
        _targetRirMeta,
        targetRir.isAcceptableOrUnknown(data['target_rir']!, _targetRirMeta),
      );
    }
    if (data.containsKey('technique')) {
      context.handle(
        _techniqueMeta,
        technique.isAcceptableOrUnknown(data['technique']!, _techniqueMeta),
      );
    }
    if (data.containsKey('set_type')) {
      context.handle(
        _setTypeMeta,
        setType.isAcceptableOrUnknown(data['set_type']!, _setTypeMeta),
      );
    }
    if (data.containsKey('partials')) {
      context.handle(
        _partialsMeta,
        partials.isAcceptableOrUnknown(data['partials']!, _partialsMeta),
      );
    }
    if (data.containsKey('adjusted_from')) {
      context.handle(
        _adjustedFromMeta,
        adjustedFrom.isAcceptableOrUnknown(
          data['adjusted_from']!,
          _adjustedFromMeta,
        ),
      );
    }
    if (data.containsKey('adjust_reason')) {
      context.handle(
        _adjustReasonMeta,
        adjustReason.isAcceptableOrUnknown(
          data['adjust_reason']!,
          _adjustReasonMeta,
        ),
      );
    }
    if (data.containsKey('rest_seconds')) {
      context.handle(
        _restSecondsMeta,
        restSeconds.isAcceptableOrUnknown(
          data['rest_seconds']!,
          _restSecondsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkoutSet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkoutSet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionExerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_exercise_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      isWarmup: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_warmup'],
      )!,
      weight: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}weight'],
      )!,
      reps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reps'],
      )!,
      rpe: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rpe'],
      ),
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
      suggestedWeight: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}suggested_weight'],
      ),
      suggestedReps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}suggested_reps'],
      ),
      isOverride: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_override'],
      )!,
      overrideReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}override_reason'],
      ),
      targetRepMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_rep_min'],
      ),
      targetRepMax: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_rep_max'],
      ),
      targetRir: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_rir'],
      ),
      technique: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}technique'],
      ),
      setType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}set_type'],
      ),
      partials: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}partials'],
      )!,
      adjustedFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}adjusted_from'],
      ),
      adjustReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}adjust_reason'],
      ),
      restSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rest_seconds'],
      ),
    );
  }

  @override
  $WorkoutSetsTable createAlias(String alias) {
    return $WorkoutSetsTable(attachedDatabase, alias);
  }
}

class WorkoutSet extends DataClass implements Insertable<WorkoutSet> {
  final int id;
  final int sessionExerciseId;
  final int position;
  final bool isWarmup;
  final double weight;
  final int reps;
  final double? rpe;
  final bool completed;
  final DateTime? completedAt;
  final double? suggestedWeight;
  final int? suggestedReps;
  final bool isOverride;
  final String? overrideReason;

  /// v3: per-set prescription (program sets can differ within one exercise, e.g. 2×4-6 then 1×20).
  final int? targetRepMin;
  final int? targetRepMax;
  final int? targetRir;

  /// v3: last-set intensity technique id (e.g. drop_sets_2x25), on the set it applies to.
  final String? technique;

  /// v5: null = a normal set (warm-up or working per [isWarmup]); 'drop' = a drop set under the set
  /// before it. Drop sets count for volume, never for e1RM, ranks or PRs. v8 adds 'myo' and 'hold'.
  final String? setType;

  /// v9: section 7's "+ partials": partial reps after the last full rep. Informational only (the
  /// full reps are what count).
  final bool partials;

  /// v11: the weight this set was planned at before an earlier set of the same exercise (this workout)
  /// changed it; null = the plan is untouched. [adjustReason] says why, for the marker's explanation.
  final double? adjustedFrom;
  final String? adjustReason;

  /// v12: the rest actually taken before this set, in seconds: from the previous set's ✓ to this ✓, or to the moment the rest
  /// timer was skipped. Null for a first set, warm-ups after nothing, or an unticked set.
  final int? restSeconds;
  const WorkoutSet({
    required this.id,
    required this.sessionExerciseId,
    required this.position,
    required this.isWarmup,
    required this.weight,
    required this.reps,
    this.rpe,
    required this.completed,
    this.completedAt,
    this.suggestedWeight,
    this.suggestedReps,
    required this.isOverride,
    this.overrideReason,
    this.targetRepMin,
    this.targetRepMax,
    this.targetRir,
    this.technique,
    this.setType,
    required this.partials,
    this.adjustedFrom,
    this.adjustReason,
    this.restSeconds,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_exercise_id'] = Variable<int>(sessionExerciseId);
    map['position'] = Variable<int>(position);
    map['is_warmup'] = Variable<bool>(isWarmup);
    map['weight'] = Variable<double>(weight);
    map['reps'] = Variable<int>(reps);
    if (!nullToAbsent || rpe != null) {
      map['rpe'] = Variable<double>(rpe);
    }
    map['completed'] = Variable<bool>(completed);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    if (!nullToAbsent || suggestedWeight != null) {
      map['suggested_weight'] = Variable<double>(suggestedWeight);
    }
    if (!nullToAbsent || suggestedReps != null) {
      map['suggested_reps'] = Variable<int>(suggestedReps);
    }
    map['is_override'] = Variable<bool>(isOverride);
    if (!nullToAbsent || overrideReason != null) {
      map['override_reason'] = Variable<String>(overrideReason);
    }
    if (!nullToAbsent || targetRepMin != null) {
      map['target_rep_min'] = Variable<int>(targetRepMin);
    }
    if (!nullToAbsent || targetRepMax != null) {
      map['target_rep_max'] = Variable<int>(targetRepMax);
    }
    if (!nullToAbsent || targetRir != null) {
      map['target_rir'] = Variable<int>(targetRir);
    }
    if (!nullToAbsent || technique != null) {
      map['technique'] = Variable<String>(technique);
    }
    if (!nullToAbsent || setType != null) {
      map['set_type'] = Variable<String>(setType);
    }
    map['partials'] = Variable<bool>(partials);
    if (!nullToAbsent || adjustedFrom != null) {
      map['adjusted_from'] = Variable<double>(adjustedFrom);
    }
    if (!nullToAbsent || adjustReason != null) {
      map['adjust_reason'] = Variable<String>(adjustReason);
    }
    if (!nullToAbsent || restSeconds != null) {
      map['rest_seconds'] = Variable<int>(restSeconds);
    }
    return map;
  }

  WorkoutSetsCompanion toCompanion(bool nullToAbsent) {
    return WorkoutSetsCompanion(
      id: Value(id),
      sessionExerciseId: Value(sessionExerciseId),
      position: Value(position),
      isWarmup: Value(isWarmup),
      weight: Value(weight),
      reps: Value(reps),
      rpe: rpe == null && nullToAbsent ? const Value.absent() : Value(rpe),
      completed: Value(completed),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      suggestedWeight: suggestedWeight == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedWeight),
      suggestedReps: suggestedReps == null && nullToAbsent
          ? const Value.absent()
          : Value(suggestedReps),
      isOverride: Value(isOverride),
      overrideReason: overrideReason == null && nullToAbsent
          ? const Value.absent()
          : Value(overrideReason),
      targetRepMin: targetRepMin == null && nullToAbsent
          ? const Value.absent()
          : Value(targetRepMin),
      targetRepMax: targetRepMax == null && nullToAbsent
          ? const Value.absent()
          : Value(targetRepMax),
      targetRir: targetRir == null && nullToAbsent
          ? const Value.absent()
          : Value(targetRir),
      technique: technique == null && nullToAbsent
          ? const Value.absent()
          : Value(technique),
      setType: setType == null && nullToAbsent
          ? const Value.absent()
          : Value(setType),
      partials: Value(partials),
      adjustedFrom: adjustedFrom == null && nullToAbsent
          ? const Value.absent()
          : Value(adjustedFrom),
      adjustReason: adjustReason == null && nullToAbsent
          ? const Value.absent()
          : Value(adjustReason),
      restSeconds: restSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(restSeconds),
    );
  }

  factory WorkoutSet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkoutSet(
      id: serializer.fromJson<int>(json['id']),
      sessionExerciseId: serializer.fromJson<int>(json['sessionExerciseId']),
      position: serializer.fromJson<int>(json['position']),
      isWarmup: serializer.fromJson<bool>(json['isWarmup']),
      weight: serializer.fromJson<double>(json['weight']),
      reps: serializer.fromJson<int>(json['reps']),
      rpe: serializer.fromJson<double?>(json['rpe']),
      completed: serializer.fromJson<bool>(json['completed']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
      suggestedWeight: serializer.fromJson<double?>(json['suggestedWeight']),
      suggestedReps: serializer.fromJson<int?>(json['suggestedReps']),
      isOverride: serializer.fromJson<bool>(json['isOverride']),
      overrideReason: serializer.fromJson<String?>(json['overrideReason']),
      targetRepMin: serializer.fromJson<int?>(json['targetRepMin']),
      targetRepMax: serializer.fromJson<int?>(json['targetRepMax']),
      targetRir: serializer.fromJson<int?>(json['targetRir']),
      technique: serializer.fromJson<String?>(json['technique']),
      setType: serializer.fromJson<String?>(json['setType']),
      partials: serializer.fromJson<bool>(json['partials']),
      adjustedFrom: serializer.fromJson<double?>(json['adjustedFrom']),
      adjustReason: serializer.fromJson<String?>(json['adjustReason']),
      restSeconds: serializer.fromJson<int?>(json['restSeconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionExerciseId': serializer.toJson<int>(sessionExerciseId),
      'position': serializer.toJson<int>(position),
      'isWarmup': serializer.toJson<bool>(isWarmup),
      'weight': serializer.toJson<double>(weight),
      'reps': serializer.toJson<int>(reps),
      'rpe': serializer.toJson<double?>(rpe),
      'completed': serializer.toJson<bool>(completed),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
      'suggestedWeight': serializer.toJson<double?>(suggestedWeight),
      'suggestedReps': serializer.toJson<int?>(suggestedReps),
      'isOverride': serializer.toJson<bool>(isOverride),
      'overrideReason': serializer.toJson<String?>(overrideReason),
      'targetRepMin': serializer.toJson<int?>(targetRepMin),
      'targetRepMax': serializer.toJson<int?>(targetRepMax),
      'targetRir': serializer.toJson<int?>(targetRir),
      'technique': serializer.toJson<String?>(technique),
      'setType': serializer.toJson<String?>(setType),
      'partials': serializer.toJson<bool>(partials),
      'adjustedFrom': serializer.toJson<double?>(adjustedFrom),
      'adjustReason': serializer.toJson<String?>(adjustReason),
      'restSeconds': serializer.toJson<int?>(restSeconds),
    };
  }

  WorkoutSet copyWith({
    int? id,
    int? sessionExerciseId,
    int? position,
    bool? isWarmup,
    double? weight,
    int? reps,
    Value<double?> rpe = const Value.absent(),
    bool? completed,
    Value<DateTime?> completedAt = const Value.absent(),
    Value<double?> suggestedWeight = const Value.absent(),
    Value<int?> suggestedReps = const Value.absent(),
    bool? isOverride,
    Value<String?> overrideReason = const Value.absent(),
    Value<int?> targetRepMin = const Value.absent(),
    Value<int?> targetRepMax = const Value.absent(),
    Value<int?> targetRir = const Value.absent(),
    Value<String?> technique = const Value.absent(),
    Value<String?> setType = const Value.absent(),
    bool? partials,
    Value<double?> adjustedFrom = const Value.absent(),
    Value<String?> adjustReason = const Value.absent(),
    Value<int?> restSeconds = const Value.absent(),
  }) => WorkoutSet(
    id: id ?? this.id,
    sessionExerciseId: sessionExerciseId ?? this.sessionExerciseId,
    position: position ?? this.position,
    isWarmup: isWarmup ?? this.isWarmup,
    weight: weight ?? this.weight,
    reps: reps ?? this.reps,
    rpe: rpe.present ? rpe.value : this.rpe,
    completed: completed ?? this.completed,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    suggestedWeight: suggestedWeight.present
        ? suggestedWeight.value
        : this.suggestedWeight,
    suggestedReps: suggestedReps.present
        ? suggestedReps.value
        : this.suggestedReps,
    isOverride: isOverride ?? this.isOverride,
    overrideReason: overrideReason.present
        ? overrideReason.value
        : this.overrideReason,
    targetRepMin: targetRepMin.present ? targetRepMin.value : this.targetRepMin,
    targetRepMax: targetRepMax.present ? targetRepMax.value : this.targetRepMax,
    targetRir: targetRir.present ? targetRir.value : this.targetRir,
    technique: technique.present ? technique.value : this.technique,
    setType: setType.present ? setType.value : this.setType,
    partials: partials ?? this.partials,
    adjustedFrom: adjustedFrom.present ? adjustedFrom.value : this.adjustedFrom,
    adjustReason: adjustReason.present ? adjustReason.value : this.adjustReason,
    restSeconds: restSeconds.present ? restSeconds.value : this.restSeconds,
  );
  WorkoutSet copyWithCompanion(WorkoutSetsCompanion data) {
    return WorkoutSet(
      id: data.id.present ? data.id.value : this.id,
      sessionExerciseId: data.sessionExerciseId.present
          ? data.sessionExerciseId.value
          : this.sessionExerciseId,
      position: data.position.present ? data.position.value : this.position,
      isWarmup: data.isWarmup.present ? data.isWarmup.value : this.isWarmup,
      weight: data.weight.present ? data.weight.value : this.weight,
      reps: data.reps.present ? data.reps.value : this.reps,
      rpe: data.rpe.present ? data.rpe.value : this.rpe,
      completed: data.completed.present ? data.completed.value : this.completed,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      suggestedWeight: data.suggestedWeight.present
          ? data.suggestedWeight.value
          : this.suggestedWeight,
      suggestedReps: data.suggestedReps.present
          ? data.suggestedReps.value
          : this.suggestedReps,
      isOverride: data.isOverride.present
          ? data.isOverride.value
          : this.isOverride,
      overrideReason: data.overrideReason.present
          ? data.overrideReason.value
          : this.overrideReason,
      targetRepMin: data.targetRepMin.present
          ? data.targetRepMin.value
          : this.targetRepMin,
      targetRepMax: data.targetRepMax.present
          ? data.targetRepMax.value
          : this.targetRepMax,
      targetRir: data.targetRir.present ? data.targetRir.value : this.targetRir,
      technique: data.technique.present ? data.technique.value : this.technique,
      setType: data.setType.present ? data.setType.value : this.setType,
      partials: data.partials.present ? data.partials.value : this.partials,
      adjustedFrom: data.adjustedFrom.present
          ? data.adjustedFrom.value
          : this.adjustedFrom,
      adjustReason: data.adjustReason.present
          ? data.adjustReason.value
          : this.adjustReason,
      restSeconds: data.restSeconds.present
          ? data.restSeconds.value
          : this.restSeconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSet(')
          ..write('id: $id, ')
          ..write('sessionExerciseId: $sessionExerciseId, ')
          ..write('position: $position, ')
          ..write('isWarmup: $isWarmup, ')
          ..write('weight: $weight, ')
          ..write('reps: $reps, ')
          ..write('rpe: $rpe, ')
          ..write('completed: $completed, ')
          ..write('completedAt: $completedAt, ')
          ..write('suggestedWeight: $suggestedWeight, ')
          ..write('suggestedReps: $suggestedReps, ')
          ..write('isOverride: $isOverride, ')
          ..write('overrideReason: $overrideReason, ')
          ..write('targetRepMin: $targetRepMin, ')
          ..write('targetRepMax: $targetRepMax, ')
          ..write('targetRir: $targetRir, ')
          ..write('technique: $technique, ')
          ..write('setType: $setType, ')
          ..write('partials: $partials, ')
          ..write('adjustedFrom: $adjustedFrom, ')
          ..write('adjustReason: $adjustReason, ')
          ..write('restSeconds: $restSeconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sessionExerciseId,
    position,
    isWarmup,
    weight,
    reps,
    rpe,
    completed,
    completedAt,
    suggestedWeight,
    suggestedReps,
    isOverride,
    overrideReason,
    targetRepMin,
    targetRepMax,
    targetRir,
    technique,
    setType,
    partials,
    adjustedFrom,
    adjustReason,
    restSeconds,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkoutSet &&
          other.id == this.id &&
          other.sessionExerciseId == this.sessionExerciseId &&
          other.position == this.position &&
          other.isWarmup == this.isWarmup &&
          other.weight == this.weight &&
          other.reps == this.reps &&
          other.rpe == this.rpe &&
          other.completed == this.completed &&
          other.completedAt == this.completedAt &&
          other.suggestedWeight == this.suggestedWeight &&
          other.suggestedReps == this.suggestedReps &&
          other.isOverride == this.isOverride &&
          other.overrideReason == this.overrideReason &&
          other.targetRepMin == this.targetRepMin &&
          other.targetRepMax == this.targetRepMax &&
          other.targetRir == this.targetRir &&
          other.technique == this.technique &&
          other.setType == this.setType &&
          other.partials == this.partials &&
          other.adjustedFrom == this.adjustedFrom &&
          other.adjustReason == this.adjustReason &&
          other.restSeconds == this.restSeconds);
}

class WorkoutSetsCompanion extends UpdateCompanion<WorkoutSet> {
  final Value<int> id;
  final Value<int> sessionExerciseId;
  final Value<int> position;
  final Value<bool> isWarmup;
  final Value<double> weight;
  final Value<int> reps;
  final Value<double?> rpe;
  final Value<bool> completed;
  final Value<DateTime?> completedAt;
  final Value<double?> suggestedWeight;
  final Value<int?> suggestedReps;
  final Value<bool> isOverride;
  final Value<String?> overrideReason;
  final Value<int?> targetRepMin;
  final Value<int?> targetRepMax;
  final Value<int?> targetRir;
  final Value<String?> technique;
  final Value<String?> setType;
  final Value<bool> partials;
  final Value<double?> adjustedFrom;
  final Value<String?> adjustReason;
  final Value<int?> restSeconds;
  const WorkoutSetsCompanion({
    this.id = const Value.absent(),
    this.sessionExerciseId = const Value.absent(),
    this.position = const Value.absent(),
    this.isWarmup = const Value.absent(),
    this.weight = const Value.absent(),
    this.reps = const Value.absent(),
    this.rpe = const Value.absent(),
    this.completed = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.suggestedWeight = const Value.absent(),
    this.suggestedReps = const Value.absent(),
    this.isOverride = const Value.absent(),
    this.overrideReason = const Value.absent(),
    this.targetRepMin = const Value.absent(),
    this.targetRepMax = const Value.absent(),
    this.targetRir = const Value.absent(),
    this.technique = const Value.absent(),
    this.setType = const Value.absent(),
    this.partials = const Value.absent(),
    this.adjustedFrom = const Value.absent(),
    this.adjustReason = const Value.absent(),
    this.restSeconds = const Value.absent(),
  });
  WorkoutSetsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionExerciseId,
    required int position,
    this.isWarmup = const Value.absent(),
    this.weight = const Value.absent(),
    this.reps = const Value.absent(),
    this.rpe = const Value.absent(),
    this.completed = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.suggestedWeight = const Value.absent(),
    this.suggestedReps = const Value.absent(),
    this.isOverride = const Value.absent(),
    this.overrideReason = const Value.absent(),
    this.targetRepMin = const Value.absent(),
    this.targetRepMax = const Value.absent(),
    this.targetRir = const Value.absent(),
    this.technique = const Value.absent(),
    this.setType = const Value.absent(),
    this.partials = const Value.absent(),
    this.adjustedFrom = const Value.absent(),
    this.adjustReason = const Value.absent(),
    this.restSeconds = const Value.absent(),
  }) : sessionExerciseId = Value(sessionExerciseId),
       position = Value(position);
  static Insertable<WorkoutSet> custom({
    Expression<int>? id,
    Expression<int>? sessionExerciseId,
    Expression<int>? position,
    Expression<bool>? isWarmup,
    Expression<double>? weight,
    Expression<int>? reps,
    Expression<double>? rpe,
    Expression<bool>? completed,
    Expression<DateTime>? completedAt,
    Expression<double>? suggestedWeight,
    Expression<int>? suggestedReps,
    Expression<bool>? isOverride,
    Expression<String>? overrideReason,
    Expression<int>? targetRepMin,
    Expression<int>? targetRepMax,
    Expression<int>? targetRir,
    Expression<String>? technique,
    Expression<String>? setType,
    Expression<bool>? partials,
    Expression<double>? adjustedFrom,
    Expression<String>? adjustReason,
    Expression<int>? restSeconds,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionExerciseId != null) 'session_exercise_id': sessionExerciseId,
      if (position != null) 'position': position,
      if (isWarmup != null) 'is_warmup': isWarmup,
      if (weight != null) 'weight': weight,
      if (reps != null) 'reps': reps,
      if (rpe != null) 'rpe': rpe,
      if (completed != null) 'completed': completed,
      if (completedAt != null) 'completed_at': completedAt,
      if (suggestedWeight != null) 'suggested_weight': suggestedWeight,
      if (suggestedReps != null) 'suggested_reps': suggestedReps,
      if (isOverride != null) 'is_override': isOverride,
      if (overrideReason != null) 'override_reason': overrideReason,
      if (targetRepMin != null) 'target_rep_min': targetRepMin,
      if (targetRepMax != null) 'target_rep_max': targetRepMax,
      if (targetRir != null) 'target_rir': targetRir,
      if (technique != null) 'technique': technique,
      if (setType != null) 'set_type': setType,
      if (partials != null) 'partials': partials,
      if (adjustedFrom != null) 'adjusted_from': adjustedFrom,
      if (adjustReason != null) 'adjust_reason': adjustReason,
      if (restSeconds != null) 'rest_seconds': restSeconds,
    });
  }

  WorkoutSetsCompanion copyWith({
    Value<int>? id,
    Value<int>? sessionExerciseId,
    Value<int>? position,
    Value<bool>? isWarmup,
    Value<double>? weight,
    Value<int>? reps,
    Value<double?>? rpe,
    Value<bool>? completed,
    Value<DateTime?>? completedAt,
    Value<double?>? suggestedWeight,
    Value<int?>? suggestedReps,
    Value<bool>? isOverride,
    Value<String?>? overrideReason,
    Value<int?>? targetRepMin,
    Value<int?>? targetRepMax,
    Value<int?>? targetRir,
    Value<String?>? technique,
    Value<String?>? setType,
    Value<bool>? partials,
    Value<double?>? adjustedFrom,
    Value<String?>? adjustReason,
    Value<int?>? restSeconds,
  }) {
    return WorkoutSetsCompanion(
      id: id ?? this.id,
      sessionExerciseId: sessionExerciseId ?? this.sessionExerciseId,
      position: position ?? this.position,
      isWarmup: isWarmup ?? this.isWarmup,
      weight: weight ?? this.weight,
      reps: reps ?? this.reps,
      rpe: rpe ?? this.rpe,
      completed: completed ?? this.completed,
      completedAt: completedAt ?? this.completedAt,
      suggestedWeight: suggestedWeight ?? this.suggestedWeight,
      suggestedReps: suggestedReps ?? this.suggestedReps,
      isOverride: isOverride ?? this.isOverride,
      overrideReason: overrideReason ?? this.overrideReason,
      targetRepMin: targetRepMin ?? this.targetRepMin,
      targetRepMax: targetRepMax ?? this.targetRepMax,
      targetRir: targetRir ?? this.targetRir,
      technique: technique ?? this.technique,
      setType: setType ?? this.setType,
      partials: partials ?? this.partials,
      adjustedFrom: adjustedFrom ?? this.adjustedFrom,
      adjustReason: adjustReason ?? this.adjustReason,
      restSeconds: restSeconds ?? this.restSeconds,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionExerciseId.present) {
      map['session_exercise_id'] = Variable<int>(sessionExerciseId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (isWarmup.present) {
      map['is_warmup'] = Variable<bool>(isWarmup.value);
    }
    if (weight.present) {
      map['weight'] = Variable<double>(weight.value);
    }
    if (reps.present) {
      map['reps'] = Variable<int>(reps.value);
    }
    if (rpe.present) {
      map['rpe'] = Variable<double>(rpe.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (suggestedWeight.present) {
      map['suggested_weight'] = Variable<double>(suggestedWeight.value);
    }
    if (suggestedReps.present) {
      map['suggested_reps'] = Variable<int>(suggestedReps.value);
    }
    if (isOverride.present) {
      map['is_override'] = Variable<bool>(isOverride.value);
    }
    if (overrideReason.present) {
      map['override_reason'] = Variable<String>(overrideReason.value);
    }
    if (targetRepMin.present) {
      map['target_rep_min'] = Variable<int>(targetRepMin.value);
    }
    if (targetRepMax.present) {
      map['target_rep_max'] = Variable<int>(targetRepMax.value);
    }
    if (targetRir.present) {
      map['target_rir'] = Variable<int>(targetRir.value);
    }
    if (technique.present) {
      map['technique'] = Variable<String>(technique.value);
    }
    if (setType.present) {
      map['set_type'] = Variable<String>(setType.value);
    }
    if (partials.present) {
      map['partials'] = Variable<bool>(partials.value);
    }
    if (adjustedFrom.present) {
      map['adjusted_from'] = Variable<double>(adjustedFrom.value);
    }
    if (adjustReason.present) {
      map['adjust_reason'] = Variable<String>(adjustReason.value);
    }
    if (restSeconds.present) {
      map['rest_seconds'] = Variable<int>(restSeconds.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkoutSetsCompanion(')
          ..write('id: $id, ')
          ..write('sessionExerciseId: $sessionExerciseId, ')
          ..write('position: $position, ')
          ..write('isWarmup: $isWarmup, ')
          ..write('weight: $weight, ')
          ..write('reps: $reps, ')
          ..write('rpe: $rpe, ')
          ..write('completed: $completed, ')
          ..write('completedAt: $completedAt, ')
          ..write('suggestedWeight: $suggestedWeight, ')
          ..write('suggestedReps: $suggestedReps, ')
          ..write('isOverride: $isOverride, ')
          ..write('overrideReason: $overrideReason, ')
          ..write('targetRepMin: $targetRepMin, ')
          ..write('targetRepMax: $targetRepMax, ')
          ..write('targetRir: $targetRir, ')
          ..write('technique: $technique, ')
          ..write('setType: $setType, ')
          ..write('partials: $partials, ')
          ..write('adjustedFrom: $adjustedFrom, ')
          ..write('adjustReason: $adjustReason, ')
          ..write('restSeconds: $restSeconds')
          ..write(')'))
        .toString();
  }
}

class $DailyMetricsTable extends DailyMetrics
    with TableInfo<$DailyMetricsTable, DailyMetric> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyMetricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<String> date = GeneratedColumn<String>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hrvMsMeta = const VerificationMeta('hrvMs');
  @override
  late final GeneratedColumn<double> hrvMs = GeneratedColumn<double>(
    'hrv_ms',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _restingHrMeta = const VerificationMeta(
    'restingHr',
  );
  @override
  late final GeneratedColumn<double> restingHr = GeneratedColumn<double>(
    'resting_hr',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sleepMinutesMeta = const VerificationMeta(
    'sleepMinutes',
  );
  @override
  late final GeneratedColumn<double> sleepMinutes = GeneratedColumn<double>(
    'sleep_minutes',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeEnergyKcalMeta = const VerificationMeta(
    'activeEnergyKcal',
  );
  @override
  late final GeneratedColumn<double> activeEnergyKcal = GeneratedColumn<double>(
    'active_energy_kcal',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dietaryKcalMeta = const VerificationMeta(
    'dietaryKcal',
  );
  @override
  late final GeneratedColumn<double> dietaryKcal = GeneratedColumn<double>(
    'dietary_kcal',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _proteinGMeta = const VerificationMeta(
    'proteinG',
  );
  @override
  late final GeneratedColumn<double> proteinG = GeneratedColumn<double>(
    'protein_g',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readinessScoreMeta = const VerificationMeta(
    'readinessScore',
  );
  @override
  late final GeneratedColumn<int> readinessScore = GeneratedColumn<int>(
    'readiness_score',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readinessBandMeta = const VerificationMeta(
    'readinessBand',
  );
  @override
  late final GeneratedColumn<String> readinessBand = GeneratedColumn<String>(
    'readiness_band',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _calibratingMeta = const VerificationMeta(
    'calibrating',
  );
  @override
  late final GeneratedColumn<bool> calibrating = GeneratedColumn<bool>(
    'calibrating',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("calibrating" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _explanationMeta = const VerificationMeta(
    'explanation',
  );
  @override
  late final GeneratedColumn<String> explanation = GeneratedColumn<String>(
    'explanation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    date,
    hrvMs,
    restingHr,
    sleepMinutes,
    activeEnergyKcal,
    dietaryKcal,
    proteinG,
    readinessScore,
    readinessBand,
    calibrating,
    explanation,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_metrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyMetric> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('hrv_ms')) {
      context.handle(
        _hrvMsMeta,
        hrvMs.isAcceptableOrUnknown(data['hrv_ms']!, _hrvMsMeta),
      );
    }
    if (data.containsKey('resting_hr')) {
      context.handle(
        _restingHrMeta,
        restingHr.isAcceptableOrUnknown(data['resting_hr']!, _restingHrMeta),
      );
    }
    if (data.containsKey('sleep_minutes')) {
      context.handle(
        _sleepMinutesMeta,
        sleepMinutes.isAcceptableOrUnknown(
          data['sleep_minutes']!,
          _sleepMinutesMeta,
        ),
      );
    }
    if (data.containsKey('active_energy_kcal')) {
      context.handle(
        _activeEnergyKcalMeta,
        activeEnergyKcal.isAcceptableOrUnknown(
          data['active_energy_kcal']!,
          _activeEnergyKcalMeta,
        ),
      );
    }
    if (data.containsKey('dietary_kcal')) {
      context.handle(
        _dietaryKcalMeta,
        dietaryKcal.isAcceptableOrUnknown(
          data['dietary_kcal']!,
          _dietaryKcalMeta,
        ),
      );
    }
    if (data.containsKey('protein_g')) {
      context.handle(
        _proteinGMeta,
        proteinG.isAcceptableOrUnknown(data['protein_g']!, _proteinGMeta),
      );
    }
    if (data.containsKey('readiness_score')) {
      context.handle(
        _readinessScoreMeta,
        readinessScore.isAcceptableOrUnknown(
          data['readiness_score']!,
          _readinessScoreMeta,
        ),
      );
    }
    if (data.containsKey('readiness_band')) {
      context.handle(
        _readinessBandMeta,
        readinessBand.isAcceptableOrUnknown(
          data['readiness_band']!,
          _readinessBandMeta,
        ),
      );
    }
    if (data.containsKey('calibrating')) {
      context.handle(
        _calibratingMeta,
        calibrating.isAcceptableOrUnknown(
          data['calibrating']!,
          _calibratingMeta,
        ),
      );
    }
    if (data.containsKey('explanation')) {
      context.handle(
        _explanationMeta,
        explanation.isAcceptableOrUnknown(
          data['explanation']!,
          _explanationMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {date};
  @override
  DailyMetric map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyMetric(
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date'],
      )!,
      hrvMs: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}hrv_ms'],
      ),
      restingHr: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}resting_hr'],
      ),
      sleepMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}sleep_minutes'],
      ),
      activeEnergyKcal: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}active_energy_kcal'],
      ),
      dietaryKcal: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}dietary_kcal'],
      ),
      proteinG: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}protein_g'],
      ),
      readinessScore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}readiness_score'],
      ),
      readinessBand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}readiness_band'],
      ),
      calibrating: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}calibrating'],
      )!,
      explanation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}explanation'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DailyMetricsTable createAlias(String alias) {
    return $DailyMetricsTable(attachedDatabase, alias);
  }
}

class DailyMetric extends DataClass implements Insertable<DailyMetric> {
  final String date;
  final double? hrvMs;
  final double? restingHr;
  final double? sleepMinutes;
  final double? activeEnergyKcal;

  /// v10: food logged in Health that day (kcal, protein g); null when nothing was logged.
  final double? dietaryKcal;
  final double? proteinG;
  final int? readinessScore;
  final String? readinessBand;
  final bool calibrating;
  final String explanation;
  final DateTime updatedAt;
  const DailyMetric({
    required this.date,
    this.hrvMs,
    this.restingHr,
    this.sleepMinutes,
    this.activeEnergyKcal,
    this.dietaryKcal,
    this.proteinG,
    this.readinessScore,
    this.readinessBand,
    required this.calibrating,
    required this.explanation,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['date'] = Variable<String>(date);
    if (!nullToAbsent || hrvMs != null) {
      map['hrv_ms'] = Variable<double>(hrvMs);
    }
    if (!nullToAbsent || restingHr != null) {
      map['resting_hr'] = Variable<double>(restingHr);
    }
    if (!nullToAbsent || sleepMinutes != null) {
      map['sleep_minutes'] = Variable<double>(sleepMinutes);
    }
    if (!nullToAbsent || activeEnergyKcal != null) {
      map['active_energy_kcal'] = Variable<double>(activeEnergyKcal);
    }
    if (!nullToAbsent || dietaryKcal != null) {
      map['dietary_kcal'] = Variable<double>(dietaryKcal);
    }
    if (!nullToAbsent || proteinG != null) {
      map['protein_g'] = Variable<double>(proteinG);
    }
    if (!nullToAbsent || readinessScore != null) {
      map['readiness_score'] = Variable<int>(readinessScore);
    }
    if (!nullToAbsent || readinessBand != null) {
      map['readiness_band'] = Variable<String>(readinessBand);
    }
    map['calibrating'] = Variable<bool>(calibrating);
    map['explanation'] = Variable<String>(explanation);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DailyMetricsCompanion toCompanion(bool nullToAbsent) {
    return DailyMetricsCompanion(
      date: Value(date),
      hrvMs: hrvMs == null && nullToAbsent
          ? const Value.absent()
          : Value(hrvMs),
      restingHr: restingHr == null && nullToAbsent
          ? const Value.absent()
          : Value(restingHr),
      sleepMinutes: sleepMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(sleepMinutes),
      activeEnergyKcal: activeEnergyKcal == null && nullToAbsent
          ? const Value.absent()
          : Value(activeEnergyKcal),
      dietaryKcal: dietaryKcal == null && nullToAbsent
          ? const Value.absent()
          : Value(dietaryKcal),
      proteinG: proteinG == null && nullToAbsent
          ? const Value.absent()
          : Value(proteinG),
      readinessScore: readinessScore == null && nullToAbsent
          ? const Value.absent()
          : Value(readinessScore),
      readinessBand: readinessBand == null && nullToAbsent
          ? const Value.absent()
          : Value(readinessBand),
      calibrating: Value(calibrating),
      explanation: Value(explanation),
      updatedAt: Value(updatedAt),
    );
  }

  factory DailyMetric.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyMetric(
      date: serializer.fromJson<String>(json['date']),
      hrvMs: serializer.fromJson<double?>(json['hrvMs']),
      restingHr: serializer.fromJson<double?>(json['restingHr']),
      sleepMinutes: serializer.fromJson<double?>(json['sleepMinutes']),
      activeEnergyKcal: serializer.fromJson<double?>(json['activeEnergyKcal']),
      dietaryKcal: serializer.fromJson<double?>(json['dietaryKcal']),
      proteinG: serializer.fromJson<double?>(json['proteinG']),
      readinessScore: serializer.fromJson<int?>(json['readinessScore']),
      readinessBand: serializer.fromJson<String?>(json['readinessBand']),
      calibrating: serializer.fromJson<bool>(json['calibrating']),
      explanation: serializer.fromJson<String>(json['explanation']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'date': serializer.toJson<String>(date),
      'hrvMs': serializer.toJson<double?>(hrvMs),
      'restingHr': serializer.toJson<double?>(restingHr),
      'sleepMinutes': serializer.toJson<double?>(sleepMinutes),
      'activeEnergyKcal': serializer.toJson<double?>(activeEnergyKcal),
      'dietaryKcal': serializer.toJson<double?>(dietaryKcal),
      'proteinG': serializer.toJson<double?>(proteinG),
      'readinessScore': serializer.toJson<int?>(readinessScore),
      'readinessBand': serializer.toJson<String?>(readinessBand),
      'calibrating': serializer.toJson<bool>(calibrating),
      'explanation': serializer.toJson<String>(explanation),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DailyMetric copyWith({
    String? date,
    Value<double?> hrvMs = const Value.absent(),
    Value<double?> restingHr = const Value.absent(),
    Value<double?> sleepMinutes = const Value.absent(),
    Value<double?> activeEnergyKcal = const Value.absent(),
    Value<double?> dietaryKcal = const Value.absent(),
    Value<double?> proteinG = const Value.absent(),
    Value<int?> readinessScore = const Value.absent(),
    Value<String?> readinessBand = const Value.absent(),
    bool? calibrating,
    String? explanation,
    DateTime? updatedAt,
  }) => DailyMetric(
    date: date ?? this.date,
    hrvMs: hrvMs.present ? hrvMs.value : this.hrvMs,
    restingHr: restingHr.present ? restingHr.value : this.restingHr,
    sleepMinutes: sleepMinutes.present ? sleepMinutes.value : this.sleepMinutes,
    activeEnergyKcal: activeEnergyKcal.present
        ? activeEnergyKcal.value
        : this.activeEnergyKcal,
    dietaryKcal: dietaryKcal.present ? dietaryKcal.value : this.dietaryKcal,
    proteinG: proteinG.present ? proteinG.value : this.proteinG,
    readinessScore: readinessScore.present
        ? readinessScore.value
        : this.readinessScore,
    readinessBand: readinessBand.present
        ? readinessBand.value
        : this.readinessBand,
    calibrating: calibrating ?? this.calibrating,
    explanation: explanation ?? this.explanation,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DailyMetric copyWithCompanion(DailyMetricsCompanion data) {
    return DailyMetric(
      date: data.date.present ? data.date.value : this.date,
      hrvMs: data.hrvMs.present ? data.hrvMs.value : this.hrvMs,
      restingHr: data.restingHr.present ? data.restingHr.value : this.restingHr,
      sleepMinutes: data.sleepMinutes.present
          ? data.sleepMinutes.value
          : this.sleepMinutes,
      activeEnergyKcal: data.activeEnergyKcal.present
          ? data.activeEnergyKcal.value
          : this.activeEnergyKcal,
      dietaryKcal: data.dietaryKcal.present
          ? data.dietaryKcal.value
          : this.dietaryKcal,
      proteinG: data.proteinG.present ? data.proteinG.value : this.proteinG,
      readinessScore: data.readinessScore.present
          ? data.readinessScore.value
          : this.readinessScore,
      readinessBand: data.readinessBand.present
          ? data.readinessBand.value
          : this.readinessBand,
      calibrating: data.calibrating.present
          ? data.calibrating.value
          : this.calibrating,
      explanation: data.explanation.present
          ? data.explanation.value
          : this.explanation,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyMetric(')
          ..write('date: $date, ')
          ..write('hrvMs: $hrvMs, ')
          ..write('restingHr: $restingHr, ')
          ..write('sleepMinutes: $sleepMinutes, ')
          ..write('activeEnergyKcal: $activeEnergyKcal, ')
          ..write('dietaryKcal: $dietaryKcal, ')
          ..write('proteinG: $proteinG, ')
          ..write('readinessScore: $readinessScore, ')
          ..write('readinessBand: $readinessBand, ')
          ..write('calibrating: $calibrating, ')
          ..write('explanation: $explanation, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    date,
    hrvMs,
    restingHr,
    sleepMinutes,
    activeEnergyKcal,
    dietaryKcal,
    proteinG,
    readinessScore,
    readinessBand,
    calibrating,
    explanation,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyMetric &&
          other.date == this.date &&
          other.hrvMs == this.hrvMs &&
          other.restingHr == this.restingHr &&
          other.sleepMinutes == this.sleepMinutes &&
          other.activeEnergyKcal == this.activeEnergyKcal &&
          other.dietaryKcal == this.dietaryKcal &&
          other.proteinG == this.proteinG &&
          other.readinessScore == this.readinessScore &&
          other.readinessBand == this.readinessBand &&
          other.calibrating == this.calibrating &&
          other.explanation == this.explanation &&
          other.updatedAt == this.updatedAt);
}

class DailyMetricsCompanion extends UpdateCompanion<DailyMetric> {
  final Value<String> date;
  final Value<double?> hrvMs;
  final Value<double?> restingHr;
  final Value<double?> sleepMinutes;
  final Value<double?> activeEnergyKcal;
  final Value<double?> dietaryKcal;
  final Value<double?> proteinG;
  final Value<int?> readinessScore;
  final Value<String?> readinessBand;
  final Value<bool> calibrating;
  final Value<String> explanation;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const DailyMetricsCompanion({
    this.date = const Value.absent(),
    this.hrvMs = const Value.absent(),
    this.restingHr = const Value.absent(),
    this.sleepMinutes = const Value.absent(),
    this.activeEnergyKcal = const Value.absent(),
    this.dietaryKcal = const Value.absent(),
    this.proteinG = const Value.absent(),
    this.readinessScore = const Value.absent(),
    this.readinessBand = const Value.absent(),
    this.calibrating = const Value.absent(),
    this.explanation = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DailyMetricsCompanion.insert({
    required String date,
    this.hrvMs = const Value.absent(),
    this.restingHr = const Value.absent(),
    this.sleepMinutes = const Value.absent(),
    this.activeEnergyKcal = const Value.absent(),
    this.dietaryKcal = const Value.absent(),
    this.proteinG = const Value.absent(),
    this.readinessScore = const Value.absent(),
    this.readinessBand = const Value.absent(),
    this.calibrating = const Value.absent(),
    this.explanation = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : date = Value(date),
       updatedAt = Value(updatedAt);
  static Insertable<DailyMetric> custom({
    Expression<String>? date,
    Expression<double>? hrvMs,
    Expression<double>? restingHr,
    Expression<double>? sleepMinutes,
    Expression<double>? activeEnergyKcal,
    Expression<double>? dietaryKcal,
    Expression<double>? proteinG,
    Expression<int>? readinessScore,
    Expression<String>? readinessBand,
    Expression<bool>? calibrating,
    Expression<String>? explanation,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (date != null) 'date': date,
      if (hrvMs != null) 'hrv_ms': hrvMs,
      if (restingHr != null) 'resting_hr': restingHr,
      if (sleepMinutes != null) 'sleep_minutes': sleepMinutes,
      if (activeEnergyKcal != null) 'active_energy_kcal': activeEnergyKcal,
      if (dietaryKcal != null) 'dietary_kcal': dietaryKcal,
      if (proteinG != null) 'protein_g': proteinG,
      if (readinessScore != null) 'readiness_score': readinessScore,
      if (readinessBand != null) 'readiness_band': readinessBand,
      if (calibrating != null) 'calibrating': calibrating,
      if (explanation != null) 'explanation': explanation,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DailyMetricsCompanion copyWith({
    Value<String>? date,
    Value<double?>? hrvMs,
    Value<double?>? restingHr,
    Value<double?>? sleepMinutes,
    Value<double?>? activeEnergyKcal,
    Value<double?>? dietaryKcal,
    Value<double?>? proteinG,
    Value<int?>? readinessScore,
    Value<String?>? readinessBand,
    Value<bool>? calibrating,
    Value<String>? explanation,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return DailyMetricsCompanion(
      date: date ?? this.date,
      hrvMs: hrvMs ?? this.hrvMs,
      restingHr: restingHr ?? this.restingHr,
      sleepMinutes: sleepMinutes ?? this.sleepMinutes,
      activeEnergyKcal: activeEnergyKcal ?? this.activeEnergyKcal,
      dietaryKcal: dietaryKcal ?? this.dietaryKcal,
      proteinG: proteinG ?? this.proteinG,
      readinessScore: readinessScore ?? this.readinessScore,
      readinessBand: readinessBand ?? this.readinessBand,
      calibrating: calibrating ?? this.calibrating,
      explanation: explanation ?? this.explanation,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (date.present) {
      map['date'] = Variable<String>(date.value);
    }
    if (hrvMs.present) {
      map['hrv_ms'] = Variable<double>(hrvMs.value);
    }
    if (restingHr.present) {
      map['resting_hr'] = Variable<double>(restingHr.value);
    }
    if (sleepMinutes.present) {
      map['sleep_minutes'] = Variable<double>(sleepMinutes.value);
    }
    if (activeEnergyKcal.present) {
      map['active_energy_kcal'] = Variable<double>(activeEnergyKcal.value);
    }
    if (dietaryKcal.present) {
      map['dietary_kcal'] = Variable<double>(dietaryKcal.value);
    }
    if (proteinG.present) {
      map['protein_g'] = Variable<double>(proteinG.value);
    }
    if (readinessScore.present) {
      map['readiness_score'] = Variable<int>(readinessScore.value);
    }
    if (readinessBand.present) {
      map['readiness_band'] = Variable<String>(readinessBand.value);
    }
    if (calibrating.present) {
      map['calibrating'] = Variable<bool>(calibrating.value);
    }
    if (explanation.present) {
      map['explanation'] = Variable<String>(explanation.value);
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
    return (StringBuffer('DailyMetricsCompanion(')
          ..write('date: $date, ')
          ..write('hrvMs: $hrvMs, ')
          ..write('restingHr: $restingHr, ')
          ..write('sleepMinutes: $sleepMinutes, ')
          ..write('activeEnergyKcal: $activeEnergyKcal, ')
          ..write('dietaryKcal: $dietaryKcal, ')
          ..write('proteinG: $proteinG, ')
          ..write('readinessScore: $readinessScore, ')
          ..write('readinessBand: $readinessBand, ')
          ..write('calibrating: $calibrating, ')
          ..write('explanation: $explanation, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BodyWeightsTable extends BodyWeights
    with TableInfo<$BodyWeightsTable, BodyWeight> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BodyWeightsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _measuredAtMeta = const VerificationMeta(
    'measuredAt',
  );
  @override
  late final GeneratedColumn<DateTime> measuredAt = GeneratedColumn<DateTime>(
    'measured_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kgMeta = const VerificationMeta('kg');
  @override
  late final GeneratedColumn<double> kg = GeneratedColumn<double>(
    'kg',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, measuredAt, kg, source];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'body_weights';
  @override
  VerificationContext validateIntegrity(
    Insertable<BodyWeight> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('measured_at')) {
      context.handle(
        _measuredAtMeta,
        measuredAt.isAcceptableOrUnknown(data['measured_at']!, _measuredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_measuredAtMeta);
    }
    if (data.containsKey('kg')) {
      context.handle(_kgMeta, kg.isAcceptableOrUnknown(data['kg']!, _kgMeta));
    } else if (isInserting) {
      context.missing(_kgMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BodyWeight map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BodyWeight(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      measuredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}measured_at'],
      )!,
      kg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}kg'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
    );
  }

  @override
  $BodyWeightsTable createAlias(String alias) {
    return $BodyWeightsTable(attachedDatabase, alias);
  }
}

class BodyWeight extends DataClass implements Insertable<BodyWeight> {
  final int id;
  final DateTime measuredAt;
  final double kg;
  final String source;
  const BodyWeight({
    required this.id,
    required this.measuredAt,
    required this.kg,
    required this.source,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['measured_at'] = Variable<DateTime>(measuredAt);
    map['kg'] = Variable<double>(kg);
    map['source'] = Variable<String>(source);
    return map;
  }

  BodyWeightsCompanion toCompanion(bool nullToAbsent) {
    return BodyWeightsCompanion(
      id: Value(id),
      measuredAt: Value(measuredAt),
      kg: Value(kg),
      source: Value(source),
    );
  }

  factory BodyWeight.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BodyWeight(
      id: serializer.fromJson<int>(json['id']),
      measuredAt: serializer.fromJson<DateTime>(json['measuredAt']),
      kg: serializer.fromJson<double>(json['kg']),
      source: serializer.fromJson<String>(json['source']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'measuredAt': serializer.toJson<DateTime>(measuredAt),
      'kg': serializer.toJson<double>(kg),
      'source': serializer.toJson<String>(source),
    };
  }

  BodyWeight copyWith({
    int? id,
    DateTime? measuredAt,
    double? kg,
    String? source,
  }) => BodyWeight(
    id: id ?? this.id,
    measuredAt: measuredAt ?? this.measuredAt,
    kg: kg ?? this.kg,
    source: source ?? this.source,
  );
  BodyWeight copyWithCompanion(BodyWeightsCompanion data) {
    return BodyWeight(
      id: data.id.present ? data.id.value : this.id,
      measuredAt: data.measuredAt.present
          ? data.measuredAt.value
          : this.measuredAt,
      kg: data.kg.present ? data.kg.value : this.kg,
      source: data.source.present ? data.source.value : this.source,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BodyWeight(')
          ..write('id: $id, ')
          ..write('measuredAt: $measuredAt, ')
          ..write('kg: $kg, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, measuredAt, kg, source);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BodyWeight &&
          other.id == this.id &&
          other.measuredAt == this.measuredAt &&
          other.kg == this.kg &&
          other.source == this.source);
}

class BodyWeightsCompanion extends UpdateCompanion<BodyWeight> {
  final Value<int> id;
  final Value<DateTime> measuredAt;
  final Value<double> kg;
  final Value<String> source;
  const BodyWeightsCompanion({
    this.id = const Value.absent(),
    this.measuredAt = const Value.absent(),
    this.kg = const Value.absent(),
    this.source = const Value.absent(),
  });
  BodyWeightsCompanion.insert({
    this.id = const Value.absent(),
    required DateTime measuredAt,
    required double kg,
    required String source,
  }) : measuredAt = Value(measuredAt),
       kg = Value(kg),
       source = Value(source);
  static Insertable<BodyWeight> custom({
    Expression<int>? id,
    Expression<DateTime>? measuredAt,
    Expression<double>? kg,
    Expression<String>? source,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (measuredAt != null) 'measured_at': measuredAt,
      if (kg != null) 'kg': kg,
      if (source != null) 'source': source,
    });
  }

  BodyWeightsCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? measuredAt,
    Value<double>? kg,
    Value<String>? source,
  }) {
    return BodyWeightsCompanion(
      id: id ?? this.id,
      measuredAt: measuredAt ?? this.measuredAt,
      kg: kg ?? this.kg,
      source: source ?? this.source,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (measuredAt.present) {
      map['measured_at'] = Variable<DateTime>(measuredAt.value);
    }
    if (kg.present) {
      map['kg'] = Variable<double>(kg.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BodyWeightsCompanion(')
          ..write('id: $id, ')
          ..write('measuredAt: $measuredAt, ')
          ..write('kg: $kg, ')
          ..write('source: $source')
          ..write(')'))
        .toString();
  }
}

class $EgoFreezesTable extends EgoFreezes
    with TableInfo<$EgoFreezesTable, EgoFreeze> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EgoFreezesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _untilMeta = const VerificationMeta('until');
  @override
  late final GeneratedColumn<DateTime> until = GeneratedColumn<DateTime>(
    'until',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseWeightMeta = const VerificationMeta(
    'baseWeight',
  );
  @override
  late final GeneratedColumn<double> baseWeight = GeneratedColumn<double>(
    'base_weight',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    exerciseId,
    startedAt,
    until,
    baseWeight,
    reason,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ego_freezes';
  @override
  VerificationContext validateIntegrity(
    Insertable<EgoFreeze> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('until')) {
      context.handle(
        _untilMeta,
        until.isAcceptableOrUnknown(data['until']!, _untilMeta),
      );
    } else if (isInserting) {
      context.missing(_untilMeta);
    }
    if (data.containsKey('base_weight')) {
      context.handle(
        _baseWeightMeta,
        baseWeight.isAcceptableOrUnknown(data['base_weight']!, _baseWeightMeta),
      );
    } else if (isInserting) {
      context.missing(_baseWeightMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EgoFreeze map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EgoFreeze(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      until: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}until'],
      )!,
      baseWeight: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}base_weight'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
    );
  }

  @override
  $EgoFreezesTable createAlias(String alias) {
    return $EgoFreezesTable(attachedDatabase, alias);
  }
}

class EgoFreeze extends DataClass implements Insertable<EgoFreeze> {
  final int id;
  final String exerciseId;
  final DateTime startedAt;
  final DateTime until;
  final double baseWeight;
  final String reason;
  const EgoFreeze({
    required this.id,
    required this.exerciseId,
    required this.startedAt,
    required this.until,
    required this.baseWeight,
    required this.reason,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['exercise_id'] = Variable<String>(exerciseId);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['until'] = Variable<DateTime>(until);
    map['base_weight'] = Variable<double>(baseWeight);
    map['reason'] = Variable<String>(reason);
    return map;
  }

  EgoFreezesCompanion toCompanion(bool nullToAbsent) {
    return EgoFreezesCompanion(
      id: Value(id),
      exerciseId: Value(exerciseId),
      startedAt: Value(startedAt),
      until: Value(until),
      baseWeight: Value(baseWeight),
      reason: Value(reason),
    );
  }

  factory EgoFreeze.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EgoFreeze(
      id: serializer.fromJson<int>(json['id']),
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      until: serializer.fromJson<DateTime>(json['until']),
      baseWeight: serializer.fromJson<double>(json['baseWeight']),
      reason: serializer.fromJson<String>(json['reason']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'exerciseId': serializer.toJson<String>(exerciseId),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'until': serializer.toJson<DateTime>(until),
      'baseWeight': serializer.toJson<double>(baseWeight),
      'reason': serializer.toJson<String>(reason),
    };
  }

  EgoFreeze copyWith({
    int? id,
    String? exerciseId,
    DateTime? startedAt,
    DateTime? until,
    double? baseWeight,
    String? reason,
  }) => EgoFreeze(
    id: id ?? this.id,
    exerciseId: exerciseId ?? this.exerciseId,
    startedAt: startedAt ?? this.startedAt,
    until: until ?? this.until,
    baseWeight: baseWeight ?? this.baseWeight,
    reason: reason ?? this.reason,
  );
  EgoFreeze copyWithCompanion(EgoFreezesCompanion data) {
    return EgoFreeze(
      id: data.id.present ? data.id.value : this.id,
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      until: data.until.present ? data.until.value : this.until,
      baseWeight: data.baseWeight.present
          ? data.baseWeight.value
          : this.baseWeight,
      reason: data.reason.present ? data.reason.value : this.reason,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EgoFreeze(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('startedAt: $startedAt, ')
          ..write('until: $until, ')
          ..write('baseWeight: $baseWeight, ')
          ..write('reason: $reason')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, exerciseId, startedAt, until, baseWeight, reason);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EgoFreeze &&
          other.id == this.id &&
          other.exerciseId == this.exerciseId &&
          other.startedAt == this.startedAt &&
          other.until == this.until &&
          other.baseWeight == this.baseWeight &&
          other.reason == this.reason);
}

class EgoFreezesCompanion extends UpdateCompanion<EgoFreeze> {
  final Value<int> id;
  final Value<String> exerciseId;
  final Value<DateTime> startedAt;
  final Value<DateTime> until;
  final Value<double> baseWeight;
  final Value<String> reason;
  const EgoFreezesCompanion({
    this.id = const Value.absent(),
    this.exerciseId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.until = const Value.absent(),
    this.baseWeight = const Value.absent(),
    this.reason = const Value.absent(),
  });
  EgoFreezesCompanion.insert({
    this.id = const Value.absent(),
    required String exerciseId,
    required DateTime startedAt,
    required DateTime until,
    required double baseWeight,
    required String reason,
  }) : exerciseId = Value(exerciseId),
       startedAt = Value(startedAt),
       until = Value(until),
       baseWeight = Value(baseWeight),
       reason = Value(reason);
  static Insertable<EgoFreeze> custom({
    Expression<int>? id,
    Expression<String>? exerciseId,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? until,
    Expression<double>? baseWeight,
    Expression<String>? reason,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (startedAt != null) 'started_at': startedAt,
      if (until != null) 'until': until,
      if (baseWeight != null) 'base_weight': baseWeight,
      if (reason != null) 'reason': reason,
    });
  }

  EgoFreezesCompanion copyWith({
    Value<int>? id,
    Value<String>? exerciseId,
    Value<DateTime>? startedAt,
    Value<DateTime>? until,
    Value<double>? baseWeight,
    Value<String>? reason,
  }) {
    return EgoFreezesCompanion(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      startedAt: startedAt ?? this.startedAt,
      until: until ?? this.until,
      baseWeight: baseWeight ?? this.baseWeight,
      reason: reason ?? this.reason,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (until.present) {
      map['until'] = Variable<DateTime>(until.value);
    }
    if (baseWeight.present) {
      map['base_weight'] = Variable<double>(baseWeight.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EgoFreezesCompanion(')
          ..write('id: $id, ')
          ..write('exerciseId: $exerciseId, ')
          ..write('startedAt: $startedAt, ')
          ..write('until: $until, ')
          ..write('baseWeight: $baseWeight, ')
          ..write('reason: $reason')
          ..write(')'))
        .toString();
  }
}

class $XpEventsTable extends XpEvents with TableInfo<$XpEventsTable, XpEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $XpEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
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
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<int> amount = GeneratedColumn<int>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weekStartMeta = const VerificationMeta(
    'weekStart',
  );
  @override
  late final GeneratedColumn<String> weekStart = GeneratedColumn<String>(
    'week_start',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    at,
    amount,
    reason,
    sessionId,
    weekStart,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'xp_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<XpEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    }
    if (data.containsKey('week_start')) {
      context.handle(
        _weekStartMeta,
        weekStart.isAcceptableOrUnknown(data['week_start']!, _weekStartMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  XpEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return XpEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      ),
      weekStart: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}week_start'],
      ),
    );
  }

  @override
  $XpEventsTable createAlias(String alias) {
    return $XpEventsTable(attachedDatabase, alias);
  }
}

class XpEvent extends DataClass implements Insertable<XpEvent> {
  final int id;
  final DateTime at;
  final int amount;
  final String reason;
  final int? sessionId;
  final String? weekStart;
  const XpEvent({
    required this.id,
    required this.at,
    required this.amount,
    required this.reason,
    this.sessionId,
    this.weekStart,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['at'] = Variable<DateTime>(at);
    map['amount'] = Variable<int>(amount);
    map['reason'] = Variable<String>(reason);
    if (!nullToAbsent || sessionId != null) {
      map['session_id'] = Variable<int>(sessionId);
    }
    if (!nullToAbsent || weekStart != null) {
      map['week_start'] = Variable<String>(weekStart);
    }
    return map;
  }

  XpEventsCompanion toCompanion(bool nullToAbsent) {
    return XpEventsCompanion(
      id: Value(id),
      at: Value(at),
      amount: Value(amount),
      reason: Value(reason),
      sessionId: sessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(sessionId),
      weekStart: weekStart == null && nullToAbsent
          ? const Value.absent()
          : Value(weekStart),
    );
  }

  factory XpEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return XpEvent(
      id: serializer.fromJson<int>(json['id']),
      at: serializer.fromJson<DateTime>(json['at']),
      amount: serializer.fromJson<int>(json['amount']),
      reason: serializer.fromJson<String>(json['reason']),
      sessionId: serializer.fromJson<int?>(json['sessionId']),
      weekStart: serializer.fromJson<String?>(json['weekStart']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'at': serializer.toJson<DateTime>(at),
      'amount': serializer.toJson<int>(amount),
      'reason': serializer.toJson<String>(reason),
      'sessionId': serializer.toJson<int?>(sessionId),
      'weekStart': serializer.toJson<String?>(weekStart),
    };
  }

  XpEvent copyWith({
    int? id,
    DateTime? at,
    int? amount,
    String? reason,
    Value<int?> sessionId = const Value.absent(),
    Value<String?> weekStart = const Value.absent(),
  }) => XpEvent(
    id: id ?? this.id,
    at: at ?? this.at,
    amount: amount ?? this.amount,
    reason: reason ?? this.reason,
    sessionId: sessionId.present ? sessionId.value : this.sessionId,
    weekStart: weekStart.present ? weekStart.value : this.weekStart,
  );
  XpEvent copyWithCompanion(XpEventsCompanion data) {
    return XpEvent(
      id: data.id.present ? data.id.value : this.id,
      at: data.at.present ? data.at.value : this.at,
      amount: data.amount.present ? data.amount.value : this.amount,
      reason: data.reason.present ? data.reason.value : this.reason,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      weekStart: data.weekStart.present ? data.weekStart.value : this.weekStart,
    );
  }

  @override
  String toString() {
    return (StringBuffer('XpEvent(')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('amount: $amount, ')
          ..write('reason: $reason, ')
          ..write('sessionId: $sessionId, ')
          ..write('weekStart: $weekStart')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, at, amount, reason, sessionId, weekStart);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is XpEvent &&
          other.id == this.id &&
          other.at == this.at &&
          other.amount == this.amount &&
          other.reason == this.reason &&
          other.sessionId == this.sessionId &&
          other.weekStart == this.weekStart);
}

class XpEventsCompanion extends UpdateCompanion<XpEvent> {
  final Value<int> id;
  final Value<DateTime> at;
  final Value<int> amount;
  final Value<String> reason;
  final Value<int?> sessionId;
  final Value<String?> weekStart;
  const XpEventsCompanion({
    this.id = const Value.absent(),
    this.at = const Value.absent(),
    this.amount = const Value.absent(),
    this.reason = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.weekStart = const Value.absent(),
  });
  XpEventsCompanion.insert({
    this.id = const Value.absent(),
    required DateTime at,
    required int amount,
    required String reason,
    this.sessionId = const Value.absent(),
    this.weekStart = const Value.absent(),
  }) : at = Value(at),
       amount = Value(amount),
       reason = Value(reason);
  static Insertable<XpEvent> custom({
    Expression<int>? id,
    Expression<DateTime>? at,
    Expression<int>? amount,
    Expression<String>? reason,
    Expression<int>? sessionId,
    Expression<String>? weekStart,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (at != null) 'at': at,
      if (amount != null) 'amount': amount,
      if (reason != null) 'reason': reason,
      if (sessionId != null) 'session_id': sessionId,
      if (weekStart != null) 'week_start': weekStart,
    });
  }

  XpEventsCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? at,
    Value<int>? amount,
    Value<String>? reason,
    Value<int?>? sessionId,
    Value<String?>? weekStart,
  }) {
    return XpEventsCompanion(
      id: id ?? this.id,
      at: at ?? this.at,
      amount: amount ?? this.amount,
      reason: reason ?? this.reason,
      sessionId: sessionId ?? this.sessionId,
      weekStart: weekStart ?? this.weekStart,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(amount.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (weekStart.present) {
      map['week_start'] = Variable<String>(weekStart.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('XpEventsCompanion(')
          ..write('id: $id, ')
          ..write('at: $at, ')
          ..write('amount: $amount, ')
          ..write('reason: $reason, ')
          ..write('sessionId: $sessionId, ')
          ..write('weekStart: $weekStart')
          ..write(')'))
        .toString();
  }
}

class $AchievementsUnlockedTable extends AchievementsUnlocked
    with TableInfo<$AchievementsUnlockedTable, AchievementsUnlockedData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AchievementsUnlockedTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unlockedAtMeta = const VerificationMeta(
    'unlockedAt',
  );
  @override
  late final GeneratedColumn<DateTime> unlockedAt = GeneratedColumn<DateTime>(
    'unlocked_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, unlockedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'achievements_unlocked';
  @override
  VerificationContext validateIntegrity(
    Insertable<AchievementsUnlockedData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('unlocked_at')) {
      context.handle(
        _unlockedAtMeta,
        unlockedAt.isAcceptableOrUnknown(data['unlocked_at']!, _unlockedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_unlockedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AchievementsUnlockedData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AchievementsUnlockedData(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      unlockedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}unlocked_at'],
      )!,
    );
  }

  @override
  $AchievementsUnlockedTable createAlias(String alias) {
    return $AchievementsUnlockedTable(attachedDatabase, alias);
  }
}

class AchievementsUnlockedData extends DataClass
    implements Insertable<AchievementsUnlockedData> {
  final String key;
  final DateTime unlockedAt;
  const AchievementsUnlockedData({required this.key, required this.unlockedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['unlocked_at'] = Variable<DateTime>(unlockedAt);
    return map;
  }

  AchievementsUnlockedCompanion toCompanion(bool nullToAbsent) {
    return AchievementsUnlockedCompanion(
      key: Value(key),
      unlockedAt: Value(unlockedAt),
    );
  }

  factory AchievementsUnlockedData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AchievementsUnlockedData(
      key: serializer.fromJson<String>(json['key']),
      unlockedAt: serializer.fromJson<DateTime>(json['unlockedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'unlockedAt': serializer.toJson<DateTime>(unlockedAt),
    };
  }

  AchievementsUnlockedData copyWith({String? key, DateTime? unlockedAt}) =>
      AchievementsUnlockedData(
        key: key ?? this.key,
        unlockedAt: unlockedAt ?? this.unlockedAt,
      );
  AchievementsUnlockedData copyWithCompanion(
    AchievementsUnlockedCompanion data,
  ) {
    return AchievementsUnlockedData(
      key: data.key.present ? data.key.value : this.key,
      unlockedAt: data.unlockedAt.present
          ? data.unlockedAt.value
          : this.unlockedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AchievementsUnlockedData(')
          ..write('key: $key, ')
          ..write('unlockedAt: $unlockedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, unlockedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AchievementsUnlockedData &&
          other.key == this.key &&
          other.unlockedAt == this.unlockedAt);
}

class AchievementsUnlockedCompanion
    extends UpdateCompanion<AchievementsUnlockedData> {
  final Value<String> key;
  final Value<DateTime> unlockedAt;
  final Value<int> rowid;
  const AchievementsUnlockedCompanion({
    this.key = const Value.absent(),
    this.unlockedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AchievementsUnlockedCompanion.insert({
    required String key,
    required DateTime unlockedAt,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       unlockedAt = Value(unlockedAt);
  static Insertable<AchievementsUnlockedData> custom({
    Expression<String>? key,
    Expression<DateTime>? unlockedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (unlockedAt != null) 'unlocked_at': unlockedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AchievementsUnlockedCompanion copyWith({
    Value<String>? key,
    Value<DateTime>? unlockedAt,
    Value<int>? rowid,
  }) {
    return AchievementsUnlockedCompanion(
      key: key ?? this.key,
      unlockedAt: unlockedAt ?? this.unlockedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (unlockedAt.present) {
      map['unlocked_at'] = Variable<DateTime>(unlockedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AchievementsUnlockedCompanion(')
          ..write('key: $key, ')
          ..write('unlockedAt: $unlockedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuestsTable extends Quests with TableInfo<$QuestsTable, Quest> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuestsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _weekStartMeta = const VerificationMeta(
    'weekStart',
  );
  @override
  late final GeneratedColumn<String> weekStart = GeneratedColumn<String>(
    'week_start',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paramsMeta = const VerificationMeta('params');
  @override
  late final GeneratedColumn<String> params = GeneratedColumn<String>(
    'params',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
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
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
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
    weekStart,
    key,
    params,
    title,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quests';
  @override
  VerificationContext validateIntegrity(
    Insertable<Quest> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('week_start')) {
      context.handle(
        _weekStartMeta,
        weekStart.isAcceptableOrUnknown(data['week_start']!, _weekStartMeta),
      );
    } else if (isInserting) {
      context.missing(_weekStartMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('params')) {
      context.handle(
        _paramsMeta,
        params.isAcceptableOrUnknown(data['params']!, _paramsMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Quest map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Quest(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      weekStart: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}week_start'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      params: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}params'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $QuestsTable createAlias(String alias) {
    return $QuestsTable(attachedDatabase, alias);
  }
}

class Quest extends DataClass implements Insertable<Quest> {
  final int id;
  final String weekStart;
  final String key;
  final String params;
  final String title;
  final DateTime? completedAt;
  const Quest({
    required this.id,
    required this.weekStart,
    required this.key,
    required this.params,
    required this.title,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['week_start'] = Variable<String>(weekStart);
    map['key'] = Variable<String>(key);
    map['params'] = Variable<String>(params);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  QuestsCompanion toCompanion(bool nullToAbsent) {
    return QuestsCompanion(
      id: Value(id),
      weekStart: Value(weekStart),
      key: Value(key),
      params: Value(params),
      title: Value(title),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory Quest.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Quest(
      id: serializer.fromJson<int>(json['id']),
      weekStart: serializer.fromJson<String>(json['weekStart']),
      key: serializer.fromJson<String>(json['key']),
      params: serializer.fromJson<String>(json['params']),
      title: serializer.fromJson<String>(json['title']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'weekStart': serializer.toJson<String>(weekStart),
      'key': serializer.toJson<String>(key),
      'params': serializer.toJson<String>(params),
      'title': serializer.toJson<String>(title),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  Quest copyWith({
    int? id,
    String? weekStart,
    String? key,
    String? params,
    String? title,
    Value<DateTime?> completedAt = const Value.absent(),
  }) => Quest(
    id: id ?? this.id,
    weekStart: weekStart ?? this.weekStart,
    key: key ?? this.key,
    params: params ?? this.params,
    title: title ?? this.title,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  Quest copyWithCompanion(QuestsCompanion data) {
    return Quest(
      id: data.id.present ? data.id.value : this.id,
      weekStart: data.weekStart.present ? data.weekStart.value : this.weekStart,
      key: data.key.present ? data.key.value : this.key,
      params: data.params.present ? data.params.value : this.params,
      title: data.title.present ? data.title.value : this.title,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Quest(')
          ..write('id: $id, ')
          ..write('weekStart: $weekStart, ')
          ..write('key: $key, ')
          ..write('params: $params, ')
          ..write('title: $title, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, weekStart, key, params, title, completedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Quest &&
          other.id == this.id &&
          other.weekStart == this.weekStart &&
          other.key == this.key &&
          other.params == this.params &&
          other.title == this.title &&
          other.completedAt == this.completedAt);
}

class QuestsCompanion extends UpdateCompanion<Quest> {
  final Value<int> id;
  final Value<String> weekStart;
  final Value<String> key;
  final Value<String> params;
  final Value<String> title;
  final Value<DateTime?> completedAt;
  const QuestsCompanion({
    this.id = const Value.absent(),
    this.weekStart = const Value.absent(),
    this.key = const Value.absent(),
    this.params = const Value.absent(),
    this.title = const Value.absent(),
    this.completedAt = const Value.absent(),
  });
  QuestsCompanion.insert({
    this.id = const Value.absent(),
    required String weekStart,
    required String key,
    this.params = const Value.absent(),
    required String title,
    this.completedAt = const Value.absent(),
  }) : weekStart = Value(weekStart),
       key = Value(key),
       title = Value(title);
  static Insertable<Quest> custom({
    Expression<int>? id,
    Expression<String>? weekStart,
    Expression<String>? key,
    Expression<String>? params,
    Expression<String>? title,
    Expression<DateTime>? completedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (weekStart != null) 'week_start': weekStart,
      if (key != null) 'key': key,
      if (params != null) 'params': params,
      if (title != null) 'title': title,
      if (completedAt != null) 'completed_at': completedAt,
    });
  }

  QuestsCompanion copyWith({
    Value<int>? id,
    Value<String>? weekStart,
    Value<String>? key,
    Value<String>? params,
    Value<String>? title,
    Value<DateTime?>? completedAt,
  }) {
    return QuestsCompanion(
      id: id ?? this.id,
      weekStart: weekStart ?? this.weekStart,
      key: key ?? this.key,
      params: params ?? this.params,
      title: title ?? this.title,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (weekStart.present) {
      map['week_start'] = Variable<String>(weekStart.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (params.present) {
      map['params'] = Variable<String>(params.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuestsCompanion(')
          ..write('id: $id, ')
          ..write('weekStart: $weekStart, ')
          ..write('key: $key, ')
          ..write('params: $params, ')
          ..write('title: $title, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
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
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final String key;
  final String value;
  const AppSetting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSetting copyWith({String? key, String? value}) =>
      AppSetting(key: key ?? this.key, value: value ?? this.value);
  AppSetting copyWithCompanion(AppSettingsCompanion data) {
    return AppSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSetting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSetting &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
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
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MediaMatchesTable extends MediaMatches
    with TableInfo<$MediaMatchesTable, MediaMatchRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MediaMatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _edbIdMeta = const VerificationMeta('edbId');
  @override
  late final GeneratedColumn<String> edbId = GeneratedColumn<String>(
    'edb_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _edbNameMeta = const VerificationMeta(
    'edbName',
  );
  @override
  late final GeneratedColumn<String> edbName = GeneratedColumn<String>(
    'edb_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gifUrlMeta = const VerificationMeta('gifUrl');
  @override
  late final GeneratedColumn<String> gifUrl = GeneratedColumn<String>(
    'gif_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('auto'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    exerciseId,
    edbId,
    edbName,
    gifUrl,
    confidence,
    source,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'media_matches';
  @override
  VerificationContext validateIntegrity(
    Insertable<MediaMatchRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('edb_id')) {
      context.handle(
        _edbIdMeta,
        edbId.isAcceptableOrUnknown(data['edb_id']!, _edbIdMeta),
      );
    }
    if (data.containsKey('edb_name')) {
      context.handle(
        _edbNameMeta,
        edbName.isAcceptableOrUnknown(data['edb_name']!, _edbNameMeta),
      );
    }
    if (data.containsKey('gif_url')) {
      context.handle(
        _gifUrlMeta,
        gifUrl.isAcceptableOrUnknown(data['gif_url']!, _gifUrlMeta),
      );
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {exerciseId};
  @override
  MediaMatchRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MediaMatchRow(
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      edbId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edb_id'],
      ),
      edbName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edb_name'],
      ),
      gifUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gif_url'],
      ),
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $MediaMatchesTable createAlias(String alias) {
    return $MediaMatchesTable(attachedDatabase, alias);
  }
}

class MediaMatchRow extends DataClass implements Insertable<MediaMatchRow> {
  final String exerciseId;

  /// Null when nothing matched (or a manual override says "no demo").
  final String? edbId;
  final String? edbName;
  final String? gifUrl;
  final double confidence;

  /// auto | override (assets/media_overrides.json) | manual (picked in the debug screen)
  final String source;
  final DateTime updatedAt;
  const MediaMatchRow({
    required this.exerciseId,
    this.edbId,
    this.edbName,
    this.gifUrl,
    required this.confidence,
    required this.source,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['exercise_id'] = Variable<String>(exerciseId);
    if (!nullToAbsent || edbId != null) {
      map['edb_id'] = Variable<String>(edbId);
    }
    if (!nullToAbsent || edbName != null) {
      map['edb_name'] = Variable<String>(edbName);
    }
    if (!nullToAbsent || gifUrl != null) {
      map['gif_url'] = Variable<String>(gifUrl);
    }
    map['confidence'] = Variable<double>(confidence);
    map['source'] = Variable<String>(source);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  MediaMatchesCompanion toCompanion(bool nullToAbsent) {
    return MediaMatchesCompanion(
      exerciseId: Value(exerciseId),
      edbId: edbId == null && nullToAbsent
          ? const Value.absent()
          : Value(edbId),
      edbName: edbName == null && nullToAbsent
          ? const Value.absent()
          : Value(edbName),
      gifUrl: gifUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(gifUrl),
      confidence: Value(confidence),
      source: Value(source),
      updatedAt: Value(updatedAt),
    );
  }

  factory MediaMatchRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MediaMatchRow(
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      edbId: serializer.fromJson<String?>(json['edbId']),
      edbName: serializer.fromJson<String?>(json['edbName']),
      gifUrl: serializer.fromJson<String?>(json['gifUrl']),
      confidence: serializer.fromJson<double>(json['confidence']),
      source: serializer.fromJson<String>(json['source']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'exerciseId': serializer.toJson<String>(exerciseId),
      'edbId': serializer.toJson<String?>(edbId),
      'edbName': serializer.toJson<String?>(edbName),
      'gifUrl': serializer.toJson<String?>(gifUrl),
      'confidence': serializer.toJson<double>(confidence),
      'source': serializer.toJson<String>(source),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  MediaMatchRow copyWith({
    String? exerciseId,
    Value<String?> edbId = const Value.absent(),
    Value<String?> edbName = const Value.absent(),
    Value<String?> gifUrl = const Value.absent(),
    double? confidence,
    String? source,
    DateTime? updatedAt,
  }) => MediaMatchRow(
    exerciseId: exerciseId ?? this.exerciseId,
    edbId: edbId.present ? edbId.value : this.edbId,
    edbName: edbName.present ? edbName.value : this.edbName,
    gifUrl: gifUrl.present ? gifUrl.value : this.gifUrl,
    confidence: confidence ?? this.confidence,
    source: source ?? this.source,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  MediaMatchRow copyWithCompanion(MediaMatchesCompanion data) {
    return MediaMatchRow(
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      edbId: data.edbId.present ? data.edbId.value : this.edbId,
      edbName: data.edbName.present ? data.edbName.value : this.edbName,
      gifUrl: data.gifUrl.present ? data.gifUrl.value : this.gifUrl,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      source: data.source.present ? data.source.value : this.source,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MediaMatchRow(')
          ..write('exerciseId: $exerciseId, ')
          ..write('edbId: $edbId, ')
          ..write('edbName: $edbName, ')
          ..write('gifUrl: $gifUrl, ')
          ..write('confidence: $confidence, ')
          ..write('source: $source, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    exerciseId,
    edbId,
    edbName,
    gifUrl,
    confidence,
    source,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MediaMatchRow &&
          other.exerciseId == this.exerciseId &&
          other.edbId == this.edbId &&
          other.edbName == this.edbName &&
          other.gifUrl == this.gifUrl &&
          other.confidence == this.confidence &&
          other.source == this.source &&
          other.updatedAt == this.updatedAt);
}

class MediaMatchesCompanion extends UpdateCompanion<MediaMatchRow> {
  final Value<String> exerciseId;
  final Value<String?> edbId;
  final Value<String?> edbName;
  final Value<String?> gifUrl;
  final Value<double> confidence;
  final Value<String> source;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const MediaMatchesCompanion({
    this.exerciseId = const Value.absent(),
    this.edbId = const Value.absent(),
    this.edbName = const Value.absent(),
    this.gifUrl = const Value.absent(),
    this.confidence = const Value.absent(),
    this.source = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MediaMatchesCompanion.insert({
    required String exerciseId,
    this.edbId = const Value.absent(),
    this.edbName = const Value.absent(),
    this.gifUrl = const Value.absent(),
    this.confidence = const Value.absent(),
    this.source = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : exerciseId = Value(exerciseId),
       updatedAt = Value(updatedAt);
  static Insertable<MediaMatchRow> custom({
    Expression<String>? exerciseId,
    Expression<String>? edbId,
    Expression<String>? edbName,
    Expression<String>? gifUrl,
    Expression<double>? confidence,
    Expression<String>? source,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (edbId != null) 'edb_id': edbId,
      if (edbName != null) 'edb_name': edbName,
      if (gifUrl != null) 'gif_url': gifUrl,
      if (confidence != null) 'confidence': confidence,
      if (source != null) 'source': source,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MediaMatchesCompanion copyWith({
    Value<String>? exerciseId,
    Value<String?>? edbId,
    Value<String?>? edbName,
    Value<String?>? gifUrl,
    Value<double>? confidence,
    Value<String>? source,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return MediaMatchesCompanion(
      exerciseId: exerciseId ?? this.exerciseId,
      edbId: edbId ?? this.edbId,
      edbName: edbName ?? this.edbName,
      gifUrl: gifUrl ?? this.gifUrl,
      confidence: confidence ?? this.confidence,
      source: source ?? this.source,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (edbId.present) {
      map['edb_id'] = Variable<String>(edbId.value);
    }
    if (edbName.present) {
      map['edb_name'] = Variable<String>(edbName.value);
    }
    if (gifUrl.present) {
      map['gif_url'] = Variable<String>(gifUrl.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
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
    return (StringBuffer('MediaMatchesCompanion(')
          ..write('exerciseId: $exerciseId, ')
          ..write('edbId: $edbId, ')
          ..write('edbName: $edbName, ')
          ..write('gifUrl: $gifUrl, ')
          ..write('confidence: $confidence, ')
          ..write('source: $source, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PinnedVideosTable extends PinnedVideos
    with TableInfo<$PinnedVideosTable, PinnedVideo> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PinnedVideosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _videoIdMeta = const VerificationMeta(
    'videoId',
  );
  @override
  late final GeneratedColumn<String> videoId = GeneratedColumn<String>(
    'video_id',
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
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _channelMeta = const VerificationMeta(
    'channel',
  );
  @override
  late final GeneratedColumn<String> channel = GeneratedColumn<String>(
    'channel',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _startSecondsMeta = const VerificationMeta(
    'startSeconds',
  );
  @override
  late final GeneratedColumn<int> startSeconds = GeneratedColumn<int>(
    'start_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pinnedAtMeta = const VerificationMeta(
    'pinnedAt',
  );
  @override
  late final GeneratedColumn<DateTime> pinnedAt = GeneratedColumn<DateTime>(
    'pinned_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    exerciseId,
    videoId,
    title,
    channel,
    startSeconds,
    pinnedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pinned_videos';
  @override
  VerificationContext validateIntegrity(
    Insertable<PinnedVideo> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('video_id')) {
      context.handle(
        _videoIdMeta,
        videoId.isAcceptableOrUnknown(data['video_id']!, _videoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_videoIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('channel')) {
      context.handle(
        _channelMeta,
        channel.isAcceptableOrUnknown(data['channel']!, _channelMeta),
      );
    }
    if (data.containsKey('start_seconds')) {
      context.handle(
        _startSecondsMeta,
        startSeconds.isAcceptableOrUnknown(
          data['start_seconds']!,
          _startSecondsMeta,
        ),
      );
    }
    if (data.containsKey('pinned_at')) {
      context.handle(
        _pinnedAtMeta,
        pinnedAt.isAcceptableOrUnknown(data['pinned_at']!, _pinnedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_pinnedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {exerciseId};
  @override
  PinnedVideo map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PinnedVideo(
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      videoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}video_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      channel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}channel'],
      )!,
      startSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_seconds'],
      )!,
      pinnedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}pinned_at'],
      )!,
    );
  }

  @override
  $PinnedVideosTable createAlias(String alias) {
    return $PinnedVideosTable(attachedDatabase, alias);
  }
}

class PinnedVideo extends DataClass implements Insertable<PinnedVideo> {
  final String exerciseId;
  final String videoId;
  final String title;
  final String channel;
  final int startSeconds;
  final DateTime pinnedAt;
  const PinnedVideo({
    required this.exerciseId,
    required this.videoId,
    required this.title,
    required this.channel,
    required this.startSeconds,
    required this.pinnedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['exercise_id'] = Variable<String>(exerciseId);
    map['video_id'] = Variable<String>(videoId);
    map['title'] = Variable<String>(title);
    map['channel'] = Variable<String>(channel);
    map['start_seconds'] = Variable<int>(startSeconds);
    map['pinned_at'] = Variable<DateTime>(pinnedAt);
    return map;
  }

  PinnedVideosCompanion toCompanion(bool nullToAbsent) {
    return PinnedVideosCompanion(
      exerciseId: Value(exerciseId),
      videoId: Value(videoId),
      title: Value(title),
      channel: Value(channel),
      startSeconds: Value(startSeconds),
      pinnedAt: Value(pinnedAt),
    );
  }

  factory PinnedVideo.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PinnedVideo(
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      videoId: serializer.fromJson<String>(json['videoId']),
      title: serializer.fromJson<String>(json['title']),
      channel: serializer.fromJson<String>(json['channel']),
      startSeconds: serializer.fromJson<int>(json['startSeconds']),
      pinnedAt: serializer.fromJson<DateTime>(json['pinnedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'exerciseId': serializer.toJson<String>(exerciseId),
      'videoId': serializer.toJson<String>(videoId),
      'title': serializer.toJson<String>(title),
      'channel': serializer.toJson<String>(channel),
      'startSeconds': serializer.toJson<int>(startSeconds),
      'pinnedAt': serializer.toJson<DateTime>(pinnedAt),
    };
  }

  PinnedVideo copyWith({
    String? exerciseId,
    String? videoId,
    String? title,
    String? channel,
    int? startSeconds,
    DateTime? pinnedAt,
  }) => PinnedVideo(
    exerciseId: exerciseId ?? this.exerciseId,
    videoId: videoId ?? this.videoId,
    title: title ?? this.title,
    channel: channel ?? this.channel,
    startSeconds: startSeconds ?? this.startSeconds,
    pinnedAt: pinnedAt ?? this.pinnedAt,
  );
  PinnedVideo copyWithCompanion(PinnedVideosCompanion data) {
    return PinnedVideo(
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      videoId: data.videoId.present ? data.videoId.value : this.videoId,
      title: data.title.present ? data.title.value : this.title,
      channel: data.channel.present ? data.channel.value : this.channel,
      startSeconds: data.startSeconds.present
          ? data.startSeconds.value
          : this.startSeconds,
      pinnedAt: data.pinnedAt.present ? data.pinnedAt.value : this.pinnedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PinnedVideo(')
          ..write('exerciseId: $exerciseId, ')
          ..write('videoId: $videoId, ')
          ..write('title: $title, ')
          ..write('channel: $channel, ')
          ..write('startSeconds: $startSeconds, ')
          ..write('pinnedAt: $pinnedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(exerciseId, videoId, title, channel, startSeconds, pinnedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PinnedVideo &&
          other.exerciseId == this.exerciseId &&
          other.videoId == this.videoId &&
          other.title == this.title &&
          other.channel == this.channel &&
          other.startSeconds == this.startSeconds &&
          other.pinnedAt == this.pinnedAt);
}

class PinnedVideosCompanion extends UpdateCompanion<PinnedVideo> {
  final Value<String> exerciseId;
  final Value<String> videoId;
  final Value<String> title;
  final Value<String> channel;
  final Value<int> startSeconds;
  final Value<DateTime> pinnedAt;
  final Value<int> rowid;
  const PinnedVideosCompanion({
    this.exerciseId = const Value.absent(),
    this.videoId = const Value.absent(),
    this.title = const Value.absent(),
    this.channel = const Value.absent(),
    this.startSeconds = const Value.absent(),
    this.pinnedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PinnedVideosCompanion.insert({
    required String exerciseId,
    required String videoId,
    this.title = const Value.absent(),
    this.channel = const Value.absent(),
    this.startSeconds = const Value.absent(),
    required DateTime pinnedAt,
    this.rowid = const Value.absent(),
  }) : exerciseId = Value(exerciseId),
       videoId = Value(videoId),
       pinnedAt = Value(pinnedAt);
  static Insertable<PinnedVideo> custom({
    Expression<String>? exerciseId,
    Expression<String>? videoId,
    Expression<String>? title,
    Expression<String>? channel,
    Expression<int>? startSeconds,
    Expression<DateTime>? pinnedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (videoId != null) 'video_id': videoId,
      if (title != null) 'title': title,
      if (channel != null) 'channel': channel,
      if (startSeconds != null) 'start_seconds': startSeconds,
      if (pinnedAt != null) 'pinned_at': pinnedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PinnedVideosCompanion copyWith({
    Value<String>? exerciseId,
    Value<String>? videoId,
    Value<String>? title,
    Value<String>? channel,
    Value<int>? startSeconds,
    Value<DateTime>? pinnedAt,
    Value<int>? rowid,
  }) {
    return PinnedVideosCompanion(
      exerciseId: exerciseId ?? this.exerciseId,
      videoId: videoId ?? this.videoId,
      title: title ?? this.title,
      channel: channel ?? this.channel,
      startSeconds: startSeconds ?? this.startSeconds,
      pinnedAt: pinnedAt ?? this.pinnedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (videoId.present) {
      map['video_id'] = Variable<String>(videoId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (channel.present) {
      map['channel'] = Variable<String>(channel.value);
    }
    if (startSeconds.present) {
      map['start_seconds'] = Variable<int>(startSeconds.value);
    }
    if (pinnedAt.present) {
      map['pinned_at'] = Variable<DateTime>(pinnedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PinnedVideosCompanion(')
          ..write('exerciseId: $exerciseId, ')
          ..write('videoId: $videoId, ')
          ..write('title: $title, ')
          ..write('channel: $channel, ')
          ..write('startSeconds: $startSeconds, ')
          ..write('pinnedAt: $pinnedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EdbV2MapsTable extends EdbV2Maps
    with TableInfo<$EdbV2MapsTable, EdbV2Map> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EdbV2MapsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _exerciseIdMeta = const VerificationMeta(
    'exerciseId',
  );
  @override
  late final GeneratedColumn<String> exerciseId = GeneratedColumn<String>(
    'exercise_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _edbIdMeta = const VerificationMeta('edbId');
  @override
  late final GeneratedColumn<String> edbId = GeneratedColumn<String>(
    'edb_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _queryMeta = const VerificationMeta('query');
  @override
  late final GeneratedColumn<String> query = GeneratedColumn<String>(
    'query',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _candidatesMeta = const VerificationMeta(
    'candidates',
  );
  @override
  late final GeneratedColumn<String> candidates = GeneratedColumn<String>(
    'candidates',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    exerciseId,
    edbId,
    status,
    confidence,
    query,
    candidates,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'edb_v2_maps';
  @override
  VerificationContext validateIntegrity(
    Insertable<EdbV2Map> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('exercise_id')) {
      context.handle(
        _exerciseIdMeta,
        exerciseId.isAcceptableOrUnknown(data['exercise_id']!, _exerciseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_exerciseIdMeta);
    }
    if (data.containsKey('edb_id')) {
      context.handle(
        _edbIdMeta,
        edbId.isAcceptableOrUnknown(data['edb_id']!, _edbIdMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    }
    if (data.containsKey('query')) {
      context.handle(
        _queryMeta,
        query.isAcceptableOrUnknown(data['query']!, _queryMeta),
      );
    }
    if (data.containsKey('candidates')) {
      context.handle(
        _candidatesMeta,
        candidates.isAcceptableOrUnknown(data['candidates']!, _candidatesMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {exerciseId};
  @override
  EdbV2Map map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EdbV2Map(
      exerciseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exercise_id'],
      )!,
      edbId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edb_id'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      query: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}query'],
      )!,
      candidates: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidates'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $EdbV2MapsTable createAlias(String alias) {
    return $EdbV2MapsTable(attachedDatabase, alias);
  }
}

class EdbV2Map extends DataClass implements Insertable<EdbV2Map> {
  final String exerciseId;

  /// Null while queued or when nothing fits.
  final String? edbId;

  /// auto (high-confidence) | confirmed (picked in the debug screen) | queued (needs review) | none
  final String status;
  final double confidence;

  /// The search term used.
  final String query;

  /// Queued items: top candidates as JSON [{id, name, score}] for the review screen.
  final String candidates;
  final DateTime updatedAt;
  const EdbV2Map({
    required this.exerciseId,
    this.edbId,
    required this.status,
    required this.confidence,
    required this.query,
    required this.candidates,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['exercise_id'] = Variable<String>(exerciseId);
    if (!nullToAbsent || edbId != null) {
      map['edb_id'] = Variable<String>(edbId);
    }
    map['status'] = Variable<String>(status);
    map['confidence'] = Variable<double>(confidence);
    map['query'] = Variable<String>(query);
    map['candidates'] = Variable<String>(candidates);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  EdbV2MapsCompanion toCompanion(bool nullToAbsent) {
    return EdbV2MapsCompanion(
      exerciseId: Value(exerciseId),
      edbId: edbId == null && nullToAbsent
          ? const Value.absent()
          : Value(edbId),
      status: Value(status),
      confidence: Value(confidence),
      query: Value(query),
      candidates: Value(candidates),
      updatedAt: Value(updatedAt),
    );
  }

  factory EdbV2Map.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EdbV2Map(
      exerciseId: serializer.fromJson<String>(json['exerciseId']),
      edbId: serializer.fromJson<String?>(json['edbId']),
      status: serializer.fromJson<String>(json['status']),
      confidence: serializer.fromJson<double>(json['confidence']),
      query: serializer.fromJson<String>(json['query']),
      candidates: serializer.fromJson<String>(json['candidates']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'exerciseId': serializer.toJson<String>(exerciseId),
      'edbId': serializer.toJson<String?>(edbId),
      'status': serializer.toJson<String>(status),
      'confidence': serializer.toJson<double>(confidence),
      'query': serializer.toJson<String>(query),
      'candidates': serializer.toJson<String>(candidates),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  EdbV2Map copyWith({
    String? exerciseId,
    Value<String?> edbId = const Value.absent(),
    String? status,
    double? confidence,
    String? query,
    String? candidates,
    DateTime? updatedAt,
  }) => EdbV2Map(
    exerciseId: exerciseId ?? this.exerciseId,
    edbId: edbId.present ? edbId.value : this.edbId,
    status: status ?? this.status,
    confidence: confidence ?? this.confidence,
    query: query ?? this.query,
    candidates: candidates ?? this.candidates,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  EdbV2Map copyWithCompanion(EdbV2MapsCompanion data) {
    return EdbV2Map(
      exerciseId: data.exerciseId.present
          ? data.exerciseId.value
          : this.exerciseId,
      edbId: data.edbId.present ? data.edbId.value : this.edbId,
      status: data.status.present ? data.status.value : this.status,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      query: data.query.present ? data.query.value : this.query,
      candidates: data.candidates.present
          ? data.candidates.value
          : this.candidates,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EdbV2Map(')
          ..write('exerciseId: $exerciseId, ')
          ..write('edbId: $edbId, ')
          ..write('status: $status, ')
          ..write('confidence: $confidence, ')
          ..write('query: $query, ')
          ..write('candidates: $candidates, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    exerciseId,
    edbId,
    status,
    confidence,
    query,
    candidates,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EdbV2Map &&
          other.exerciseId == this.exerciseId &&
          other.edbId == this.edbId &&
          other.status == this.status &&
          other.confidence == this.confidence &&
          other.query == this.query &&
          other.candidates == this.candidates &&
          other.updatedAt == this.updatedAt);
}

class EdbV2MapsCompanion extends UpdateCompanion<EdbV2Map> {
  final Value<String> exerciseId;
  final Value<String?> edbId;
  final Value<String> status;
  final Value<double> confidence;
  final Value<String> query;
  final Value<String> candidates;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const EdbV2MapsCompanion({
    this.exerciseId = const Value.absent(),
    this.edbId = const Value.absent(),
    this.status = const Value.absent(),
    this.confidence = const Value.absent(),
    this.query = const Value.absent(),
    this.candidates = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EdbV2MapsCompanion.insert({
    required String exerciseId,
    this.edbId = const Value.absent(),
    required String status,
    this.confidence = const Value.absent(),
    this.query = const Value.absent(),
    this.candidates = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : exerciseId = Value(exerciseId),
       status = Value(status),
       updatedAt = Value(updatedAt);
  static Insertable<EdbV2Map> custom({
    Expression<String>? exerciseId,
    Expression<String>? edbId,
    Expression<String>? status,
    Expression<double>? confidence,
    Expression<String>? query,
    Expression<String>? candidates,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (exerciseId != null) 'exercise_id': exerciseId,
      if (edbId != null) 'edb_id': edbId,
      if (status != null) 'status': status,
      if (confidence != null) 'confidence': confidence,
      if (query != null) 'query': query,
      if (candidates != null) 'candidates': candidates,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EdbV2MapsCompanion copyWith({
    Value<String>? exerciseId,
    Value<String?>? edbId,
    Value<String>? status,
    Value<double>? confidence,
    Value<String>? query,
    Value<String>? candidates,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return EdbV2MapsCompanion(
      exerciseId: exerciseId ?? this.exerciseId,
      edbId: edbId ?? this.edbId,
      status: status ?? this.status,
      confidence: confidence ?? this.confidence,
      query: query ?? this.query,
      candidates: candidates ?? this.candidates,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (exerciseId.present) {
      map['exercise_id'] = Variable<String>(exerciseId.value);
    }
    if (edbId.present) {
      map['edb_id'] = Variable<String>(edbId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (query.present) {
      map['query'] = Variable<String>(query.value);
    }
    if (candidates.present) {
      map['candidates'] = Variable<String>(candidates.value);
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
    return (StringBuffer('EdbV2MapsCompanion(')
          ..write('exerciseId: $exerciseId, ')
          ..write('edbId: $edbId, ')
          ..write('status: $status, ')
          ..write('confidence: $confidence, ')
          ..write('query: $query, ')
          ..write('candidates: $candidates, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CardioSessionsTable extends CardioSessions
    with TableInfo<$CardioSessionsTable, CardioSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CardioSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _planKeyMeta = const VerificationMeta(
    'planKey',
  );
  @override
  late final GeneratedColumn<String> planKey = GeneratedColumn<String>(
    'plan_key',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _weekMeta = const VerificationMeta('week');
  @override
  late final GeneratedColumn<int> week = GeneratedColumn<int>(
    'week',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modalityMeta = const VerificationMeta(
    'modality',
  );
  @override
  late final GeneratedColumn<String> modality = GeneratedColumn<String>(
    'modality',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actualModalityMeta = const VerificationMeta(
    'actualModality',
  );
  @override
  late final GeneratedColumn<String> actualModality = GeneratedColumn<String>(
    'actual_modality',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ladderStepMeta = const VerificationMeta(
    'ladderStep',
  );
  @override
  late final GeneratedColumn<int> ladderStep = GeneratedColumn<int>(
    'ladder_step',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stepsJsonMeta = const VerificationMeta(
    'stepsJson',
  );
  @override
  late final GeneratedColumn<String> stepsJson = GeneratedColumn<String>(
    'steps_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _plannedSecondsMeta = const VerificationMeta(
    'plannedSeconds',
  );
  @override
  late final GeneratedColumn<int> plannedSeconds = GeneratedColumn<int>(
    'planned_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _plannedLoadMeta = const VerificationMeta(
    'plannedLoad',
  );
  @override
  late final GeneratedColumn<double> plannedLoad = GeneratedColumn<double>(
    'planned_load',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isGoalEventMeta = const VerificationMeta(
    'isGoalEvent',
  );
  @override
  late final GeneratedColumn<bool> isGoalEvent = GeneratedColumn<bool>(
    'is_goal_event',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_goal_event" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('phone'),
  );
  static const VerificationMeta _healthWorkoutIdMeta = const VerificationMeta(
    'healthWorkoutId',
  );
  @override
  late final GeneratedColumn<String> healthWorkoutId = GeneratedColumn<String>(
    'health_workout_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completionPctMeta = const VerificationMeta(
    'completionPct',
  );
  @override
  late final GeneratedColumn<double> completionPct = GeneratedColumn<double>(
    'completion_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeInZonePctMeta = const VerificationMeta(
    'timeInZonePct',
  );
  @override
  late final GeneratedColumn<double> timeInZonePct = GeneratedColumn<double>(
    'time_in_zone_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _aboveZonePctMeta = const VerificationMeta(
    'aboveZonePct',
  );
  @override
  late final GeneratedColumn<double> aboveZonePct = GeneratedColumn<double>(
    'above_zone_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avgHrMeta = const VerificationMeta('avgHr');
  @override
  late final GeneratedColumn<double> avgHr = GeneratedColumn<double>(
    'avg_hr',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxHrMeta = const VerificationMeta('maxHr');
  @override
  late final GeneratedColumn<double> maxHr = GeneratedColumn<double>(
    'max_hr',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hrDriftPctMeta = const VerificationMeta(
    'hrDriftPct',
  );
  @override
  late final GeneratedColumn<double> hrDriftPct = GeneratedColumn<double>(
    'hr_drift_pct',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hrRecovery1mMeta = const VerificationMeta(
    'hrRecovery1m',
  );
  @override
  late final GeneratedColumn<double> hrRecovery1m = GeneratedColumn<double>(
    'hr_recovery1m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loadMeta = const VerificationMeta('load');
  @override
  late final GeneratedColumn<double> load = GeneratedColumn<double>(
    'load',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _zoneSecondsJsonMeta = const VerificationMeta(
    'zoneSecondsJson',
  );
  @override
  late final GeneratedColumn<String> zoneSecondsJson = GeneratedColumn<String>(
    'zone_seconds_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _levelsJsonMeta = const VerificationMeta(
    'levelsJson',
  );
  @override
  late final GeneratedColumn<String> levelsJson = GeneratedColumn<String>(
    'levels_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<String> rating = GeneratedColumn<String>(
    'rating',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _xpEarnedMeta = const VerificationMeta(
    'xpEarned',
  );
  @override
  late final GeneratedColumn<int> xpEarned = GeneratedColumn<int>(
    'xp_earned',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    planKey,
    week,
    startedAt,
    endedAt,
    status,
    type,
    modality,
    actualModality,
    ladderStep,
    stepsJson,
    plannedSeconds,
    plannedLoad,
    isGoalEvent,
    source,
    healthWorkoutId,
    completionPct,
    timeInZonePct,
    aboveZonePct,
    avgHr,
    maxHr,
    hrDriftPct,
    hrRecovery1m,
    load,
    distanceM,
    zoneSecondsJson,
    levelsJson,
    rating,
    notes,
    xpEarned,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cardio_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<CardioSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('plan_key')) {
      context.handle(
        _planKeyMeta,
        planKey.isAcceptableOrUnknown(data['plan_key']!, _planKeyMeta),
      );
    }
    if (data.containsKey('week')) {
      context.handle(
        _weekMeta,
        week.isAcceptableOrUnknown(data['week']!, _weekMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('modality')) {
      context.handle(
        _modalityMeta,
        modality.isAcceptableOrUnknown(data['modality']!, _modalityMeta),
      );
    } else if (isInserting) {
      context.missing(_modalityMeta);
    }
    if (data.containsKey('actual_modality')) {
      context.handle(
        _actualModalityMeta,
        actualModality.isAcceptableOrUnknown(
          data['actual_modality']!,
          _actualModalityMeta,
        ),
      );
    }
    if (data.containsKey('ladder_step')) {
      context.handle(
        _ladderStepMeta,
        ladderStep.isAcceptableOrUnknown(data['ladder_step']!, _ladderStepMeta),
      );
    }
    if (data.containsKey('steps_json')) {
      context.handle(
        _stepsJsonMeta,
        stepsJson.isAcceptableOrUnknown(data['steps_json']!, _stepsJsonMeta),
      );
    }
    if (data.containsKey('planned_seconds')) {
      context.handle(
        _plannedSecondsMeta,
        plannedSeconds.isAcceptableOrUnknown(
          data['planned_seconds']!,
          _plannedSecondsMeta,
        ),
      );
    }
    if (data.containsKey('planned_load')) {
      context.handle(
        _plannedLoadMeta,
        plannedLoad.isAcceptableOrUnknown(
          data['planned_load']!,
          _plannedLoadMeta,
        ),
      );
    }
    if (data.containsKey('is_goal_event')) {
      context.handle(
        _isGoalEventMeta,
        isGoalEvent.isAcceptableOrUnknown(
          data['is_goal_event']!,
          _isGoalEventMeta,
        ),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    }
    if (data.containsKey('health_workout_id')) {
      context.handle(
        _healthWorkoutIdMeta,
        healthWorkoutId.isAcceptableOrUnknown(
          data['health_workout_id']!,
          _healthWorkoutIdMeta,
        ),
      );
    }
    if (data.containsKey('completion_pct')) {
      context.handle(
        _completionPctMeta,
        completionPct.isAcceptableOrUnknown(
          data['completion_pct']!,
          _completionPctMeta,
        ),
      );
    }
    if (data.containsKey('time_in_zone_pct')) {
      context.handle(
        _timeInZonePctMeta,
        timeInZonePct.isAcceptableOrUnknown(
          data['time_in_zone_pct']!,
          _timeInZonePctMeta,
        ),
      );
    }
    if (data.containsKey('above_zone_pct')) {
      context.handle(
        _aboveZonePctMeta,
        aboveZonePct.isAcceptableOrUnknown(
          data['above_zone_pct']!,
          _aboveZonePctMeta,
        ),
      );
    }
    if (data.containsKey('avg_hr')) {
      context.handle(
        _avgHrMeta,
        avgHr.isAcceptableOrUnknown(data['avg_hr']!, _avgHrMeta),
      );
    }
    if (data.containsKey('max_hr')) {
      context.handle(
        _maxHrMeta,
        maxHr.isAcceptableOrUnknown(data['max_hr']!, _maxHrMeta),
      );
    }
    if (data.containsKey('hr_drift_pct')) {
      context.handle(
        _hrDriftPctMeta,
        hrDriftPct.isAcceptableOrUnknown(
          data['hr_drift_pct']!,
          _hrDriftPctMeta,
        ),
      );
    }
    if (data.containsKey('hr_recovery1m')) {
      context.handle(
        _hrRecovery1mMeta,
        hrRecovery1m.isAcceptableOrUnknown(
          data['hr_recovery1m']!,
          _hrRecovery1mMeta,
        ),
      );
    }
    if (data.containsKey('load')) {
      context.handle(
        _loadMeta,
        load.isAcceptableOrUnknown(data['load']!, _loadMeta),
      );
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    }
    if (data.containsKey('zone_seconds_json')) {
      context.handle(
        _zoneSecondsJsonMeta,
        zoneSecondsJson.isAcceptableOrUnknown(
          data['zone_seconds_json']!,
          _zoneSecondsJsonMeta,
        ),
      );
    }
    if (data.containsKey('levels_json')) {
      context.handle(
        _levelsJsonMeta,
        levelsJson.isAcceptableOrUnknown(data['levels_json']!, _levelsJsonMeta),
      );
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('xp_earned')) {
      context.handle(
        _xpEarnedMeta,
        xpEarned.isAcceptableOrUnknown(data['xp_earned']!, _xpEarnedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CardioSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CardioSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      planKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan_key'],
      ),
      week: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}week'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      modality: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}modality'],
      )!,
      actualModality: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}actual_modality'],
      ),
      ladderStep: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ladder_step'],
      ),
      stepsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}steps_json'],
      )!,
      plannedSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}planned_seconds'],
      )!,
      plannedLoad: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}planned_load'],
      )!,
      isGoalEvent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_goal_event'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      healthWorkoutId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}health_workout_id'],
      ),
      completionPct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}completion_pct'],
      ),
      timeInZonePct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}time_in_zone_pct'],
      ),
      aboveZonePct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}above_zone_pct'],
      ),
      avgHr: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}avg_hr'],
      ),
      maxHr: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}max_hr'],
      ),
      hrDriftPct: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}hr_drift_pct'],
      ),
      hrRecovery1m: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}hr_recovery1m'],
      ),
      load: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}load'],
      ),
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      ),
      zoneSecondsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}zone_seconds_json'],
      ),
      levelsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}levels_json'],
      ),
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rating'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      xpEarned: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}xp_earned'],
      )!,
    );
  }

  @override
  $CardioSessionsTable createAlias(String alias) {
    return $CardioSessionsTable(attachedDatabase, alias);
  }
}

class CardioSession extends DataClass implements Insertable<CardioSession> {
  final int id;

  /// Plan key ("w3-d2") of the planned session this one fulfils; null for an ad-hoc session.
  final String? planKey;
  final int? week;
  final DateTime startedAt;
  final DateTime? endedAt;

  /// active | finished
  final String status;

  /// SessionType.name and CardioModality.name (planned, then what was actually used).
  final String type;
  final String modality;
  final String? actualModality;
  final int? ladderStep;

  /// The planned steps (JSON) so the session can be shown and judged later.
  final String stepsJson;
  final int plannedSeconds;
  final double plannedLoad;
  final bool isGoalEvent;

  /// phone | watch
  final String source;
  final String? healthWorkoutId;
  final double? completionPct;
  final double? timeInZonePct;
  final double? aboveZonePct;
  final double? avgHr;
  final double? maxHr;
  final double? hrDriftPct;
  final double? hrRecovery1m;
  final double? load;
  final double? distanceM;
  final String? zoneSecondsJson;

  /// Machine levels held (JSON list of {atSec, level, speed?, incline?}) for level learning.
  final String? levelsJson;

  /// easy | justRight | hard | couldntFinish
  final String? rating;
  final String notes;
  final int xpEarned;
  const CardioSession({
    required this.id,
    this.planKey,
    this.week,
    required this.startedAt,
    this.endedAt,
    required this.status,
    required this.type,
    required this.modality,
    this.actualModality,
    this.ladderStep,
    required this.stepsJson,
    required this.plannedSeconds,
    required this.plannedLoad,
    required this.isGoalEvent,
    required this.source,
    this.healthWorkoutId,
    this.completionPct,
    this.timeInZonePct,
    this.aboveZonePct,
    this.avgHr,
    this.maxHr,
    this.hrDriftPct,
    this.hrRecovery1m,
    this.load,
    this.distanceM,
    this.zoneSecondsJson,
    this.levelsJson,
    this.rating,
    required this.notes,
    required this.xpEarned,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || planKey != null) {
      map['plan_key'] = Variable<String>(planKey);
    }
    if (!nullToAbsent || week != null) {
      map['week'] = Variable<int>(week);
    }
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['status'] = Variable<String>(status);
    map['type'] = Variable<String>(type);
    map['modality'] = Variable<String>(modality);
    if (!nullToAbsent || actualModality != null) {
      map['actual_modality'] = Variable<String>(actualModality);
    }
    if (!nullToAbsent || ladderStep != null) {
      map['ladder_step'] = Variable<int>(ladderStep);
    }
    map['steps_json'] = Variable<String>(stepsJson);
    map['planned_seconds'] = Variable<int>(plannedSeconds);
    map['planned_load'] = Variable<double>(plannedLoad);
    map['is_goal_event'] = Variable<bool>(isGoalEvent);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || healthWorkoutId != null) {
      map['health_workout_id'] = Variable<String>(healthWorkoutId);
    }
    if (!nullToAbsent || completionPct != null) {
      map['completion_pct'] = Variable<double>(completionPct);
    }
    if (!nullToAbsent || timeInZonePct != null) {
      map['time_in_zone_pct'] = Variable<double>(timeInZonePct);
    }
    if (!nullToAbsent || aboveZonePct != null) {
      map['above_zone_pct'] = Variable<double>(aboveZonePct);
    }
    if (!nullToAbsent || avgHr != null) {
      map['avg_hr'] = Variable<double>(avgHr);
    }
    if (!nullToAbsent || maxHr != null) {
      map['max_hr'] = Variable<double>(maxHr);
    }
    if (!nullToAbsent || hrDriftPct != null) {
      map['hr_drift_pct'] = Variable<double>(hrDriftPct);
    }
    if (!nullToAbsent || hrRecovery1m != null) {
      map['hr_recovery1m'] = Variable<double>(hrRecovery1m);
    }
    if (!nullToAbsent || load != null) {
      map['load'] = Variable<double>(load);
    }
    if (!nullToAbsent || distanceM != null) {
      map['distance_m'] = Variable<double>(distanceM);
    }
    if (!nullToAbsent || zoneSecondsJson != null) {
      map['zone_seconds_json'] = Variable<String>(zoneSecondsJson);
    }
    if (!nullToAbsent || levelsJson != null) {
      map['levels_json'] = Variable<String>(levelsJson);
    }
    if (!nullToAbsent || rating != null) {
      map['rating'] = Variable<String>(rating);
    }
    map['notes'] = Variable<String>(notes);
    map['xp_earned'] = Variable<int>(xpEarned);
    return map;
  }

  CardioSessionsCompanion toCompanion(bool nullToAbsent) {
    return CardioSessionsCompanion(
      id: Value(id),
      planKey: planKey == null && nullToAbsent
          ? const Value.absent()
          : Value(planKey),
      week: week == null && nullToAbsent ? const Value.absent() : Value(week),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      status: Value(status),
      type: Value(type),
      modality: Value(modality),
      actualModality: actualModality == null && nullToAbsent
          ? const Value.absent()
          : Value(actualModality),
      ladderStep: ladderStep == null && nullToAbsent
          ? const Value.absent()
          : Value(ladderStep),
      stepsJson: Value(stepsJson),
      plannedSeconds: Value(plannedSeconds),
      plannedLoad: Value(plannedLoad),
      isGoalEvent: Value(isGoalEvent),
      source: Value(source),
      healthWorkoutId: healthWorkoutId == null && nullToAbsent
          ? const Value.absent()
          : Value(healthWorkoutId),
      completionPct: completionPct == null && nullToAbsent
          ? const Value.absent()
          : Value(completionPct),
      timeInZonePct: timeInZonePct == null && nullToAbsent
          ? const Value.absent()
          : Value(timeInZonePct),
      aboveZonePct: aboveZonePct == null && nullToAbsent
          ? const Value.absent()
          : Value(aboveZonePct),
      avgHr: avgHr == null && nullToAbsent
          ? const Value.absent()
          : Value(avgHr),
      maxHr: maxHr == null && nullToAbsent
          ? const Value.absent()
          : Value(maxHr),
      hrDriftPct: hrDriftPct == null && nullToAbsent
          ? const Value.absent()
          : Value(hrDriftPct),
      hrRecovery1m: hrRecovery1m == null && nullToAbsent
          ? const Value.absent()
          : Value(hrRecovery1m),
      load: load == null && nullToAbsent ? const Value.absent() : Value(load),
      distanceM: distanceM == null && nullToAbsent
          ? const Value.absent()
          : Value(distanceM),
      zoneSecondsJson: zoneSecondsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(zoneSecondsJson),
      levelsJson: levelsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(levelsJson),
      rating: rating == null && nullToAbsent
          ? const Value.absent()
          : Value(rating),
      notes: Value(notes),
      xpEarned: Value(xpEarned),
    );
  }

  factory CardioSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CardioSession(
      id: serializer.fromJson<int>(json['id']),
      planKey: serializer.fromJson<String?>(json['planKey']),
      week: serializer.fromJson<int?>(json['week']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      status: serializer.fromJson<String>(json['status']),
      type: serializer.fromJson<String>(json['type']),
      modality: serializer.fromJson<String>(json['modality']),
      actualModality: serializer.fromJson<String?>(json['actualModality']),
      ladderStep: serializer.fromJson<int?>(json['ladderStep']),
      stepsJson: serializer.fromJson<String>(json['stepsJson']),
      plannedSeconds: serializer.fromJson<int>(json['plannedSeconds']),
      plannedLoad: serializer.fromJson<double>(json['plannedLoad']),
      isGoalEvent: serializer.fromJson<bool>(json['isGoalEvent']),
      source: serializer.fromJson<String>(json['source']),
      healthWorkoutId: serializer.fromJson<String?>(json['healthWorkoutId']),
      completionPct: serializer.fromJson<double?>(json['completionPct']),
      timeInZonePct: serializer.fromJson<double?>(json['timeInZonePct']),
      aboveZonePct: serializer.fromJson<double?>(json['aboveZonePct']),
      avgHr: serializer.fromJson<double?>(json['avgHr']),
      maxHr: serializer.fromJson<double?>(json['maxHr']),
      hrDriftPct: serializer.fromJson<double?>(json['hrDriftPct']),
      hrRecovery1m: serializer.fromJson<double?>(json['hrRecovery1m']),
      load: serializer.fromJson<double?>(json['load']),
      distanceM: serializer.fromJson<double?>(json['distanceM']),
      zoneSecondsJson: serializer.fromJson<String?>(json['zoneSecondsJson']),
      levelsJson: serializer.fromJson<String?>(json['levelsJson']),
      rating: serializer.fromJson<String?>(json['rating']),
      notes: serializer.fromJson<String>(json['notes']),
      xpEarned: serializer.fromJson<int>(json['xpEarned']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'planKey': serializer.toJson<String?>(planKey),
      'week': serializer.toJson<int?>(week),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'status': serializer.toJson<String>(status),
      'type': serializer.toJson<String>(type),
      'modality': serializer.toJson<String>(modality),
      'actualModality': serializer.toJson<String?>(actualModality),
      'ladderStep': serializer.toJson<int?>(ladderStep),
      'stepsJson': serializer.toJson<String>(stepsJson),
      'plannedSeconds': serializer.toJson<int>(plannedSeconds),
      'plannedLoad': serializer.toJson<double>(plannedLoad),
      'isGoalEvent': serializer.toJson<bool>(isGoalEvent),
      'source': serializer.toJson<String>(source),
      'healthWorkoutId': serializer.toJson<String?>(healthWorkoutId),
      'completionPct': serializer.toJson<double?>(completionPct),
      'timeInZonePct': serializer.toJson<double?>(timeInZonePct),
      'aboveZonePct': serializer.toJson<double?>(aboveZonePct),
      'avgHr': serializer.toJson<double?>(avgHr),
      'maxHr': serializer.toJson<double?>(maxHr),
      'hrDriftPct': serializer.toJson<double?>(hrDriftPct),
      'hrRecovery1m': serializer.toJson<double?>(hrRecovery1m),
      'load': serializer.toJson<double?>(load),
      'distanceM': serializer.toJson<double?>(distanceM),
      'zoneSecondsJson': serializer.toJson<String?>(zoneSecondsJson),
      'levelsJson': serializer.toJson<String?>(levelsJson),
      'rating': serializer.toJson<String?>(rating),
      'notes': serializer.toJson<String>(notes),
      'xpEarned': serializer.toJson<int>(xpEarned),
    };
  }

  CardioSession copyWith({
    int? id,
    Value<String?> planKey = const Value.absent(),
    Value<int?> week = const Value.absent(),
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    String? status,
    String? type,
    String? modality,
    Value<String?> actualModality = const Value.absent(),
    Value<int?> ladderStep = const Value.absent(),
    String? stepsJson,
    int? plannedSeconds,
    double? plannedLoad,
    bool? isGoalEvent,
    String? source,
    Value<String?> healthWorkoutId = const Value.absent(),
    Value<double?> completionPct = const Value.absent(),
    Value<double?> timeInZonePct = const Value.absent(),
    Value<double?> aboveZonePct = const Value.absent(),
    Value<double?> avgHr = const Value.absent(),
    Value<double?> maxHr = const Value.absent(),
    Value<double?> hrDriftPct = const Value.absent(),
    Value<double?> hrRecovery1m = const Value.absent(),
    Value<double?> load = const Value.absent(),
    Value<double?> distanceM = const Value.absent(),
    Value<String?> zoneSecondsJson = const Value.absent(),
    Value<String?> levelsJson = const Value.absent(),
    Value<String?> rating = const Value.absent(),
    String? notes,
    int? xpEarned,
  }) => CardioSession(
    id: id ?? this.id,
    planKey: planKey.present ? planKey.value : this.planKey,
    week: week.present ? week.value : this.week,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    status: status ?? this.status,
    type: type ?? this.type,
    modality: modality ?? this.modality,
    actualModality: actualModality.present
        ? actualModality.value
        : this.actualModality,
    ladderStep: ladderStep.present ? ladderStep.value : this.ladderStep,
    stepsJson: stepsJson ?? this.stepsJson,
    plannedSeconds: plannedSeconds ?? this.plannedSeconds,
    plannedLoad: plannedLoad ?? this.plannedLoad,
    isGoalEvent: isGoalEvent ?? this.isGoalEvent,
    source: source ?? this.source,
    healthWorkoutId: healthWorkoutId.present
        ? healthWorkoutId.value
        : this.healthWorkoutId,
    completionPct: completionPct.present
        ? completionPct.value
        : this.completionPct,
    timeInZonePct: timeInZonePct.present
        ? timeInZonePct.value
        : this.timeInZonePct,
    aboveZonePct: aboveZonePct.present ? aboveZonePct.value : this.aboveZonePct,
    avgHr: avgHr.present ? avgHr.value : this.avgHr,
    maxHr: maxHr.present ? maxHr.value : this.maxHr,
    hrDriftPct: hrDriftPct.present ? hrDriftPct.value : this.hrDriftPct,
    hrRecovery1m: hrRecovery1m.present ? hrRecovery1m.value : this.hrRecovery1m,
    load: load.present ? load.value : this.load,
    distanceM: distanceM.present ? distanceM.value : this.distanceM,
    zoneSecondsJson: zoneSecondsJson.present
        ? zoneSecondsJson.value
        : this.zoneSecondsJson,
    levelsJson: levelsJson.present ? levelsJson.value : this.levelsJson,
    rating: rating.present ? rating.value : this.rating,
    notes: notes ?? this.notes,
    xpEarned: xpEarned ?? this.xpEarned,
  );
  CardioSession copyWithCompanion(CardioSessionsCompanion data) {
    return CardioSession(
      id: data.id.present ? data.id.value : this.id,
      planKey: data.planKey.present ? data.planKey.value : this.planKey,
      week: data.week.present ? data.week.value : this.week,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      status: data.status.present ? data.status.value : this.status,
      type: data.type.present ? data.type.value : this.type,
      modality: data.modality.present ? data.modality.value : this.modality,
      actualModality: data.actualModality.present
          ? data.actualModality.value
          : this.actualModality,
      ladderStep: data.ladderStep.present
          ? data.ladderStep.value
          : this.ladderStep,
      stepsJson: data.stepsJson.present ? data.stepsJson.value : this.stepsJson,
      plannedSeconds: data.plannedSeconds.present
          ? data.plannedSeconds.value
          : this.plannedSeconds,
      plannedLoad: data.plannedLoad.present
          ? data.plannedLoad.value
          : this.plannedLoad,
      isGoalEvent: data.isGoalEvent.present
          ? data.isGoalEvent.value
          : this.isGoalEvent,
      source: data.source.present ? data.source.value : this.source,
      healthWorkoutId: data.healthWorkoutId.present
          ? data.healthWorkoutId.value
          : this.healthWorkoutId,
      completionPct: data.completionPct.present
          ? data.completionPct.value
          : this.completionPct,
      timeInZonePct: data.timeInZonePct.present
          ? data.timeInZonePct.value
          : this.timeInZonePct,
      aboveZonePct: data.aboveZonePct.present
          ? data.aboveZonePct.value
          : this.aboveZonePct,
      avgHr: data.avgHr.present ? data.avgHr.value : this.avgHr,
      maxHr: data.maxHr.present ? data.maxHr.value : this.maxHr,
      hrDriftPct: data.hrDriftPct.present
          ? data.hrDriftPct.value
          : this.hrDriftPct,
      hrRecovery1m: data.hrRecovery1m.present
          ? data.hrRecovery1m.value
          : this.hrRecovery1m,
      load: data.load.present ? data.load.value : this.load,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      zoneSecondsJson: data.zoneSecondsJson.present
          ? data.zoneSecondsJson.value
          : this.zoneSecondsJson,
      levelsJson: data.levelsJson.present
          ? data.levelsJson.value
          : this.levelsJson,
      rating: data.rating.present ? data.rating.value : this.rating,
      notes: data.notes.present ? data.notes.value : this.notes,
      xpEarned: data.xpEarned.present ? data.xpEarned.value : this.xpEarned,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CardioSession(')
          ..write('id: $id, ')
          ..write('planKey: $planKey, ')
          ..write('week: $week, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('status: $status, ')
          ..write('type: $type, ')
          ..write('modality: $modality, ')
          ..write('actualModality: $actualModality, ')
          ..write('ladderStep: $ladderStep, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('plannedSeconds: $plannedSeconds, ')
          ..write('plannedLoad: $plannedLoad, ')
          ..write('isGoalEvent: $isGoalEvent, ')
          ..write('source: $source, ')
          ..write('healthWorkoutId: $healthWorkoutId, ')
          ..write('completionPct: $completionPct, ')
          ..write('timeInZonePct: $timeInZonePct, ')
          ..write('aboveZonePct: $aboveZonePct, ')
          ..write('avgHr: $avgHr, ')
          ..write('maxHr: $maxHr, ')
          ..write('hrDriftPct: $hrDriftPct, ')
          ..write('hrRecovery1m: $hrRecovery1m, ')
          ..write('load: $load, ')
          ..write('distanceM: $distanceM, ')
          ..write('zoneSecondsJson: $zoneSecondsJson, ')
          ..write('levelsJson: $levelsJson, ')
          ..write('rating: $rating, ')
          ..write('notes: $notes, ')
          ..write('xpEarned: $xpEarned')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    planKey,
    week,
    startedAt,
    endedAt,
    status,
    type,
    modality,
    actualModality,
    ladderStep,
    stepsJson,
    plannedSeconds,
    plannedLoad,
    isGoalEvent,
    source,
    healthWorkoutId,
    completionPct,
    timeInZonePct,
    aboveZonePct,
    avgHr,
    maxHr,
    hrDriftPct,
    hrRecovery1m,
    load,
    distanceM,
    zoneSecondsJson,
    levelsJson,
    rating,
    notes,
    xpEarned,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CardioSession &&
          other.id == this.id &&
          other.planKey == this.planKey &&
          other.week == this.week &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.status == this.status &&
          other.type == this.type &&
          other.modality == this.modality &&
          other.actualModality == this.actualModality &&
          other.ladderStep == this.ladderStep &&
          other.stepsJson == this.stepsJson &&
          other.plannedSeconds == this.plannedSeconds &&
          other.plannedLoad == this.plannedLoad &&
          other.isGoalEvent == this.isGoalEvent &&
          other.source == this.source &&
          other.healthWorkoutId == this.healthWorkoutId &&
          other.completionPct == this.completionPct &&
          other.timeInZonePct == this.timeInZonePct &&
          other.aboveZonePct == this.aboveZonePct &&
          other.avgHr == this.avgHr &&
          other.maxHr == this.maxHr &&
          other.hrDriftPct == this.hrDriftPct &&
          other.hrRecovery1m == this.hrRecovery1m &&
          other.load == this.load &&
          other.distanceM == this.distanceM &&
          other.zoneSecondsJson == this.zoneSecondsJson &&
          other.levelsJson == this.levelsJson &&
          other.rating == this.rating &&
          other.notes == this.notes &&
          other.xpEarned == this.xpEarned);
}

class CardioSessionsCompanion extends UpdateCompanion<CardioSession> {
  final Value<int> id;
  final Value<String?> planKey;
  final Value<int?> week;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String> status;
  final Value<String> type;
  final Value<String> modality;
  final Value<String?> actualModality;
  final Value<int?> ladderStep;
  final Value<String> stepsJson;
  final Value<int> plannedSeconds;
  final Value<double> plannedLoad;
  final Value<bool> isGoalEvent;
  final Value<String> source;
  final Value<String?> healthWorkoutId;
  final Value<double?> completionPct;
  final Value<double?> timeInZonePct;
  final Value<double?> aboveZonePct;
  final Value<double?> avgHr;
  final Value<double?> maxHr;
  final Value<double?> hrDriftPct;
  final Value<double?> hrRecovery1m;
  final Value<double?> load;
  final Value<double?> distanceM;
  final Value<String?> zoneSecondsJson;
  final Value<String?> levelsJson;
  final Value<String?> rating;
  final Value<String> notes;
  final Value<int> xpEarned;
  const CardioSessionsCompanion({
    this.id = const Value.absent(),
    this.planKey = const Value.absent(),
    this.week = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.status = const Value.absent(),
    this.type = const Value.absent(),
    this.modality = const Value.absent(),
    this.actualModality = const Value.absent(),
    this.ladderStep = const Value.absent(),
    this.stepsJson = const Value.absent(),
    this.plannedSeconds = const Value.absent(),
    this.plannedLoad = const Value.absent(),
    this.isGoalEvent = const Value.absent(),
    this.source = const Value.absent(),
    this.healthWorkoutId = const Value.absent(),
    this.completionPct = const Value.absent(),
    this.timeInZonePct = const Value.absent(),
    this.aboveZonePct = const Value.absent(),
    this.avgHr = const Value.absent(),
    this.maxHr = const Value.absent(),
    this.hrDriftPct = const Value.absent(),
    this.hrRecovery1m = const Value.absent(),
    this.load = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.zoneSecondsJson = const Value.absent(),
    this.levelsJson = const Value.absent(),
    this.rating = const Value.absent(),
    this.notes = const Value.absent(),
    this.xpEarned = const Value.absent(),
  });
  CardioSessionsCompanion.insert({
    this.id = const Value.absent(),
    this.planKey = const Value.absent(),
    this.week = const Value.absent(),
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.status = const Value.absent(),
    required String type,
    required String modality,
    this.actualModality = const Value.absent(),
    this.ladderStep = const Value.absent(),
    this.stepsJson = const Value.absent(),
    this.plannedSeconds = const Value.absent(),
    this.plannedLoad = const Value.absent(),
    this.isGoalEvent = const Value.absent(),
    this.source = const Value.absent(),
    this.healthWorkoutId = const Value.absent(),
    this.completionPct = const Value.absent(),
    this.timeInZonePct = const Value.absent(),
    this.aboveZonePct = const Value.absent(),
    this.avgHr = const Value.absent(),
    this.maxHr = const Value.absent(),
    this.hrDriftPct = const Value.absent(),
    this.hrRecovery1m = const Value.absent(),
    this.load = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.zoneSecondsJson = const Value.absent(),
    this.levelsJson = const Value.absent(),
    this.rating = const Value.absent(),
    this.notes = const Value.absent(),
    this.xpEarned = const Value.absent(),
  }) : startedAt = Value(startedAt),
       type = Value(type),
       modality = Value(modality);
  static Insertable<CardioSession> custom({
    Expression<int>? id,
    Expression<String>? planKey,
    Expression<int>? week,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? status,
    Expression<String>? type,
    Expression<String>? modality,
    Expression<String>? actualModality,
    Expression<int>? ladderStep,
    Expression<String>? stepsJson,
    Expression<int>? plannedSeconds,
    Expression<double>? plannedLoad,
    Expression<bool>? isGoalEvent,
    Expression<String>? source,
    Expression<String>? healthWorkoutId,
    Expression<double>? completionPct,
    Expression<double>? timeInZonePct,
    Expression<double>? aboveZonePct,
    Expression<double>? avgHr,
    Expression<double>? maxHr,
    Expression<double>? hrDriftPct,
    Expression<double>? hrRecovery1m,
    Expression<double>? load,
    Expression<double>? distanceM,
    Expression<String>? zoneSecondsJson,
    Expression<String>? levelsJson,
    Expression<String>? rating,
    Expression<String>? notes,
    Expression<int>? xpEarned,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (planKey != null) 'plan_key': planKey,
      if (week != null) 'week': week,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (status != null) 'status': status,
      if (type != null) 'type': type,
      if (modality != null) 'modality': modality,
      if (actualModality != null) 'actual_modality': actualModality,
      if (ladderStep != null) 'ladder_step': ladderStep,
      if (stepsJson != null) 'steps_json': stepsJson,
      if (plannedSeconds != null) 'planned_seconds': plannedSeconds,
      if (plannedLoad != null) 'planned_load': plannedLoad,
      if (isGoalEvent != null) 'is_goal_event': isGoalEvent,
      if (source != null) 'source': source,
      if (healthWorkoutId != null) 'health_workout_id': healthWorkoutId,
      if (completionPct != null) 'completion_pct': completionPct,
      if (timeInZonePct != null) 'time_in_zone_pct': timeInZonePct,
      if (aboveZonePct != null) 'above_zone_pct': aboveZonePct,
      if (avgHr != null) 'avg_hr': avgHr,
      if (maxHr != null) 'max_hr': maxHr,
      if (hrDriftPct != null) 'hr_drift_pct': hrDriftPct,
      if (hrRecovery1m != null) 'hr_recovery1m': hrRecovery1m,
      if (load != null) 'load': load,
      if (distanceM != null) 'distance_m': distanceM,
      if (zoneSecondsJson != null) 'zone_seconds_json': zoneSecondsJson,
      if (levelsJson != null) 'levels_json': levelsJson,
      if (rating != null) 'rating': rating,
      if (notes != null) 'notes': notes,
      if (xpEarned != null) 'xp_earned': xpEarned,
    });
  }

  CardioSessionsCompanion copyWith({
    Value<int>? id,
    Value<String?>? planKey,
    Value<int?>? week,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<String>? status,
    Value<String>? type,
    Value<String>? modality,
    Value<String?>? actualModality,
    Value<int?>? ladderStep,
    Value<String>? stepsJson,
    Value<int>? plannedSeconds,
    Value<double>? plannedLoad,
    Value<bool>? isGoalEvent,
    Value<String>? source,
    Value<String?>? healthWorkoutId,
    Value<double?>? completionPct,
    Value<double?>? timeInZonePct,
    Value<double?>? aboveZonePct,
    Value<double?>? avgHr,
    Value<double?>? maxHr,
    Value<double?>? hrDriftPct,
    Value<double?>? hrRecovery1m,
    Value<double?>? load,
    Value<double?>? distanceM,
    Value<String?>? zoneSecondsJson,
    Value<String?>? levelsJson,
    Value<String?>? rating,
    Value<String>? notes,
    Value<int>? xpEarned,
  }) {
    return CardioSessionsCompanion(
      id: id ?? this.id,
      planKey: planKey ?? this.planKey,
      week: week ?? this.week,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      status: status ?? this.status,
      type: type ?? this.type,
      modality: modality ?? this.modality,
      actualModality: actualModality ?? this.actualModality,
      ladderStep: ladderStep ?? this.ladderStep,
      stepsJson: stepsJson ?? this.stepsJson,
      plannedSeconds: plannedSeconds ?? this.plannedSeconds,
      plannedLoad: plannedLoad ?? this.plannedLoad,
      isGoalEvent: isGoalEvent ?? this.isGoalEvent,
      source: source ?? this.source,
      healthWorkoutId: healthWorkoutId ?? this.healthWorkoutId,
      completionPct: completionPct ?? this.completionPct,
      timeInZonePct: timeInZonePct ?? this.timeInZonePct,
      aboveZonePct: aboveZonePct ?? this.aboveZonePct,
      avgHr: avgHr ?? this.avgHr,
      maxHr: maxHr ?? this.maxHr,
      hrDriftPct: hrDriftPct ?? this.hrDriftPct,
      hrRecovery1m: hrRecovery1m ?? this.hrRecovery1m,
      load: load ?? this.load,
      distanceM: distanceM ?? this.distanceM,
      zoneSecondsJson: zoneSecondsJson ?? this.zoneSecondsJson,
      levelsJson: levelsJson ?? this.levelsJson,
      rating: rating ?? this.rating,
      notes: notes ?? this.notes,
      xpEarned: xpEarned ?? this.xpEarned,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (planKey.present) {
      map['plan_key'] = Variable<String>(planKey.value);
    }
    if (week.present) {
      map['week'] = Variable<int>(week.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (modality.present) {
      map['modality'] = Variable<String>(modality.value);
    }
    if (actualModality.present) {
      map['actual_modality'] = Variable<String>(actualModality.value);
    }
    if (ladderStep.present) {
      map['ladder_step'] = Variable<int>(ladderStep.value);
    }
    if (stepsJson.present) {
      map['steps_json'] = Variable<String>(stepsJson.value);
    }
    if (plannedSeconds.present) {
      map['planned_seconds'] = Variable<int>(plannedSeconds.value);
    }
    if (plannedLoad.present) {
      map['planned_load'] = Variable<double>(plannedLoad.value);
    }
    if (isGoalEvent.present) {
      map['is_goal_event'] = Variable<bool>(isGoalEvent.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (healthWorkoutId.present) {
      map['health_workout_id'] = Variable<String>(healthWorkoutId.value);
    }
    if (completionPct.present) {
      map['completion_pct'] = Variable<double>(completionPct.value);
    }
    if (timeInZonePct.present) {
      map['time_in_zone_pct'] = Variable<double>(timeInZonePct.value);
    }
    if (aboveZonePct.present) {
      map['above_zone_pct'] = Variable<double>(aboveZonePct.value);
    }
    if (avgHr.present) {
      map['avg_hr'] = Variable<double>(avgHr.value);
    }
    if (maxHr.present) {
      map['max_hr'] = Variable<double>(maxHr.value);
    }
    if (hrDriftPct.present) {
      map['hr_drift_pct'] = Variable<double>(hrDriftPct.value);
    }
    if (hrRecovery1m.present) {
      map['hr_recovery1m'] = Variable<double>(hrRecovery1m.value);
    }
    if (load.present) {
      map['load'] = Variable<double>(load.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (zoneSecondsJson.present) {
      map['zone_seconds_json'] = Variable<String>(zoneSecondsJson.value);
    }
    if (levelsJson.present) {
      map['levels_json'] = Variable<String>(levelsJson.value);
    }
    if (rating.present) {
      map['rating'] = Variable<String>(rating.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (xpEarned.present) {
      map['xp_earned'] = Variable<int>(xpEarned.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CardioSessionsCompanion(')
          ..write('id: $id, ')
          ..write('planKey: $planKey, ')
          ..write('week: $week, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('status: $status, ')
          ..write('type: $type, ')
          ..write('modality: $modality, ')
          ..write('actualModality: $actualModality, ')
          ..write('ladderStep: $ladderStep, ')
          ..write('stepsJson: $stepsJson, ')
          ..write('plannedSeconds: $plannedSeconds, ')
          ..write('plannedLoad: $plannedLoad, ')
          ..write('isGoalEvent: $isGoalEvent, ')
          ..write('source: $source, ')
          ..write('healthWorkoutId: $healthWorkoutId, ')
          ..write('completionPct: $completionPct, ')
          ..write('timeInZonePct: $timeInZonePct, ')
          ..write('aboveZonePct: $aboveZonePct, ')
          ..write('avgHr: $avgHr, ')
          ..write('maxHr: $maxHr, ')
          ..write('hrDriftPct: $hrDriftPct, ')
          ..write('hrRecovery1m: $hrRecovery1m, ')
          ..write('load: $load, ')
          ..write('distanceM: $distanceM, ')
          ..write('zoneSecondsJson: $zoneSecondsJson, ')
          ..write('levelsJson: $levelsJson, ')
          ..write('rating: $rating, ')
          ..write('notes: $notes, ')
          ..write('xpEarned: $xpEarned')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ExercisesTable exercises = $ExercisesTable(this);
  late final $RoutinesTable routines = $RoutinesTable(this);
  late final $RoutineExercisesTable routineExercises = $RoutineExercisesTable(
    this,
  );
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $SessionExercisesTable sessionExercises = $SessionExercisesTable(
    this,
  );
  late final $WorkoutSetsTable workoutSets = $WorkoutSetsTable(this);
  late final $DailyMetricsTable dailyMetrics = $DailyMetricsTable(this);
  late final $BodyWeightsTable bodyWeights = $BodyWeightsTable(this);
  late final $EgoFreezesTable egoFreezes = $EgoFreezesTable(this);
  late final $XpEventsTable xpEvents = $XpEventsTable(this);
  late final $AchievementsUnlockedTable achievementsUnlocked =
      $AchievementsUnlockedTable(this);
  late final $QuestsTable quests = $QuestsTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $MediaMatchesTable mediaMatches = $MediaMatchesTable(this);
  late final $PinnedVideosTable pinnedVideos = $PinnedVideosTable(this);
  late final $EdbV2MapsTable edbV2Maps = $EdbV2MapsTable(this);
  late final $CardioSessionsTable cardioSessions = $CardioSessionsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    exercises,
    routines,
    routineExercises,
    sessions,
    sessionExercises,
    workoutSets,
    dailyMetrics,
    bodyWeights,
    egoFreezes,
    xpEvents,
    achievementsUnlocked,
    quests,
    appSettings,
    mediaMatches,
    pinnedVideos,
    edbV2Maps,
    cardioSessions,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'routines',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('routine_exercises', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('session_exercises', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'session_exercises',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('workout_sets', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ExercisesTableCreateCompanionBuilder =
    ExercisesCompanion Function({
      required String id,
      required String name,
      Value<String> primaryMuscles,
      Value<String> secondaryMuscles,
      Value<String?> equipment,
      Value<String?> level,
      Value<String?> mechanic,
      Value<String?> category,
      Value<String> instructions,
      Value<String> images,
      Value<bool> isCustom,
      Value<bool> isFavorite,
      Value<String?> notes,
      Value<String> extraImages,
      Value<String?> source,
      Value<String?> credit,
      Value<String?> edbV1Id,
      Value<int> rowid,
    });
typedef $$ExercisesTableUpdateCompanionBuilder =
    ExercisesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> primaryMuscles,
      Value<String> secondaryMuscles,
      Value<String?> equipment,
      Value<String?> level,
      Value<String?> mechanic,
      Value<String?> category,
      Value<String> instructions,
      Value<String> images,
      Value<bool> isCustom,
      Value<bool> isFavorite,
      Value<String?> notes,
      Value<String> extraImages,
      Value<String?> source,
      Value<String?> credit,
      Value<String?> edbV1Id,
      Value<int> rowid,
    });

final class $$ExercisesTableReferences
    extends BaseReferences<_$AppDatabase, $ExercisesTable, Exercise> {
  $$ExercisesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RoutineExercisesTable, List<RoutineExercise>>
  _routineExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.routineExercises,
    aliasName: 'exercises__id__routine_exercises__exercise_id',
  );

  $$RoutineExercisesTableProcessedTableManager get routineExercisesRefs {
    final manager = $$RoutineExercisesTableTableManager(
      $_db,
      $_db.routineExercises,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _routineExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SessionExercisesTable, List<SessionExercise>>
  _sessionExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.sessionExercises,
    aliasName: 'exercises__id__session_exercises__exercise_id',
  );

  $$SessionExercisesTableProcessedTableManager get sessionExercisesRefs {
    final manager = $$SessionExercisesTableTableManager(
      $_db,
      $_db.sessionExercises,
    ).filter((f) => f.exerciseId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _sessionExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get primaryMuscles => $composableBuilder(
    column: $table.primaryMuscles,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get secondaryMuscles => $composableBuilder(
    column: $table.secondaryMuscles,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipment => $composableBuilder(
    column: $table.equipment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mechanic => $composableBuilder(
    column: $table.mechanic,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get images => $composableBuilder(
    column: $table.images,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCustom => $composableBuilder(
    column: $table.isCustom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extraImages => $composableBuilder(
    column: $table.extraImages,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get credit => $composableBuilder(
    column: $table.credit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get edbV1Id => $composableBuilder(
    column: $table.edbV1Id,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> routineExercisesRefs(
    Expression<bool> Function($$RoutineExercisesTableFilterComposer f) f,
  ) {
    final $$RoutineExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableFilterComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> sessionExercisesRefs(
    Expression<bool> Function($$SessionExercisesTableFilterComposer f) f,
  ) {
    final $$SessionExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sessionExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionExercisesTableFilterComposer(
            $db: $db,
            $table: $db.sessionExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get primaryMuscles => $composableBuilder(
    column: $table.primaryMuscles,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get secondaryMuscles => $composableBuilder(
    column: $table.secondaryMuscles,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipment => $composableBuilder(
    column: $table.equipment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mechanic => $composableBuilder(
    column: $table.mechanic,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get images => $composableBuilder(
    column: $table.images,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCustom => $composableBuilder(
    column: $table.isCustom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extraImages => $composableBuilder(
    column: $table.extraImages,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get credit => $composableBuilder(
    column: $table.credit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get edbV1Id => $composableBuilder(
    column: $table.edbV1Id,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ExercisesTable> {
  $$ExercisesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get primaryMuscles => $composableBuilder(
    column: $table.primaryMuscles,
    builder: (column) => column,
  );

  GeneratedColumn<String> get secondaryMuscles => $composableBuilder(
    column: $table.secondaryMuscles,
    builder: (column) => column,
  );

  GeneratedColumn<String> get equipment =>
      $composableBuilder(column: $table.equipment, builder: (column) => column);

  GeneratedColumn<String> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<String> get mechanic =>
      $composableBuilder(column: $table.mechanic, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get instructions => $composableBuilder(
    column: $table.instructions,
    builder: (column) => column,
  );

  GeneratedColumn<String> get images =>
      $composableBuilder(column: $table.images, builder: (column) => column);

  GeneratedColumn<bool> get isCustom =>
      $composableBuilder(column: $table.isCustom, builder: (column) => column);

  GeneratedColumn<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get extraImages => $composableBuilder(
    column: $table.extraImages,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get credit =>
      $composableBuilder(column: $table.credit, builder: (column) => column);

  GeneratedColumn<String> get edbV1Id =>
      $composableBuilder(column: $table.edbV1Id, builder: (column) => column);

  Expression<T> routineExercisesRefs<T extends Object>(
    Expression<T> Function($$RoutineExercisesTableAnnotationComposer a) f,
  ) {
    final $$RoutineExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> sessionExercisesRefs<T extends Object>(
    Expression<T> Function($$SessionExercisesTableAnnotationComposer a) f,
  ) {
    final $$SessionExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sessionExercises,
      getReferencedColumn: (t) => t.exerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ExercisesTable,
          Exercise,
          $$ExercisesTableFilterComposer,
          $$ExercisesTableOrderingComposer,
          $$ExercisesTableAnnotationComposer,
          $$ExercisesTableCreateCompanionBuilder,
          $$ExercisesTableUpdateCompanionBuilder,
          (Exercise, $$ExercisesTableReferences),
          Exercise,
          PrefetchHooks Function({
            bool routineExercisesRefs,
            bool sessionExercisesRefs,
          })
        > {
  $$ExercisesTableTableManager(_$AppDatabase db, $ExercisesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> primaryMuscles = const Value.absent(),
                Value<String> secondaryMuscles = const Value.absent(),
                Value<String?> equipment = const Value.absent(),
                Value<String?> level = const Value.absent(),
                Value<String?> mechanic = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<String> instructions = const Value.absent(),
                Value<String> images = const Value.absent(),
                Value<bool> isCustom = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> extraImages = const Value.absent(),
                Value<String?> source = const Value.absent(),
                Value<String?> credit = const Value.absent(),
                Value<String?> edbV1Id = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExercisesCompanion(
                id: id,
                name: name,
                primaryMuscles: primaryMuscles,
                secondaryMuscles: secondaryMuscles,
                equipment: equipment,
                level: level,
                mechanic: mechanic,
                category: category,
                instructions: instructions,
                images: images,
                isCustom: isCustom,
                isFavorite: isFavorite,
                notes: notes,
                extraImages: extraImages,
                source: source,
                credit: credit,
                edbV1Id: edbV1Id,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> primaryMuscles = const Value.absent(),
                Value<String> secondaryMuscles = const Value.absent(),
                Value<String?> equipment = const Value.absent(),
                Value<String?> level = const Value.absent(),
                Value<String?> mechanic = const Value.absent(),
                Value<String?> category = const Value.absent(),
                Value<String> instructions = const Value.absent(),
                Value<String> images = const Value.absent(),
                Value<bool> isCustom = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<String> extraImages = const Value.absent(),
                Value<String?> source = const Value.absent(),
                Value<String?> credit = const Value.absent(),
                Value<String?> edbV1Id = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExercisesCompanion.insert(
                id: id,
                name: name,
                primaryMuscles: primaryMuscles,
                secondaryMuscles: secondaryMuscles,
                equipment: equipment,
                level: level,
                mechanic: mechanic,
                category: category,
                instructions: instructions,
                images: images,
                isCustom: isCustom,
                isFavorite: isFavorite,
                notes: notes,
                extraImages: extraImages,
                source: source,
                credit: credit,
                edbV1Id: edbV1Id,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ExercisesTable, Exercise>(table),
                  $$ExercisesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({routineExercisesRefs = false, sessionExercisesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (routineExercisesRefs) db.routineExercises,
                    if (sessionExercisesRefs) db.sessionExercises,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (routineExercisesRefs)
                        await $_getPrefetchedData<
                          Exercise,
                          $ExercisesTable,
                          RoutineExercise
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._routineExercisesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).routineExercisesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.exerciseId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (sessionExercisesRefs)
                        await $_getPrefetchedData<
                          Exercise,
                          $ExercisesTable,
                          SessionExercise
                        >(
                          currentTable: table,
                          referencedTable: $$ExercisesTableReferences
                              ._sessionExercisesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).sessionExercisesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.exerciseId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ExercisesTable,
      Exercise,
      $$ExercisesTableFilterComposer,
      $$ExercisesTableOrderingComposer,
      $$ExercisesTableAnnotationComposer,
      $$ExercisesTableCreateCompanionBuilder,
      $$ExercisesTableUpdateCompanionBuilder,
      (Exercise, $$ExercisesTableReferences),
      Exercise,
      PrefetchHooks Function({
        bool routineExercisesRefs,
        bool sessionExercisesRefs,
      })
    >;
typedef $$RoutinesTableCreateCompanionBuilder =
    RoutinesCompanion Function({
      Value<int> id,
      required String name,
      Value<int> position,
      required DateTime createdAt,
      Value<String?> programDay,
    });
typedef $$RoutinesTableUpdateCompanionBuilder =
    RoutinesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> position,
      Value<DateTime> createdAt,
      Value<String?> programDay,
    });

final class $$RoutinesTableReferences
    extends BaseReferences<_$AppDatabase, $RoutinesTable, Routine> {
  $$RoutinesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RoutineExercisesTable, List<RoutineExercise>>
  _routineExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.routineExercises,
    aliasName: 'routines__id__routine_exercises__routine_id',
  );

  $$RoutineExercisesTableProcessedTableManager get routineExercisesRefs {
    final manager = $$RoutineExercisesTableTableManager(
      $_db,
      $_db.routineExercises,
    ).filter((f) => f.routineId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _routineExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RoutinesTableFilterComposer
    extends Composer<_$AppDatabase, $RoutinesTable> {
  $$RoutinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get programDay => $composableBuilder(
    column: $table.programDay,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> routineExercisesRefs(
    Expression<bool> Function($$RoutineExercisesTableFilterComposer f) f,
  ) {
    final $$RoutineExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.routineId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableFilterComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutinesTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutinesTable> {
  $$RoutinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get programDay => $composableBuilder(
    column: $table.programDay,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RoutinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutinesTable> {
  $$RoutinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get programDay => $composableBuilder(
    column: $table.programDay,
    builder: (column) => column,
  );

  Expression<T> routineExercisesRefs<T extends Object>(
    Expression<T> Function($$RoutineExercisesTableAnnotationComposer a) f,
  ) {
    final $$RoutineExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.routineExercises,
      getReferencedColumn: (t) => t.routineId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutineExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.routineExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RoutinesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutinesTable,
          Routine,
          $$RoutinesTableFilterComposer,
          $$RoutinesTableOrderingComposer,
          $$RoutinesTableAnnotationComposer,
          $$RoutinesTableCreateCompanionBuilder,
          $$RoutinesTableUpdateCompanionBuilder,
          (Routine, $$RoutinesTableReferences),
          Routine,
          PrefetchHooks Function({bool routineExercisesRefs})
        > {
  $$RoutinesTableTableManager(_$AppDatabase db, $RoutinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> programDay = const Value.absent(),
              }) => RoutinesCompanion(
                id: id,
                name: name,
                position: position,
                createdAt: createdAt,
                programDay: programDay,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int> position = const Value.absent(),
                required DateTime createdAt,
                Value<String?> programDay = const Value.absent(),
              }) => RoutinesCompanion.insert(
                id: id,
                name: name,
                position: position,
                createdAt: createdAt,
                programDay: programDay,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutinesTable, Routine>(table),
                  $$RoutinesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({routineExercisesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (routineExercisesRefs) db.routineExercises,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (routineExercisesRefs)
                    await $_getPrefetchedData<
                      Routine,
                      $RoutinesTable,
                      RoutineExercise
                    >(
                      currentTable: table,
                      referencedTable: $$RoutinesTableReferences
                          ._routineExercisesRefsTable(db),
                      managerFromTypedResult: (p0) => $$RoutinesTableReferences(
                        db,
                        table,
                        p0,
                      ).routineExercisesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.routineId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$RoutinesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutinesTable,
      Routine,
      $$RoutinesTableFilterComposer,
      $$RoutinesTableOrderingComposer,
      $$RoutinesTableAnnotationComposer,
      $$RoutinesTableCreateCompanionBuilder,
      $$RoutinesTableUpdateCompanionBuilder,
      (Routine, $$RoutinesTableReferences),
      Routine,
      PrefetchHooks Function({bool routineExercisesRefs})
    >;
typedef $$RoutineExercisesTableCreateCompanionBuilder =
    RoutineExercisesCompanion Function({
      Value<int> id,
      required int routineId,
      required String exerciseId,
      required int position,
      required int repMin,
      required int repMax,
      required int targetSets,
      required int restSeconds,
      Value<int> targetRir,
      Value<String?> programSlots,
      Value<String?> programRelation,
      Value<String?> programExercise,
      Value<String?> displayName,
      Value<int?> overrideRepMin,
      Value<int?> overrideRepMax,
      Value<int?> supersetGroup,
    });
typedef $$RoutineExercisesTableUpdateCompanionBuilder =
    RoutineExercisesCompanion Function({
      Value<int> id,
      Value<int> routineId,
      Value<String> exerciseId,
      Value<int> position,
      Value<int> repMin,
      Value<int> repMax,
      Value<int> targetSets,
      Value<int> restSeconds,
      Value<int> targetRir,
      Value<String?> programSlots,
      Value<String?> programRelation,
      Value<String?> programExercise,
      Value<String?> displayName,
      Value<int?> overrideRepMin,
      Value<int?> overrideRepMax,
      Value<int?> supersetGroup,
    });

final class $$RoutineExercisesTableReferences
    extends
        BaseReferences<_$AppDatabase, $RoutineExercisesTable, RoutineExercise> {
  $$RoutineExercisesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RoutinesTable _routineIdTable(_$AppDatabase db) =>
      db.routines.createAlias('routine_exercises__routine_id__routines__id');

  $$RoutinesTableProcessedTableManager get routineId {
    final $_column = $_itemColumn<int>('routine_id')!;

    final manager = $$RoutinesTableTableManager(
      $_db,
      $_db.routines,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_routineIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('routine_exercises__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RoutineExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $RoutineExercisesTable> {
  $$RoutineExercisesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repMin => $composableBuilder(
    column: $table.repMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repMax => $composableBuilder(
    column: $table.repMax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetSets => $composableBuilder(
    column: $table.targetSets,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetRir => $composableBuilder(
    column: $table.targetRir,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get programSlots => $composableBuilder(
    column: $table.programSlots,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get programRelation => $composableBuilder(
    column: $table.programRelation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get programExercise => $composableBuilder(
    column: $table.programExercise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get overrideRepMin => $composableBuilder(
    column: $table.overrideRepMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get overrideRepMax => $composableBuilder(
    column: $table.overrideRepMax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get supersetGroup => $composableBuilder(
    column: $table.supersetGroup,
    builder: (column) => ColumnFilters(column),
  );

  $$RoutinesTableFilterComposer get routineId {
    final $$RoutinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableFilterComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutineExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $RoutineExercisesTable> {
  $$RoutineExercisesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repMin => $composableBuilder(
    column: $table.repMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repMax => $composableBuilder(
    column: $table.repMax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetSets => $composableBuilder(
    column: $table.targetSets,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetRir => $composableBuilder(
    column: $table.targetRir,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get programSlots => $composableBuilder(
    column: $table.programSlots,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get programRelation => $composableBuilder(
    column: $table.programRelation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get programExercise => $composableBuilder(
    column: $table.programExercise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get overrideRepMin => $composableBuilder(
    column: $table.overrideRepMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get overrideRepMax => $composableBuilder(
    column: $table.overrideRepMax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get supersetGroup => $composableBuilder(
    column: $table.supersetGroup,
    builder: (column) => ColumnOrderings(column),
  );

  $$RoutinesTableOrderingComposer get routineId {
    final $$RoutinesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableOrderingComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutineExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RoutineExercisesTable> {
  $$RoutineExercisesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get repMin =>
      $composableBuilder(column: $table.repMin, builder: (column) => column);

  GeneratedColumn<int> get repMax =>
      $composableBuilder(column: $table.repMax, builder: (column) => column);

  GeneratedColumn<int> get targetSets => $composableBuilder(
    column: $table.targetSets,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetRir =>
      $composableBuilder(column: $table.targetRir, builder: (column) => column);

  GeneratedColumn<String> get programSlots => $composableBuilder(
    column: $table.programSlots,
    builder: (column) => column,
  );

  GeneratedColumn<String> get programRelation => $composableBuilder(
    column: $table.programRelation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get programExercise => $composableBuilder(
    column: $table.programExercise,
    builder: (column) => column,
  );

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get overrideRepMin => $composableBuilder(
    column: $table.overrideRepMin,
    builder: (column) => column,
  );

  GeneratedColumn<int> get overrideRepMax => $composableBuilder(
    column: $table.overrideRepMax,
    builder: (column) => column,
  );

  GeneratedColumn<int> get supersetGroup => $composableBuilder(
    column: $table.supersetGroup,
    builder: (column) => column,
  );

  $$RoutinesTableAnnotationComposer get routineId {
    final $$RoutinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.routineId,
      referencedTable: $db.routines,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RoutinesTableAnnotationComposer(
            $db: $db,
            $table: $db.routines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RoutineExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RoutineExercisesTable,
          RoutineExercise,
          $$RoutineExercisesTableFilterComposer,
          $$RoutineExercisesTableOrderingComposer,
          $$RoutineExercisesTableAnnotationComposer,
          $$RoutineExercisesTableCreateCompanionBuilder,
          $$RoutineExercisesTableUpdateCompanionBuilder,
          (RoutineExercise, $$RoutineExercisesTableReferences),
          RoutineExercise,
          PrefetchHooks Function({bool routineId, bool exerciseId})
        > {
  $$RoutineExercisesTableTableManager(
    _$AppDatabase db,
    $RoutineExercisesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RoutineExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RoutineExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RoutineExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> routineId = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> repMin = const Value.absent(),
                Value<int> repMax = const Value.absent(),
                Value<int> targetSets = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<int> targetRir = const Value.absent(),
                Value<String?> programSlots = const Value.absent(),
                Value<String?> programRelation = const Value.absent(),
                Value<String?> programExercise = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<int?> overrideRepMin = const Value.absent(),
                Value<int?> overrideRepMax = const Value.absent(),
                Value<int?> supersetGroup = const Value.absent(),
              }) => RoutineExercisesCompanion(
                id: id,
                routineId: routineId,
                exerciseId: exerciseId,
                position: position,
                repMin: repMin,
                repMax: repMax,
                targetSets: targetSets,
                restSeconds: restSeconds,
                targetRir: targetRir,
                programSlots: programSlots,
                programRelation: programRelation,
                programExercise: programExercise,
                displayName: displayName,
                overrideRepMin: overrideRepMin,
                overrideRepMax: overrideRepMax,
                supersetGroup: supersetGroup,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int routineId,
                required String exerciseId,
                required int position,
                required int repMin,
                required int repMax,
                required int targetSets,
                required int restSeconds,
                Value<int> targetRir = const Value.absent(),
                Value<String?> programSlots = const Value.absent(),
                Value<String?> programRelation = const Value.absent(),
                Value<String?> programExercise = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<int?> overrideRepMin = const Value.absent(),
                Value<int?> overrideRepMax = const Value.absent(),
                Value<int?> supersetGroup = const Value.absent(),
              }) => RoutineExercisesCompanion.insert(
                id: id,
                routineId: routineId,
                exerciseId: exerciseId,
                position: position,
                repMin: repMin,
                repMax: repMax,
                targetSets: targetSets,
                restSeconds: restSeconds,
                targetRir: targetRir,
                programSlots: programSlots,
                programRelation: programRelation,
                programExercise: programExercise,
                displayName: displayName,
                overrideRepMin: overrideRepMin,
                overrideRepMax: overrideRepMax,
                supersetGroup: supersetGroup,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RoutineExercisesTable, RoutineExercise>(table),
                  $$RoutineExercisesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({routineId = false, exerciseId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (routineId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.routineId,
                                referencedTable:
                                    $$RoutineExercisesTableReferences
                                        ._routineIdTable(db),
                                referencedColumn:
                                    $$RoutineExercisesTableReferences
                                        ._routineIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (exerciseId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.exerciseId,
                                referencedTable:
                                    $$RoutineExercisesTableReferences
                                        ._exerciseIdTable(db),
                                referencedColumn:
                                    $$RoutineExercisesTableReferences
                                        ._exerciseIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RoutineExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RoutineExercisesTable,
      RoutineExercise,
      $$RoutineExercisesTableFilterComposer,
      $$RoutineExercisesTableOrderingComposer,
      $$RoutineExercisesTableAnnotationComposer,
      $$RoutineExercisesTableCreateCompanionBuilder,
      $$RoutineExercisesTableUpdateCompanionBuilder,
      (RoutineExercise, $$RoutineExercisesTableReferences),
      RoutineExercise,
      PrefetchHooks Function({bool routineId, bool exerciseId})
    >;
typedef $$SessionsTableCreateCompanionBuilder =
    SessionsCompanion Function({
      Value<int> id,
      Value<int?> routineId,
      required String name,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      Value<String> notes,
      Value<String> status,
      Value<int?> readinessScore,
      Value<String?> readinessBand,
      Value<bool> healthSynced,
      Value<int> xpEarned,
      Value<String> source,
      Value<String?> externalId,
    });
typedef $$SessionsTableUpdateCompanionBuilder =
    SessionsCompanion Function({
      Value<int> id,
      Value<int?> routineId,
      Value<String> name,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<String> notes,
      Value<String> status,
      Value<int?> readinessScore,
      Value<String?> readinessBand,
      Value<bool> healthSynced,
      Value<int> xpEarned,
      Value<String> source,
      Value<String?> externalId,
    });

final class $$SessionsTableReferences
    extends BaseReferences<_$AppDatabase, $SessionsTable, Session> {
  $$SessionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$SessionExercisesTable, List<SessionExercise>>
  _sessionExercisesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.sessionExercises,
    aliasName: 'sessions__id__session_exercises__session_id',
  );

  $$SessionExercisesTableProcessedTableManager get sessionExercisesRefs {
    final manager = $$SessionExercisesTableTableManager(
      $_db,
      $_db.sessionExercises,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _sessionExercisesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get routineId => $composableBuilder(
    column: $table.routineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readinessScore => $composableBuilder(
    column: $table.readinessScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get readinessBand => $composableBuilder(
    column: $table.readinessBand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get healthSynced => $composableBuilder(
    column: $table.healthSynced,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get xpEarned => $composableBuilder(
    column: $table.xpEarned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> sessionExercisesRefs(
    Expression<bool> Function($$SessionExercisesTableFilterComposer f) f,
  ) {
    final $$SessionExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sessionExercises,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionExercisesTableFilterComposer(
            $db: $db,
            $table: $db.sessionExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get routineId => $composableBuilder(
    column: $table.routineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readinessScore => $composableBuilder(
    column: $table.readinessScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get readinessBand => $composableBuilder(
    column: $table.readinessBand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get healthSynced => $composableBuilder(
    column: $table.healthSynced,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get xpEarned => $composableBuilder(
    column: $table.xpEarned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get routineId =>
      $composableBuilder(column: $table.routineId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get readinessScore => $composableBuilder(
    column: $table.readinessScore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get readinessBand => $composableBuilder(
    column: $table.readinessBand,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get healthSynced => $composableBuilder(
    column: $table.healthSynced,
    builder: (column) => column,
  );

  GeneratedColumn<int> get xpEarned =>
      $composableBuilder(column: $table.xpEarned, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => column,
  );

  Expression<T> sessionExercisesRefs<T extends Object>(
    Expression<T> Function($$SessionExercisesTableAnnotationComposer a) f,
  ) {
    final $$SessionExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.sessionExercises,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionsTable,
          Session,
          $$SessionsTableFilterComposer,
          $$SessionsTableOrderingComposer,
          $$SessionsTableAnnotationComposer,
          $$SessionsTableCreateCompanionBuilder,
          $$SessionsTableUpdateCompanionBuilder,
          (Session, $$SessionsTableReferences),
          Session,
          PrefetchHooks Function({bool sessionExercisesRefs})
        > {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> routineId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> readinessScore = const Value.absent(),
                Value<String?> readinessBand = const Value.absent(),
                Value<bool> healthSynced = const Value.absent(),
                Value<int> xpEarned = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> externalId = const Value.absent(),
              }) => SessionsCompanion(
                id: id,
                routineId: routineId,
                name: name,
                startedAt: startedAt,
                endedAt: endedAt,
                notes: notes,
                status: status,
                readinessScore: readinessScore,
                readinessBand: readinessBand,
                healthSynced: healthSynced,
                xpEarned: xpEarned,
                source: source,
                externalId: externalId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> routineId = const Value.absent(),
                required String name,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int?> readinessScore = const Value.absent(),
                Value<String?> readinessBand = const Value.absent(),
                Value<bool> healthSynced = const Value.absent(),
                Value<int> xpEarned = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> externalId = const Value.absent(),
              }) => SessionsCompanion.insert(
                id: id,
                routineId: routineId,
                name: name,
                startedAt: startedAt,
                endedAt: endedAt,
                notes: notes,
                status: status,
                readinessScore: readinessScore,
                readinessBand: readinessBand,
                healthSynced: healthSynced,
                xpEarned: xpEarned,
                source: source,
                externalId: externalId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionsTable, Session>(table),
                  $$SessionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({sessionExercisesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (sessionExercisesRefs) db.sessionExercises,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (sessionExercisesRefs)
                    await $_getPrefetchedData<
                      Session,
                      $SessionsTable,
                      SessionExercise
                    >(
                      currentTable: table,
                      referencedTable: $$SessionsTableReferences
                          ._sessionExercisesRefsTable(db),
                      managerFromTypedResult: (p0) => $$SessionsTableReferences(
                        db,
                        table,
                        p0,
                      ).sessionExercisesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.sessionId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$SessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionsTable,
      Session,
      $$SessionsTableFilterComposer,
      $$SessionsTableOrderingComposer,
      $$SessionsTableAnnotationComposer,
      $$SessionsTableCreateCompanionBuilder,
      $$SessionsTableUpdateCompanionBuilder,
      (Session, $$SessionsTableReferences),
      Session,
      PrefetchHooks Function({bool sessionExercisesRefs})
    >;
typedef $$SessionExercisesTableCreateCompanionBuilder =
    SessionExercisesCompanion Function({
      Value<int> id,
      required int sessionId,
      required String exerciseId,
      required int position,
      Value<String> notes,
      required int repMin,
      required int repMax,
      required int targetSets,
      required int restSeconds,
      Value<int> targetRir,
      Value<String> suggestionKind,
      Value<double?> suggestedWeight,
      Value<int?> suggestedReps,
      Value<int?> suggestedSets,
      Value<String?> suggestionJson,
      Value<String?> programSlots,
      Value<int?> programWeek,
      Value<String?> displayName,
      Value<bool> restEnabled,
      Value<int?> supersetGroup,
      Value<int?> routineExerciseId,
      Value<bool> targetsEdited,
    });
typedef $$SessionExercisesTableUpdateCompanionBuilder =
    SessionExercisesCompanion Function({
      Value<int> id,
      Value<int> sessionId,
      Value<String> exerciseId,
      Value<int> position,
      Value<String> notes,
      Value<int> repMin,
      Value<int> repMax,
      Value<int> targetSets,
      Value<int> restSeconds,
      Value<int> targetRir,
      Value<String> suggestionKind,
      Value<double?> suggestedWeight,
      Value<int?> suggestedReps,
      Value<int?> suggestedSets,
      Value<String?> suggestionJson,
      Value<String?> programSlots,
      Value<int?> programWeek,
      Value<String?> displayName,
      Value<bool> restEnabled,
      Value<int?> supersetGroup,
      Value<int?> routineExerciseId,
      Value<bool> targetsEdited,
    });

final class $$SessionExercisesTableReferences
    extends
        BaseReferences<_$AppDatabase, $SessionExercisesTable, SessionExercise> {
  $$SessionExercisesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SessionsTable _sessionIdTable(_$AppDatabase db) =>
      db.sessions.createAlias('session_exercises__session_id__sessions__id');

  $$SessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$SessionsTableTableManager(
      $_db,
      $_db.sessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ExercisesTable _exerciseIdTable(_$AppDatabase db) =>
      db.exercises.createAlias('session_exercises__exercise_id__exercises__id');

  $$ExercisesTableProcessedTableManager get exerciseId {
    final $_column = $_itemColumn<String>('exercise_id')!;

    final manager = $$ExercisesTableTableManager(
      $_db,
      $_db.exercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_exerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$WorkoutSetsTable, List<WorkoutSet>>
  _workoutSetsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.workoutSets,
    aliasName: 'session_exercises__id__workout_sets__session_exercise_id',
  );

  $$WorkoutSetsTableProcessedTableManager get workoutSetsRefs {
    final manager = $$WorkoutSetsTableTableManager(
      $_db,
      $_db.workoutSets,
    ).filter((f) => f.sessionExerciseId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_workoutSetsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SessionExercisesTableFilterComposer
    extends Composer<_$AppDatabase, $SessionExercisesTable> {
  $$SessionExercisesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repMin => $composableBuilder(
    column: $table.repMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repMax => $composableBuilder(
    column: $table.repMax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetSets => $composableBuilder(
    column: $table.targetSets,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetRir => $composableBuilder(
    column: $table.targetRir,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get suggestionKind => $composableBuilder(
    column: $table.suggestionKind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get suggestedWeight => $composableBuilder(
    column: $table.suggestedWeight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get suggestedReps => $composableBuilder(
    column: $table.suggestedReps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get suggestedSets => $composableBuilder(
    column: $table.suggestedSets,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get suggestionJson => $composableBuilder(
    column: $table.suggestionJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get programSlots => $composableBuilder(
    column: $table.programSlots,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get programWeek => $composableBuilder(
    column: $table.programWeek,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get restEnabled => $composableBuilder(
    column: $table.restEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get supersetGroup => $composableBuilder(
    column: $table.supersetGroup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get routineExerciseId => $composableBuilder(
    column: $table.routineExerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get targetsEdited => $composableBuilder(
    column: $table.targetsEdited,
    builder: (column) => ColumnFilters(column),
  );

  $$SessionsTableFilterComposer get sessionId {
    final $$SessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableFilterComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableFilterComposer get exerciseId {
    final $$ExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableFilterComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> workoutSetsRefs(
    Expression<bool> Function($$WorkoutSetsTableFilterComposer f) f,
  ) {
    final $$WorkoutSetsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutSets,
      getReferencedColumn: (t) => t.sessionExerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutSetsTableFilterComposer(
            $db: $db,
            $table: $db.workoutSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionExercisesTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionExercisesTable> {
  $$SessionExercisesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repMin => $composableBuilder(
    column: $table.repMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repMax => $composableBuilder(
    column: $table.repMax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetSets => $composableBuilder(
    column: $table.targetSets,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetRir => $composableBuilder(
    column: $table.targetRir,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get suggestionKind => $composableBuilder(
    column: $table.suggestionKind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get suggestedWeight => $composableBuilder(
    column: $table.suggestedWeight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get suggestedReps => $composableBuilder(
    column: $table.suggestedReps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get suggestedSets => $composableBuilder(
    column: $table.suggestedSets,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get suggestionJson => $composableBuilder(
    column: $table.suggestionJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get programSlots => $composableBuilder(
    column: $table.programSlots,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get programWeek => $composableBuilder(
    column: $table.programWeek,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get restEnabled => $composableBuilder(
    column: $table.restEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get supersetGroup => $composableBuilder(
    column: $table.supersetGroup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get routineExerciseId => $composableBuilder(
    column: $table.routineExerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get targetsEdited => $composableBuilder(
    column: $table.targetsEdited,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionsTableOrderingComposer get sessionId {
    final $$SessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableOrderingComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableOrderingComposer get exerciseId {
    final $$ExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SessionExercisesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionExercisesTable> {
  $$SessionExercisesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get repMin =>
      $composableBuilder(column: $table.repMin, builder: (column) => column);

  GeneratedColumn<int> get repMax =>
      $composableBuilder(column: $table.repMax, builder: (column) => column);

  GeneratedColumn<int> get targetSets => $composableBuilder(
    column: $table.targetSets,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetRir =>
      $composableBuilder(column: $table.targetRir, builder: (column) => column);

  GeneratedColumn<String> get suggestionKind => $composableBuilder(
    column: $table.suggestionKind,
    builder: (column) => column,
  );

  GeneratedColumn<double> get suggestedWeight => $composableBuilder(
    column: $table.suggestedWeight,
    builder: (column) => column,
  );

  GeneratedColumn<int> get suggestedReps => $composableBuilder(
    column: $table.suggestedReps,
    builder: (column) => column,
  );

  GeneratedColumn<int> get suggestedSets => $composableBuilder(
    column: $table.suggestedSets,
    builder: (column) => column,
  );

  GeneratedColumn<String> get suggestionJson => $composableBuilder(
    column: $table.suggestionJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get programSlots => $composableBuilder(
    column: $table.programSlots,
    builder: (column) => column,
  );

  GeneratedColumn<int> get programWeek => $composableBuilder(
    column: $table.programWeek,
    builder: (column) => column,
  );

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get restEnabled => $composableBuilder(
    column: $table.restEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get supersetGroup => $composableBuilder(
    column: $table.supersetGroup,
    builder: (column) => column,
  );

  GeneratedColumn<int> get routineExerciseId => $composableBuilder(
    column: $table.routineExerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get targetsEdited => $composableBuilder(
    column: $table.targetsEdited,
    builder: (column) => column,
  );

  $$SessionsTableAnnotationComposer get sessionId {
    final $$SessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.sessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.sessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ExercisesTableAnnotationComposer get exerciseId {
    final $$ExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.exerciseId,
      referencedTable: $db.exercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.exercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> workoutSetsRefs<T extends Object>(
    Expression<T> Function($$WorkoutSetsTableAnnotationComposer a) f,
  ) {
    final $$WorkoutSetsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.workoutSets,
      getReferencedColumn: (t) => t.sessionExerciseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WorkoutSetsTableAnnotationComposer(
            $db: $db,
            $table: $db.workoutSets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SessionExercisesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionExercisesTable,
          SessionExercise,
          $$SessionExercisesTableFilterComposer,
          $$SessionExercisesTableOrderingComposer,
          $$SessionExercisesTableAnnotationComposer,
          $$SessionExercisesTableCreateCompanionBuilder,
          $$SessionExercisesTableUpdateCompanionBuilder,
          (SessionExercise, $$SessionExercisesTableReferences),
          SessionExercise,
          PrefetchHooks Function({
            bool sessionId,
            bool exerciseId,
            bool workoutSetsRefs,
          })
        > {
  $$SessionExercisesTableTableManager(
    _$AppDatabase db,
    $SessionExercisesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionExercisesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionExercisesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionExercisesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> repMin = const Value.absent(),
                Value<int> repMax = const Value.absent(),
                Value<int> targetSets = const Value.absent(),
                Value<int> restSeconds = const Value.absent(),
                Value<int> targetRir = const Value.absent(),
                Value<String> suggestionKind = const Value.absent(),
                Value<double?> suggestedWeight = const Value.absent(),
                Value<int?> suggestedReps = const Value.absent(),
                Value<int?> suggestedSets = const Value.absent(),
                Value<String?> suggestionJson = const Value.absent(),
                Value<String?> programSlots = const Value.absent(),
                Value<int?> programWeek = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<bool> restEnabled = const Value.absent(),
                Value<int?> supersetGroup = const Value.absent(),
                Value<int?> routineExerciseId = const Value.absent(),
                Value<bool> targetsEdited = const Value.absent(),
              }) => SessionExercisesCompanion(
                id: id,
                sessionId: sessionId,
                exerciseId: exerciseId,
                position: position,
                notes: notes,
                repMin: repMin,
                repMax: repMax,
                targetSets: targetSets,
                restSeconds: restSeconds,
                targetRir: targetRir,
                suggestionKind: suggestionKind,
                suggestedWeight: suggestedWeight,
                suggestedReps: suggestedReps,
                suggestedSets: suggestedSets,
                suggestionJson: suggestionJson,
                programSlots: programSlots,
                programWeek: programWeek,
                displayName: displayName,
                restEnabled: restEnabled,
                supersetGroup: supersetGroup,
                routineExerciseId: routineExerciseId,
                targetsEdited: targetsEdited,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int sessionId,
                required String exerciseId,
                required int position,
                Value<String> notes = const Value.absent(),
                required int repMin,
                required int repMax,
                required int targetSets,
                required int restSeconds,
                Value<int> targetRir = const Value.absent(),
                Value<String> suggestionKind = const Value.absent(),
                Value<double?> suggestedWeight = const Value.absent(),
                Value<int?> suggestedReps = const Value.absent(),
                Value<int?> suggestedSets = const Value.absent(),
                Value<String?> suggestionJson = const Value.absent(),
                Value<String?> programSlots = const Value.absent(),
                Value<int?> programWeek = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<bool> restEnabled = const Value.absent(),
                Value<int?> supersetGroup = const Value.absent(),
                Value<int?> routineExerciseId = const Value.absent(),
                Value<bool> targetsEdited = const Value.absent(),
              }) => SessionExercisesCompanion.insert(
                id: id,
                sessionId: sessionId,
                exerciseId: exerciseId,
                position: position,
                notes: notes,
                repMin: repMin,
                repMax: repMax,
                targetSets: targetSets,
                restSeconds: restSeconds,
                targetRir: targetRir,
                suggestionKind: suggestionKind,
                suggestedWeight: suggestedWeight,
                suggestedReps: suggestedReps,
                suggestedSets: suggestedSets,
                suggestionJson: suggestionJson,
                programSlots: programSlots,
                programWeek: programWeek,
                displayName: displayName,
                restEnabled: restEnabled,
                supersetGroup: supersetGroup,
                routineExerciseId: routineExerciseId,
                targetsEdited: targetsEdited,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionExercisesTable, SessionExercise>(table),
                  $$SessionExercisesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                sessionId = false,
                exerciseId = false,
                workoutSetsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (workoutSetsRefs) db.workoutSets,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (sessionId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.sessionId,
                                    referencedTable:
                                        $$SessionExercisesTableReferences
                                            ._sessionIdTable(db),
                                    referencedColumn:
                                        $$SessionExercisesTableReferences
                                            ._sessionIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }
                        if (exerciseId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.exerciseId,
                                    referencedTable:
                                        $$SessionExercisesTableReferences
                                            ._exerciseIdTable(db),
                                    referencedColumn:
                                        $$SessionExercisesTableReferences
                                            ._exerciseIdTable(db)
                                            .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (workoutSetsRefs)
                        await $_getPrefetchedData<
                          SessionExercise,
                          $SessionExercisesTable,
                          WorkoutSet
                        >(
                          currentTable: table,
                          referencedTable: $$SessionExercisesTableReferences
                              ._workoutSetsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SessionExercisesTableReferences(
                                db,
                                table,
                                p0,
                              ).workoutSetsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.sessionExerciseId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SessionExercisesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionExercisesTable,
      SessionExercise,
      $$SessionExercisesTableFilterComposer,
      $$SessionExercisesTableOrderingComposer,
      $$SessionExercisesTableAnnotationComposer,
      $$SessionExercisesTableCreateCompanionBuilder,
      $$SessionExercisesTableUpdateCompanionBuilder,
      (SessionExercise, $$SessionExercisesTableReferences),
      SessionExercise,
      PrefetchHooks Function({
        bool sessionId,
        bool exerciseId,
        bool workoutSetsRefs,
      })
    >;
typedef $$WorkoutSetsTableCreateCompanionBuilder =
    WorkoutSetsCompanion Function({
      Value<int> id,
      required int sessionExerciseId,
      required int position,
      Value<bool> isWarmup,
      Value<double> weight,
      Value<int> reps,
      Value<double?> rpe,
      Value<bool> completed,
      Value<DateTime?> completedAt,
      Value<double?> suggestedWeight,
      Value<int?> suggestedReps,
      Value<bool> isOverride,
      Value<String?> overrideReason,
      Value<int?> targetRepMin,
      Value<int?> targetRepMax,
      Value<int?> targetRir,
      Value<String?> technique,
      Value<String?> setType,
      Value<bool> partials,
      Value<double?> adjustedFrom,
      Value<String?> adjustReason,
      Value<int?> restSeconds,
    });
typedef $$WorkoutSetsTableUpdateCompanionBuilder =
    WorkoutSetsCompanion Function({
      Value<int> id,
      Value<int> sessionExerciseId,
      Value<int> position,
      Value<bool> isWarmup,
      Value<double> weight,
      Value<int> reps,
      Value<double?> rpe,
      Value<bool> completed,
      Value<DateTime?> completedAt,
      Value<double?> suggestedWeight,
      Value<int?> suggestedReps,
      Value<bool> isOverride,
      Value<String?> overrideReason,
      Value<int?> targetRepMin,
      Value<int?> targetRepMax,
      Value<int?> targetRir,
      Value<String?> technique,
      Value<String?> setType,
      Value<bool> partials,
      Value<double?> adjustedFrom,
      Value<String?> adjustReason,
      Value<int?> restSeconds,
    });

final class $$WorkoutSetsTableReferences
    extends BaseReferences<_$AppDatabase, $WorkoutSetsTable, WorkoutSet> {
  $$WorkoutSetsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $SessionExercisesTable _sessionExerciseIdTable(_$AppDatabase db) => db
      .sessionExercises
      .createAlias('workout_sets__session_exercise_id__session_exercises__id');

  $$SessionExercisesTableProcessedTableManager get sessionExerciseId {
    final $_column = $_itemColumn<int>('session_exercise_id')!;

    final manager = $$SessionExercisesTableTableManager(
      $_db,
      $_db.sessionExercises,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionExerciseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$WorkoutSetsTableFilterComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isWarmup => $composableBuilder(
    column: $table.isWarmup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rpe => $composableBuilder(
    column: $table.rpe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get suggestedWeight => $composableBuilder(
    column: $table.suggestedWeight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get suggestedReps => $composableBuilder(
    column: $table.suggestedReps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isOverride => $composableBuilder(
    column: $table.isOverride,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get overrideReason => $composableBuilder(
    column: $table.overrideReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetRepMin => $composableBuilder(
    column: $table.targetRepMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetRepMax => $composableBuilder(
    column: $table.targetRepMax,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetRir => $composableBuilder(
    column: $table.targetRir,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get technique => $composableBuilder(
    column: $table.technique,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get partials => $composableBuilder(
    column: $table.partials,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get adjustedFrom => $composableBuilder(
    column: $table.adjustedFrom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get adjustReason => $composableBuilder(
    column: $table.adjustReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnFilters(column),
  );

  $$SessionExercisesTableFilterComposer get sessionExerciseId {
    final $$SessionExercisesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionExerciseId,
      referencedTable: $db.sessionExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionExercisesTableFilterComposer(
            $db: $db,
            $table: $db.sessionExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutSetsTableOrderingComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isWarmup => $composableBuilder(
    column: $table.isWarmup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reps => $composableBuilder(
    column: $table.reps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rpe => $composableBuilder(
    column: $table.rpe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get suggestedWeight => $composableBuilder(
    column: $table.suggestedWeight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get suggestedReps => $composableBuilder(
    column: $table.suggestedReps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isOverride => $composableBuilder(
    column: $table.isOverride,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get overrideReason => $composableBuilder(
    column: $table.overrideReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetRepMin => $composableBuilder(
    column: $table.targetRepMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetRepMax => $composableBuilder(
    column: $table.targetRepMax,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetRir => $composableBuilder(
    column: $table.targetRir,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get technique => $composableBuilder(
    column: $table.technique,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get setType => $composableBuilder(
    column: $table.setType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get partials => $composableBuilder(
    column: $table.partials,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get adjustedFrom => $composableBuilder(
    column: $table.adjustedFrom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get adjustReason => $composableBuilder(
    column: $table.adjustReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  $$SessionExercisesTableOrderingComposer get sessionExerciseId {
    final $$SessionExercisesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionExerciseId,
      referencedTable: $db.sessionExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionExercisesTableOrderingComposer(
            $db: $db,
            $table: $db.sessionExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutSetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WorkoutSetsTable> {
  $$WorkoutSetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<bool> get isWarmup =>
      $composableBuilder(column: $table.isWarmup, builder: (column) => column);

  GeneratedColumn<double> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<int> get reps =>
      $composableBuilder(column: $table.reps, builder: (column) => column);

  GeneratedColumn<double> get rpe =>
      $composableBuilder(column: $table.rpe, builder: (column) => column);

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<double> get suggestedWeight => $composableBuilder(
    column: $table.suggestedWeight,
    builder: (column) => column,
  );

  GeneratedColumn<int> get suggestedReps => $composableBuilder(
    column: $table.suggestedReps,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isOverride => $composableBuilder(
    column: $table.isOverride,
    builder: (column) => column,
  );

  GeneratedColumn<String> get overrideReason => $composableBuilder(
    column: $table.overrideReason,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetRepMin => $composableBuilder(
    column: $table.targetRepMin,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetRepMax => $composableBuilder(
    column: $table.targetRepMax,
    builder: (column) => column,
  );

  GeneratedColumn<int> get targetRir =>
      $composableBuilder(column: $table.targetRir, builder: (column) => column);

  GeneratedColumn<String> get technique =>
      $composableBuilder(column: $table.technique, builder: (column) => column);

  GeneratedColumn<String> get setType =>
      $composableBuilder(column: $table.setType, builder: (column) => column);

  GeneratedColumn<bool> get partials =>
      $composableBuilder(column: $table.partials, builder: (column) => column);

  GeneratedColumn<double> get adjustedFrom => $composableBuilder(
    column: $table.adjustedFrom,
    builder: (column) => column,
  );

  GeneratedColumn<String> get adjustReason => $composableBuilder(
    column: $table.adjustReason,
    builder: (column) => column,
  );

  GeneratedColumn<int> get restSeconds => $composableBuilder(
    column: $table.restSeconds,
    builder: (column) => column,
  );

  $$SessionExercisesTableAnnotationComposer get sessionExerciseId {
    final $$SessionExercisesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionExerciseId,
      referencedTable: $db.sessionExercises,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SessionExercisesTableAnnotationComposer(
            $db: $db,
            $table: $db.sessionExercises,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WorkoutSetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WorkoutSetsTable,
          WorkoutSet,
          $$WorkoutSetsTableFilterComposer,
          $$WorkoutSetsTableOrderingComposer,
          $$WorkoutSetsTableAnnotationComposer,
          $$WorkoutSetsTableCreateCompanionBuilder,
          $$WorkoutSetsTableUpdateCompanionBuilder,
          (WorkoutSet, $$WorkoutSetsTableReferences),
          WorkoutSet,
          PrefetchHooks Function({bool sessionExerciseId})
        > {
  $$WorkoutSetsTableTableManager(_$AppDatabase db, $WorkoutSetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkoutSetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkoutSetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkoutSetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> sessionExerciseId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<bool> isWarmup = const Value.absent(),
                Value<double> weight = const Value.absent(),
                Value<int> reps = const Value.absent(),
                Value<double?> rpe = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<double?> suggestedWeight = const Value.absent(),
                Value<int?> suggestedReps = const Value.absent(),
                Value<bool> isOverride = const Value.absent(),
                Value<String?> overrideReason = const Value.absent(),
                Value<int?> targetRepMin = const Value.absent(),
                Value<int?> targetRepMax = const Value.absent(),
                Value<int?> targetRir = const Value.absent(),
                Value<String?> technique = const Value.absent(),
                Value<String?> setType = const Value.absent(),
                Value<bool> partials = const Value.absent(),
                Value<double?> adjustedFrom = const Value.absent(),
                Value<String?> adjustReason = const Value.absent(),
                Value<int?> restSeconds = const Value.absent(),
              }) => WorkoutSetsCompanion(
                id: id,
                sessionExerciseId: sessionExerciseId,
                position: position,
                isWarmup: isWarmup,
                weight: weight,
                reps: reps,
                rpe: rpe,
                completed: completed,
                completedAt: completedAt,
                suggestedWeight: suggestedWeight,
                suggestedReps: suggestedReps,
                isOverride: isOverride,
                overrideReason: overrideReason,
                targetRepMin: targetRepMin,
                targetRepMax: targetRepMax,
                targetRir: targetRir,
                technique: technique,
                setType: setType,
                partials: partials,
                adjustedFrom: adjustedFrom,
                adjustReason: adjustReason,
                restSeconds: restSeconds,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int sessionExerciseId,
                required int position,
                Value<bool> isWarmup = const Value.absent(),
                Value<double> weight = const Value.absent(),
                Value<int> reps = const Value.absent(),
                Value<double?> rpe = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<double?> suggestedWeight = const Value.absent(),
                Value<int?> suggestedReps = const Value.absent(),
                Value<bool> isOverride = const Value.absent(),
                Value<String?> overrideReason = const Value.absent(),
                Value<int?> targetRepMin = const Value.absent(),
                Value<int?> targetRepMax = const Value.absent(),
                Value<int?> targetRir = const Value.absent(),
                Value<String?> technique = const Value.absent(),
                Value<String?> setType = const Value.absent(),
                Value<bool> partials = const Value.absent(),
                Value<double?> adjustedFrom = const Value.absent(),
                Value<String?> adjustReason = const Value.absent(),
                Value<int?> restSeconds = const Value.absent(),
              }) => WorkoutSetsCompanion.insert(
                id: id,
                sessionExerciseId: sessionExerciseId,
                position: position,
                isWarmup: isWarmup,
                weight: weight,
                reps: reps,
                rpe: rpe,
                completed: completed,
                completedAt: completedAt,
                suggestedWeight: suggestedWeight,
                suggestedReps: suggestedReps,
                isOverride: isOverride,
                overrideReason: overrideReason,
                targetRepMin: targetRepMin,
                targetRepMax: targetRepMax,
                targetRir: targetRir,
                technique: technique,
                setType: setType,
                partials: partials,
                adjustedFrom: adjustedFrom,
                adjustReason: adjustReason,
                restSeconds: restSeconds,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WorkoutSetsTable, WorkoutSet>(table),
                  $$WorkoutSetsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({sessionExerciseId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (sessionExerciseId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.sessionExerciseId,
                                referencedTable: $$WorkoutSetsTableReferences
                                    ._sessionExerciseIdTable(db),
                                referencedColumn: $$WorkoutSetsTableReferences
                                    ._sessionExerciseIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$WorkoutSetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WorkoutSetsTable,
      WorkoutSet,
      $$WorkoutSetsTableFilterComposer,
      $$WorkoutSetsTableOrderingComposer,
      $$WorkoutSetsTableAnnotationComposer,
      $$WorkoutSetsTableCreateCompanionBuilder,
      $$WorkoutSetsTableUpdateCompanionBuilder,
      (WorkoutSet, $$WorkoutSetsTableReferences),
      WorkoutSet,
      PrefetchHooks Function({bool sessionExerciseId})
    >;
typedef $$DailyMetricsTableCreateCompanionBuilder =
    DailyMetricsCompanion Function({
      required String date,
      Value<double?> hrvMs,
      Value<double?> restingHr,
      Value<double?> sleepMinutes,
      Value<double?> activeEnergyKcal,
      Value<double?> dietaryKcal,
      Value<double?> proteinG,
      Value<int?> readinessScore,
      Value<String?> readinessBand,
      Value<bool> calibrating,
      Value<String> explanation,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$DailyMetricsTableUpdateCompanionBuilder =
    DailyMetricsCompanion Function({
      Value<String> date,
      Value<double?> hrvMs,
      Value<double?> restingHr,
      Value<double?> sleepMinutes,
      Value<double?> activeEnergyKcal,
      Value<double?> dietaryKcal,
      Value<double?> proteinG,
      Value<int?> readinessScore,
      Value<String?> readinessBand,
      Value<bool> calibrating,
      Value<String> explanation,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$DailyMetricsTableFilterComposer
    extends Composer<_$AppDatabase, $DailyMetricsTable> {
  $$DailyMetricsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get hrvMs => $composableBuilder(
    column: $table.hrvMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get restingHr => $composableBuilder(
    column: $table.restingHr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get sleepMinutes => $composableBuilder(
    column: $table.sleepMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get activeEnergyKcal => $composableBuilder(
    column: $table.activeEnergyKcal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get dietaryKcal => $composableBuilder(
    column: $table.dietaryKcal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get proteinG => $composableBuilder(
    column: $table.proteinG,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readinessScore => $composableBuilder(
    column: $table.readinessScore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get readinessBand => $composableBuilder(
    column: $table.readinessBand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get calibrating => $composableBuilder(
    column: $table.calibrating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get explanation => $composableBuilder(
    column: $table.explanation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DailyMetricsTableOrderingComposer
    extends Composer<_$AppDatabase, $DailyMetricsTable> {
  $$DailyMetricsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get hrvMs => $composableBuilder(
    column: $table.hrvMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get restingHr => $composableBuilder(
    column: $table.restingHr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get sleepMinutes => $composableBuilder(
    column: $table.sleepMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get activeEnergyKcal => $composableBuilder(
    column: $table.activeEnergyKcal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get dietaryKcal => $composableBuilder(
    column: $table.dietaryKcal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get proteinG => $composableBuilder(
    column: $table.proteinG,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readinessScore => $composableBuilder(
    column: $table.readinessScore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get readinessBand => $composableBuilder(
    column: $table.readinessBand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get calibrating => $composableBuilder(
    column: $table.calibrating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get explanation => $composableBuilder(
    column: $table.explanation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DailyMetricsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DailyMetricsTable> {
  $$DailyMetricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get hrvMs =>
      $composableBuilder(column: $table.hrvMs, builder: (column) => column);

  GeneratedColumn<double> get restingHr =>
      $composableBuilder(column: $table.restingHr, builder: (column) => column);

  GeneratedColumn<double> get sleepMinutes => $composableBuilder(
    column: $table.sleepMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<double> get activeEnergyKcal => $composableBuilder(
    column: $table.activeEnergyKcal,
    builder: (column) => column,
  );

  GeneratedColumn<double> get dietaryKcal => $composableBuilder(
    column: $table.dietaryKcal,
    builder: (column) => column,
  );

  GeneratedColumn<double> get proteinG =>
      $composableBuilder(column: $table.proteinG, builder: (column) => column);

  GeneratedColumn<int> get readinessScore => $composableBuilder(
    column: $table.readinessScore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get readinessBand => $composableBuilder(
    column: $table.readinessBand,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get calibrating => $composableBuilder(
    column: $table.calibrating,
    builder: (column) => column,
  );

  GeneratedColumn<String> get explanation => $composableBuilder(
    column: $table.explanation,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DailyMetricsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DailyMetricsTable,
          DailyMetric,
          $$DailyMetricsTableFilterComposer,
          $$DailyMetricsTableOrderingComposer,
          $$DailyMetricsTableAnnotationComposer,
          $$DailyMetricsTableCreateCompanionBuilder,
          $$DailyMetricsTableUpdateCompanionBuilder,
          (
            DailyMetric,
            BaseReferences<_$AppDatabase, $DailyMetricsTable, DailyMetric>,
          ),
          DailyMetric,
          PrefetchHooks Function()
        > {
  $$DailyMetricsTableTableManager(_$AppDatabase db, $DailyMetricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyMetricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DailyMetricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DailyMetricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> date = const Value.absent(),
                Value<double?> hrvMs = const Value.absent(),
                Value<double?> restingHr = const Value.absent(),
                Value<double?> sleepMinutes = const Value.absent(),
                Value<double?> activeEnergyKcal = const Value.absent(),
                Value<double?> dietaryKcal = const Value.absent(),
                Value<double?> proteinG = const Value.absent(),
                Value<int?> readinessScore = const Value.absent(),
                Value<String?> readinessBand = const Value.absent(),
                Value<bool> calibrating = const Value.absent(),
                Value<String> explanation = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyMetricsCompanion(
                date: date,
                hrvMs: hrvMs,
                restingHr: restingHr,
                sleepMinutes: sleepMinutes,
                activeEnergyKcal: activeEnergyKcal,
                dietaryKcal: dietaryKcal,
                proteinG: proteinG,
                readinessScore: readinessScore,
                readinessBand: readinessBand,
                calibrating: calibrating,
                explanation: explanation,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String date,
                Value<double?> hrvMs = const Value.absent(),
                Value<double?> restingHr = const Value.absent(),
                Value<double?> sleepMinutes = const Value.absent(),
                Value<double?> activeEnergyKcal = const Value.absent(),
                Value<double?> dietaryKcal = const Value.absent(),
                Value<double?> proteinG = const Value.absent(),
                Value<int?> readinessScore = const Value.absent(),
                Value<String?> readinessBand = const Value.absent(),
                Value<bool> calibrating = const Value.absent(),
                Value<String> explanation = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DailyMetricsCompanion.insert(
                date: date,
                hrvMs: hrvMs,
                restingHr: restingHr,
                sleepMinutes: sleepMinutes,
                activeEnergyKcal: activeEnergyKcal,
                dietaryKcal: dietaryKcal,
                proteinG: proteinG,
                readinessScore: readinessScore,
                readinessBand: readinessBand,
                calibrating: calibrating,
                explanation: explanation,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DailyMetricsTable, DailyMetric>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DailyMetricsTable,
                    DailyMetric
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DailyMetricsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DailyMetricsTable,
      DailyMetric,
      $$DailyMetricsTableFilterComposer,
      $$DailyMetricsTableOrderingComposer,
      $$DailyMetricsTableAnnotationComposer,
      $$DailyMetricsTableCreateCompanionBuilder,
      $$DailyMetricsTableUpdateCompanionBuilder,
      (
        DailyMetric,
        BaseReferences<_$AppDatabase, $DailyMetricsTable, DailyMetric>,
      ),
      DailyMetric,
      PrefetchHooks Function()
    >;
typedef $$BodyWeightsTableCreateCompanionBuilder =
    BodyWeightsCompanion Function({
      Value<int> id,
      required DateTime measuredAt,
      required double kg,
      required String source,
    });
typedef $$BodyWeightsTableUpdateCompanionBuilder =
    BodyWeightsCompanion Function({
      Value<int> id,
      Value<DateTime> measuredAt,
      Value<double> kg,
      Value<String> source,
    });

class $$BodyWeightsTableFilterComposer
    extends Composer<_$AppDatabase, $BodyWeightsTable> {
  $$BodyWeightsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get kg => $composableBuilder(
    column: $table.kg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BodyWeightsTableOrderingComposer
    extends Composer<_$AppDatabase, $BodyWeightsTable> {
  $$BodyWeightsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get kg => $composableBuilder(
    column: $table.kg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BodyWeightsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BodyWeightsTable> {
  $$BodyWeightsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => column,
  );

  GeneratedColumn<double> get kg =>
      $composableBuilder(column: $table.kg, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);
}

class $$BodyWeightsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BodyWeightsTable,
          BodyWeight,
          $$BodyWeightsTableFilterComposer,
          $$BodyWeightsTableOrderingComposer,
          $$BodyWeightsTableAnnotationComposer,
          $$BodyWeightsTableCreateCompanionBuilder,
          $$BodyWeightsTableUpdateCompanionBuilder,
          (
            BodyWeight,
            BaseReferences<_$AppDatabase, $BodyWeightsTable, BodyWeight>,
          ),
          BodyWeight,
          PrefetchHooks Function()
        > {
  $$BodyWeightsTableTableManager(_$AppDatabase db, $BodyWeightsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BodyWeightsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BodyWeightsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BodyWeightsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> measuredAt = const Value.absent(),
                Value<double> kg = const Value.absent(),
                Value<String> source = const Value.absent(),
              }) => BodyWeightsCompanion(
                id: id,
                measuredAt: measuredAt,
                kg: kg,
                source: source,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime measuredAt,
                required double kg,
                required String source,
              }) => BodyWeightsCompanion.insert(
                id: id,
                measuredAt: measuredAt,
                kg: kg,
                source: source,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BodyWeightsTable, BodyWeight>(table),
                  BaseReferences<_$AppDatabase, $BodyWeightsTable, BodyWeight>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BodyWeightsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BodyWeightsTable,
      BodyWeight,
      $$BodyWeightsTableFilterComposer,
      $$BodyWeightsTableOrderingComposer,
      $$BodyWeightsTableAnnotationComposer,
      $$BodyWeightsTableCreateCompanionBuilder,
      $$BodyWeightsTableUpdateCompanionBuilder,
      (
        BodyWeight,
        BaseReferences<_$AppDatabase, $BodyWeightsTable, BodyWeight>,
      ),
      BodyWeight,
      PrefetchHooks Function()
    >;
typedef $$EgoFreezesTableCreateCompanionBuilder =
    EgoFreezesCompanion Function({
      Value<int> id,
      required String exerciseId,
      required DateTime startedAt,
      required DateTime until,
      required double baseWeight,
      required String reason,
    });
typedef $$EgoFreezesTableUpdateCompanionBuilder =
    EgoFreezesCompanion Function({
      Value<int> id,
      Value<String> exerciseId,
      Value<DateTime> startedAt,
      Value<DateTime> until,
      Value<double> baseWeight,
      Value<String> reason,
    });

class $$EgoFreezesTableFilterComposer
    extends Composer<_$AppDatabase, $EgoFreezesTable> {
  $$EgoFreezesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get until => $composableBuilder(
    column: $table.until,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get baseWeight => $composableBuilder(
    column: $table.baseWeight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EgoFreezesTableOrderingComposer
    extends Composer<_$AppDatabase, $EgoFreezesTable> {
  $$EgoFreezesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get until => $composableBuilder(
    column: $table.until,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get baseWeight => $composableBuilder(
    column: $table.baseWeight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EgoFreezesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EgoFreezesTable> {
  $$EgoFreezesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get until =>
      $composableBuilder(column: $table.until, builder: (column) => column);

  GeneratedColumn<double> get baseWeight => $composableBuilder(
    column: $table.baseWeight,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);
}

class $$EgoFreezesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EgoFreezesTable,
          EgoFreeze,
          $$EgoFreezesTableFilterComposer,
          $$EgoFreezesTableOrderingComposer,
          $$EgoFreezesTableAnnotationComposer,
          $$EgoFreezesTableCreateCompanionBuilder,
          $$EgoFreezesTableUpdateCompanionBuilder,
          (
            EgoFreeze,
            BaseReferences<_$AppDatabase, $EgoFreezesTable, EgoFreeze>,
          ),
          EgoFreeze,
          PrefetchHooks Function()
        > {
  $$EgoFreezesTableTableManager(_$AppDatabase db, $EgoFreezesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EgoFreezesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EgoFreezesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EgoFreezesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> exerciseId = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> until = const Value.absent(),
                Value<double> baseWeight = const Value.absent(),
                Value<String> reason = const Value.absent(),
              }) => EgoFreezesCompanion(
                id: id,
                exerciseId: exerciseId,
                startedAt: startedAt,
                until: until,
                baseWeight: baseWeight,
                reason: reason,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String exerciseId,
                required DateTime startedAt,
                required DateTime until,
                required double baseWeight,
                required String reason,
              }) => EgoFreezesCompanion.insert(
                id: id,
                exerciseId: exerciseId,
                startedAt: startedAt,
                until: until,
                baseWeight: baseWeight,
                reason: reason,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EgoFreezesTable, EgoFreeze>(table),
                  BaseReferences<_$AppDatabase, $EgoFreezesTable, EgoFreeze>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EgoFreezesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EgoFreezesTable,
      EgoFreeze,
      $$EgoFreezesTableFilterComposer,
      $$EgoFreezesTableOrderingComposer,
      $$EgoFreezesTableAnnotationComposer,
      $$EgoFreezesTableCreateCompanionBuilder,
      $$EgoFreezesTableUpdateCompanionBuilder,
      (EgoFreeze, BaseReferences<_$AppDatabase, $EgoFreezesTable, EgoFreeze>),
      EgoFreeze,
      PrefetchHooks Function()
    >;
typedef $$XpEventsTableCreateCompanionBuilder =
    XpEventsCompanion Function({
      Value<int> id,
      required DateTime at,
      required int amount,
      required String reason,
      Value<int?> sessionId,
      Value<String?> weekStart,
    });
typedef $$XpEventsTableUpdateCompanionBuilder =
    XpEventsCompanion Function({
      Value<int> id,
      Value<DateTime> at,
      Value<int> amount,
      Value<String> reason,
      Value<int?> sessionId,
      Value<String?> weekStart,
    });

class $$XpEventsTableFilterComposer
    extends Composer<_$AppDatabase, $XpEventsTable> {
  $$XpEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnFilters(column),
  );
}

class $$XpEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $XpEventsTable> {
  $$XpEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$XpEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $XpEventsTable> {
  $$XpEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<int> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get weekStart =>
      $composableBuilder(column: $table.weekStart, builder: (column) => column);
}

class $$XpEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $XpEventsTable,
          XpEvent,
          $$XpEventsTableFilterComposer,
          $$XpEventsTableOrderingComposer,
          $$XpEventsTableAnnotationComposer,
          $$XpEventsTableCreateCompanionBuilder,
          $$XpEventsTableUpdateCompanionBuilder,
          (XpEvent, BaseReferences<_$AppDatabase, $XpEventsTable, XpEvent>),
          XpEvent,
          PrefetchHooks Function()
        > {
  $$XpEventsTableTableManager(_$AppDatabase db, $XpEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$XpEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$XpEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$XpEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<int> amount = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<int?> sessionId = const Value.absent(),
                Value<String?> weekStart = const Value.absent(),
              }) => XpEventsCompanion(
                id: id,
                at: at,
                amount: amount,
                reason: reason,
                sessionId: sessionId,
                weekStart: weekStart,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime at,
                required int amount,
                required String reason,
                Value<int?> sessionId = const Value.absent(),
                Value<String?> weekStart = const Value.absent(),
              }) => XpEventsCompanion.insert(
                id: id,
                at: at,
                amount: amount,
                reason: reason,
                sessionId: sessionId,
                weekStart: weekStart,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$XpEventsTable, XpEvent>(table),
                  BaseReferences<_$AppDatabase, $XpEventsTable, XpEvent>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$XpEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $XpEventsTable,
      XpEvent,
      $$XpEventsTableFilterComposer,
      $$XpEventsTableOrderingComposer,
      $$XpEventsTableAnnotationComposer,
      $$XpEventsTableCreateCompanionBuilder,
      $$XpEventsTableUpdateCompanionBuilder,
      (XpEvent, BaseReferences<_$AppDatabase, $XpEventsTable, XpEvent>),
      XpEvent,
      PrefetchHooks Function()
    >;
typedef $$AchievementsUnlockedTableCreateCompanionBuilder =
    AchievementsUnlockedCompanion Function({
      required String key,
      required DateTime unlockedAt,
      Value<int> rowid,
    });
typedef $$AchievementsUnlockedTableUpdateCompanionBuilder =
    AchievementsUnlockedCompanion Function({
      Value<String> key,
      Value<DateTime> unlockedAt,
      Value<int> rowid,
    });

class $$AchievementsUnlockedTableFilterComposer
    extends Composer<_$AppDatabase, $AchievementsUnlockedTable> {
  $$AchievementsUnlockedTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AchievementsUnlockedTableOrderingComposer
    extends Composer<_$AppDatabase, $AchievementsUnlockedTable> {
  $$AchievementsUnlockedTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AchievementsUnlockedTableAnnotationComposer
    extends Composer<_$AppDatabase, $AchievementsUnlockedTable> {
  $$AchievementsUnlockedTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<DateTime> get unlockedAt => $composableBuilder(
    column: $table.unlockedAt,
    builder: (column) => column,
  );
}

class $$AchievementsUnlockedTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AchievementsUnlockedTable,
          AchievementsUnlockedData,
          $$AchievementsUnlockedTableFilterComposer,
          $$AchievementsUnlockedTableOrderingComposer,
          $$AchievementsUnlockedTableAnnotationComposer,
          $$AchievementsUnlockedTableCreateCompanionBuilder,
          $$AchievementsUnlockedTableUpdateCompanionBuilder,
          (
            AchievementsUnlockedData,
            BaseReferences<
              _$AppDatabase,
              $AchievementsUnlockedTable,
              AchievementsUnlockedData
            >,
          ),
          AchievementsUnlockedData,
          PrefetchHooks Function()
        > {
  $$AchievementsUnlockedTableTableManager(
    _$AppDatabase db,
    $AchievementsUnlockedTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AchievementsUnlockedTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AchievementsUnlockedTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AchievementsUnlockedTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<DateTime> unlockedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AchievementsUnlockedCompanion(
                key: key,
                unlockedAt: unlockedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required DateTime unlockedAt,
                Value<int> rowid = const Value.absent(),
              }) => AchievementsUnlockedCompanion.insert(
                key: key,
                unlockedAt: unlockedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $AchievementsUnlockedTable,
                    AchievementsUnlockedData
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AchievementsUnlockedTable,
                    AchievementsUnlockedData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AchievementsUnlockedTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AchievementsUnlockedTable,
      AchievementsUnlockedData,
      $$AchievementsUnlockedTableFilterComposer,
      $$AchievementsUnlockedTableOrderingComposer,
      $$AchievementsUnlockedTableAnnotationComposer,
      $$AchievementsUnlockedTableCreateCompanionBuilder,
      $$AchievementsUnlockedTableUpdateCompanionBuilder,
      (
        AchievementsUnlockedData,
        BaseReferences<
          _$AppDatabase,
          $AchievementsUnlockedTable,
          AchievementsUnlockedData
        >,
      ),
      AchievementsUnlockedData,
      PrefetchHooks Function()
    >;
typedef $$QuestsTableCreateCompanionBuilder =
    QuestsCompanion Function({
      Value<int> id,
      required String weekStart,
      required String key,
      Value<String> params,
      required String title,
      Value<DateTime?> completedAt,
    });
typedef $$QuestsTableUpdateCompanionBuilder =
    QuestsCompanion Function({
      Value<int> id,
      Value<String> weekStart,
      Value<String> key,
      Value<String> params,
      Value<String> title,
      Value<DateTime?> completedAt,
    });

class $$QuestsTableFilterComposer
    extends Composer<_$AppDatabase, $QuestsTable> {
  $$QuestsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get params => $composableBuilder(
    column: $table.params,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuestsTableOrderingComposer
    extends Composer<_$AppDatabase, $QuestsTable> {
  $$QuestsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get weekStart => $composableBuilder(
    column: $table.weekStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get params => $composableBuilder(
    column: $table.params,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuestsTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuestsTable> {
  $$QuestsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get weekStart =>
      $composableBuilder(column: $table.weekStart, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get params =>
      $composableBuilder(column: $table.params, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );
}

class $$QuestsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuestsTable,
          Quest,
          $$QuestsTableFilterComposer,
          $$QuestsTableOrderingComposer,
          $$QuestsTableAnnotationComposer,
          $$QuestsTableCreateCompanionBuilder,
          $$QuestsTableUpdateCompanionBuilder,
          (Quest, BaseReferences<_$AppDatabase, $QuestsTable, Quest>),
          Quest,
          PrefetchHooks Function()
        > {
  $$QuestsTableTableManager(_$AppDatabase db, $QuestsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuestsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuestsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuestsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> weekStart = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> params = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
              }) => QuestsCompanion(
                id: id,
                weekStart: weekStart,
                key: key,
                params: params,
                title: title,
                completedAt: completedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String weekStart,
                required String key,
                Value<String> params = const Value.absent(),
                required String title,
                Value<DateTime?> completedAt = const Value.absent(),
              }) => QuestsCompanion.insert(
                id: id,
                weekStart: weekStart,
                key: key,
                params: params,
                title: title,
                completedAt: completedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuestsTable, Quest>(table),
                  BaseReferences<_$AppDatabase, $QuestsTable, Quest>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuestsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuestsTable,
      Quest,
      $$QuestsTableFilterComposer,
      $$QuestsTableOrderingComposer,
      $$QuestsTableAnnotationComposer,
      $$QuestsTableCreateCompanionBuilder,
      $$QuestsTableUpdateCompanionBuilder,
      (Quest, BaseReferences<_$AppDatabase, $QuestsTable, Quest>),
      Quest,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
          ),
          AppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSetting>(table),
                  BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
      ),
      AppSetting,
      PrefetchHooks Function()
    >;
typedef $$MediaMatchesTableCreateCompanionBuilder =
    MediaMatchesCompanion Function({
      required String exerciseId,
      Value<String?> edbId,
      Value<String?> edbName,
      Value<String?> gifUrl,
      Value<double> confidence,
      Value<String> source,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$MediaMatchesTableUpdateCompanionBuilder =
    MediaMatchesCompanion Function({
      Value<String> exerciseId,
      Value<String?> edbId,
      Value<String?> edbName,
      Value<String?> gifUrl,
      Value<double> confidence,
      Value<String> source,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$MediaMatchesTableFilterComposer
    extends Composer<_$AppDatabase, $MediaMatchesTable> {
  $$MediaMatchesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get edbId => $composableBuilder(
    column: $table.edbId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get edbName => $composableBuilder(
    column: $table.edbName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gifUrl => $composableBuilder(
    column: $table.gifUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MediaMatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $MediaMatchesTable> {
  $$MediaMatchesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get edbId => $composableBuilder(
    column: $table.edbId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get edbName => $composableBuilder(
    column: $table.edbName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gifUrl => $composableBuilder(
    column: $table.gifUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MediaMatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MediaMatchesTable> {
  $$MediaMatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get edbId =>
      $composableBuilder(column: $table.edbId, builder: (column) => column);

  GeneratedColumn<String> get edbName =>
      $composableBuilder(column: $table.edbName, builder: (column) => column);

  GeneratedColumn<String> get gifUrl =>
      $composableBuilder(column: $table.gifUrl, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MediaMatchesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MediaMatchesTable,
          MediaMatchRow,
          $$MediaMatchesTableFilterComposer,
          $$MediaMatchesTableOrderingComposer,
          $$MediaMatchesTableAnnotationComposer,
          $$MediaMatchesTableCreateCompanionBuilder,
          $$MediaMatchesTableUpdateCompanionBuilder,
          (
            MediaMatchRow,
            BaseReferences<_$AppDatabase, $MediaMatchesTable, MediaMatchRow>,
          ),
          MediaMatchRow,
          PrefetchHooks Function()
        > {
  $$MediaMatchesTableTableManager(_$AppDatabase db, $MediaMatchesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MediaMatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MediaMatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MediaMatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> exerciseId = const Value.absent(),
                Value<String?> edbId = const Value.absent(),
                Value<String?> edbName = const Value.absent(),
                Value<String?> gifUrl = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MediaMatchesCompanion(
                exerciseId: exerciseId,
                edbId: edbId,
                edbName: edbName,
                gifUrl: gifUrl,
                confidence: confidence,
                source: source,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String exerciseId,
                Value<String?> edbId = const Value.absent(),
                Value<String?> edbName = const Value.absent(),
                Value<String?> gifUrl = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String> source = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => MediaMatchesCompanion.insert(
                exerciseId: exerciseId,
                edbId: edbId,
                edbName: edbName,
                gifUrl: gifUrl,
                confidence: confidence,
                source: source,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MediaMatchesTable, MediaMatchRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MediaMatchesTable,
                    MediaMatchRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MediaMatchesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MediaMatchesTable,
      MediaMatchRow,
      $$MediaMatchesTableFilterComposer,
      $$MediaMatchesTableOrderingComposer,
      $$MediaMatchesTableAnnotationComposer,
      $$MediaMatchesTableCreateCompanionBuilder,
      $$MediaMatchesTableUpdateCompanionBuilder,
      (
        MediaMatchRow,
        BaseReferences<_$AppDatabase, $MediaMatchesTable, MediaMatchRow>,
      ),
      MediaMatchRow,
      PrefetchHooks Function()
    >;
typedef $$PinnedVideosTableCreateCompanionBuilder =
    PinnedVideosCompanion Function({
      required String exerciseId,
      required String videoId,
      Value<String> title,
      Value<String> channel,
      Value<int> startSeconds,
      required DateTime pinnedAt,
      Value<int> rowid,
    });
typedef $$PinnedVideosTableUpdateCompanionBuilder =
    PinnedVideosCompanion Function({
      Value<String> exerciseId,
      Value<String> videoId,
      Value<String> title,
      Value<String> channel,
      Value<int> startSeconds,
      Value<DateTime> pinnedAt,
      Value<int> rowid,
    });

class $$PinnedVideosTableFilterComposer
    extends Composer<_$AppDatabase, $PinnedVideosTable> {
  $$PinnedVideosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startSeconds => $composableBuilder(
    column: $table.startSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get pinnedAt => $composableBuilder(
    column: $table.pinnedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PinnedVideosTableOrderingComposer
    extends Composer<_$AppDatabase, $PinnedVideosTable> {
  $$PinnedVideosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get videoId => $composableBuilder(
    column: $table.videoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get channel => $composableBuilder(
    column: $table.channel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startSeconds => $composableBuilder(
    column: $table.startSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get pinnedAt => $composableBuilder(
    column: $table.pinnedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PinnedVideosTableAnnotationComposer
    extends Composer<_$AppDatabase, $PinnedVideosTable> {
  $$PinnedVideosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get videoId =>
      $composableBuilder(column: $table.videoId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get channel =>
      $composableBuilder(column: $table.channel, builder: (column) => column);

  GeneratedColumn<int> get startSeconds => $composableBuilder(
    column: $table.startSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get pinnedAt =>
      $composableBuilder(column: $table.pinnedAt, builder: (column) => column);
}

class $$PinnedVideosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PinnedVideosTable,
          PinnedVideo,
          $$PinnedVideosTableFilterComposer,
          $$PinnedVideosTableOrderingComposer,
          $$PinnedVideosTableAnnotationComposer,
          $$PinnedVideosTableCreateCompanionBuilder,
          $$PinnedVideosTableUpdateCompanionBuilder,
          (
            PinnedVideo,
            BaseReferences<_$AppDatabase, $PinnedVideosTable, PinnedVideo>,
          ),
          PinnedVideo,
          PrefetchHooks Function()
        > {
  $$PinnedVideosTableTableManager(_$AppDatabase db, $PinnedVideosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PinnedVideosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PinnedVideosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PinnedVideosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> exerciseId = const Value.absent(),
                Value<String> videoId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> channel = const Value.absent(),
                Value<int> startSeconds = const Value.absent(),
                Value<DateTime> pinnedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PinnedVideosCompanion(
                exerciseId: exerciseId,
                videoId: videoId,
                title: title,
                channel: channel,
                startSeconds: startSeconds,
                pinnedAt: pinnedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String exerciseId,
                required String videoId,
                Value<String> title = const Value.absent(),
                Value<String> channel = const Value.absent(),
                Value<int> startSeconds = const Value.absent(),
                required DateTime pinnedAt,
                Value<int> rowid = const Value.absent(),
              }) => PinnedVideosCompanion.insert(
                exerciseId: exerciseId,
                videoId: videoId,
                title: title,
                channel: channel,
                startSeconds: startSeconds,
                pinnedAt: pinnedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PinnedVideosTable, PinnedVideo>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PinnedVideosTable,
                    PinnedVideo
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PinnedVideosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PinnedVideosTable,
      PinnedVideo,
      $$PinnedVideosTableFilterComposer,
      $$PinnedVideosTableOrderingComposer,
      $$PinnedVideosTableAnnotationComposer,
      $$PinnedVideosTableCreateCompanionBuilder,
      $$PinnedVideosTableUpdateCompanionBuilder,
      (
        PinnedVideo,
        BaseReferences<_$AppDatabase, $PinnedVideosTable, PinnedVideo>,
      ),
      PinnedVideo,
      PrefetchHooks Function()
    >;
typedef $$EdbV2MapsTableCreateCompanionBuilder =
    EdbV2MapsCompanion Function({
      required String exerciseId,
      Value<String?> edbId,
      required String status,
      Value<double> confidence,
      Value<String> query,
      Value<String> candidates,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$EdbV2MapsTableUpdateCompanionBuilder =
    EdbV2MapsCompanion Function({
      Value<String> exerciseId,
      Value<String?> edbId,
      Value<String> status,
      Value<double> confidence,
      Value<String> query,
      Value<String> candidates,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$EdbV2MapsTableFilterComposer
    extends Composer<_$AppDatabase, $EdbV2MapsTable> {
  $$EdbV2MapsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get edbId => $composableBuilder(
    column: $table.edbId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get query => $composableBuilder(
    column: $table.query,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidates => $composableBuilder(
    column: $table.candidates,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EdbV2MapsTableOrderingComposer
    extends Composer<_$AppDatabase, $EdbV2MapsTable> {
  $$EdbV2MapsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get edbId => $composableBuilder(
    column: $table.edbId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get query => $composableBuilder(
    column: $table.query,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidates => $composableBuilder(
    column: $table.candidates,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EdbV2MapsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EdbV2MapsTable> {
  $$EdbV2MapsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get exerciseId => $composableBuilder(
    column: $table.exerciseId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get edbId =>
      $composableBuilder(column: $table.edbId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get query =>
      $composableBuilder(column: $table.query, builder: (column) => column);

  GeneratedColumn<String> get candidates => $composableBuilder(
    column: $table.candidates,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$EdbV2MapsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EdbV2MapsTable,
          EdbV2Map,
          $$EdbV2MapsTableFilterComposer,
          $$EdbV2MapsTableOrderingComposer,
          $$EdbV2MapsTableAnnotationComposer,
          $$EdbV2MapsTableCreateCompanionBuilder,
          $$EdbV2MapsTableUpdateCompanionBuilder,
          (EdbV2Map, BaseReferences<_$AppDatabase, $EdbV2MapsTable, EdbV2Map>),
          EdbV2Map,
          PrefetchHooks Function()
        > {
  $$EdbV2MapsTableTableManager(_$AppDatabase db, $EdbV2MapsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EdbV2MapsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EdbV2MapsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EdbV2MapsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> exerciseId = const Value.absent(),
                Value<String?> edbId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String> query = const Value.absent(),
                Value<String> candidates = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EdbV2MapsCompanion(
                exerciseId: exerciseId,
                edbId: edbId,
                status: status,
                confidence: confidence,
                query: query,
                candidates: candidates,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String exerciseId,
                Value<String?> edbId = const Value.absent(),
                required String status,
                Value<double> confidence = const Value.absent(),
                Value<String> query = const Value.absent(),
                Value<String> candidates = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => EdbV2MapsCompanion.insert(
                exerciseId: exerciseId,
                edbId: edbId,
                status: status,
                confidence: confidence,
                query: query,
                candidates: candidates,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EdbV2MapsTable, EdbV2Map>(table),
                  BaseReferences<_$AppDatabase, $EdbV2MapsTable, EdbV2Map>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EdbV2MapsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EdbV2MapsTable,
      EdbV2Map,
      $$EdbV2MapsTableFilterComposer,
      $$EdbV2MapsTableOrderingComposer,
      $$EdbV2MapsTableAnnotationComposer,
      $$EdbV2MapsTableCreateCompanionBuilder,
      $$EdbV2MapsTableUpdateCompanionBuilder,
      (EdbV2Map, BaseReferences<_$AppDatabase, $EdbV2MapsTable, EdbV2Map>),
      EdbV2Map,
      PrefetchHooks Function()
    >;
typedef $$CardioSessionsTableCreateCompanionBuilder =
    CardioSessionsCompanion Function({
      Value<int> id,
      Value<String?> planKey,
      Value<int?> week,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      Value<String> status,
      required String type,
      required String modality,
      Value<String?> actualModality,
      Value<int?> ladderStep,
      Value<String> stepsJson,
      Value<int> plannedSeconds,
      Value<double> plannedLoad,
      Value<bool> isGoalEvent,
      Value<String> source,
      Value<String?> healthWorkoutId,
      Value<double?> completionPct,
      Value<double?> timeInZonePct,
      Value<double?> aboveZonePct,
      Value<double?> avgHr,
      Value<double?> maxHr,
      Value<double?> hrDriftPct,
      Value<double?> hrRecovery1m,
      Value<double?> load,
      Value<double?> distanceM,
      Value<String?> zoneSecondsJson,
      Value<String?> levelsJson,
      Value<String?> rating,
      Value<String> notes,
      Value<int> xpEarned,
    });
typedef $$CardioSessionsTableUpdateCompanionBuilder =
    CardioSessionsCompanion Function({
      Value<int> id,
      Value<String?> planKey,
      Value<int?> week,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<String> status,
      Value<String> type,
      Value<String> modality,
      Value<String?> actualModality,
      Value<int?> ladderStep,
      Value<String> stepsJson,
      Value<int> plannedSeconds,
      Value<double> plannedLoad,
      Value<bool> isGoalEvent,
      Value<String> source,
      Value<String?> healthWorkoutId,
      Value<double?> completionPct,
      Value<double?> timeInZonePct,
      Value<double?> aboveZonePct,
      Value<double?> avgHr,
      Value<double?> maxHr,
      Value<double?> hrDriftPct,
      Value<double?> hrRecovery1m,
      Value<double?> load,
      Value<double?> distanceM,
      Value<String?> zoneSecondsJson,
      Value<String?> levelsJson,
      Value<String?> rating,
      Value<String> notes,
      Value<int> xpEarned,
    });

class $$CardioSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $CardioSessionsTable> {
  $$CardioSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get planKey => $composableBuilder(
    column: $table.planKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get week => $composableBuilder(
    column: $table.week,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modality => $composableBuilder(
    column: $table.modality,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get actualModality => $composableBuilder(
    column: $table.actualModality,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ladderStep => $composableBuilder(
    column: $table.ladderStep,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get plannedSeconds => $composableBuilder(
    column: $table.plannedSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get plannedLoad => $composableBuilder(
    column: $table.plannedLoad,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isGoalEvent => $composableBuilder(
    column: $table.isGoalEvent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get healthWorkoutId => $composableBuilder(
    column: $table.healthWorkoutId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get completionPct => $composableBuilder(
    column: $table.completionPct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get timeInZonePct => $composableBuilder(
    column: $table.timeInZonePct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get aboveZonePct => $composableBuilder(
    column: $table.aboveZonePct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get avgHr => $composableBuilder(
    column: $table.avgHr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maxHr => $composableBuilder(
    column: $table.maxHr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get hrDriftPct => $composableBuilder(
    column: $table.hrDriftPct,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get hrRecovery1m => $composableBuilder(
    column: $table.hrRecovery1m,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get load => $composableBuilder(
    column: $table.load,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get zoneSecondsJson => $composableBuilder(
    column: $table.zoneSecondsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get levelsJson => $composableBuilder(
    column: $table.levelsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get xpEarned => $composableBuilder(
    column: $table.xpEarned,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CardioSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $CardioSessionsTable> {
  $$CardioSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get planKey => $composableBuilder(
    column: $table.planKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get week => $composableBuilder(
    column: $table.week,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modality => $composableBuilder(
    column: $table.modality,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get actualModality => $composableBuilder(
    column: $table.actualModality,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ladderStep => $composableBuilder(
    column: $table.ladderStep,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stepsJson => $composableBuilder(
    column: $table.stepsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get plannedSeconds => $composableBuilder(
    column: $table.plannedSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get plannedLoad => $composableBuilder(
    column: $table.plannedLoad,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isGoalEvent => $composableBuilder(
    column: $table.isGoalEvent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get healthWorkoutId => $composableBuilder(
    column: $table.healthWorkoutId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get completionPct => $composableBuilder(
    column: $table.completionPct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get timeInZonePct => $composableBuilder(
    column: $table.timeInZonePct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get aboveZonePct => $composableBuilder(
    column: $table.aboveZonePct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get avgHr => $composableBuilder(
    column: $table.avgHr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maxHr => $composableBuilder(
    column: $table.maxHr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get hrDriftPct => $composableBuilder(
    column: $table.hrDriftPct,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get hrRecovery1m => $composableBuilder(
    column: $table.hrRecovery1m,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get load => $composableBuilder(
    column: $table.load,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get zoneSecondsJson => $composableBuilder(
    column: $table.zoneSecondsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get levelsJson => $composableBuilder(
    column: $table.levelsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get xpEarned => $composableBuilder(
    column: $table.xpEarned,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CardioSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CardioSessionsTable> {
  $$CardioSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get planKey =>
      $composableBuilder(column: $table.planKey, builder: (column) => column);

  GeneratedColumn<int> get week =>
      $composableBuilder(column: $table.week, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get modality =>
      $composableBuilder(column: $table.modality, builder: (column) => column);

  GeneratedColumn<String> get actualModality => $composableBuilder(
    column: $table.actualModality,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ladderStep => $composableBuilder(
    column: $table.ladderStep,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stepsJson =>
      $composableBuilder(column: $table.stepsJson, builder: (column) => column);

  GeneratedColumn<int> get plannedSeconds => $composableBuilder(
    column: $table.plannedSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<double> get plannedLoad => $composableBuilder(
    column: $table.plannedLoad,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isGoalEvent => $composableBuilder(
    column: $table.isGoalEvent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get healthWorkoutId => $composableBuilder(
    column: $table.healthWorkoutId,
    builder: (column) => column,
  );

  GeneratedColumn<double> get completionPct => $composableBuilder(
    column: $table.completionPct,
    builder: (column) => column,
  );

  GeneratedColumn<double> get timeInZonePct => $composableBuilder(
    column: $table.timeInZonePct,
    builder: (column) => column,
  );

  GeneratedColumn<double> get aboveZonePct => $composableBuilder(
    column: $table.aboveZonePct,
    builder: (column) => column,
  );

  GeneratedColumn<double> get avgHr =>
      $composableBuilder(column: $table.avgHr, builder: (column) => column);

  GeneratedColumn<double> get maxHr =>
      $composableBuilder(column: $table.maxHr, builder: (column) => column);

  GeneratedColumn<double> get hrDriftPct => $composableBuilder(
    column: $table.hrDriftPct,
    builder: (column) => column,
  );

  GeneratedColumn<double> get hrRecovery1m => $composableBuilder(
    column: $table.hrRecovery1m,
    builder: (column) => column,
  );

  GeneratedColumn<double> get load =>
      $composableBuilder(column: $table.load, builder: (column) => column);

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<String> get zoneSecondsJson => $composableBuilder(
    column: $table.zoneSecondsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get levelsJson => $composableBuilder(
    column: $table.levelsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get xpEarned =>
      $composableBuilder(column: $table.xpEarned, builder: (column) => column);
}

class $$CardioSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CardioSessionsTable,
          CardioSession,
          $$CardioSessionsTableFilterComposer,
          $$CardioSessionsTableOrderingComposer,
          $$CardioSessionsTableAnnotationComposer,
          $$CardioSessionsTableCreateCompanionBuilder,
          $$CardioSessionsTableUpdateCompanionBuilder,
          (
            CardioSession,
            BaseReferences<_$AppDatabase, $CardioSessionsTable, CardioSession>,
          ),
          CardioSession,
          PrefetchHooks Function()
        > {
  $$CardioSessionsTableTableManager(
    _$AppDatabase db,
    $CardioSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CardioSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CardioSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CardioSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> planKey = const Value.absent(),
                Value<int?> week = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> modality = const Value.absent(),
                Value<String?> actualModality = const Value.absent(),
                Value<int?> ladderStep = const Value.absent(),
                Value<String> stepsJson = const Value.absent(),
                Value<int> plannedSeconds = const Value.absent(),
                Value<double> plannedLoad = const Value.absent(),
                Value<bool> isGoalEvent = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> healthWorkoutId = const Value.absent(),
                Value<double?> completionPct = const Value.absent(),
                Value<double?> timeInZonePct = const Value.absent(),
                Value<double?> aboveZonePct = const Value.absent(),
                Value<double?> avgHr = const Value.absent(),
                Value<double?> maxHr = const Value.absent(),
                Value<double?> hrDriftPct = const Value.absent(),
                Value<double?> hrRecovery1m = const Value.absent(),
                Value<double?> load = const Value.absent(),
                Value<double?> distanceM = const Value.absent(),
                Value<String?> zoneSecondsJson = const Value.absent(),
                Value<String?> levelsJson = const Value.absent(),
                Value<String?> rating = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> xpEarned = const Value.absent(),
              }) => CardioSessionsCompanion(
                id: id,
                planKey: planKey,
                week: week,
                startedAt: startedAt,
                endedAt: endedAt,
                status: status,
                type: type,
                modality: modality,
                actualModality: actualModality,
                ladderStep: ladderStep,
                stepsJson: stepsJson,
                plannedSeconds: plannedSeconds,
                plannedLoad: plannedLoad,
                isGoalEvent: isGoalEvent,
                source: source,
                healthWorkoutId: healthWorkoutId,
                completionPct: completionPct,
                timeInZonePct: timeInZonePct,
                aboveZonePct: aboveZonePct,
                avgHr: avgHr,
                maxHr: maxHr,
                hrDriftPct: hrDriftPct,
                hrRecovery1m: hrRecovery1m,
                load: load,
                distanceM: distanceM,
                zoneSecondsJson: zoneSecondsJson,
                levelsJson: levelsJson,
                rating: rating,
                notes: notes,
                xpEarned: xpEarned,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> planKey = const Value.absent(),
                Value<int?> week = const Value.absent(),
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                required String type,
                required String modality,
                Value<String?> actualModality = const Value.absent(),
                Value<int?> ladderStep = const Value.absent(),
                Value<String> stepsJson = const Value.absent(),
                Value<int> plannedSeconds = const Value.absent(),
                Value<double> plannedLoad = const Value.absent(),
                Value<bool> isGoalEvent = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> healthWorkoutId = const Value.absent(),
                Value<double?> completionPct = const Value.absent(),
                Value<double?> timeInZonePct = const Value.absent(),
                Value<double?> aboveZonePct = const Value.absent(),
                Value<double?> avgHr = const Value.absent(),
                Value<double?> maxHr = const Value.absent(),
                Value<double?> hrDriftPct = const Value.absent(),
                Value<double?> hrRecovery1m = const Value.absent(),
                Value<double?> load = const Value.absent(),
                Value<double?> distanceM = const Value.absent(),
                Value<String?> zoneSecondsJson = const Value.absent(),
                Value<String?> levelsJson = const Value.absent(),
                Value<String?> rating = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int> xpEarned = const Value.absent(),
              }) => CardioSessionsCompanion.insert(
                id: id,
                planKey: planKey,
                week: week,
                startedAt: startedAt,
                endedAt: endedAt,
                status: status,
                type: type,
                modality: modality,
                actualModality: actualModality,
                ladderStep: ladderStep,
                stepsJson: stepsJson,
                plannedSeconds: plannedSeconds,
                plannedLoad: plannedLoad,
                isGoalEvent: isGoalEvent,
                source: source,
                healthWorkoutId: healthWorkoutId,
                completionPct: completionPct,
                timeInZonePct: timeInZonePct,
                aboveZonePct: aboveZonePct,
                avgHr: avgHr,
                maxHr: maxHr,
                hrDriftPct: hrDriftPct,
                hrRecovery1m: hrRecovery1m,
                load: load,
                distanceM: distanceM,
                zoneSecondsJson: zoneSecondsJson,
                levelsJson: levelsJson,
                rating: rating,
                notes: notes,
                xpEarned: xpEarned,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CardioSessionsTable, CardioSession>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CardioSessionsTable,
                    CardioSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CardioSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CardioSessionsTable,
      CardioSession,
      $$CardioSessionsTableFilterComposer,
      $$CardioSessionsTableOrderingComposer,
      $$CardioSessionsTableAnnotationComposer,
      $$CardioSessionsTableCreateCompanionBuilder,
      $$CardioSessionsTableUpdateCompanionBuilder,
      (
        CardioSession,
        BaseReferences<_$AppDatabase, $CardioSessionsTable, CardioSession>,
      ),
      CardioSession,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ExercisesTableTableManager get exercises =>
      $$ExercisesTableTableManager(_db, _db.exercises);
  $$RoutinesTableTableManager get routines =>
      $$RoutinesTableTableManager(_db, _db.routines);
  $$RoutineExercisesTableTableManager get routineExercises =>
      $$RoutineExercisesTableTableManager(_db, _db.routineExercises);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$SessionExercisesTableTableManager get sessionExercises =>
      $$SessionExercisesTableTableManager(_db, _db.sessionExercises);
  $$WorkoutSetsTableTableManager get workoutSets =>
      $$WorkoutSetsTableTableManager(_db, _db.workoutSets);
  $$DailyMetricsTableTableManager get dailyMetrics =>
      $$DailyMetricsTableTableManager(_db, _db.dailyMetrics);
  $$BodyWeightsTableTableManager get bodyWeights =>
      $$BodyWeightsTableTableManager(_db, _db.bodyWeights);
  $$EgoFreezesTableTableManager get egoFreezes =>
      $$EgoFreezesTableTableManager(_db, _db.egoFreezes);
  $$XpEventsTableTableManager get xpEvents =>
      $$XpEventsTableTableManager(_db, _db.xpEvents);
  $$AchievementsUnlockedTableTableManager get achievementsUnlocked =>
      $$AchievementsUnlockedTableTableManager(_db, _db.achievementsUnlocked);
  $$QuestsTableTableManager get quests =>
      $$QuestsTableTableManager(_db, _db.quests);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$MediaMatchesTableTableManager get mediaMatches =>
      $$MediaMatchesTableTableManager(_db, _db.mediaMatches);
  $$PinnedVideosTableTableManager get pinnedVideos =>
      $$PinnedVideosTableTableManager(_db, _db.pinnedVideos);
  $$EdbV2MapsTableTableManager get edbV2Maps =>
      $$EdbV2MapsTableTableManager(_db, _db.edbV2Maps);
  $$CardioSessionsTableTableManager get cardioSessions =>
      $$CardioSessionsTableTableManager(_db, _db.cardioSessions);
}
