// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $WalletsTable extends Wallets with TableInfo<$WalletsTable, Dompet> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WalletsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _namaMeta = const VerificationMeta('nama');
  @override
  late final GeneratedColumn<String> nama = GeneratedColumn<String>(
    'nama',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 40,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipeMeta = const VerificationMeta('tipe');
  @override
  late final GeneratedColumn<String> tipe = GeneratedColumn<String>(
    'tipe',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(TipeDompet.tunai),
  );
  static const VerificationMeta _saldoAwalMeta = const VerificationMeta(
    'saldoAwal',
  );
  @override
  late final GeneratedColumn<int> saldoAwal = GeneratedColumn<int>(
    'saldo_awal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _ikonMeta = const VerificationMeta('ikon');
  @override
  late final GeneratedColumn<String> ikon = GeneratedColumn<String>(
    'ikon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('wallet'),
  );
  static const VerificationMeta _warnaMeta = const VerificationMeta('warna');
  @override
  late final GeneratedColumn<int> warna = GeneratedColumn<int>(
    'warna',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0xFF1E6B4E),
  );
  static const VerificationMeta _urutanMeta = const VerificationMeta('urutan');
  @override
  late final GeneratedColumn<int> urutan = GeneratedColumn<int>(
    'urutan',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _diarsipkanMeta = const VerificationMeta(
    'diarsipkan',
  );
  @override
  late final GeneratedColumn<bool> diarsipkan = GeneratedColumn<bool>(
    'diarsipkan',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("diarsipkan" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dibuatPadaMeta = const VerificationMeta(
    'dibuatPada',
  );
  @override
  late final GeneratedColumn<int> dibuatPada = GeneratedColumn<int>(
    'dibuat_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _diubahPadaMeta = const VerificationMeta(
    'diubahPada',
  );
  @override
  late final GeneratedColumn<int> diubahPada = GeneratedColumn<int>(
    'diubah_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dihapusPadaMeta = const VerificationMeta(
    'dihapusPada',
  );
  @override
  late final GeneratedColumn<int> dihapusPada = GeneratedColumn<int>(
    'dihapus_pada',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nama,
    tipe,
    saldoAwal,
    ikon,
    warna,
    urutan,
    diarsipkan,
    dibuatPada,
    diubahPada,
    dihapusPada,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'wallets';
  @override
  VerificationContext validateIntegrity(
    Insertable<Dompet> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nama')) {
      context.handle(
        _namaMeta,
        nama.isAcceptableOrUnknown(data['nama']!, _namaMeta),
      );
    } else if (isInserting) {
      context.missing(_namaMeta);
    }
    if (data.containsKey('tipe')) {
      context.handle(
        _tipeMeta,
        tipe.isAcceptableOrUnknown(data['tipe']!, _tipeMeta),
      );
    }
    if (data.containsKey('saldo_awal')) {
      context.handle(
        _saldoAwalMeta,
        saldoAwal.isAcceptableOrUnknown(data['saldo_awal']!, _saldoAwalMeta),
      );
    }
    if (data.containsKey('ikon')) {
      context.handle(
        _ikonMeta,
        ikon.isAcceptableOrUnknown(data['ikon']!, _ikonMeta),
      );
    }
    if (data.containsKey('warna')) {
      context.handle(
        _warnaMeta,
        warna.isAcceptableOrUnknown(data['warna']!, _warnaMeta),
      );
    }
    if (data.containsKey('urutan')) {
      context.handle(
        _urutanMeta,
        urutan.isAcceptableOrUnknown(data['urutan']!, _urutanMeta),
      );
    }
    if (data.containsKey('diarsipkan')) {
      context.handle(
        _diarsipkanMeta,
        diarsipkan.isAcceptableOrUnknown(data['diarsipkan']!, _diarsipkanMeta),
      );
    }
    if (data.containsKey('dibuat_pada')) {
      context.handle(
        _dibuatPadaMeta,
        dibuatPada.isAcceptableOrUnknown(data['dibuat_pada']!, _dibuatPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_dibuatPadaMeta);
    }
    if (data.containsKey('diubah_pada')) {
      context.handle(
        _diubahPadaMeta,
        diubahPada.isAcceptableOrUnknown(data['diubah_pada']!, _diubahPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_diubahPadaMeta);
    }
    if (data.containsKey('dihapus_pada')) {
      context.handle(
        _dihapusPadaMeta,
        dihapusPada.isAcceptableOrUnknown(
          data['dihapus_pada']!,
          _dihapusPadaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Dompet map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Dompet(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      nama: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama'],
      )!,
      tipe: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipe'],
      )!,
      saldoAwal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}saldo_awal'],
      )!,
      ikon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ikon'],
      )!,
      warna: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}warna'],
      )!,
      urutan: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}urutan'],
      )!,
      diarsipkan: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}diarsipkan'],
      )!,
      dibuatPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dibuat_pada'],
      )!,
      diubahPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}diubah_pada'],
      )!,
      dihapusPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dihapus_pada'],
      ),
    );
  }

  @override
  $WalletsTable createAlias(String alias) {
    return $WalletsTable(attachedDatabase, alias);
  }
}

class Dompet extends DataClass implements Insertable<Dompet> {
  final String id;
  final String nama;
  final String tipe;
  final int saldoAwal;
  final String ikon;
  final int warna;
  final int urutan;
  final bool diarsipkan;
  final int dibuatPada;
  final int diubahPada;
  final int? dihapusPada;
  const Dompet({
    required this.id,
    required this.nama,
    required this.tipe,
    required this.saldoAwal,
    required this.ikon,
    required this.warna,
    required this.urutan,
    required this.diarsipkan,
    required this.dibuatPada,
    required this.diubahPada,
    this.dihapusPada,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nama'] = Variable<String>(nama);
    map['tipe'] = Variable<String>(tipe);
    map['saldo_awal'] = Variable<int>(saldoAwal);
    map['ikon'] = Variable<String>(ikon);
    map['warna'] = Variable<int>(warna);
    map['urutan'] = Variable<int>(urutan);
    map['diarsipkan'] = Variable<bool>(diarsipkan);
    map['dibuat_pada'] = Variable<int>(dibuatPada);
    map['diubah_pada'] = Variable<int>(diubahPada);
    if (!nullToAbsent || dihapusPada != null) {
      map['dihapus_pada'] = Variable<int>(dihapusPada);
    }
    return map;
  }

  WalletsCompanion toCompanion(bool nullToAbsent) {
    return WalletsCompanion(
      id: Value(id),
      nama: Value(nama),
      tipe: Value(tipe),
      saldoAwal: Value(saldoAwal),
      ikon: Value(ikon),
      warna: Value(warna),
      urutan: Value(urutan),
      diarsipkan: Value(diarsipkan),
      dibuatPada: Value(dibuatPada),
      diubahPada: Value(diubahPada),
      dihapusPada: dihapusPada == null && nullToAbsent
          ? const Value.absent()
          : Value(dihapusPada),
    );
  }

  factory Dompet.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Dompet(
      id: serializer.fromJson<String>(json['id']),
      nama: serializer.fromJson<String>(json['nama']),
      tipe: serializer.fromJson<String>(json['tipe']),
      saldoAwal: serializer.fromJson<int>(json['saldoAwal']),
      ikon: serializer.fromJson<String>(json['ikon']),
      warna: serializer.fromJson<int>(json['warna']),
      urutan: serializer.fromJson<int>(json['urutan']),
      diarsipkan: serializer.fromJson<bool>(json['diarsipkan']),
      dibuatPada: serializer.fromJson<int>(json['dibuatPada']),
      diubahPada: serializer.fromJson<int>(json['diubahPada']),
      dihapusPada: serializer.fromJson<int?>(json['dihapusPada']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nama': serializer.toJson<String>(nama),
      'tipe': serializer.toJson<String>(tipe),
      'saldoAwal': serializer.toJson<int>(saldoAwal),
      'ikon': serializer.toJson<String>(ikon),
      'warna': serializer.toJson<int>(warna),
      'urutan': serializer.toJson<int>(urutan),
      'diarsipkan': serializer.toJson<bool>(diarsipkan),
      'dibuatPada': serializer.toJson<int>(dibuatPada),
      'diubahPada': serializer.toJson<int>(diubahPada),
      'dihapusPada': serializer.toJson<int?>(dihapusPada),
    };
  }

  Dompet copyWith({
    String? id,
    String? nama,
    String? tipe,
    int? saldoAwal,
    String? ikon,
    int? warna,
    int? urutan,
    bool? diarsipkan,
    int? dibuatPada,
    int? diubahPada,
    Value<int?> dihapusPada = const Value.absent(),
  }) => Dompet(
    id: id ?? this.id,
    nama: nama ?? this.nama,
    tipe: tipe ?? this.tipe,
    saldoAwal: saldoAwal ?? this.saldoAwal,
    ikon: ikon ?? this.ikon,
    warna: warna ?? this.warna,
    urutan: urutan ?? this.urutan,
    diarsipkan: diarsipkan ?? this.diarsipkan,
    dibuatPada: dibuatPada ?? this.dibuatPada,
    diubahPada: diubahPada ?? this.diubahPada,
    dihapusPada: dihapusPada.present ? dihapusPada.value : this.dihapusPada,
  );
  Dompet copyWithCompanion(WalletsCompanion data) {
    return Dompet(
      id: data.id.present ? data.id.value : this.id,
      nama: data.nama.present ? data.nama.value : this.nama,
      tipe: data.tipe.present ? data.tipe.value : this.tipe,
      saldoAwal: data.saldoAwal.present ? data.saldoAwal.value : this.saldoAwal,
      ikon: data.ikon.present ? data.ikon.value : this.ikon,
      warna: data.warna.present ? data.warna.value : this.warna,
      urutan: data.urutan.present ? data.urutan.value : this.urutan,
      diarsipkan: data.diarsipkan.present
          ? data.diarsipkan.value
          : this.diarsipkan,
      dibuatPada: data.dibuatPada.present
          ? data.dibuatPada.value
          : this.dibuatPada,
      diubahPada: data.diubahPada.present
          ? data.diubahPada.value
          : this.diubahPada,
      dihapusPada: data.dihapusPada.present
          ? data.dihapusPada.value
          : this.dihapusPada,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Dompet(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('tipe: $tipe, ')
          ..write('saldoAwal: $saldoAwal, ')
          ..write('ikon: $ikon, ')
          ..write('warna: $warna, ')
          ..write('urutan: $urutan, ')
          ..write('diarsipkan: $diarsipkan, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nama,
    tipe,
    saldoAwal,
    ikon,
    warna,
    urutan,
    diarsipkan,
    dibuatPada,
    diubahPada,
    dihapusPada,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Dompet &&
          other.id == this.id &&
          other.nama == this.nama &&
          other.tipe == this.tipe &&
          other.saldoAwal == this.saldoAwal &&
          other.ikon == this.ikon &&
          other.warna == this.warna &&
          other.urutan == this.urutan &&
          other.diarsipkan == this.diarsipkan &&
          other.dibuatPada == this.dibuatPada &&
          other.diubahPada == this.diubahPada &&
          other.dihapusPada == this.dihapusPada);
}

class WalletsCompanion extends UpdateCompanion<Dompet> {
  final Value<String> id;
  final Value<String> nama;
  final Value<String> tipe;
  final Value<int> saldoAwal;
  final Value<String> ikon;
  final Value<int> warna;
  final Value<int> urutan;
  final Value<bool> diarsipkan;
  final Value<int> dibuatPada;
  final Value<int> diubahPada;
  final Value<int?> dihapusPada;
  final Value<int> rowid;
  const WalletsCompanion({
    this.id = const Value.absent(),
    this.nama = const Value.absent(),
    this.tipe = const Value.absent(),
    this.saldoAwal = const Value.absent(),
    this.ikon = const Value.absent(),
    this.warna = const Value.absent(),
    this.urutan = const Value.absent(),
    this.diarsipkan = const Value.absent(),
    this.dibuatPada = const Value.absent(),
    this.diubahPada = const Value.absent(),
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WalletsCompanion.insert({
    required String id,
    required String nama,
    this.tipe = const Value.absent(),
    this.saldoAwal = const Value.absent(),
    this.ikon = const Value.absent(),
    this.warna = const Value.absent(),
    this.urutan = const Value.absent(),
    this.diarsipkan = const Value.absent(),
    required int dibuatPada,
    required int diubahPada,
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nama = Value(nama),
       dibuatPada = Value(dibuatPada),
       diubahPada = Value(diubahPada);
  static Insertable<Dompet> custom({
    Expression<String>? id,
    Expression<String>? nama,
    Expression<String>? tipe,
    Expression<int>? saldoAwal,
    Expression<String>? ikon,
    Expression<int>? warna,
    Expression<int>? urutan,
    Expression<bool>? diarsipkan,
    Expression<int>? dibuatPada,
    Expression<int>? diubahPada,
    Expression<int>? dihapusPada,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nama != null) 'nama': nama,
      if (tipe != null) 'tipe': tipe,
      if (saldoAwal != null) 'saldo_awal': saldoAwal,
      if (ikon != null) 'ikon': ikon,
      if (warna != null) 'warna': warna,
      if (urutan != null) 'urutan': urutan,
      if (diarsipkan != null) 'diarsipkan': diarsipkan,
      if (dibuatPada != null) 'dibuat_pada': dibuatPada,
      if (diubahPada != null) 'diubah_pada': diubahPada,
      if (dihapusPada != null) 'dihapus_pada': dihapusPada,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WalletsCompanion copyWith({
    Value<String>? id,
    Value<String>? nama,
    Value<String>? tipe,
    Value<int>? saldoAwal,
    Value<String>? ikon,
    Value<int>? warna,
    Value<int>? urutan,
    Value<bool>? diarsipkan,
    Value<int>? dibuatPada,
    Value<int>? diubahPada,
    Value<int?>? dihapusPada,
    Value<int>? rowid,
  }) {
    return WalletsCompanion(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      tipe: tipe ?? this.tipe,
      saldoAwal: saldoAwal ?? this.saldoAwal,
      ikon: ikon ?? this.ikon,
      warna: warna ?? this.warna,
      urutan: urutan ?? this.urutan,
      diarsipkan: diarsipkan ?? this.diarsipkan,
      dibuatPada: dibuatPada ?? this.dibuatPada,
      diubahPada: diubahPada ?? this.diubahPada,
      dihapusPada: dihapusPada ?? this.dihapusPada,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nama.present) {
      map['nama'] = Variable<String>(nama.value);
    }
    if (tipe.present) {
      map['tipe'] = Variable<String>(tipe.value);
    }
    if (saldoAwal.present) {
      map['saldo_awal'] = Variable<int>(saldoAwal.value);
    }
    if (ikon.present) {
      map['ikon'] = Variable<String>(ikon.value);
    }
    if (warna.present) {
      map['warna'] = Variable<int>(warna.value);
    }
    if (urutan.present) {
      map['urutan'] = Variable<int>(urutan.value);
    }
    if (diarsipkan.present) {
      map['diarsipkan'] = Variable<bool>(diarsipkan.value);
    }
    if (dibuatPada.present) {
      map['dibuat_pada'] = Variable<int>(dibuatPada.value);
    }
    if (diubahPada.present) {
      map['diubah_pada'] = Variable<int>(diubahPada.value);
    }
    if (dihapusPada.present) {
      map['dihapus_pada'] = Variable<int>(dihapusPada.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WalletsCompanion(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('tipe: $tipe, ')
          ..write('saldoAwal: $saldoAwal, ')
          ..write('ikon: $ikon, ')
          ..write('warna: $warna, ')
          ..write('urutan: $urutan, ')
          ..write('diarsipkan: $diarsipkan, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, Kategori> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _namaMeta = const VerificationMeta('nama');
  @override
  late final GeneratedColumn<String> nama = GeneratedColumn<String>(
    'nama',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 40,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipeMeta = const VerificationMeta('tipe');
  @override
  late final GeneratedColumn<String> tipe = GeneratedColumn<String>(
    'tipe',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ikonMeta = const VerificationMeta('ikon');
  @override
  late final GeneratedColumn<String> ikon = GeneratedColumn<String>(
    'ikon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _warnaMeta = const VerificationMeta('warna');
  @override
  late final GeneratedColumn<int> warna = GeneratedColumn<int>(
    'warna',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urutanMeta = const VerificationMeta('urutan');
  @override
  late final GeneratedColumn<int> urutan = GeneratedColumn<int>(
    'urutan',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bawaanMeta = const VerificationMeta('bawaan');
  @override
  late final GeneratedColumn<bool> bawaan = GeneratedColumn<bool>(
    'bawaan',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("bawaan" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dibuatPadaMeta = const VerificationMeta(
    'dibuatPada',
  );
  @override
  late final GeneratedColumn<int> dibuatPada = GeneratedColumn<int>(
    'dibuat_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _diubahPadaMeta = const VerificationMeta(
    'diubahPada',
  );
  @override
  late final GeneratedColumn<int> diubahPada = GeneratedColumn<int>(
    'diubah_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dihapusPadaMeta = const VerificationMeta(
    'dihapusPada',
  );
  @override
  late final GeneratedColumn<int> dihapusPada = GeneratedColumn<int>(
    'dihapus_pada',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nama,
    tipe,
    ikon,
    warna,
    urutan,
    bawaan,
    dibuatPada,
    diubahPada,
    dihapusPada,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<Kategori> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nama')) {
      context.handle(
        _namaMeta,
        nama.isAcceptableOrUnknown(data['nama']!, _namaMeta),
      );
    } else if (isInserting) {
      context.missing(_namaMeta);
    }
    if (data.containsKey('tipe')) {
      context.handle(
        _tipeMeta,
        tipe.isAcceptableOrUnknown(data['tipe']!, _tipeMeta),
      );
    } else if (isInserting) {
      context.missing(_tipeMeta);
    }
    if (data.containsKey('ikon')) {
      context.handle(
        _ikonMeta,
        ikon.isAcceptableOrUnknown(data['ikon']!, _ikonMeta),
      );
    } else if (isInserting) {
      context.missing(_ikonMeta);
    }
    if (data.containsKey('warna')) {
      context.handle(
        _warnaMeta,
        warna.isAcceptableOrUnknown(data['warna']!, _warnaMeta),
      );
    } else if (isInserting) {
      context.missing(_warnaMeta);
    }
    if (data.containsKey('urutan')) {
      context.handle(
        _urutanMeta,
        urutan.isAcceptableOrUnknown(data['urutan']!, _urutanMeta),
      );
    }
    if (data.containsKey('bawaan')) {
      context.handle(
        _bawaanMeta,
        bawaan.isAcceptableOrUnknown(data['bawaan']!, _bawaanMeta),
      );
    }
    if (data.containsKey('dibuat_pada')) {
      context.handle(
        _dibuatPadaMeta,
        dibuatPada.isAcceptableOrUnknown(data['dibuat_pada']!, _dibuatPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_dibuatPadaMeta);
    }
    if (data.containsKey('diubah_pada')) {
      context.handle(
        _diubahPadaMeta,
        diubahPada.isAcceptableOrUnknown(data['diubah_pada']!, _diubahPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_diubahPadaMeta);
    }
    if (data.containsKey('dihapus_pada')) {
      context.handle(
        _dihapusPadaMeta,
        dihapusPada.isAcceptableOrUnknown(
          data['dihapus_pada']!,
          _dihapusPadaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Kategori map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Kategori(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      nama: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama'],
      )!,
      tipe: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipe'],
      )!,
      ikon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ikon'],
      )!,
      warna: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}warna'],
      )!,
      urutan: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}urutan'],
      )!,
      bawaan: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}bawaan'],
      )!,
      dibuatPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dibuat_pada'],
      )!,
      diubahPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}diubah_pada'],
      )!,
      dihapusPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dihapus_pada'],
      ),
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }
}

class Kategori extends DataClass implements Insertable<Kategori> {
  final String id;
  final String nama;
  final String tipe;
  final String ikon;
  final int warna;
  final int urutan;
  final bool bawaan;
  final int dibuatPada;
  final int diubahPada;
  final int? dihapusPada;
  const Kategori({
    required this.id,
    required this.nama,
    required this.tipe,
    required this.ikon,
    required this.warna,
    required this.urutan,
    required this.bawaan,
    required this.dibuatPada,
    required this.diubahPada,
    this.dihapusPada,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nama'] = Variable<String>(nama);
    map['tipe'] = Variable<String>(tipe);
    map['ikon'] = Variable<String>(ikon);
    map['warna'] = Variable<int>(warna);
    map['urutan'] = Variable<int>(urutan);
    map['bawaan'] = Variable<bool>(bawaan);
    map['dibuat_pada'] = Variable<int>(dibuatPada);
    map['diubah_pada'] = Variable<int>(diubahPada);
    if (!nullToAbsent || dihapusPada != null) {
      map['dihapus_pada'] = Variable<int>(dihapusPada);
    }
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      id: Value(id),
      nama: Value(nama),
      tipe: Value(tipe),
      ikon: Value(ikon),
      warna: Value(warna),
      urutan: Value(urutan),
      bawaan: Value(bawaan),
      dibuatPada: Value(dibuatPada),
      diubahPada: Value(diubahPada),
      dihapusPada: dihapusPada == null && nullToAbsent
          ? const Value.absent()
          : Value(dihapusPada),
    );
  }

  factory Kategori.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Kategori(
      id: serializer.fromJson<String>(json['id']),
      nama: serializer.fromJson<String>(json['nama']),
      tipe: serializer.fromJson<String>(json['tipe']),
      ikon: serializer.fromJson<String>(json['ikon']),
      warna: serializer.fromJson<int>(json['warna']),
      urutan: serializer.fromJson<int>(json['urutan']),
      bawaan: serializer.fromJson<bool>(json['bawaan']),
      dibuatPada: serializer.fromJson<int>(json['dibuatPada']),
      diubahPada: serializer.fromJson<int>(json['diubahPada']),
      dihapusPada: serializer.fromJson<int?>(json['dihapusPada']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nama': serializer.toJson<String>(nama),
      'tipe': serializer.toJson<String>(tipe),
      'ikon': serializer.toJson<String>(ikon),
      'warna': serializer.toJson<int>(warna),
      'urutan': serializer.toJson<int>(urutan),
      'bawaan': serializer.toJson<bool>(bawaan),
      'dibuatPada': serializer.toJson<int>(dibuatPada),
      'diubahPada': serializer.toJson<int>(diubahPada),
      'dihapusPada': serializer.toJson<int?>(dihapusPada),
    };
  }

  Kategori copyWith({
    String? id,
    String? nama,
    String? tipe,
    String? ikon,
    int? warna,
    int? urutan,
    bool? bawaan,
    int? dibuatPada,
    int? diubahPada,
    Value<int?> dihapusPada = const Value.absent(),
  }) => Kategori(
    id: id ?? this.id,
    nama: nama ?? this.nama,
    tipe: tipe ?? this.tipe,
    ikon: ikon ?? this.ikon,
    warna: warna ?? this.warna,
    urutan: urutan ?? this.urutan,
    bawaan: bawaan ?? this.bawaan,
    dibuatPada: dibuatPada ?? this.dibuatPada,
    diubahPada: diubahPada ?? this.diubahPada,
    dihapusPada: dihapusPada.present ? dihapusPada.value : this.dihapusPada,
  );
  Kategori copyWithCompanion(CategoriesCompanion data) {
    return Kategori(
      id: data.id.present ? data.id.value : this.id,
      nama: data.nama.present ? data.nama.value : this.nama,
      tipe: data.tipe.present ? data.tipe.value : this.tipe,
      ikon: data.ikon.present ? data.ikon.value : this.ikon,
      warna: data.warna.present ? data.warna.value : this.warna,
      urutan: data.urutan.present ? data.urutan.value : this.urutan,
      bawaan: data.bawaan.present ? data.bawaan.value : this.bawaan,
      dibuatPada: data.dibuatPada.present
          ? data.dibuatPada.value
          : this.dibuatPada,
      diubahPada: data.diubahPada.present
          ? data.diubahPada.value
          : this.diubahPada,
      dihapusPada: data.dihapusPada.present
          ? data.dihapusPada.value
          : this.dihapusPada,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Kategori(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('tipe: $tipe, ')
          ..write('ikon: $ikon, ')
          ..write('warna: $warna, ')
          ..write('urutan: $urutan, ')
          ..write('bawaan: $bawaan, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nama,
    tipe,
    ikon,
    warna,
    urutan,
    bawaan,
    dibuatPada,
    diubahPada,
    dihapusPada,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Kategori &&
          other.id == this.id &&
          other.nama == this.nama &&
          other.tipe == this.tipe &&
          other.ikon == this.ikon &&
          other.warna == this.warna &&
          other.urutan == this.urutan &&
          other.bawaan == this.bawaan &&
          other.dibuatPada == this.dibuatPada &&
          other.diubahPada == this.diubahPada &&
          other.dihapusPada == this.dihapusPada);
}

class CategoriesCompanion extends UpdateCompanion<Kategori> {
  final Value<String> id;
  final Value<String> nama;
  final Value<String> tipe;
  final Value<String> ikon;
  final Value<int> warna;
  final Value<int> urutan;
  final Value<bool> bawaan;
  final Value<int> dibuatPada;
  final Value<int> diubahPada;
  final Value<int?> dihapusPada;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.id = const Value.absent(),
    this.nama = const Value.absent(),
    this.tipe = const Value.absent(),
    this.ikon = const Value.absent(),
    this.warna = const Value.absent(),
    this.urutan = const Value.absent(),
    this.bawaan = const Value.absent(),
    this.dibuatPada = const Value.absent(),
    this.diubahPada = const Value.absent(),
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    required String id,
    required String nama,
    required String tipe,
    required String ikon,
    required int warna,
    this.urutan = const Value.absent(),
    this.bawaan = const Value.absent(),
    required int dibuatPada,
    required int diubahPada,
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nama = Value(nama),
       tipe = Value(tipe),
       ikon = Value(ikon),
       warna = Value(warna),
       dibuatPada = Value(dibuatPada),
       diubahPada = Value(diubahPada);
  static Insertable<Kategori> custom({
    Expression<String>? id,
    Expression<String>? nama,
    Expression<String>? tipe,
    Expression<String>? ikon,
    Expression<int>? warna,
    Expression<int>? urutan,
    Expression<bool>? bawaan,
    Expression<int>? dibuatPada,
    Expression<int>? diubahPada,
    Expression<int>? dihapusPada,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nama != null) 'nama': nama,
      if (tipe != null) 'tipe': tipe,
      if (ikon != null) 'ikon': ikon,
      if (warna != null) 'warna': warna,
      if (urutan != null) 'urutan': urutan,
      if (bawaan != null) 'bawaan': bawaan,
      if (dibuatPada != null) 'dibuat_pada': dibuatPada,
      if (diubahPada != null) 'diubah_pada': diubahPada,
      if (dihapusPada != null) 'dihapus_pada': dihapusPada,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith({
    Value<String>? id,
    Value<String>? nama,
    Value<String>? tipe,
    Value<String>? ikon,
    Value<int>? warna,
    Value<int>? urutan,
    Value<bool>? bawaan,
    Value<int>? dibuatPada,
    Value<int>? diubahPada,
    Value<int?>? dihapusPada,
    Value<int>? rowid,
  }) {
    return CategoriesCompanion(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      tipe: tipe ?? this.tipe,
      ikon: ikon ?? this.ikon,
      warna: warna ?? this.warna,
      urutan: urutan ?? this.urutan,
      bawaan: bawaan ?? this.bawaan,
      dibuatPada: dibuatPada ?? this.dibuatPada,
      diubahPada: diubahPada ?? this.diubahPada,
      dihapusPada: dihapusPada ?? this.dihapusPada,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nama.present) {
      map['nama'] = Variable<String>(nama.value);
    }
    if (tipe.present) {
      map['tipe'] = Variable<String>(tipe.value);
    }
    if (ikon.present) {
      map['ikon'] = Variable<String>(ikon.value);
    }
    if (warna.present) {
      map['warna'] = Variable<int>(warna.value);
    }
    if (urutan.present) {
      map['urutan'] = Variable<int>(urutan.value);
    }
    if (bawaan.present) {
      map['bawaan'] = Variable<bool>(bawaan.value);
    }
    if (dibuatPada.present) {
      map['dibuat_pada'] = Variable<int>(dibuatPada.value);
    }
    if (diubahPada.present) {
      map['diubah_pada'] = Variable<int>(diubahPada.value);
    }
    if (dihapusPada.present) {
      map['dihapus_pada'] = Variable<int>(dihapusPada.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('tipe: $tipe, ')
          ..write('ikon: $ikon, ')
          ..write('warna: $warna, ')
          ..write('urutan: $urutan, ')
          ..write('bawaan: $bawaan, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavingGoalsTable extends SavingGoals
    with TableInfo<$SavingGoalsTable, TargetTabungan> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavingGoalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _namaMeta = const VerificationMeta('nama');
  @override
  late final GeneratedColumn<String> nama = GeneratedColumn<String>(
    'nama',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 60,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetNominalMeta = const VerificationMeta(
    'targetNominal',
  );
  @override
  late final GeneratedColumn<int> targetNominal = GeneratedColumn<int>(
    'target_nominal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tenggatMeta = const VerificationMeta(
    'tenggat',
  );
  @override
  late final GeneratedColumn<int> tenggat = GeneratedColumn<int>(
    'tenggat',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ikonMeta = const VerificationMeta('ikon');
  @override
  late final GeneratedColumn<String> ikon = GeneratedColumn<String>(
    'ikon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('savings'),
  );
  static const VerificationMeta _warnaMeta = const VerificationMeta('warna');
  @override
  late final GeneratedColumn<int> warna = GeneratedColumn<int>(
    'warna',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0xFF1E6B4E),
  );
  static const VerificationMeta _tercapaiPadaMeta = const VerificationMeta(
    'tercapaiPada',
  );
  @override
  late final GeneratedColumn<int> tercapaiPada = GeneratedColumn<int>(
    'tercapai_pada',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dibuatPadaMeta = const VerificationMeta(
    'dibuatPada',
  );
  @override
  late final GeneratedColumn<int> dibuatPada = GeneratedColumn<int>(
    'dibuat_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _diubahPadaMeta = const VerificationMeta(
    'diubahPada',
  );
  @override
  late final GeneratedColumn<int> diubahPada = GeneratedColumn<int>(
    'diubah_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dihapusPadaMeta = const VerificationMeta(
    'dihapusPada',
  );
  @override
  late final GeneratedColumn<int> dihapusPada = GeneratedColumn<int>(
    'dihapus_pada',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nama,
    targetNominal,
    tenggat,
    ikon,
    warna,
    tercapaiPada,
    dibuatPada,
    diubahPada,
    dihapusPada,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saving_goals';
  @override
  VerificationContext validateIntegrity(
    Insertable<TargetTabungan> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nama')) {
      context.handle(
        _namaMeta,
        nama.isAcceptableOrUnknown(data['nama']!, _namaMeta),
      );
    } else if (isInserting) {
      context.missing(_namaMeta);
    }
    if (data.containsKey('target_nominal')) {
      context.handle(
        _targetNominalMeta,
        targetNominal.isAcceptableOrUnknown(
          data['target_nominal']!,
          _targetNominalMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_targetNominalMeta);
    }
    if (data.containsKey('tenggat')) {
      context.handle(
        _tenggatMeta,
        tenggat.isAcceptableOrUnknown(data['tenggat']!, _tenggatMeta),
      );
    }
    if (data.containsKey('ikon')) {
      context.handle(
        _ikonMeta,
        ikon.isAcceptableOrUnknown(data['ikon']!, _ikonMeta),
      );
    }
    if (data.containsKey('warna')) {
      context.handle(
        _warnaMeta,
        warna.isAcceptableOrUnknown(data['warna']!, _warnaMeta),
      );
    }
    if (data.containsKey('tercapai_pada')) {
      context.handle(
        _tercapaiPadaMeta,
        tercapaiPada.isAcceptableOrUnknown(
          data['tercapai_pada']!,
          _tercapaiPadaMeta,
        ),
      );
    }
    if (data.containsKey('dibuat_pada')) {
      context.handle(
        _dibuatPadaMeta,
        dibuatPada.isAcceptableOrUnknown(data['dibuat_pada']!, _dibuatPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_dibuatPadaMeta);
    }
    if (data.containsKey('diubah_pada')) {
      context.handle(
        _diubahPadaMeta,
        diubahPada.isAcceptableOrUnknown(data['diubah_pada']!, _diubahPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_diubahPadaMeta);
    }
    if (data.containsKey('dihapus_pada')) {
      context.handle(
        _dihapusPadaMeta,
        dihapusPada.isAcceptableOrUnknown(
          data['dihapus_pada']!,
          _dihapusPadaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TargetTabungan map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TargetTabungan(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      nama: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama'],
      )!,
      targetNominal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_nominal'],
      )!,
      tenggat: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tenggat'],
      ),
      ikon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ikon'],
      )!,
      warna: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}warna'],
      )!,
      tercapaiPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tercapai_pada'],
      ),
      dibuatPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dibuat_pada'],
      )!,
      diubahPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}diubah_pada'],
      )!,
      dihapusPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dihapus_pada'],
      ),
    );
  }

  @override
  $SavingGoalsTable createAlias(String alias) {
    return $SavingGoalsTable(attachedDatabase, alias);
  }
}

class TargetTabungan extends DataClass implements Insertable<TargetTabungan> {
  final String id;
  final String nama;
  final int targetNominal;
  final int? tenggat;
  final String ikon;
  final int warna;
  final int? tercapaiPada;
  final int dibuatPada;
  final int diubahPada;
  final int? dihapusPada;
  const TargetTabungan({
    required this.id,
    required this.nama,
    required this.targetNominal,
    this.tenggat,
    required this.ikon,
    required this.warna,
    this.tercapaiPada,
    required this.dibuatPada,
    required this.diubahPada,
    this.dihapusPada,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nama'] = Variable<String>(nama);
    map['target_nominal'] = Variable<int>(targetNominal);
    if (!nullToAbsent || tenggat != null) {
      map['tenggat'] = Variable<int>(tenggat);
    }
    map['ikon'] = Variable<String>(ikon);
    map['warna'] = Variable<int>(warna);
    if (!nullToAbsent || tercapaiPada != null) {
      map['tercapai_pada'] = Variable<int>(tercapaiPada);
    }
    map['dibuat_pada'] = Variable<int>(dibuatPada);
    map['diubah_pada'] = Variable<int>(diubahPada);
    if (!nullToAbsent || dihapusPada != null) {
      map['dihapus_pada'] = Variable<int>(dihapusPada);
    }
    return map;
  }

  SavingGoalsCompanion toCompanion(bool nullToAbsent) {
    return SavingGoalsCompanion(
      id: Value(id),
      nama: Value(nama),
      targetNominal: Value(targetNominal),
      tenggat: tenggat == null && nullToAbsent
          ? const Value.absent()
          : Value(tenggat),
      ikon: Value(ikon),
      warna: Value(warna),
      tercapaiPada: tercapaiPada == null && nullToAbsent
          ? const Value.absent()
          : Value(tercapaiPada),
      dibuatPada: Value(dibuatPada),
      diubahPada: Value(diubahPada),
      dihapusPada: dihapusPada == null && nullToAbsent
          ? const Value.absent()
          : Value(dihapusPada),
    );
  }

  factory TargetTabungan.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TargetTabungan(
      id: serializer.fromJson<String>(json['id']),
      nama: serializer.fromJson<String>(json['nama']),
      targetNominal: serializer.fromJson<int>(json['targetNominal']),
      tenggat: serializer.fromJson<int?>(json['tenggat']),
      ikon: serializer.fromJson<String>(json['ikon']),
      warna: serializer.fromJson<int>(json['warna']),
      tercapaiPada: serializer.fromJson<int?>(json['tercapaiPada']),
      dibuatPada: serializer.fromJson<int>(json['dibuatPada']),
      diubahPada: serializer.fromJson<int>(json['diubahPada']),
      dihapusPada: serializer.fromJson<int?>(json['dihapusPada']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nama': serializer.toJson<String>(nama),
      'targetNominal': serializer.toJson<int>(targetNominal),
      'tenggat': serializer.toJson<int?>(tenggat),
      'ikon': serializer.toJson<String>(ikon),
      'warna': serializer.toJson<int>(warna),
      'tercapaiPada': serializer.toJson<int?>(tercapaiPada),
      'dibuatPada': serializer.toJson<int>(dibuatPada),
      'diubahPada': serializer.toJson<int>(diubahPada),
      'dihapusPada': serializer.toJson<int?>(dihapusPada),
    };
  }

  TargetTabungan copyWith({
    String? id,
    String? nama,
    int? targetNominal,
    Value<int?> tenggat = const Value.absent(),
    String? ikon,
    int? warna,
    Value<int?> tercapaiPada = const Value.absent(),
    int? dibuatPada,
    int? diubahPada,
    Value<int?> dihapusPada = const Value.absent(),
  }) => TargetTabungan(
    id: id ?? this.id,
    nama: nama ?? this.nama,
    targetNominal: targetNominal ?? this.targetNominal,
    tenggat: tenggat.present ? tenggat.value : this.tenggat,
    ikon: ikon ?? this.ikon,
    warna: warna ?? this.warna,
    tercapaiPada: tercapaiPada.present ? tercapaiPada.value : this.tercapaiPada,
    dibuatPada: dibuatPada ?? this.dibuatPada,
    diubahPada: diubahPada ?? this.diubahPada,
    dihapusPada: dihapusPada.present ? dihapusPada.value : this.dihapusPada,
  );
  TargetTabungan copyWithCompanion(SavingGoalsCompanion data) {
    return TargetTabungan(
      id: data.id.present ? data.id.value : this.id,
      nama: data.nama.present ? data.nama.value : this.nama,
      targetNominal: data.targetNominal.present
          ? data.targetNominal.value
          : this.targetNominal,
      tenggat: data.tenggat.present ? data.tenggat.value : this.tenggat,
      ikon: data.ikon.present ? data.ikon.value : this.ikon,
      warna: data.warna.present ? data.warna.value : this.warna,
      tercapaiPada: data.tercapaiPada.present
          ? data.tercapaiPada.value
          : this.tercapaiPada,
      dibuatPada: data.dibuatPada.present
          ? data.dibuatPada.value
          : this.dibuatPada,
      diubahPada: data.diubahPada.present
          ? data.diubahPada.value
          : this.diubahPada,
      dihapusPada: data.dihapusPada.present
          ? data.dihapusPada.value
          : this.dihapusPada,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TargetTabungan(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('targetNominal: $targetNominal, ')
          ..write('tenggat: $tenggat, ')
          ..write('ikon: $ikon, ')
          ..write('warna: $warna, ')
          ..write('tercapaiPada: $tercapaiPada, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nama,
    targetNominal,
    tenggat,
    ikon,
    warna,
    tercapaiPada,
    dibuatPada,
    diubahPada,
    dihapusPada,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TargetTabungan &&
          other.id == this.id &&
          other.nama == this.nama &&
          other.targetNominal == this.targetNominal &&
          other.tenggat == this.tenggat &&
          other.ikon == this.ikon &&
          other.warna == this.warna &&
          other.tercapaiPada == this.tercapaiPada &&
          other.dibuatPada == this.dibuatPada &&
          other.diubahPada == this.diubahPada &&
          other.dihapusPada == this.dihapusPada);
}

class SavingGoalsCompanion extends UpdateCompanion<TargetTabungan> {
  final Value<String> id;
  final Value<String> nama;
  final Value<int> targetNominal;
  final Value<int?> tenggat;
  final Value<String> ikon;
  final Value<int> warna;
  final Value<int?> tercapaiPada;
  final Value<int> dibuatPada;
  final Value<int> diubahPada;
  final Value<int?> dihapusPada;
  final Value<int> rowid;
  const SavingGoalsCompanion({
    this.id = const Value.absent(),
    this.nama = const Value.absent(),
    this.targetNominal = const Value.absent(),
    this.tenggat = const Value.absent(),
    this.ikon = const Value.absent(),
    this.warna = const Value.absent(),
    this.tercapaiPada = const Value.absent(),
    this.dibuatPada = const Value.absent(),
    this.diubahPada = const Value.absent(),
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavingGoalsCompanion.insert({
    required String id,
    required String nama,
    required int targetNominal,
    this.tenggat = const Value.absent(),
    this.ikon = const Value.absent(),
    this.warna = const Value.absent(),
    this.tercapaiPada = const Value.absent(),
    required int dibuatPada,
    required int diubahPada,
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nama = Value(nama),
       targetNominal = Value(targetNominal),
       dibuatPada = Value(dibuatPada),
       diubahPada = Value(diubahPada);
  static Insertable<TargetTabungan> custom({
    Expression<String>? id,
    Expression<String>? nama,
    Expression<int>? targetNominal,
    Expression<int>? tenggat,
    Expression<String>? ikon,
    Expression<int>? warna,
    Expression<int>? tercapaiPada,
    Expression<int>? dibuatPada,
    Expression<int>? diubahPada,
    Expression<int>? dihapusPada,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nama != null) 'nama': nama,
      if (targetNominal != null) 'target_nominal': targetNominal,
      if (tenggat != null) 'tenggat': tenggat,
      if (ikon != null) 'ikon': ikon,
      if (warna != null) 'warna': warna,
      if (tercapaiPada != null) 'tercapai_pada': tercapaiPada,
      if (dibuatPada != null) 'dibuat_pada': dibuatPada,
      if (diubahPada != null) 'diubah_pada': diubahPada,
      if (dihapusPada != null) 'dihapus_pada': dihapusPada,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavingGoalsCompanion copyWith({
    Value<String>? id,
    Value<String>? nama,
    Value<int>? targetNominal,
    Value<int?>? tenggat,
    Value<String>? ikon,
    Value<int>? warna,
    Value<int?>? tercapaiPada,
    Value<int>? dibuatPada,
    Value<int>? diubahPada,
    Value<int?>? dihapusPada,
    Value<int>? rowid,
  }) {
    return SavingGoalsCompanion(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      targetNominal: targetNominal ?? this.targetNominal,
      tenggat: tenggat ?? this.tenggat,
      ikon: ikon ?? this.ikon,
      warna: warna ?? this.warna,
      tercapaiPada: tercapaiPada ?? this.tercapaiPada,
      dibuatPada: dibuatPada ?? this.dibuatPada,
      diubahPada: diubahPada ?? this.diubahPada,
      dihapusPada: dihapusPada ?? this.dihapusPada,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nama.present) {
      map['nama'] = Variable<String>(nama.value);
    }
    if (targetNominal.present) {
      map['target_nominal'] = Variable<int>(targetNominal.value);
    }
    if (tenggat.present) {
      map['tenggat'] = Variable<int>(tenggat.value);
    }
    if (ikon.present) {
      map['ikon'] = Variable<String>(ikon.value);
    }
    if (warna.present) {
      map['warna'] = Variable<int>(warna.value);
    }
    if (tercapaiPada.present) {
      map['tercapai_pada'] = Variable<int>(tercapaiPada.value);
    }
    if (dibuatPada.present) {
      map['dibuat_pada'] = Variable<int>(dibuatPada.value);
    }
    if (diubahPada.present) {
      map['diubah_pada'] = Variable<int>(diubahPada.value);
    }
    if (dihapusPada.present) {
      map['dihapus_pada'] = Variable<int>(dihapusPada.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavingGoalsCompanion(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('targetNominal: $targetNominal, ')
          ..write('tenggat: $tenggat, ')
          ..write('ikon: $ikon, ')
          ..write('warna: $warna, ')
          ..write('tercapaiPada: $tercapaiPada, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, Transaksi> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tipeMeta = const VerificationMeta('tipe');
  @override
  late final GeneratedColumn<String> tipe = GeneratedColumn<String>(
    'tipe',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nominalMeta = const VerificationMeta(
    'nominal',
  );
  @override
  late final GeneratedColumn<int> nominal = GeneratedColumn<int>(
    'nominal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _walletIdMeta = const VerificationMeta(
    'walletId',
  );
  @override
  late final GeneratedColumn<String> walletId = GeneratedColumn<String>(
    'wallet_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES wallets (id)',
    ),
  );
  static const VerificationMeta _goalIdMeta = const VerificationMeta('goalId');
  @override
  late final GeneratedColumn<String> goalId = GeneratedColumn<String>(
    'goal_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES saving_goals (id)',
    ),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
    ),
  );
  static const VerificationMeta _catatanMeta = const VerificationMeta(
    'catatan',
  );
  @override
  late final GeneratedColumn<String> catatan = GeneratedColumn<String>(
    'catatan',
    aliasedName,
    true,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _terjadiPadaMeta = const VerificationMeta(
    'terjadiPada',
  );
  @override
  late final GeneratedColumn<int> terjadiPada = GeneratedColumn<int>(
    'terjadi_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sumberMeta = const VerificationMeta('sumber');
  @override
  late final GeneratedColumn<String> sumber = GeneratedColumn<String>(
    'sumber',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(SumberTransaksi.manual),
  );
  static const VerificationMeta _dibuatPadaMeta = const VerificationMeta(
    'dibuatPada',
  );
  @override
  late final GeneratedColumn<int> dibuatPada = GeneratedColumn<int>(
    'dibuat_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _diubahPadaMeta = const VerificationMeta(
    'diubahPada',
  );
  @override
  late final GeneratedColumn<int> diubahPada = GeneratedColumn<int>(
    'diubah_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dihapusPadaMeta = const VerificationMeta(
    'dihapusPada',
  );
  @override
  late final GeneratedColumn<int> dihapusPada = GeneratedColumn<int>(
    'dihapus_pada',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    tipe,
    nominal,
    walletId,
    goalId,
    categoryId,
    catatan,
    terjadiPada,
    sumber,
    dibuatPada,
    diubahPada,
    dihapusPada,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Transaksi> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('tipe')) {
      context.handle(
        _tipeMeta,
        tipe.isAcceptableOrUnknown(data['tipe']!, _tipeMeta),
      );
    } else if (isInserting) {
      context.missing(_tipeMeta);
    }
    if (data.containsKey('nominal')) {
      context.handle(
        _nominalMeta,
        nominal.isAcceptableOrUnknown(data['nominal']!, _nominalMeta),
      );
    } else if (isInserting) {
      context.missing(_nominalMeta);
    }
    if (data.containsKey('wallet_id')) {
      context.handle(
        _walletIdMeta,
        walletId.isAcceptableOrUnknown(data['wallet_id']!, _walletIdMeta),
      );
    }
    if (data.containsKey('goal_id')) {
      context.handle(
        _goalIdMeta,
        goalId.isAcceptableOrUnknown(data['goal_id']!, _goalIdMeta),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('catatan')) {
      context.handle(
        _catatanMeta,
        catatan.isAcceptableOrUnknown(data['catatan']!, _catatanMeta),
      );
    }
    if (data.containsKey('terjadi_pada')) {
      context.handle(
        _terjadiPadaMeta,
        terjadiPada.isAcceptableOrUnknown(
          data['terjadi_pada']!,
          _terjadiPadaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_terjadiPadaMeta);
    }
    if (data.containsKey('sumber')) {
      context.handle(
        _sumberMeta,
        sumber.isAcceptableOrUnknown(data['sumber']!, _sumberMeta),
      );
    }
    if (data.containsKey('dibuat_pada')) {
      context.handle(
        _dibuatPadaMeta,
        dibuatPada.isAcceptableOrUnknown(data['dibuat_pada']!, _dibuatPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_dibuatPadaMeta);
    }
    if (data.containsKey('diubah_pada')) {
      context.handle(
        _diubahPadaMeta,
        diubahPada.isAcceptableOrUnknown(data['diubah_pada']!, _diubahPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_diubahPadaMeta);
    }
    if (data.containsKey('dihapus_pada')) {
      context.handle(
        _dihapusPadaMeta,
        dihapusPada.isAcceptableOrUnknown(
          data['dihapus_pada']!,
          _dihapusPadaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Transaksi map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Transaksi(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      tipe: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipe'],
      )!,
      nominal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}nominal'],
      )!,
      walletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet_id'],
      ),
      goalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}goal_id'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      )!,
      catatan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catatan'],
      ),
      terjadiPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}terjadi_pada'],
      )!,
      sumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sumber'],
      )!,
      dibuatPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dibuat_pada'],
      )!,
      diubahPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}diubah_pada'],
      )!,
      dihapusPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dihapus_pada'],
      ),
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }
}

class Transaksi extends DataClass implements Insertable<Transaksi> {
  final String id;
  final String tipe;
  final int nominal;

  /// Sumber dana dompet. Kosong bila pengeluaran dibayar dari tabungan.
  ///
  /// Saldo dompet dihitung dari kolom ini, jadi pengeluaran dari tabungan
  /// **tidak** memotong dompet mana pun — uangnya sudah keluar dari dompet
  /// saat disetorkan ke target, dan memotongnya lagi berarti menghitung satu
  /// rupiah dua kali.
  final String? walletId;

  /// Sumber dana tabungan, dipakai bila pengeluaran dibayar dari target
  /// tabungan (mis. uang Liburan dipakai membeli tiket).
  final String? goalId;
  final String categoryId;
  final String? catatan;
  final int terjadiPada;
  final String sumber;
  final int dibuatPada;
  final int diubahPada;
  final int? dihapusPada;
  const Transaksi({
    required this.id,
    required this.tipe,
    required this.nominal,
    this.walletId,
    this.goalId,
    required this.categoryId,
    this.catatan,
    required this.terjadiPada,
    required this.sumber,
    required this.dibuatPada,
    required this.diubahPada,
    this.dihapusPada,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['tipe'] = Variable<String>(tipe);
    map['nominal'] = Variable<int>(nominal);
    if (!nullToAbsent || walletId != null) {
      map['wallet_id'] = Variable<String>(walletId);
    }
    if (!nullToAbsent || goalId != null) {
      map['goal_id'] = Variable<String>(goalId);
    }
    map['category_id'] = Variable<String>(categoryId);
    if (!nullToAbsent || catatan != null) {
      map['catatan'] = Variable<String>(catatan);
    }
    map['terjadi_pada'] = Variable<int>(terjadiPada);
    map['sumber'] = Variable<String>(sumber);
    map['dibuat_pada'] = Variable<int>(dibuatPada);
    map['diubah_pada'] = Variable<int>(diubahPada);
    if (!nullToAbsent || dihapusPada != null) {
      map['dihapus_pada'] = Variable<int>(dihapusPada);
    }
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      id: Value(id),
      tipe: Value(tipe),
      nominal: Value(nominal),
      walletId: walletId == null && nullToAbsent
          ? const Value.absent()
          : Value(walletId),
      goalId: goalId == null && nullToAbsent
          ? const Value.absent()
          : Value(goalId),
      categoryId: Value(categoryId),
      catatan: catatan == null && nullToAbsent
          ? const Value.absent()
          : Value(catatan),
      terjadiPada: Value(terjadiPada),
      sumber: Value(sumber),
      dibuatPada: Value(dibuatPada),
      diubahPada: Value(diubahPada),
      dihapusPada: dihapusPada == null && nullToAbsent
          ? const Value.absent()
          : Value(dihapusPada),
    );
  }

  factory Transaksi.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Transaksi(
      id: serializer.fromJson<String>(json['id']),
      tipe: serializer.fromJson<String>(json['tipe']),
      nominal: serializer.fromJson<int>(json['nominal']),
      walletId: serializer.fromJson<String?>(json['walletId']),
      goalId: serializer.fromJson<String?>(json['goalId']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      catatan: serializer.fromJson<String?>(json['catatan']),
      terjadiPada: serializer.fromJson<int>(json['terjadiPada']),
      sumber: serializer.fromJson<String>(json['sumber']),
      dibuatPada: serializer.fromJson<int>(json['dibuatPada']),
      diubahPada: serializer.fromJson<int>(json['diubahPada']),
      dihapusPada: serializer.fromJson<int?>(json['dihapusPada']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'tipe': serializer.toJson<String>(tipe),
      'nominal': serializer.toJson<int>(nominal),
      'walletId': serializer.toJson<String?>(walletId),
      'goalId': serializer.toJson<String?>(goalId),
      'categoryId': serializer.toJson<String>(categoryId),
      'catatan': serializer.toJson<String?>(catatan),
      'terjadiPada': serializer.toJson<int>(terjadiPada),
      'sumber': serializer.toJson<String>(sumber),
      'dibuatPada': serializer.toJson<int>(dibuatPada),
      'diubahPada': serializer.toJson<int>(diubahPada),
      'dihapusPada': serializer.toJson<int?>(dihapusPada),
    };
  }

  Transaksi copyWith({
    String? id,
    String? tipe,
    int? nominal,
    Value<String?> walletId = const Value.absent(),
    Value<String?> goalId = const Value.absent(),
    String? categoryId,
    Value<String?> catatan = const Value.absent(),
    int? terjadiPada,
    String? sumber,
    int? dibuatPada,
    int? diubahPada,
    Value<int?> dihapusPada = const Value.absent(),
  }) => Transaksi(
    id: id ?? this.id,
    tipe: tipe ?? this.tipe,
    nominal: nominal ?? this.nominal,
    walletId: walletId.present ? walletId.value : this.walletId,
    goalId: goalId.present ? goalId.value : this.goalId,
    categoryId: categoryId ?? this.categoryId,
    catatan: catatan.present ? catatan.value : this.catatan,
    terjadiPada: terjadiPada ?? this.terjadiPada,
    sumber: sumber ?? this.sumber,
    dibuatPada: dibuatPada ?? this.dibuatPada,
    diubahPada: diubahPada ?? this.diubahPada,
    dihapusPada: dihapusPada.present ? dihapusPada.value : this.dihapusPada,
  );
  Transaksi copyWithCompanion(TransactionsCompanion data) {
    return Transaksi(
      id: data.id.present ? data.id.value : this.id,
      tipe: data.tipe.present ? data.tipe.value : this.tipe,
      nominal: data.nominal.present ? data.nominal.value : this.nominal,
      walletId: data.walletId.present ? data.walletId.value : this.walletId,
      goalId: data.goalId.present ? data.goalId.value : this.goalId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      catatan: data.catatan.present ? data.catatan.value : this.catatan,
      terjadiPada: data.terjadiPada.present
          ? data.terjadiPada.value
          : this.terjadiPada,
      sumber: data.sumber.present ? data.sumber.value : this.sumber,
      dibuatPada: data.dibuatPada.present
          ? data.dibuatPada.value
          : this.dibuatPada,
      diubahPada: data.diubahPada.present
          ? data.diubahPada.value
          : this.diubahPada,
      dihapusPada: data.dihapusPada.present
          ? data.dihapusPada.value
          : this.dihapusPada,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Transaksi(')
          ..write('id: $id, ')
          ..write('tipe: $tipe, ')
          ..write('nominal: $nominal, ')
          ..write('walletId: $walletId, ')
          ..write('goalId: $goalId, ')
          ..write('categoryId: $categoryId, ')
          ..write('catatan: $catatan, ')
          ..write('terjadiPada: $terjadiPada, ')
          ..write('sumber: $sumber, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    tipe,
    nominal,
    walletId,
    goalId,
    categoryId,
    catatan,
    terjadiPada,
    sumber,
    dibuatPada,
    diubahPada,
    dihapusPada,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Transaksi &&
          other.id == this.id &&
          other.tipe == this.tipe &&
          other.nominal == this.nominal &&
          other.walletId == this.walletId &&
          other.goalId == this.goalId &&
          other.categoryId == this.categoryId &&
          other.catatan == this.catatan &&
          other.terjadiPada == this.terjadiPada &&
          other.sumber == this.sumber &&
          other.dibuatPada == this.dibuatPada &&
          other.diubahPada == this.diubahPada &&
          other.dihapusPada == this.dihapusPada);
}

class TransactionsCompanion extends UpdateCompanion<Transaksi> {
  final Value<String> id;
  final Value<String> tipe;
  final Value<int> nominal;
  final Value<String?> walletId;
  final Value<String?> goalId;
  final Value<String> categoryId;
  final Value<String?> catatan;
  final Value<int> terjadiPada;
  final Value<String> sumber;
  final Value<int> dibuatPada;
  final Value<int> diubahPada;
  final Value<int?> dihapusPada;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.id = const Value.absent(),
    this.tipe = const Value.absent(),
    this.nominal = const Value.absent(),
    this.walletId = const Value.absent(),
    this.goalId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.catatan = const Value.absent(),
    this.terjadiPada = const Value.absent(),
    this.sumber = const Value.absent(),
    this.dibuatPada = const Value.absent(),
    this.diubahPada = const Value.absent(),
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    required String id,
    required String tipe,
    required int nominal,
    this.walletId = const Value.absent(),
    this.goalId = const Value.absent(),
    required String categoryId,
    this.catatan = const Value.absent(),
    required int terjadiPada,
    this.sumber = const Value.absent(),
    required int dibuatPada,
    required int diubahPada,
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       tipe = Value(tipe),
       nominal = Value(nominal),
       categoryId = Value(categoryId),
       terjadiPada = Value(terjadiPada),
       dibuatPada = Value(dibuatPada),
       diubahPada = Value(diubahPada);
  static Insertable<Transaksi> custom({
    Expression<String>? id,
    Expression<String>? tipe,
    Expression<int>? nominal,
    Expression<String>? walletId,
    Expression<String>? goalId,
    Expression<String>? categoryId,
    Expression<String>? catatan,
    Expression<int>? terjadiPada,
    Expression<String>? sumber,
    Expression<int>? dibuatPada,
    Expression<int>? diubahPada,
    Expression<int>? dihapusPada,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (tipe != null) 'tipe': tipe,
      if (nominal != null) 'nominal': nominal,
      if (walletId != null) 'wallet_id': walletId,
      if (goalId != null) 'goal_id': goalId,
      if (categoryId != null) 'category_id': categoryId,
      if (catatan != null) 'catatan': catatan,
      if (terjadiPada != null) 'terjadi_pada': terjadiPada,
      if (sumber != null) 'sumber': sumber,
      if (dibuatPada != null) 'dibuat_pada': dibuatPada,
      if (diubahPada != null) 'diubah_pada': diubahPada,
      if (dihapusPada != null) 'dihapus_pada': dihapusPada,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith({
    Value<String>? id,
    Value<String>? tipe,
    Value<int>? nominal,
    Value<String?>? walletId,
    Value<String?>? goalId,
    Value<String>? categoryId,
    Value<String?>? catatan,
    Value<int>? terjadiPada,
    Value<String>? sumber,
    Value<int>? dibuatPada,
    Value<int>? diubahPada,
    Value<int?>? dihapusPada,
    Value<int>? rowid,
  }) {
    return TransactionsCompanion(
      id: id ?? this.id,
      tipe: tipe ?? this.tipe,
      nominal: nominal ?? this.nominal,
      walletId: walletId ?? this.walletId,
      goalId: goalId ?? this.goalId,
      categoryId: categoryId ?? this.categoryId,
      catatan: catatan ?? this.catatan,
      terjadiPada: terjadiPada ?? this.terjadiPada,
      sumber: sumber ?? this.sumber,
      dibuatPada: dibuatPada ?? this.dibuatPada,
      diubahPada: diubahPada ?? this.diubahPada,
      dihapusPada: dihapusPada ?? this.dihapusPada,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (tipe.present) {
      map['tipe'] = Variable<String>(tipe.value);
    }
    if (nominal.present) {
      map['nominal'] = Variable<int>(nominal.value);
    }
    if (walletId.present) {
      map['wallet_id'] = Variable<String>(walletId.value);
    }
    if (goalId.present) {
      map['goal_id'] = Variable<String>(goalId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (catatan.present) {
      map['catatan'] = Variable<String>(catatan.value);
    }
    if (terjadiPada.present) {
      map['terjadi_pada'] = Variable<int>(terjadiPada.value);
    }
    if (sumber.present) {
      map['sumber'] = Variable<String>(sumber.value);
    }
    if (dibuatPada.present) {
      map['dibuat_pada'] = Variable<int>(dibuatPada.value);
    }
    if (diubahPada.present) {
      map['diubah_pada'] = Variable<int>(diubahPada.value);
    }
    if (dihapusPada.present) {
      map['dihapus_pada'] = Variable<int>(dihapusPada.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('id: $id, ')
          ..write('tipe: $tipe, ')
          ..write('nominal: $nominal, ')
          ..write('walletId: $walletId, ')
          ..write('goalId: $goalId, ')
          ..write('categoryId: $categoryId, ')
          ..write('catatan: $catatan, ')
          ..write('terjadiPada: $terjadiPada, ')
          ..write('sumber: $sumber, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransfersTable extends Transfers
    with TableInfo<$TransfersTable, Transfer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransfersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dariWalletIdMeta = const VerificationMeta(
    'dariWalletId',
  );
  @override
  late final GeneratedColumn<String> dariWalletId = GeneratedColumn<String>(
    'dari_wallet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES wallets (id)',
    ),
  );
  static const VerificationMeta _keWalletIdMeta = const VerificationMeta(
    'keWalletId',
  );
  @override
  late final GeneratedColumn<String> keWalletId = GeneratedColumn<String>(
    'ke_wallet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES wallets (id)',
    ),
  );
  static const VerificationMeta _nominalMeta = const VerificationMeta(
    'nominal',
  );
  @override
  late final GeneratedColumn<int> nominal = GeneratedColumn<int>(
    'nominal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _catatanMeta = const VerificationMeta(
    'catatan',
  );
  @override
  late final GeneratedColumn<String> catatan = GeneratedColumn<String>(
    'catatan',
    aliasedName,
    true,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _terjadiPadaMeta = const VerificationMeta(
    'terjadiPada',
  );
  @override
  late final GeneratedColumn<int> terjadiPada = GeneratedColumn<int>(
    'terjadi_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dibuatPadaMeta = const VerificationMeta(
    'dibuatPada',
  );
  @override
  late final GeneratedColumn<int> dibuatPada = GeneratedColumn<int>(
    'dibuat_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _diubahPadaMeta = const VerificationMeta(
    'diubahPada',
  );
  @override
  late final GeneratedColumn<int> diubahPada = GeneratedColumn<int>(
    'diubah_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dihapusPadaMeta = const VerificationMeta(
    'dihapusPada',
  );
  @override
  late final GeneratedColumn<int> dihapusPada = GeneratedColumn<int>(
    'dihapus_pada',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dariWalletId,
    keWalletId,
    nominal,
    catatan,
    terjadiPada,
    dibuatPada,
    diubahPada,
    dihapusPada,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transfers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Transfer> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('dari_wallet_id')) {
      context.handle(
        _dariWalletIdMeta,
        dariWalletId.isAcceptableOrUnknown(
          data['dari_wallet_id']!,
          _dariWalletIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dariWalletIdMeta);
    }
    if (data.containsKey('ke_wallet_id')) {
      context.handle(
        _keWalletIdMeta,
        keWalletId.isAcceptableOrUnknown(
          data['ke_wallet_id']!,
          _keWalletIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_keWalletIdMeta);
    }
    if (data.containsKey('nominal')) {
      context.handle(
        _nominalMeta,
        nominal.isAcceptableOrUnknown(data['nominal']!, _nominalMeta),
      );
    } else if (isInserting) {
      context.missing(_nominalMeta);
    }
    if (data.containsKey('catatan')) {
      context.handle(
        _catatanMeta,
        catatan.isAcceptableOrUnknown(data['catatan']!, _catatanMeta),
      );
    }
    if (data.containsKey('terjadi_pada')) {
      context.handle(
        _terjadiPadaMeta,
        terjadiPada.isAcceptableOrUnknown(
          data['terjadi_pada']!,
          _terjadiPadaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_terjadiPadaMeta);
    }
    if (data.containsKey('dibuat_pada')) {
      context.handle(
        _dibuatPadaMeta,
        dibuatPada.isAcceptableOrUnknown(data['dibuat_pada']!, _dibuatPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_dibuatPadaMeta);
    }
    if (data.containsKey('diubah_pada')) {
      context.handle(
        _diubahPadaMeta,
        diubahPada.isAcceptableOrUnknown(data['diubah_pada']!, _diubahPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_diubahPadaMeta);
    }
    if (data.containsKey('dihapus_pada')) {
      context.handle(
        _dihapusPadaMeta,
        dihapusPada.isAcceptableOrUnknown(
          data['dihapus_pada']!,
          _dihapusPadaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Transfer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Transfer(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dariWalletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dari_wallet_id'],
      )!,
      keWalletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ke_wallet_id'],
      )!,
      nominal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}nominal'],
      )!,
      catatan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catatan'],
      ),
      terjadiPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}terjadi_pada'],
      )!,
      dibuatPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dibuat_pada'],
      )!,
      diubahPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}diubah_pada'],
      )!,
      dihapusPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dihapus_pada'],
      ),
    );
  }

  @override
  $TransfersTable createAlias(String alias) {
    return $TransfersTable(attachedDatabase, alias);
  }
}

class Transfer extends DataClass implements Insertable<Transfer> {
  final String id;

  /// Nama referensi dibedakan supaya drift tidak menghasilkan dua relasi
  /// bernama sama ke tabel `wallets`.
  final String dariWalletId;
  final String keWalletId;
  final int nominal;
  final String? catatan;
  final int terjadiPada;
  final int dibuatPada;
  final int diubahPada;
  final int? dihapusPada;
  const Transfer({
    required this.id,
    required this.dariWalletId,
    required this.keWalletId,
    required this.nominal,
    this.catatan,
    required this.terjadiPada,
    required this.dibuatPada,
    required this.diubahPada,
    this.dihapusPada,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['dari_wallet_id'] = Variable<String>(dariWalletId);
    map['ke_wallet_id'] = Variable<String>(keWalletId);
    map['nominal'] = Variable<int>(nominal);
    if (!nullToAbsent || catatan != null) {
      map['catatan'] = Variable<String>(catatan);
    }
    map['terjadi_pada'] = Variable<int>(terjadiPada);
    map['dibuat_pada'] = Variable<int>(dibuatPada);
    map['diubah_pada'] = Variable<int>(diubahPada);
    if (!nullToAbsent || dihapusPada != null) {
      map['dihapus_pada'] = Variable<int>(dihapusPada);
    }
    return map;
  }

  TransfersCompanion toCompanion(bool nullToAbsent) {
    return TransfersCompanion(
      id: Value(id),
      dariWalletId: Value(dariWalletId),
      keWalletId: Value(keWalletId),
      nominal: Value(nominal),
      catatan: catatan == null && nullToAbsent
          ? const Value.absent()
          : Value(catatan),
      terjadiPada: Value(terjadiPada),
      dibuatPada: Value(dibuatPada),
      diubahPada: Value(diubahPada),
      dihapusPada: dihapusPada == null && nullToAbsent
          ? const Value.absent()
          : Value(dihapusPada),
    );
  }

  factory Transfer.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Transfer(
      id: serializer.fromJson<String>(json['id']),
      dariWalletId: serializer.fromJson<String>(json['dariWalletId']),
      keWalletId: serializer.fromJson<String>(json['keWalletId']),
      nominal: serializer.fromJson<int>(json['nominal']),
      catatan: serializer.fromJson<String?>(json['catatan']),
      terjadiPada: serializer.fromJson<int>(json['terjadiPada']),
      dibuatPada: serializer.fromJson<int>(json['dibuatPada']),
      diubahPada: serializer.fromJson<int>(json['diubahPada']),
      dihapusPada: serializer.fromJson<int?>(json['dihapusPada']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dariWalletId': serializer.toJson<String>(dariWalletId),
      'keWalletId': serializer.toJson<String>(keWalletId),
      'nominal': serializer.toJson<int>(nominal),
      'catatan': serializer.toJson<String?>(catatan),
      'terjadiPada': serializer.toJson<int>(terjadiPada),
      'dibuatPada': serializer.toJson<int>(dibuatPada),
      'diubahPada': serializer.toJson<int>(diubahPada),
      'dihapusPada': serializer.toJson<int?>(dihapusPada),
    };
  }

  Transfer copyWith({
    String? id,
    String? dariWalletId,
    String? keWalletId,
    int? nominal,
    Value<String?> catatan = const Value.absent(),
    int? terjadiPada,
    int? dibuatPada,
    int? diubahPada,
    Value<int?> dihapusPada = const Value.absent(),
  }) => Transfer(
    id: id ?? this.id,
    dariWalletId: dariWalletId ?? this.dariWalletId,
    keWalletId: keWalletId ?? this.keWalletId,
    nominal: nominal ?? this.nominal,
    catatan: catatan.present ? catatan.value : this.catatan,
    terjadiPada: terjadiPada ?? this.terjadiPada,
    dibuatPada: dibuatPada ?? this.dibuatPada,
    diubahPada: diubahPada ?? this.diubahPada,
    dihapusPada: dihapusPada.present ? dihapusPada.value : this.dihapusPada,
  );
  Transfer copyWithCompanion(TransfersCompanion data) {
    return Transfer(
      id: data.id.present ? data.id.value : this.id,
      dariWalletId: data.dariWalletId.present
          ? data.dariWalletId.value
          : this.dariWalletId,
      keWalletId: data.keWalletId.present
          ? data.keWalletId.value
          : this.keWalletId,
      nominal: data.nominal.present ? data.nominal.value : this.nominal,
      catatan: data.catatan.present ? data.catatan.value : this.catatan,
      terjadiPada: data.terjadiPada.present
          ? data.terjadiPada.value
          : this.terjadiPada,
      dibuatPada: data.dibuatPada.present
          ? data.dibuatPada.value
          : this.dibuatPada,
      diubahPada: data.diubahPada.present
          ? data.diubahPada.value
          : this.diubahPada,
      dihapusPada: data.dihapusPada.present
          ? data.dihapusPada.value
          : this.dihapusPada,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Transfer(')
          ..write('id: $id, ')
          ..write('dariWalletId: $dariWalletId, ')
          ..write('keWalletId: $keWalletId, ')
          ..write('nominal: $nominal, ')
          ..write('catatan: $catatan, ')
          ..write('terjadiPada: $terjadiPada, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dariWalletId,
    keWalletId,
    nominal,
    catatan,
    terjadiPada,
    dibuatPada,
    diubahPada,
    dihapusPada,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Transfer &&
          other.id == this.id &&
          other.dariWalletId == this.dariWalletId &&
          other.keWalletId == this.keWalletId &&
          other.nominal == this.nominal &&
          other.catatan == this.catatan &&
          other.terjadiPada == this.terjadiPada &&
          other.dibuatPada == this.dibuatPada &&
          other.diubahPada == this.diubahPada &&
          other.dihapusPada == this.dihapusPada);
}

class TransfersCompanion extends UpdateCompanion<Transfer> {
  final Value<String> id;
  final Value<String> dariWalletId;
  final Value<String> keWalletId;
  final Value<int> nominal;
  final Value<String?> catatan;
  final Value<int> terjadiPada;
  final Value<int> dibuatPada;
  final Value<int> diubahPada;
  final Value<int?> dihapusPada;
  final Value<int> rowid;
  const TransfersCompanion({
    this.id = const Value.absent(),
    this.dariWalletId = const Value.absent(),
    this.keWalletId = const Value.absent(),
    this.nominal = const Value.absent(),
    this.catatan = const Value.absent(),
    this.terjadiPada = const Value.absent(),
    this.dibuatPada = const Value.absent(),
    this.diubahPada = const Value.absent(),
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransfersCompanion.insert({
    required String id,
    required String dariWalletId,
    required String keWalletId,
    required int nominal,
    this.catatan = const Value.absent(),
    required int terjadiPada,
    required int dibuatPada,
    required int diubahPada,
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dariWalletId = Value(dariWalletId),
       keWalletId = Value(keWalletId),
       nominal = Value(nominal),
       terjadiPada = Value(terjadiPada),
       dibuatPada = Value(dibuatPada),
       diubahPada = Value(diubahPada);
  static Insertable<Transfer> custom({
    Expression<String>? id,
    Expression<String>? dariWalletId,
    Expression<String>? keWalletId,
    Expression<int>? nominal,
    Expression<String>? catatan,
    Expression<int>? terjadiPada,
    Expression<int>? dibuatPada,
    Expression<int>? diubahPada,
    Expression<int>? dihapusPada,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dariWalletId != null) 'dari_wallet_id': dariWalletId,
      if (keWalletId != null) 'ke_wallet_id': keWalletId,
      if (nominal != null) 'nominal': nominal,
      if (catatan != null) 'catatan': catatan,
      if (terjadiPada != null) 'terjadi_pada': terjadiPada,
      if (dibuatPada != null) 'dibuat_pada': dibuatPada,
      if (diubahPada != null) 'diubah_pada': diubahPada,
      if (dihapusPada != null) 'dihapus_pada': dihapusPada,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransfersCompanion copyWith({
    Value<String>? id,
    Value<String>? dariWalletId,
    Value<String>? keWalletId,
    Value<int>? nominal,
    Value<String?>? catatan,
    Value<int>? terjadiPada,
    Value<int>? dibuatPada,
    Value<int>? diubahPada,
    Value<int?>? dihapusPada,
    Value<int>? rowid,
  }) {
    return TransfersCompanion(
      id: id ?? this.id,
      dariWalletId: dariWalletId ?? this.dariWalletId,
      keWalletId: keWalletId ?? this.keWalletId,
      nominal: nominal ?? this.nominal,
      catatan: catatan ?? this.catatan,
      terjadiPada: terjadiPada ?? this.terjadiPada,
      dibuatPada: dibuatPada ?? this.dibuatPada,
      diubahPada: diubahPada ?? this.diubahPada,
      dihapusPada: dihapusPada ?? this.dihapusPada,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dariWalletId.present) {
      map['dari_wallet_id'] = Variable<String>(dariWalletId.value);
    }
    if (keWalletId.present) {
      map['ke_wallet_id'] = Variable<String>(keWalletId.value);
    }
    if (nominal.present) {
      map['nominal'] = Variable<int>(nominal.value);
    }
    if (catatan.present) {
      map['catatan'] = Variable<String>(catatan.value);
    }
    if (terjadiPada.present) {
      map['terjadi_pada'] = Variable<int>(terjadiPada.value);
    }
    if (dibuatPada.present) {
      map['dibuat_pada'] = Variable<int>(dibuatPada.value);
    }
    if (diubahPada.present) {
      map['diubah_pada'] = Variable<int>(diubahPada.value);
    }
    if (dihapusPada.present) {
      map['dihapus_pada'] = Variable<int>(dihapusPada.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransfersCompanion(')
          ..write('id: $id, ')
          ..write('dariWalletId: $dariWalletId, ')
          ..write('keWalletId: $keWalletId, ')
          ..write('nominal: $nominal, ')
          ..write('catatan: $catatan, ')
          ..write('terjadiPada: $terjadiPada, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SavingContributionsTable extends SavingContributions
    with TableInfo<$SavingContributionsTable, KontribusiTabungan> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavingContributionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goalIdMeta = const VerificationMeta('goalId');
  @override
  late final GeneratedColumn<String> goalId = GeneratedColumn<String>(
    'goal_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES saving_goals (id)',
    ),
  );
  static const VerificationMeta _walletIdMeta = const VerificationMeta(
    'walletId',
  );
  @override
  late final GeneratedColumn<String> walletId = GeneratedColumn<String>(
    'wallet_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES wallets (id)',
    ),
  );
  static const VerificationMeta _nominalMeta = const VerificationMeta(
    'nominal',
  );
  @override
  late final GeneratedColumn<int> nominal = GeneratedColumn<int>(
    'nominal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _catatanMeta = const VerificationMeta(
    'catatan',
  );
  @override
  late final GeneratedColumn<String> catatan = GeneratedColumn<String>(
    'catatan',
    aliasedName,
    true,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 0,
      maxTextLength: 200,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _terjadiPadaMeta = const VerificationMeta(
    'terjadiPada',
  );
  @override
  late final GeneratedColumn<int> terjadiPada = GeneratedColumn<int>(
    'terjadi_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dibuatPadaMeta = const VerificationMeta(
    'dibuatPada',
  );
  @override
  late final GeneratedColumn<int> dibuatPada = GeneratedColumn<int>(
    'dibuat_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _diubahPadaMeta = const VerificationMeta(
    'diubahPada',
  );
  @override
  late final GeneratedColumn<int> diubahPada = GeneratedColumn<int>(
    'diubah_pada',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dihapusPadaMeta = const VerificationMeta(
    'dihapusPada',
  );
  @override
  late final GeneratedColumn<int> dihapusPada = GeneratedColumn<int>(
    'dihapus_pada',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    goalId,
    walletId,
    nominal,
    catatan,
    terjadiPada,
    dibuatPada,
    diubahPada,
    dihapusPada,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saving_contributions';
  @override
  VerificationContext validateIntegrity(
    Insertable<KontribusiTabungan> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('goal_id')) {
      context.handle(
        _goalIdMeta,
        goalId.isAcceptableOrUnknown(data['goal_id']!, _goalIdMeta),
      );
    } else if (isInserting) {
      context.missing(_goalIdMeta);
    }
    if (data.containsKey('wallet_id')) {
      context.handle(
        _walletIdMeta,
        walletId.isAcceptableOrUnknown(data['wallet_id']!, _walletIdMeta),
      );
    }
    if (data.containsKey('nominal')) {
      context.handle(
        _nominalMeta,
        nominal.isAcceptableOrUnknown(data['nominal']!, _nominalMeta),
      );
    } else if (isInserting) {
      context.missing(_nominalMeta);
    }
    if (data.containsKey('catatan')) {
      context.handle(
        _catatanMeta,
        catatan.isAcceptableOrUnknown(data['catatan']!, _catatanMeta),
      );
    }
    if (data.containsKey('terjadi_pada')) {
      context.handle(
        _terjadiPadaMeta,
        terjadiPada.isAcceptableOrUnknown(
          data['terjadi_pada']!,
          _terjadiPadaMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_terjadiPadaMeta);
    }
    if (data.containsKey('dibuat_pada')) {
      context.handle(
        _dibuatPadaMeta,
        dibuatPada.isAcceptableOrUnknown(data['dibuat_pada']!, _dibuatPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_dibuatPadaMeta);
    }
    if (data.containsKey('diubah_pada')) {
      context.handle(
        _diubahPadaMeta,
        diubahPada.isAcceptableOrUnknown(data['diubah_pada']!, _diubahPadaMeta),
      );
    } else if (isInserting) {
      context.missing(_diubahPadaMeta);
    }
    if (data.containsKey('dihapus_pada')) {
      context.handle(
        _dihapusPadaMeta,
        dihapusPada.isAcceptableOrUnknown(
          data['dihapus_pada']!,
          _dihapusPadaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  KontribusiTabungan map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KontribusiTabungan(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      goalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}goal_id'],
      )!,
      walletId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}wallet_id'],
      ),
      nominal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}nominal'],
      )!,
      catatan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catatan'],
      ),
      terjadiPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}terjadi_pada'],
      )!,
      dibuatPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dibuat_pada'],
      )!,
      diubahPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}diubah_pada'],
      )!,
      dihapusPada: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dihapus_pada'],
      ),
    );
  }

  @override
  $SavingContributionsTable createAlias(String alias) {
    return $SavingContributionsTable(attachedDatabase, alias);
  }
}

class KontribusiTabungan extends DataClass
    implements Insertable<KontribusiTabungan> {
  final String id;
  final String goalId;

  /// Kosong berarti dana ditambahkan tanpa memotong saldo dompet mana pun,
  /// misal mencatat uang yang sudah terkumpul sebelum target dibuat.
  final String? walletId;
  final int nominal;
  final String? catatan;
  final int terjadiPada;
  final int dibuatPada;
  final int diubahPada;
  final int? dihapusPada;
  const KontribusiTabungan({
    required this.id,
    required this.goalId,
    this.walletId,
    required this.nominal,
    this.catatan,
    required this.terjadiPada,
    required this.dibuatPada,
    required this.diubahPada,
    this.dihapusPada,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['goal_id'] = Variable<String>(goalId);
    if (!nullToAbsent || walletId != null) {
      map['wallet_id'] = Variable<String>(walletId);
    }
    map['nominal'] = Variable<int>(nominal);
    if (!nullToAbsent || catatan != null) {
      map['catatan'] = Variable<String>(catatan);
    }
    map['terjadi_pada'] = Variable<int>(terjadiPada);
    map['dibuat_pada'] = Variable<int>(dibuatPada);
    map['diubah_pada'] = Variable<int>(diubahPada);
    if (!nullToAbsent || dihapusPada != null) {
      map['dihapus_pada'] = Variable<int>(dihapusPada);
    }
    return map;
  }

  SavingContributionsCompanion toCompanion(bool nullToAbsent) {
    return SavingContributionsCompanion(
      id: Value(id),
      goalId: Value(goalId),
      walletId: walletId == null && nullToAbsent
          ? const Value.absent()
          : Value(walletId),
      nominal: Value(nominal),
      catatan: catatan == null && nullToAbsent
          ? const Value.absent()
          : Value(catatan),
      terjadiPada: Value(terjadiPada),
      dibuatPada: Value(dibuatPada),
      diubahPada: Value(diubahPada),
      dihapusPada: dihapusPada == null && nullToAbsent
          ? const Value.absent()
          : Value(dihapusPada),
    );
  }

  factory KontribusiTabungan.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KontribusiTabungan(
      id: serializer.fromJson<String>(json['id']),
      goalId: serializer.fromJson<String>(json['goalId']),
      walletId: serializer.fromJson<String?>(json['walletId']),
      nominal: serializer.fromJson<int>(json['nominal']),
      catatan: serializer.fromJson<String?>(json['catatan']),
      terjadiPada: serializer.fromJson<int>(json['terjadiPada']),
      dibuatPada: serializer.fromJson<int>(json['dibuatPada']),
      diubahPada: serializer.fromJson<int>(json['diubahPada']),
      dihapusPada: serializer.fromJson<int?>(json['dihapusPada']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'goalId': serializer.toJson<String>(goalId),
      'walletId': serializer.toJson<String?>(walletId),
      'nominal': serializer.toJson<int>(nominal),
      'catatan': serializer.toJson<String?>(catatan),
      'terjadiPada': serializer.toJson<int>(terjadiPada),
      'dibuatPada': serializer.toJson<int>(dibuatPada),
      'diubahPada': serializer.toJson<int>(diubahPada),
      'dihapusPada': serializer.toJson<int?>(dihapusPada),
    };
  }

  KontribusiTabungan copyWith({
    String? id,
    String? goalId,
    Value<String?> walletId = const Value.absent(),
    int? nominal,
    Value<String?> catatan = const Value.absent(),
    int? terjadiPada,
    int? dibuatPada,
    int? diubahPada,
    Value<int?> dihapusPada = const Value.absent(),
  }) => KontribusiTabungan(
    id: id ?? this.id,
    goalId: goalId ?? this.goalId,
    walletId: walletId.present ? walletId.value : this.walletId,
    nominal: nominal ?? this.nominal,
    catatan: catatan.present ? catatan.value : this.catatan,
    terjadiPada: terjadiPada ?? this.terjadiPada,
    dibuatPada: dibuatPada ?? this.dibuatPada,
    diubahPada: diubahPada ?? this.diubahPada,
    dihapusPada: dihapusPada.present ? dihapusPada.value : this.dihapusPada,
  );
  KontribusiTabungan copyWithCompanion(SavingContributionsCompanion data) {
    return KontribusiTabungan(
      id: data.id.present ? data.id.value : this.id,
      goalId: data.goalId.present ? data.goalId.value : this.goalId,
      walletId: data.walletId.present ? data.walletId.value : this.walletId,
      nominal: data.nominal.present ? data.nominal.value : this.nominal,
      catatan: data.catatan.present ? data.catatan.value : this.catatan,
      terjadiPada: data.terjadiPada.present
          ? data.terjadiPada.value
          : this.terjadiPada,
      dibuatPada: data.dibuatPada.present
          ? data.dibuatPada.value
          : this.dibuatPada,
      diubahPada: data.diubahPada.present
          ? data.diubahPada.value
          : this.diubahPada,
      dihapusPada: data.dihapusPada.present
          ? data.dihapusPada.value
          : this.dihapusPada,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KontribusiTabungan(')
          ..write('id: $id, ')
          ..write('goalId: $goalId, ')
          ..write('walletId: $walletId, ')
          ..write('nominal: $nominal, ')
          ..write('catatan: $catatan, ')
          ..write('terjadiPada: $terjadiPada, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    goalId,
    walletId,
    nominal,
    catatan,
    terjadiPada,
    dibuatPada,
    diubahPada,
    dihapusPada,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KontribusiTabungan &&
          other.id == this.id &&
          other.goalId == this.goalId &&
          other.walletId == this.walletId &&
          other.nominal == this.nominal &&
          other.catatan == this.catatan &&
          other.terjadiPada == this.terjadiPada &&
          other.dibuatPada == this.dibuatPada &&
          other.diubahPada == this.diubahPada &&
          other.dihapusPada == this.dihapusPada);
}

class SavingContributionsCompanion extends UpdateCompanion<KontribusiTabungan> {
  final Value<String> id;
  final Value<String> goalId;
  final Value<String?> walletId;
  final Value<int> nominal;
  final Value<String?> catatan;
  final Value<int> terjadiPada;
  final Value<int> dibuatPada;
  final Value<int> diubahPada;
  final Value<int?> dihapusPada;
  final Value<int> rowid;
  const SavingContributionsCompanion({
    this.id = const Value.absent(),
    this.goalId = const Value.absent(),
    this.walletId = const Value.absent(),
    this.nominal = const Value.absent(),
    this.catatan = const Value.absent(),
    this.terjadiPada = const Value.absent(),
    this.dibuatPada = const Value.absent(),
    this.diubahPada = const Value.absent(),
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavingContributionsCompanion.insert({
    required String id,
    required String goalId,
    this.walletId = const Value.absent(),
    required int nominal,
    this.catatan = const Value.absent(),
    required int terjadiPada,
    required int dibuatPada,
    required int diubahPada,
    this.dihapusPada = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       goalId = Value(goalId),
       nominal = Value(nominal),
       terjadiPada = Value(terjadiPada),
       dibuatPada = Value(dibuatPada),
       diubahPada = Value(diubahPada);
  static Insertable<KontribusiTabungan> custom({
    Expression<String>? id,
    Expression<String>? goalId,
    Expression<String>? walletId,
    Expression<int>? nominal,
    Expression<String>? catatan,
    Expression<int>? terjadiPada,
    Expression<int>? dibuatPada,
    Expression<int>? diubahPada,
    Expression<int>? dihapusPada,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (goalId != null) 'goal_id': goalId,
      if (walletId != null) 'wallet_id': walletId,
      if (nominal != null) 'nominal': nominal,
      if (catatan != null) 'catatan': catatan,
      if (terjadiPada != null) 'terjadi_pada': terjadiPada,
      if (dibuatPada != null) 'dibuat_pada': dibuatPada,
      if (diubahPada != null) 'diubah_pada': diubahPada,
      if (dihapusPada != null) 'dihapus_pada': dihapusPada,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavingContributionsCompanion copyWith({
    Value<String>? id,
    Value<String>? goalId,
    Value<String?>? walletId,
    Value<int>? nominal,
    Value<String?>? catatan,
    Value<int>? terjadiPada,
    Value<int>? dibuatPada,
    Value<int>? diubahPada,
    Value<int?>? dihapusPada,
    Value<int>? rowid,
  }) {
    return SavingContributionsCompanion(
      id: id ?? this.id,
      goalId: goalId ?? this.goalId,
      walletId: walletId ?? this.walletId,
      nominal: nominal ?? this.nominal,
      catatan: catatan ?? this.catatan,
      terjadiPada: terjadiPada ?? this.terjadiPada,
      dibuatPada: dibuatPada ?? this.dibuatPada,
      diubahPada: diubahPada ?? this.diubahPada,
      dihapusPada: dihapusPada ?? this.dihapusPada,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (goalId.present) {
      map['goal_id'] = Variable<String>(goalId.value);
    }
    if (walletId.present) {
      map['wallet_id'] = Variable<String>(walletId.value);
    }
    if (nominal.present) {
      map['nominal'] = Variable<int>(nominal.value);
    }
    if (catatan.present) {
      map['catatan'] = Variable<String>(catatan.value);
    }
    if (terjadiPada.present) {
      map['terjadi_pada'] = Variable<int>(terjadiPada.value);
    }
    if (dibuatPada.present) {
      map['dibuat_pada'] = Variable<int>(dibuatPada.value);
    }
    if (diubahPada.present) {
      map['diubah_pada'] = Variable<int>(diubahPada.value);
    }
    if (dihapusPada.present) {
      map['dihapus_pada'] = Variable<int>(dihapusPada.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavingContributionsCompanion(')
          ..write('id: $id, ')
          ..write('goalId: $goalId, ')
          ..write('walletId: $walletId, ')
          ..write('nominal: $nominal, ')
          ..write('catatan: $catatan, ')
          ..write('terjadiPada: $terjadiPada, ')
          ..write('dibuatPada: $dibuatPada, ')
          ..write('diubahPada: $diubahPada, ')
          ..write('dihapusPada: $dihapusPada, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppMetaTable extends AppMeta with TableInfo<$AppMetaTable, MetaBaris> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppMetaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _kunciMeta = const VerificationMeta('kunci');
  @override
  late final GeneratedColumn<String> kunci = GeneratedColumn<String>(
    'kunci',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nilaiMeta = const VerificationMeta('nilai');
  @override
  late final GeneratedColumn<String> nilai = GeneratedColumn<String>(
    'nilai',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [kunci, nilai];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<MetaBaris> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('kunci')) {
      context.handle(
        _kunciMeta,
        kunci.isAcceptableOrUnknown(data['kunci']!, _kunciMeta),
      );
    } else if (isInserting) {
      context.missing(_kunciMeta);
    }
    if (data.containsKey('nilai')) {
      context.handle(
        _nilaiMeta,
        nilai.isAcceptableOrUnknown(data['nilai']!, _nilaiMeta),
      );
    } else if (isInserting) {
      context.missing(_nilaiMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {kunci};
  @override
  MetaBaris map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MetaBaris(
      kunci: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kunci'],
      )!,
      nilai: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nilai'],
      )!,
    );
  }

  @override
  $AppMetaTable createAlias(String alias) {
    return $AppMetaTable(attachedDatabase, alias);
  }
}

class MetaBaris extends DataClass implements Insertable<MetaBaris> {
  final String kunci;
  final String nilai;
  const MetaBaris({required this.kunci, required this.nilai});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['kunci'] = Variable<String>(kunci);
    map['nilai'] = Variable<String>(nilai);
    return map;
  }

  AppMetaCompanion toCompanion(bool nullToAbsent) {
    return AppMetaCompanion(kunci: Value(kunci), nilai: Value(nilai));
  }

  factory MetaBaris.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MetaBaris(
      kunci: serializer.fromJson<String>(json['kunci']),
      nilai: serializer.fromJson<String>(json['nilai']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'kunci': serializer.toJson<String>(kunci),
      'nilai': serializer.toJson<String>(nilai),
    };
  }

  MetaBaris copyWith({String? kunci, String? nilai}) =>
      MetaBaris(kunci: kunci ?? this.kunci, nilai: nilai ?? this.nilai);
  MetaBaris copyWithCompanion(AppMetaCompanion data) {
    return MetaBaris(
      kunci: data.kunci.present ? data.kunci.value : this.kunci,
      nilai: data.nilai.present ? data.nilai.value : this.nilai,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MetaBaris(')
          ..write('kunci: $kunci, ')
          ..write('nilai: $nilai')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(kunci, nilai);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MetaBaris &&
          other.kunci == this.kunci &&
          other.nilai == this.nilai);
}

class AppMetaCompanion extends UpdateCompanion<MetaBaris> {
  final Value<String> kunci;
  final Value<String> nilai;
  final Value<int> rowid;
  const AppMetaCompanion({
    this.kunci = const Value.absent(),
    this.nilai = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppMetaCompanion.insert({
    required String kunci,
    required String nilai,
    this.rowid = const Value.absent(),
  }) : kunci = Value(kunci),
       nilai = Value(nilai);
  static Insertable<MetaBaris> custom({
    Expression<String>? kunci,
    Expression<String>? nilai,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (kunci != null) 'kunci': kunci,
      if (nilai != null) 'nilai': nilai,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppMetaCompanion copyWith({
    Value<String>? kunci,
    Value<String>? nilai,
    Value<int>? rowid,
  }) {
    return AppMetaCompanion(
      kunci: kunci ?? this.kunci,
      nilai: nilai ?? this.nilai,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (kunci.present) {
      map['kunci'] = Variable<String>(kunci.value);
    }
    if (nilai.present) {
      map['nilai'] = Variable<String>(nilai.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppMetaCompanion(')
          ..write('kunci: $kunci, ')
          ..write('nilai: $nilai, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $WalletsTable wallets = $WalletsTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $SavingGoalsTable savingGoals = $SavingGoalsTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final $TransfersTable transfers = $TransfersTable(this);
  late final $SavingContributionsTable savingContributions =
      $SavingContributionsTable(this);
  late final $AppMetaTable appMeta = $AppMetaTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    wallets,
    categories,
    savingGoals,
    transactions,
    transfers,
    savingContributions,
    appMeta,
  ];
}

typedef $$WalletsTableCreateCompanionBuilder = WalletsCompanion Function({
  required String id,
  required String nama,
  Value<String> tipe,
  Value<int> saldoAwal,
  Value<String> ikon,
  Value<int> warna,
  Value<int> urutan,
  Value<bool> diarsipkan,
  required int dibuatPada,
  required int diubahPada,
  Value<int?> dihapusPada,
  Value<int> rowid,
});
typedef $$WalletsTableUpdateCompanionBuilder = WalletsCompanion Function({
  Value<String> id,
  Value<String> nama,
  Value<String> tipe,
  Value<int> saldoAwal,
  Value<String> ikon,
  Value<int> warna,
  Value<int> urutan,
  Value<bool> diarsipkan,
  Value<int> dibuatPada,
  Value<int> diubahPada,
  Value<int?> dihapusPada,
  Value<int> rowid,
});

final class $$WalletsTableReferences
    extends BaseReferences<_$AppDatabase, $WalletsTable, Dompet> {
  $$WalletsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransactionsTable, List<Transaksi>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'wallets__id__transactions__wallet_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.walletId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TransfersTable, List<Transfer>>
  _transferKeluarTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transfers,
    aliasName: 'wallets__id__transfers__dari_wallet_id',
  );

  $$TransfersTableProcessedTableManager get transferKeluar {
    final manager = $$TransfersTableTableManager(
      $_db,
      $_db.transfers,
    ).filter((f) => f.dariWalletId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transferKeluarTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TransfersTable, List<Transfer>>
  _transferMasukTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transfers,
    aliasName: 'wallets__id__transfers__ke_wallet_id',
  );

  $$TransfersTableProcessedTableManager get transferMasuk {
    final manager = $$TransfersTableTableManager(
      $_db,
      $_db.transfers,
    ).filter((f) => f.keWalletId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transferMasukTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $SavingContributionsTable,
    List<KontribusiTabungan>
  >
  _savingContributionsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.savingContributions,
        aliasName: 'wallets__id__saving_contributions__wallet_id',
      );

  $$SavingContributionsTableProcessedTableManager get savingContributionsRefs {
    final manager = $$SavingContributionsTableTableManager(
      $_db,
      $_db.savingContributions,
    ).filter((f) => f.walletId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _savingContributionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$WalletsTableFilterComposer
    extends Composer<_$AppDatabase, $WalletsTable> {
  $$WalletsTableFilterComposer({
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

  ColumnFilters<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get saldoAwal => $composableBuilder(
    column: $table.saldoAwal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ikon => $composableBuilder(
    column: $table.ikon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get warna => $composableBuilder(
    column: $table.warna,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get urutan => $composableBuilder(
    column: $table.urutan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get diarsipkan => $composableBuilder(
    column: $table.diarsipkan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.walletId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> transferKeluar(
    Expression<bool> Function($$TransfersTableFilterComposer f) f,
  ) {
    final $$TransfersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transfers,
      getReferencedColumn: (t) => t.dariWalletId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransfersTableFilterComposer(
            $db: $db,
            $table: $db.transfers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> transferMasuk(
    Expression<bool> Function($$TransfersTableFilterComposer f) f,
  ) {
    final $$TransfersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transfers,
      getReferencedColumn: (t) => t.keWalletId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransfersTableFilterComposer(
            $db: $db,
            $table: $db.transfers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> savingContributionsRefs(
    Expression<bool> Function($$SavingContributionsTableFilterComposer f) f,
  ) {
    final $$SavingContributionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.savingContributions,
      getReferencedColumn: (t) => t.walletId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingContributionsTableFilterComposer(
            $db: $db,
            $table: $db.savingContributions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$WalletsTableOrderingComposer
    extends Composer<_$AppDatabase, $WalletsTable> {
  $$WalletsTableOrderingComposer({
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

  ColumnOrderings<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get saldoAwal => $composableBuilder(
    column: $table.saldoAwal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ikon => $composableBuilder(
    column: $table.ikon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get warna => $composableBuilder(
    column: $table.warna,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get urutan => $composableBuilder(
    column: $table.urutan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get diarsipkan => $composableBuilder(
    column: $table.diarsipkan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WalletsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WalletsTable> {
  $$WalletsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nama =>
      $composableBuilder(column: $table.nama, builder: (column) => column);

  GeneratedColumn<String> get tipe =>
      $composableBuilder(column: $table.tipe, builder: (column) => column);

  GeneratedColumn<int> get saldoAwal =>
      $composableBuilder(column: $table.saldoAwal, builder: (column) => column);

  GeneratedColumn<String> get ikon =>
      $composableBuilder(column: $table.ikon, builder: (column) => column);

  GeneratedColumn<int> get warna =>
      $composableBuilder(column: $table.warna, builder: (column) => column);

  GeneratedColumn<int> get urutan =>
      $composableBuilder(column: $table.urutan, builder: (column) => column);

  GeneratedColumn<bool> get diarsipkan => $composableBuilder(
    column: $table.diarsipkan,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => column,
  );

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.walletId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> transferKeluar<T extends Object>(
    Expression<T> Function($$TransfersTableAnnotationComposer a) f,
  ) {
    final $$TransfersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transfers,
      getReferencedColumn: (t) => t.dariWalletId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransfersTableAnnotationComposer(
            $db: $db,
            $table: $db.transfers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> transferMasuk<T extends Object>(
    Expression<T> Function($$TransfersTableAnnotationComposer a) f,
  ) {
    final $$TransfersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transfers,
      getReferencedColumn: (t) => t.keWalletId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransfersTableAnnotationComposer(
            $db: $db,
            $table: $db.transfers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> savingContributionsRefs<T extends Object>(
    Expression<T> Function($$SavingContributionsTableAnnotationComposer a) f,
  ) {
    final $$SavingContributionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.savingContributions,
          getReferencedColumn: (t) => t.walletId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SavingContributionsTableAnnotationComposer(
                $db: $db,
                $table: $db.savingContributions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$WalletsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WalletsTable,
          Dompet,
          $$WalletsTableFilterComposer,
          $$WalletsTableOrderingComposer,
          $$WalletsTableAnnotationComposer,
          $$WalletsTableCreateCompanionBuilder,
          $$WalletsTableUpdateCompanionBuilder,
          (Dompet, $$WalletsTableReferences),
          Dompet,
          PrefetchHooks Function({
            bool transactionsRefs,
            bool transferKeluar,
            bool transferMasuk,
            bool savingContributionsRefs,
          })
        > {
  $$WalletsTableTableManager(_$AppDatabase db, $WalletsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WalletsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WalletsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WalletsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> nama = const Value.absent(),
                Value<String> tipe = const Value.absent(),
                Value<int> saldoAwal = const Value.absent(),
                Value<String> ikon = const Value.absent(),
                Value<int> warna = const Value.absent(),
                Value<int> urutan = const Value.absent(),
                Value<bool> diarsipkan = const Value.absent(),
                Value<int> dibuatPada = const Value.absent(),
                Value<int> diubahPada = const Value.absent(),
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WalletsCompanion(
                id: id,
                nama: nama,
                tipe: tipe,
                saldoAwal: saldoAwal,
                ikon: ikon,
                warna: warna,
                urutan: urutan,
                diarsipkan: diarsipkan,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String nama,
                Value<String> tipe = const Value.absent(),
                Value<int> saldoAwal = const Value.absent(),
                Value<String> ikon = const Value.absent(),
                Value<int> warna = const Value.absent(),
                Value<int> urutan = const Value.absent(),
                Value<bool> diarsipkan = const Value.absent(),
                required int dibuatPada,
                required int diubahPada,
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WalletsCompanion.insert(
                id: id,
                nama: nama,
                tipe: tipe,
                saldoAwal: saldoAwal,
                ikon: ikon,
                warna: warna,
                urutan: urutan,
                diarsipkan: diarsipkan,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$WalletsTable, Dompet>(table),
                  $$WalletsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                transactionsRefs = false,
                transferKeluar = false,
                transferMasuk = false,
                savingContributionsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (transactionsRefs) db.transactions,
                    if (transferKeluar) db.transfers,
                    if (transferMasuk) db.transfers,
                    if (savingContributionsRefs) db.savingContributions,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (transactionsRefs)
                        await $_getPrefetchedDataByColumns<
                          Dompet,
                          $WalletsTable,
                          Transaksi,
                          $TransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$WalletsTableReferences
                              ._transactionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WalletsTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'wallet_id',
                          typedResults: items,
                        ),
                      if (transferKeluar)
                        await $_getPrefetchedDataByColumns<
                          Dompet,
                          $WalletsTable,
                          Transfer,
                          $TransfersTable
                        >(
                          currentTable: table,
                          referencedTable: $$WalletsTableReferences
                              ._transferKeluarTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WalletsTableReferences(
                                db,
                                table,
                                p0,
                              ).transferKeluar,
                          currentColumn: 'id',
                          referencedColumn: 'dari_wallet_id',
                          typedResults: items,
                        ),
                      if (transferMasuk)
                        await $_getPrefetchedDataByColumns<
                          Dompet,
                          $WalletsTable,
                          Transfer,
                          $TransfersTable
                        >(
                          currentTable: table,
                          referencedTable: $$WalletsTableReferences
                              ._transferMasukTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WalletsTableReferences(
                                db,
                                table,
                                p0,
                              ).transferMasuk,
                          currentColumn: 'id',
                          referencedColumn: 'ke_wallet_id',
                          typedResults: items,
                        ),
                      if (savingContributionsRefs)
                        await $_getPrefetchedDataByColumns<
                          Dompet,
                          $WalletsTable,
                          KontribusiTabungan,
                          $SavingContributionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$WalletsTableReferences
                              ._savingContributionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$WalletsTableReferences(
                                db,
                                table,
                                p0,
                              ).savingContributionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'wallet_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$WalletsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WalletsTable,
      Dompet,
      $$WalletsTableFilterComposer,
      $$WalletsTableOrderingComposer,
      $$WalletsTableAnnotationComposer,
      $$WalletsTableCreateCompanionBuilder,
      $$WalletsTableUpdateCompanionBuilder,
      (Dompet, $$WalletsTableReferences),
      Dompet,
      PrefetchHooks Function({
        bool transactionsRefs,
        bool transferKeluar,
        bool transferMasuk,
        bool savingContributionsRefs,
      })
    >;
typedef $$CategoriesTableCreateCompanionBuilder = CategoriesCompanion Function({
  required String id,
  required String nama,
  required String tipe,
  required String ikon,
  required int warna,
  Value<int> urutan,
  Value<bool> bawaan,
  required int dibuatPada,
  required int diubahPada,
  Value<int?> dihapusPada,
  Value<int> rowid,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<String> id,
  Value<String> nama,
  Value<String> tipe,
  Value<String> ikon,
  Value<int> warna,
  Value<int> urutan,
  Value<bool> bawaan,
  Value<int> dibuatPada,
  Value<int> diubahPada,
  Value<int?> dihapusPada,
  Value<int> rowid,
});

final class $$CategoriesTableReferences
    extends BaseReferences<_$AppDatabase, $CategoriesTable, Kategori> {
  $$CategoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransactionsTable, List<Transaksi>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'categories__id__transactions__category_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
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

  ColumnFilters<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ikon => $composableBuilder(
    column: $table.ikon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get warna => $composableBuilder(
    column: $table.warna,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get urutan => $composableBuilder(
    column: $table.urutan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get bawaan => $composableBuilder(
    column: $table.bawaan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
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

  ColumnOrderings<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ikon => $composableBuilder(
    column: $table.ikon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get warna => $composableBuilder(
    column: $table.warna,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get urutan => $composableBuilder(
    column: $table.urutan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get bawaan => $composableBuilder(
    column: $table.bawaan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nama =>
      $composableBuilder(column: $table.nama, builder: (column) => column);

  GeneratedColumn<String> get tipe =>
      $composableBuilder(column: $table.tipe, builder: (column) => column);

  GeneratedColumn<String> get ikon =>
      $composableBuilder(column: $table.ikon, builder: (column) => column);

  GeneratedColumn<int> get warna =>
      $composableBuilder(column: $table.warna, builder: (column) => column);

  GeneratedColumn<int> get urutan =>
      $composableBuilder(column: $table.urutan, builder: (column) => column);

  GeneratedColumn<bool> get bawaan =>
      $composableBuilder(column: $table.bawaan, builder: (column) => column);

  GeneratedColumn<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => column,
  );

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriesTable,
          Kategori,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (Kategori, $$CategoriesTableReferences),
          Kategori,
          PrefetchHooks Function({bool transactionsRefs})
        > {
  $$CategoriesTableTableManager(_$AppDatabase db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> nama = const Value.absent(),
                Value<String> tipe = const Value.absent(),
                Value<String> ikon = const Value.absent(),
                Value<int> warna = const Value.absent(),
                Value<int> urutan = const Value.absent(),
                Value<bool> bawaan = const Value.absent(),
                Value<int> dibuatPada = const Value.absent(),
                Value<int> diubahPada = const Value.absent(),
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion(
                id: id,
                nama: nama,
                tipe: tipe,
                ikon: ikon,
                warna: warna,
                urutan: urutan,
                bawaan: bawaan,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String nama,
                required String tipe,
                required String ikon,
                required int warna,
                Value<int> urutan = const Value.absent(),
                Value<bool> bawaan = const Value.absent(),
                required int dibuatPada,
                required int diubahPada,
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion.insert(
                id: id,
                nama: nama,
                tipe: tipe,
                ikon: ikon,
                warna: warna,
                urutan: urutan,
                bawaan: bawaan,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTable, Kategori>(table),
                  $$CategoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({transactionsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (transactionsRefs) db.transactions],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (transactionsRefs)
                    await $_getPrefetchedDataByColumns<
                      Kategori,
                      $CategoriesTable,
                      Transaksi,
                      $TransactionsTable
                    >(
                      currentTable: table,
                      referencedTable: $$CategoriesTableReferences
                          ._transactionsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CategoriesTableReferences(
                            db,
                            table,
                            p0,
                          ).transactionsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'category_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriesTable,
      Kategori,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (Kategori, $$CategoriesTableReferences),
      Kategori,
      PrefetchHooks Function({bool transactionsRefs})
    >;
typedef $$SavingGoalsTableCreateCompanionBuilder =
    SavingGoalsCompanion Function({
      required String id,
      required String nama,
      required int targetNominal,
      Value<int?> tenggat,
      Value<String> ikon,
      Value<int> warna,
      Value<int?> tercapaiPada,
      required int dibuatPada,
      required int diubahPada,
      Value<int?> dihapusPada,
      Value<int> rowid,
    });
typedef $$SavingGoalsTableUpdateCompanionBuilder =
    SavingGoalsCompanion Function({
      Value<String> id,
      Value<String> nama,
      Value<int> targetNominal,
      Value<int?> tenggat,
      Value<String> ikon,
      Value<int> warna,
      Value<int?> tercapaiPada,
      Value<int> dibuatPada,
      Value<int> diubahPada,
      Value<int?> dihapusPada,
      Value<int> rowid,
    });

final class $$SavingGoalsTableReferences
    extends BaseReferences<_$AppDatabase, $SavingGoalsTable, TargetTabungan> {
  $$SavingGoalsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransactionsTable, List<Transaksi>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'saving_goals__id__transactions__goal_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.goalId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $SavingContributionsTable,
    List<KontribusiTabungan>
  >
  _savingContributionsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.savingContributions,
        aliasName: 'saving_goals__id__saving_contributions__goal_id',
      );

  $$SavingContributionsTableProcessedTableManager get savingContributionsRefs {
    final manager = $$SavingContributionsTableTableManager(
      $_db,
      $_db.savingContributions,
    ).filter((f) => f.goalId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _savingContributionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$SavingGoalsTableFilterComposer
    extends Composer<_$AppDatabase, $SavingGoalsTable> {
  $$SavingGoalsTableFilterComposer({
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

  ColumnFilters<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetNominal => $composableBuilder(
    column: $table.targetNominal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tenggat => $composableBuilder(
    column: $table.tenggat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ikon => $composableBuilder(
    column: $table.ikon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get warna => $composableBuilder(
    column: $table.warna,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tercapaiPada => $composableBuilder(
    column: $table.tercapaiPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.goalId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> savingContributionsRefs(
    Expression<bool> Function($$SavingContributionsTableFilterComposer f) f,
  ) {
    final $$SavingContributionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.savingContributions,
      getReferencedColumn: (t) => t.goalId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingContributionsTableFilterComposer(
            $db: $db,
            $table: $db.savingContributions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$SavingGoalsTableOrderingComposer
    extends Composer<_$AppDatabase, $SavingGoalsTable> {
  $$SavingGoalsTableOrderingComposer({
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

  ColumnOrderings<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetNominal => $composableBuilder(
    column: $table.targetNominal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tenggat => $composableBuilder(
    column: $table.tenggat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ikon => $composableBuilder(
    column: $table.ikon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get warna => $composableBuilder(
    column: $table.warna,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tercapaiPada => $composableBuilder(
    column: $table.tercapaiPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavingGoalsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavingGoalsTable> {
  $$SavingGoalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nama =>
      $composableBuilder(column: $table.nama, builder: (column) => column);

  GeneratedColumn<int> get targetNominal => $composableBuilder(
    column: $table.targetNominal,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tenggat =>
      $composableBuilder(column: $table.tenggat, builder: (column) => column);

  GeneratedColumn<String> get ikon =>
      $composableBuilder(column: $table.ikon, builder: (column) => column);

  GeneratedColumn<int> get warna =>
      $composableBuilder(column: $table.warna, builder: (column) => column);

  GeneratedColumn<int> get tercapaiPada => $composableBuilder(
    column: $table.tercapaiPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => column,
  );

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.goalId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> savingContributionsRefs<T extends Object>(
    Expression<T> Function($$SavingContributionsTableAnnotationComposer a) f,
  ) {
    final $$SavingContributionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.savingContributions,
          getReferencedColumn: (t) => t.goalId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$SavingContributionsTableAnnotationComposer(
                $db: $db,
                $table: $db.savingContributions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$SavingGoalsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavingGoalsTable,
          TargetTabungan,
          $$SavingGoalsTableFilterComposer,
          $$SavingGoalsTableOrderingComposer,
          $$SavingGoalsTableAnnotationComposer,
          $$SavingGoalsTableCreateCompanionBuilder,
          $$SavingGoalsTableUpdateCompanionBuilder,
          (TargetTabungan, $$SavingGoalsTableReferences),
          TargetTabungan,
          PrefetchHooks Function({
            bool transactionsRefs,
            bool savingContributionsRefs,
          })
        > {
  $$SavingGoalsTableTableManager(_$AppDatabase db, $SavingGoalsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavingGoalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavingGoalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavingGoalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> nama = const Value.absent(),
                Value<int> targetNominal = const Value.absent(),
                Value<int?> tenggat = const Value.absent(),
                Value<String> ikon = const Value.absent(),
                Value<int> warna = const Value.absent(),
                Value<int?> tercapaiPada = const Value.absent(),
                Value<int> dibuatPada = const Value.absent(),
                Value<int> diubahPada = const Value.absent(),
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavingGoalsCompanion(
                id: id,
                nama: nama,
                targetNominal: targetNominal,
                tenggat: tenggat,
                ikon: ikon,
                warna: warna,
                tercapaiPada: tercapaiPada,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String nama,
                required int targetNominal,
                Value<int?> tenggat = const Value.absent(),
                Value<String> ikon = const Value.absent(),
                Value<int> warna = const Value.absent(),
                Value<int?> tercapaiPada = const Value.absent(),
                required int dibuatPada,
                required int diubahPada,
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavingGoalsCompanion.insert(
                id: id,
                nama: nama,
                targetNominal: targetNominal,
                tenggat: tenggat,
                ikon: ikon,
                warna: warna,
                tercapaiPada: tercapaiPada,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavingGoalsTable, TargetTabungan>(table),
                  $$SavingGoalsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({transactionsRefs = false, savingContributionsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (transactionsRefs) db.transactions,
                    if (savingContributionsRefs) db.savingContributions,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (transactionsRefs)
                        await $_getPrefetchedDataByColumns<
                          TargetTabungan,
                          $SavingGoalsTable,
                          Transaksi,
                          $TransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$SavingGoalsTableReferences
                              ._transactionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SavingGoalsTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'goal_id',
                          typedResults: items,
                        ),
                      if (savingContributionsRefs)
                        await $_getPrefetchedDataByColumns<
                          TargetTabungan,
                          $SavingGoalsTable,
                          KontribusiTabungan,
                          $SavingContributionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$SavingGoalsTableReferences
                              ._savingContributionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$SavingGoalsTableReferences(
                                db,
                                table,
                                p0,
                              ).savingContributionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'goal_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$SavingGoalsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavingGoalsTable,
      TargetTabungan,
      $$SavingGoalsTableFilterComposer,
      $$SavingGoalsTableOrderingComposer,
      $$SavingGoalsTableAnnotationComposer,
      $$SavingGoalsTableCreateCompanionBuilder,
      $$SavingGoalsTableUpdateCompanionBuilder,
      (TargetTabungan, $$SavingGoalsTableReferences),
      TargetTabungan,
      PrefetchHooks Function({
        bool transactionsRefs,
        bool savingContributionsRefs,
      })
    >;
typedef $$TransactionsTableCreateCompanionBuilder =
    TransactionsCompanion Function({
      required String id,
      required String tipe,
      required int nominal,
      Value<String?> walletId,
      Value<String?> goalId,
      required String categoryId,
      Value<String?> catatan,
      required int terjadiPada,
      Value<String> sumber,
      required int dibuatPada,
      required int diubahPada,
      Value<int?> dihapusPada,
      Value<int> rowid,
    });
typedef $$TransactionsTableUpdateCompanionBuilder =
    TransactionsCompanion Function({
      Value<String> id,
      Value<String> tipe,
      Value<int> nominal,
      Value<String?> walletId,
      Value<String?> goalId,
      Value<String> categoryId,
      Value<String?> catatan,
      Value<int> terjadiPada,
      Value<String> sumber,
      Value<int> dibuatPada,
      Value<int> diubahPada,
      Value<int?> dihapusPada,
      Value<int> rowid,
    });

final class $$TransactionsTableReferences
    extends BaseReferences<_$AppDatabase, $TransactionsTable, Transaksi> {
  $$TransactionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $WalletsTable _walletIdTable(_$AppDatabase db) =>
      db.wallets.createAlias('transactions__wallet_id__wallets__id');

  $$WalletsTableProcessedTableManager? get walletId {
    final $_column = $_itemColumn<String>('wallet_id');
    if ($_column == null) return null;
    final manager = $$WalletsTableTableManager(
      $_db,
      $_db.wallets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_walletIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $SavingGoalsTable _goalIdTable(_$AppDatabase db) =>
      db.savingGoals.createAlias('transactions__goal_id__saving_goals__id');

  $$SavingGoalsTableProcessedTableManager? get goalId {
    final $_column = $_itemColumn<String>('goal_id');
    if ($_column == null) return null;
    final manager = $$SavingGoalsTableTableManager(
      $_db,
      $_db.savingGoals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_goalIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoriesTable _categoryIdTable(_$AppDatabase db) =>
      db.categories.createAlias('transactions__category_id__categories__id');

  $$CategoriesTableProcessedTableManager get categoryId {
    final $_column = $_itemColumn<String>('category_id')!;

    final manager = $$CategoriesTableTableManager(
      $_db,
      $_db.categories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TransactionsTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer({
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

  ColumnFilters<String> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nominal => $composableBuilder(
    column: $table.nominal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sumber => $composableBuilder(
    column: $table.sumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnFilters(column),
  );

  $$WalletsTableFilterComposer get walletId {
    final $$WalletsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.walletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableFilterComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SavingGoalsTableFilterComposer get goalId {
    final $$SavingGoalsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.savingGoals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingGoalsTableFilterComposer(
            $db: $db,
            $table: $db.savingGoals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableFilterComposer get categoryId {
    final $$CategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableFilterComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer({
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

  ColumnOrderings<String> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nominal => $composableBuilder(
    column: $table.nominal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sumber => $composableBuilder(
    column: $table.sumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnOrderings(column),
  );

  $$WalletsTableOrderingComposer get walletId {
    final $$WalletsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.walletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableOrderingComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SavingGoalsTableOrderingComposer get goalId {
    final $$SavingGoalsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.savingGoals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingGoalsTableOrderingComposer(
            $db: $db,
            $table: $db.savingGoals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableOrderingComposer get categoryId {
    final $$CategoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableOrderingComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get tipe =>
      $composableBuilder(column: $table.tipe, builder: (column) => column);

  GeneratedColumn<int> get nominal =>
      $composableBuilder(column: $table.nominal, builder: (column) => column);

  GeneratedColumn<String> get catatan =>
      $composableBuilder(column: $table.catatan, builder: (column) => column);

  GeneratedColumn<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sumber =>
      $composableBuilder(column: $table.sumber, builder: (column) => column);

  GeneratedColumn<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => column,
  );

  $$WalletsTableAnnotationComposer get walletId {
    final $$WalletsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.walletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableAnnotationComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$SavingGoalsTableAnnotationComposer get goalId {
    final $$SavingGoalsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.savingGoals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingGoalsTableAnnotationComposer(
            $db: $db,
            $table: $db.savingGoals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableAnnotationComposer get categoryId {
    final $$CategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransactionsTable,
          Transaksi,
          $$TransactionsTableFilterComposer,
          $$TransactionsTableOrderingComposer,
          $$TransactionsTableAnnotationComposer,
          $$TransactionsTableCreateCompanionBuilder,
          $$TransactionsTableUpdateCompanionBuilder,
          (Transaksi, $$TransactionsTableReferences),
          Transaksi,
          PrefetchHooks Function({bool walletId, bool goalId, bool categoryId})
        > {
  $$TransactionsTableTableManager(_$AppDatabase db, $TransactionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> tipe = const Value.absent(),
                Value<int> nominal = const Value.absent(),
                Value<String?> walletId = const Value.absent(),
                Value<String?> goalId = const Value.absent(),
                Value<String> categoryId = const Value.absent(),
                Value<String?> catatan = const Value.absent(),
                Value<int> terjadiPada = const Value.absent(),
                Value<String> sumber = const Value.absent(),
                Value<int> dibuatPada = const Value.absent(),
                Value<int> diubahPada = const Value.absent(),
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion(
                id: id,
                tipe: tipe,
                nominal: nominal,
                walletId: walletId,
                goalId: goalId,
                categoryId: categoryId,
                catatan: catatan,
                terjadiPada: terjadiPada,
                sumber: sumber,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String tipe,
                required int nominal,
                Value<String?> walletId = const Value.absent(),
                Value<String?> goalId = const Value.absent(),
                required String categoryId,
                Value<String?> catatan = const Value.absent(),
                required int terjadiPada,
                Value<String> sumber = const Value.absent(),
                required int dibuatPada,
                required int diubahPada,
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion.insert(
                id: id,
                tipe: tipe,
                nominal: nominal,
                walletId: walletId,
                goalId: goalId,
                categoryId: categoryId,
                catatan: catatan,
                terjadiPada: terjadiPada,
                sumber: sumber,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransactionsTable, Transaksi>(table),
                  $$TransactionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({walletId = false, goalId = false, categoryId = false}) {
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
                        if (walletId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.walletId,
                            referencedTable: $$TransactionsTableReferences
                                ._walletIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._walletIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (goalId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.goalId,
                            referencedTable: $$TransactionsTableReferences
                                ._goalIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._goalIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (categoryId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.categoryId,
                            referencedTable: $$TransactionsTableReferences
                                ._categoryIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._categoryIdTable(db)
                                .id,
                          ) as T;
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

typedef $$TransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransactionsTable,
      Transaksi,
      $$TransactionsTableFilterComposer,
      $$TransactionsTableOrderingComposer,
      $$TransactionsTableAnnotationComposer,
      $$TransactionsTableCreateCompanionBuilder,
      $$TransactionsTableUpdateCompanionBuilder,
      (Transaksi, $$TransactionsTableReferences),
      Transaksi,
      PrefetchHooks Function({bool walletId, bool goalId, bool categoryId})
    >;
typedef $$TransfersTableCreateCompanionBuilder = TransfersCompanion Function({
  required String id,
  required String dariWalletId,
  required String keWalletId,
  required int nominal,
  Value<String?> catatan,
  required int terjadiPada,
  required int dibuatPada,
  required int diubahPada,
  Value<int?> dihapusPada,
  Value<int> rowid,
});
typedef $$TransfersTableUpdateCompanionBuilder = TransfersCompanion Function({
  Value<String> id,
  Value<String> dariWalletId,
  Value<String> keWalletId,
  Value<int> nominal,
  Value<String?> catatan,
  Value<int> terjadiPada,
  Value<int> dibuatPada,
  Value<int> diubahPada,
  Value<int?> dihapusPada,
  Value<int> rowid,
});

final class $$TransfersTableReferences
    extends BaseReferences<_$AppDatabase, $TransfersTable, Transfer> {
  $$TransfersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $WalletsTable _dariWalletIdTable(_$AppDatabase db) =>
      db.wallets.createAlias('transfers__dari_wallet_id__wallets__id');

  $$WalletsTableProcessedTableManager get dariWalletId {
    final $_column = $_itemColumn<String>('dari_wallet_id')!;

    final manager = $$WalletsTableTableManager(
      $_db,
      $_db.wallets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_dariWalletIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $WalletsTable _keWalletIdTable(_$AppDatabase db) =>
      db.wallets.createAlias('transfers__ke_wallet_id__wallets__id');

  $$WalletsTableProcessedTableManager get keWalletId {
    final $_column = $_itemColumn<String>('ke_wallet_id')!;

    final manager = $$WalletsTableTableManager(
      $_db,
      $_db.wallets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_keWalletIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TransfersTableFilterComposer
    extends Composer<_$AppDatabase, $TransfersTable> {
  $$TransfersTableFilterComposer({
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

  ColumnFilters<int> get nominal => $composableBuilder(
    column: $table.nominal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnFilters(column),
  );

  $$WalletsTableFilterComposer get dariWalletId {
    final $$WalletsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dariWalletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableFilterComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WalletsTableFilterComposer get keWalletId {
    final $$WalletsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.keWalletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableFilterComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransfersTableOrderingComposer
    extends Composer<_$AppDatabase, $TransfersTable> {
  $$TransfersTableOrderingComposer({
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

  ColumnOrderings<int> get nominal => $composableBuilder(
    column: $table.nominal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnOrderings(column),
  );

  $$WalletsTableOrderingComposer get dariWalletId {
    final $$WalletsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dariWalletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableOrderingComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WalletsTableOrderingComposer get keWalletId {
    final $$WalletsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.keWalletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableOrderingComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransfersTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransfersTable> {
  $$TransfersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get nominal =>
      $composableBuilder(column: $table.nominal, builder: (column) => column);

  GeneratedColumn<String> get catatan =>
      $composableBuilder(column: $table.catatan, builder: (column) => column);

  GeneratedColumn<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => column,
  );

  $$WalletsTableAnnotationComposer get dariWalletId {
    final $$WalletsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.dariWalletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableAnnotationComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WalletsTableAnnotationComposer get keWalletId {
    final $$WalletsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.keWalletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableAnnotationComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransfersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransfersTable,
          Transfer,
          $$TransfersTableFilterComposer,
          $$TransfersTableOrderingComposer,
          $$TransfersTableAnnotationComposer,
          $$TransfersTableCreateCompanionBuilder,
          $$TransfersTableUpdateCompanionBuilder,
          (Transfer, $$TransfersTableReferences),
          Transfer,
          PrefetchHooks Function({bool dariWalletId, bool keWalletId})
        > {
  $$TransfersTableTableManager(_$AppDatabase db, $TransfersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransfersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransfersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransfersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dariWalletId = const Value.absent(),
                Value<String> keWalletId = const Value.absent(),
                Value<int> nominal = const Value.absent(),
                Value<String?> catatan = const Value.absent(),
                Value<int> terjadiPada = const Value.absent(),
                Value<int> dibuatPada = const Value.absent(),
                Value<int> diubahPada = const Value.absent(),
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion(
                id: id,
                dariWalletId: dariWalletId,
                keWalletId: keWalletId,
                nominal: nominal,
                catatan: catatan,
                terjadiPada: terjadiPada,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dariWalletId,
                required String keWalletId,
                required int nominal,
                Value<String?> catatan = const Value.absent(),
                required int terjadiPada,
                required int dibuatPada,
                required int diubahPada,
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransfersCompanion.insert(
                id: id,
                dariWalletId: dariWalletId,
                keWalletId: keWalletId,
                nominal: nominal,
                catatan: catatan,
                terjadiPada: terjadiPada,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransfersTable, Transfer>(table),
                  $$TransfersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dariWalletId = false, keWalletId = false}) {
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
                    if (dariWalletId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.dariWalletId,
                        referencedTable: $$TransfersTableReferences
                            ._dariWalletIdTable(db),
                        referencedColumn: $$TransfersTableReferences
                            ._dariWalletIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (keWalletId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.keWalletId,
                        referencedTable: $$TransfersTableReferences
                            ._keWalletIdTable(db),
                        referencedColumn: $$TransfersTableReferences
                            ._keWalletIdTable(db)
                            .id,
                      ) as T;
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

typedef $$TransfersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransfersTable,
      Transfer,
      $$TransfersTableFilterComposer,
      $$TransfersTableOrderingComposer,
      $$TransfersTableAnnotationComposer,
      $$TransfersTableCreateCompanionBuilder,
      $$TransfersTableUpdateCompanionBuilder,
      (Transfer, $$TransfersTableReferences),
      Transfer,
      PrefetchHooks Function({bool dariWalletId, bool keWalletId})
    >;
typedef $$SavingContributionsTableCreateCompanionBuilder =
    SavingContributionsCompanion Function({
      required String id,
      required String goalId,
      Value<String?> walletId,
      required int nominal,
      Value<String?> catatan,
      required int terjadiPada,
      required int dibuatPada,
      required int diubahPada,
      Value<int?> dihapusPada,
      Value<int> rowid,
    });
typedef $$SavingContributionsTableUpdateCompanionBuilder =
    SavingContributionsCompanion Function({
      Value<String> id,
      Value<String> goalId,
      Value<String?> walletId,
      Value<int> nominal,
      Value<String?> catatan,
      Value<int> terjadiPada,
      Value<int> dibuatPada,
      Value<int> diubahPada,
      Value<int?> dihapusPada,
      Value<int> rowid,
    });

final class $$SavingContributionsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $SavingContributionsTable,
          KontribusiTabungan
        > {
  $$SavingContributionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $SavingGoalsTable _goalIdTable(_$AppDatabase db) => db.savingGoals
      .createAlias('saving_contributions__goal_id__saving_goals__id');

  $$SavingGoalsTableProcessedTableManager get goalId {
    final $_column = $_itemColumn<String>('goal_id')!;

    final manager = $$SavingGoalsTableTableManager(
      $_db,
      $_db.savingGoals,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_goalIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $WalletsTable _walletIdTable(_$AppDatabase db) =>
      db.wallets.createAlias('saving_contributions__wallet_id__wallets__id');

  $$WalletsTableProcessedTableManager? get walletId {
    final $_column = $_itemColumn<String>('wallet_id');
    if ($_column == null) return null;
    final manager = $$WalletsTableTableManager(
      $_db,
      $_db.wallets,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_walletIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SavingContributionsTableFilterComposer
    extends Composer<_$AppDatabase, $SavingContributionsTable> {
  $$SavingContributionsTableFilterComposer({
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

  ColumnFilters<int> get nominal => $composableBuilder(
    column: $table.nominal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnFilters(column),
  );

  $$SavingGoalsTableFilterComposer get goalId {
    final $$SavingGoalsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.savingGoals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingGoalsTableFilterComposer(
            $db: $db,
            $table: $db.savingGoals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WalletsTableFilterComposer get walletId {
    final $$WalletsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.walletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableFilterComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SavingContributionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SavingContributionsTable> {
  $$SavingContributionsTableOrderingComposer({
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

  ColumnOrderings<int> get nominal => $composableBuilder(
    column: $table.nominal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => ColumnOrderings(column),
  );

  $$SavingGoalsTableOrderingComposer get goalId {
    final $$SavingGoalsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.savingGoals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingGoalsTableOrderingComposer(
            $db: $db,
            $table: $db.savingGoals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WalletsTableOrderingComposer get walletId {
    final $$WalletsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.walletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableOrderingComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SavingContributionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavingContributionsTable> {
  $$SavingContributionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get nominal =>
      $composableBuilder(column: $table.nominal, builder: (column) => column);

  GeneratedColumn<String> get catatan =>
      $composableBuilder(column: $table.catatan, builder: (column) => column);

  GeneratedColumn<int> get terjadiPada => $composableBuilder(
    column: $table.terjadiPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dibuatPada => $composableBuilder(
    column: $table.dibuatPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get diubahPada => $composableBuilder(
    column: $table.diubahPada,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dihapusPada => $composableBuilder(
    column: $table.dihapusPada,
    builder: (column) => column,
  );

  $$SavingGoalsTableAnnotationComposer get goalId {
    final $$SavingGoalsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.goalId,
      referencedTable: $db.savingGoals,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SavingGoalsTableAnnotationComposer(
            $db: $db,
            $table: $db.savingGoals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$WalletsTableAnnotationComposer get walletId {
    final $$WalletsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.walletId,
      referencedTable: $db.wallets,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WalletsTableAnnotationComposer(
            $db: $db,
            $table: $db.wallets,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SavingContributionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavingContributionsTable,
          KontribusiTabungan,
          $$SavingContributionsTableFilterComposer,
          $$SavingContributionsTableOrderingComposer,
          $$SavingContributionsTableAnnotationComposer,
          $$SavingContributionsTableCreateCompanionBuilder,
          $$SavingContributionsTableUpdateCompanionBuilder,
          (KontribusiTabungan, $$SavingContributionsTableReferences),
          KontribusiTabungan,
          PrefetchHooks Function({bool goalId, bool walletId})
        > {
  $$SavingContributionsTableTableManager(
    _$AppDatabase db,
    $SavingContributionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavingContributionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavingContributionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SavingContributionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> goalId = const Value.absent(),
                Value<String?> walletId = const Value.absent(),
                Value<int> nominal = const Value.absent(),
                Value<String?> catatan = const Value.absent(),
                Value<int> terjadiPada = const Value.absent(),
                Value<int> dibuatPada = const Value.absent(),
                Value<int> diubahPada = const Value.absent(),
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavingContributionsCompanion(
                id: id,
                goalId: goalId,
                walletId: walletId,
                nominal: nominal,
                catatan: catatan,
                terjadiPada: terjadiPada,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String goalId,
                Value<String?> walletId = const Value.absent(),
                required int nominal,
                Value<String?> catatan = const Value.absent(),
                required int terjadiPada,
                required int dibuatPada,
                required int diubahPada,
                Value<int?> dihapusPada = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavingContributionsCompanion.insert(
                id: id,
                goalId: goalId,
                walletId: walletId,
                nominal: nominal,
                catatan: catatan,
                terjadiPada: terjadiPada,
                dibuatPada: dibuatPada,
                diubahPada: diubahPada,
                dihapusPada: dihapusPada,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavingContributionsTable, KontribusiTabungan>(
                    table,
                  ),
                  $$SavingContributionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({goalId = false, walletId = false}) {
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
                    if (goalId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.goalId,
                        referencedTable: $$SavingContributionsTableReferences
                            ._goalIdTable(db),
                        referencedColumn: $$SavingContributionsTableReferences
                            ._goalIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (walletId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.walletId,
                        referencedTable: $$SavingContributionsTableReferences
                            ._walletIdTable(db),
                        referencedColumn: $$SavingContributionsTableReferences
                            ._walletIdTable(db)
                            .id,
                      ) as T;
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

typedef $$SavingContributionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavingContributionsTable,
      KontribusiTabungan,
      $$SavingContributionsTableFilterComposer,
      $$SavingContributionsTableOrderingComposer,
      $$SavingContributionsTableAnnotationComposer,
      $$SavingContributionsTableCreateCompanionBuilder,
      $$SavingContributionsTableUpdateCompanionBuilder,
      (KontribusiTabungan, $$SavingContributionsTableReferences),
      KontribusiTabungan,
      PrefetchHooks Function({bool goalId, bool walletId})
    >;
typedef $$AppMetaTableCreateCompanionBuilder = AppMetaCompanion Function({
  required String kunci,
  required String nilai,
  Value<int> rowid,
});
typedef $$AppMetaTableUpdateCompanionBuilder = AppMetaCompanion Function({
  Value<String> kunci,
  Value<String> nilai,
  Value<int> rowid,
});

class $$AppMetaTableFilterComposer
    extends Composer<_$AppDatabase, $AppMetaTable> {
  $$AppMetaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get kunci => $composableBuilder(
    column: $table.kunci,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nilai => $composableBuilder(
    column: $table.nilai,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppMetaTableOrderingComposer
    extends Composer<_$AppDatabase, $AppMetaTable> {
  $$AppMetaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get kunci => $composableBuilder(
    column: $table.kunci,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nilai => $composableBuilder(
    column: $table.nilai,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppMetaTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppMetaTable> {
  $$AppMetaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get kunci =>
      $composableBuilder(column: $table.kunci, builder: (column) => column);

  GeneratedColumn<String> get nilai =>
      $composableBuilder(column: $table.nilai, builder: (column) => column);
}

class $$AppMetaTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppMetaTable,
          MetaBaris,
          $$AppMetaTableFilterComposer,
          $$AppMetaTableOrderingComposer,
          $$AppMetaTableAnnotationComposer,
          $$AppMetaTableCreateCompanionBuilder,
          $$AppMetaTableUpdateCompanionBuilder,
          (MetaBaris, BaseReferences<_$AppDatabase, $AppMetaTable, MetaBaris>),
          MetaBaris,
          PrefetchHooks Function()
        > {
  $$AppMetaTableTableManager(_$AppDatabase db, $AppMetaTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppMetaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppMetaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppMetaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> kunci = const Value.absent(),
            Value<String> nilai = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppMetaCompanion(kunci: kunci, nilai: nilai, rowid: rowid),
          createCompanionCallback:
              ({
                required String kunci,
                required String nilai,
                Value<int> rowid = const Value.absent(),
              }) => AppMetaCompanion.insert(
                kunci: kunci,
                nilai: nilai,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppMetaTable, MetaBaris>(table),
                  BaseReferences<_$AppDatabase, $AppMetaTable, MetaBaris>(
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

typedef $$AppMetaTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppMetaTable,
      MetaBaris,
      $$AppMetaTableFilterComposer,
      $$AppMetaTableOrderingComposer,
      $$AppMetaTableAnnotationComposer,
      $$AppMetaTableCreateCompanionBuilder,
      $$AppMetaTableUpdateCompanionBuilder,
      (MetaBaris, BaseReferences<_$AppDatabase, $AppMetaTable, MetaBaris>),
      MetaBaris,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$WalletsTableTableManager get wallets =>
      $$WalletsTableTableManager(_db, _db.wallets);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$SavingGoalsTableTableManager get savingGoals =>
      $$SavingGoalsTableTableManager(_db, _db.savingGoals);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
  $$TransfersTableTableManager get transfers =>
      $$TransfersTableTableManager(_db, _db.transfers);
  $$SavingContributionsTableTableManager get savingContributions =>
      $$SavingContributionsTableTableManager(_db, _db.savingContributions);
  $$AppMetaTableTableManager get appMeta =>
      $$AppMetaTableTableManager(_db, _db.appMeta);
}
