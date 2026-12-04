// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $TrackedScreenshotsTable extends TrackedScreenshots
    with TableInfo<$TrackedScreenshotsTable, TrackedScreenshot> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackedScreenshotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _assetIdMeta = const VerificationMeta(
    'assetId',
  );
  @override
  late final GeneratedColumn<String> assetId = GeneratedColumn<String>(
    'asset_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ocrTextMeta = const VerificationMeta(
    'ocrText',
  );
  @override
  late final GeneratedColumn<String> ocrText = GeneratedColumn<String>(
    'ocr_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _ocrPreviewMeta = const VerificationMeta(
    'ocrPreview',
  );
  @override
  late final GeneratedColumn<String> ocrPreview = GeneratedColumn<String>(
    'ocr_preview',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _ocrCompressedMeta = const VerificationMeta(
    'ocrCompressed',
  );
  @override
  late final GeneratedColumn<Uint8List> ocrCompressed =
      GeneratedColumn<Uint8List>(
        'ocr_compressed',
        aliasedName,
        true,
        type: DriftSqlType.blob,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _fileSizeBytesMeta = const VerificationMeta(
    'fileSizeBytes',
  );
  @override
  late final GeneratedColumn<int> fileSizeBytes = GeneratedColumn<int>(
    'file_size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _capturedAtMeta = const VerificationMeta(
    'capturedAt',
  );
  @override
  late final GeneratedColumn<DateTime> capturedAt = GeneratedColumn<DateTime>(
    'captured_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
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
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _isBurstDuplicateMeta = const VerificationMeta(
    'isBurstDuplicate',
  );
  @override
  late final GeneratedColumn<bool> isBurstDuplicate = GeneratedColumn<bool>(
    'is_burst_duplicate',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_burst_duplicate" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _contentHashMeta = const VerificationMeta(
    'contentHash',
  );
  @override
  late final GeneratedColumn<String> contentHash = GeneratedColumn<String>(
    'content_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    assetId,
    filePath,
    category,
    ocrText,
    ocrPreview,
    ocrCompressed,
    fileSizeBytes,
    capturedAt,
    expiresAt,
    status,
    isBurstDuplicate,
    contentHash,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tracked_screenshots';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackedScreenshot> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('asset_id')) {
      context.handle(
        _assetIdMeta,
        assetId.isAcceptableOrUnknown(data['asset_id']!, _assetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_assetIdMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('ocr_text')) {
      context.handle(
        _ocrTextMeta,
        ocrText.isAcceptableOrUnknown(data['ocr_text']!, _ocrTextMeta),
      );
    }
    if (data.containsKey('ocr_preview')) {
      context.handle(
        _ocrPreviewMeta,
        ocrPreview.isAcceptableOrUnknown(data['ocr_preview']!, _ocrPreviewMeta),
      );
    }
    if (data.containsKey('ocr_compressed')) {
      context.handle(
        _ocrCompressedMeta,
        ocrCompressed.isAcceptableOrUnknown(
          data['ocr_compressed']!,
          _ocrCompressedMeta,
        ),
      );
    }
    if (data.containsKey('file_size_bytes')) {
      context.handle(
        _fileSizeBytesMeta,
        fileSizeBytes.isAcceptableOrUnknown(
          data['file_size_bytes']!,
          _fileSizeBytesMeta,
        ),
      );
    }
    if (data.containsKey('captured_at')) {
      context.handle(
        _capturedAtMeta,
        capturedAt.isAcceptableOrUnknown(data['captured_at']!, _capturedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_capturedAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('is_burst_duplicate')) {
      context.handle(
        _isBurstDuplicateMeta,
        isBurstDuplicate.isAcceptableOrUnknown(
          data['is_burst_duplicate']!,
          _isBurstDuplicateMeta,
        ),
      );
    }
    if (data.containsKey('content_hash')) {
      context.handle(
        _contentHashMeta,
        contentHash.isAcceptableOrUnknown(
          data['content_hash']!,
          _contentHashMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {assetId};
  @override
  TrackedScreenshot map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackedScreenshot(
      assetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asset_id'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      ocrText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ocr_text'],
      )!,
      ocrPreview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ocr_preview'],
      )!,
      ocrCompressed: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}ocr_compressed'],
      ),
      fileSizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size_bytes'],
      )!,
      capturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}captured_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      isBurstDuplicate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_burst_duplicate'],
      )!,
      contentHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_hash'],
      )!,
    );
  }

  @override
  $TrackedScreenshotsTable createAlias(String alias) {
    return $TrackedScreenshotsTable(attachedDatabase, alias);
  }
}

class TrackedScreenshot extends DataClass
    implements Insertable<TrackedScreenshot> {
  /// Native MediaStore ID (Android) or PHAsset localIdentifier (iOS).
  final String assetId;

  /// Reference-only device storage path (images are never copied into app storage).
  final String filePath;

  /// Category: 'ephemeral', 'payment', 'ticket', 'forms', 'notes', 'social', 'wishlist', 'general', 'protected'.
  final String category;

  /// Extracted OCR text indexed for offline instant search.
  final String ocrText;

  /// Lightweight 120-char single-line OCR preview for lag-free list rendering.
  final String ocrPreview;

  /// Zlib-compressed full UTF-8 OCR text for compact on-disk storage.
  final Uint8List? ocrCompressed;

  /// File size in bytes for accurate storage-reclaimed analytics.
  final int fileSizeBytes;

  /// Original screenshot capture timestamp.
  final DateTime capturedAt;

  /// Calculated expiration timestamp (null if status == 'kept').
  final DateTime? expiresAt;

  /// Lifecycle state: 'pending' | 'kept' | 'trash_queued' | 'trashed' | 'deleted_externally'.
  final String status;

  /// Whether this capture was flagged as a rapid burst duplicate.
  final bool isBurstDuplicate;

  /// 64-bit hex perceptual dHash for ultra-fast exact & near-duplicate matching.
  final String contentHash;
  const TrackedScreenshot({
    required this.assetId,
    required this.filePath,
    required this.category,
    required this.ocrText,
    required this.ocrPreview,
    this.ocrCompressed,
    required this.fileSizeBytes,
    required this.capturedAt,
    this.expiresAt,
    required this.status,
    required this.isBurstDuplicate,
    required this.contentHash,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['asset_id'] = Variable<String>(assetId);
    map['file_path'] = Variable<String>(filePath);
    map['category'] = Variable<String>(category);
    map['ocr_text'] = Variable<String>(ocrText);
    map['ocr_preview'] = Variable<String>(ocrPreview);
    if (!nullToAbsent || ocrCompressed != null) {
      map['ocr_compressed'] = Variable<Uint8List>(ocrCompressed);
    }
    map['file_size_bytes'] = Variable<int>(fileSizeBytes);
    map['captured_at'] = Variable<DateTime>(capturedAt);
    if (!nullToAbsent || expiresAt != null) {
      map['expires_at'] = Variable<DateTime>(expiresAt);
    }
    map['status'] = Variable<String>(status);
    map['is_burst_duplicate'] = Variable<bool>(isBurstDuplicate);
    map['content_hash'] = Variable<String>(contentHash);
    return map;
  }

  TrackedScreenshotsCompanion toCompanion(bool nullToAbsent) {
    return TrackedScreenshotsCompanion(
      assetId: Value(assetId),
      filePath: Value(filePath),
      category: Value(category),
      ocrText: Value(ocrText),
      ocrPreview: Value(ocrPreview),
      ocrCompressed: ocrCompressed == null && nullToAbsent
          ? const Value.absent()
          : Value(ocrCompressed),
      fileSizeBytes: Value(fileSizeBytes),
      capturedAt: Value(capturedAt),
      expiresAt: expiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(expiresAt),
      status: Value(status),
      isBurstDuplicate: Value(isBurstDuplicate),
      contentHash: Value(contentHash),
    );
  }

  factory TrackedScreenshot.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackedScreenshot(
      assetId: serializer.fromJson<String>(json['assetId']),
      filePath: serializer.fromJson<String>(json['filePath']),
      category: serializer.fromJson<String>(json['category']),
      ocrText: serializer.fromJson<String>(json['ocrText']),
      ocrPreview: serializer.fromJson<String>(json['ocrPreview']),
      ocrCompressed: serializer.fromJson<Uint8List?>(json['ocrCompressed']),
      fileSizeBytes: serializer.fromJson<int>(json['fileSizeBytes']),
      capturedAt: serializer.fromJson<DateTime>(json['capturedAt']),
      expiresAt: serializer.fromJson<DateTime?>(json['expiresAt']),
      status: serializer.fromJson<String>(json['status']),
      isBurstDuplicate: serializer.fromJson<bool>(json['isBurstDuplicate']),
      contentHash: serializer.fromJson<String>(json['contentHash']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'assetId': serializer.toJson<String>(assetId),
      'filePath': serializer.toJson<String>(filePath),
      'category': serializer.toJson<String>(category),
      'ocrText': serializer.toJson<String>(ocrText),
      'ocrPreview': serializer.toJson<String>(ocrPreview),
      'ocrCompressed': serializer.toJson<Uint8List?>(ocrCompressed),
      'fileSizeBytes': serializer.toJson<int>(fileSizeBytes),
      'capturedAt': serializer.toJson<DateTime>(capturedAt),
      'expiresAt': serializer.toJson<DateTime?>(expiresAt),
      'status': serializer.toJson<String>(status),
      'isBurstDuplicate': serializer.toJson<bool>(isBurstDuplicate),
      'contentHash': serializer.toJson<String>(contentHash),
    };
  }

  TrackedScreenshot copyWith({
    String? assetId,
    String? filePath,
    String? category,
    String? ocrText,
    String? ocrPreview,
    Value<Uint8List?> ocrCompressed = const Value.absent(),
    int? fileSizeBytes,
    DateTime? capturedAt,
    Value<DateTime?> expiresAt = const Value.absent(),
    String? status,
    bool? isBurstDuplicate,
    String? contentHash,
  }) => TrackedScreenshot(
    assetId: assetId ?? this.assetId,
    filePath: filePath ?? this.filePath,
    category: category ?? this.category,
    ocrText: ocrText ?? this.ocrText,
    ocrPreview: ocrPreview ?? this.ocrPreview,
    ocrCompressed: ocrCompressed.present
        ? ocrCompressed.value
        : this.ocrCompressed,
    fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    capturedAt: capturedAt ?? this.capturedAt,
    expiresAt: expiresAt.present ? expiresAt.value : this.expiresAt,
    status: status ?? this.status,
    isBurstDuplicate: isBurstDuplicate ?? this.isBurstDuplicate,
    contentHash: contentHash ?? this.contentHash,
  );
  TrackedScreenshot copyWithCompanion(TrackedScreenshotsCompanion data) {
    return TrackedScreenshot(
      assetId: data.assetId.present ? data.assetId.value : this.assetId,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      category: data.category.present ? data.category.value : this.category,
      ocrText: data.ocrText.present ? data.ocrText.value : this.ocrText,
      ocrPreview: data.ocrPreview.present
          ? data.ocrPreview.value
          : this.ocrPreview,
      ocrCompressed: data.ocrCompressed.present
          ? data.ocrCompressed.value
          : this.ocrCompressed,
      fileSizeBytes: data.fileSizeBytes.present
          ? data.fileSizeBytes.value
          : this.fileSizeBytes,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      status: data.status.present ? data.status.value : this.status,
      isBurstDuplicate: data.isBurstDuplicate.present
          ? data.isBurstDuplicate.value
          : this.isBurstDuplicate,
      contentHash: data.contentHash.present
          ? data.contentHash.value
          : this.contentHash,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackedScreenshot(')
          ..write('assetId: $assetId, ')
          ..write('filePath: $filePath, ')
          ..write('category: $category, ')
          ..write('ocrText: $ocrText, ')
          ..write('ocrPreview: $ocrPreview, ')
          ..write('ocrCompressed: $ocrCompressed, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('status: $status, ')
          ..write('isBurstDuplicate: $isBurstDuplicate, ')
          ..write('contentHash: $contentHash')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    assetId,
    filePath,
    category,
    ocrText,
    ocrPreview,
    $driftBlobEquality.hash(ocrCompressed),
    fileSizeBytes,
    capturedAt,
    expiresAt,
    status,
    isBurstDuplicate,
    contentHash,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackedScreenshot &&
          other.assetId == this.assetId &&
          other.filePath == this.filePath &&
          other.category == this.category &&
          other.ocrText == this.ocrText &&
          other.ocrPreview == this.ocrPreview &&
          $driftBlobEquality.equals(other.ocrCompressed, this.ocrCompressed) &&
          other.fileSizeBytes == this.fileSizeBytes &&
          other.capturedAt == this.capturedAt &&
          other.expiresAt == this.expiresAt &&
          other.status == this.status &&
          other.isBurstDuplicate == this.isBurstDuplicate &&
          other.contentHash == this.contentHash);
}

class TrackedScreenshotsCompanion extends UpdateCompanion<TrackedScreenshot> {
  final Value<String> assetId;
  final Value<String> filePath;
  final Value<String> category;
  final Value<String> ocrText;
  final Value<String> ocrPreview;
  final Value<Uint8List?> ocrCompressed;
  final Value<int> fileSizeBytes;
  final Value<DateTime> capturedAt;
  final Value<DateTime?> expiresAt;
  final Value<String> status;
  final Value<bool> isBurstDuplicate;
  final Value<String> contentHash;
  final Value<int> rowid;
  const TrackedScreenshotsCompanion({
    this.assetId = const Value.absent(),
    this.filePath = const Value.absent(),
    this.category = const Value.absent(),
    this.ocrText = const Value.absent(),
    this.ocrPreview = const Value.absent(),
    this.ocrCompressed = const Value.absent(),
    this.fileSizeBytes = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.status = const Value.absent(),
    this.isBurstDuplicate = const Value.absent(),
    this.contentHash = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackedScreenshotsCompanion.insert({
    required String assetId,
    this.filePath = const Value.absent(),
    required String category,
    this.ocrText = const Value.absent(),
    this.ocrPreview = const Value.absent(),
    this.ocrCompressed = const Value.absent(),
    this.fileSizeBytes = const Value.absent(),
    required DateTime capturedAt,
    this.expiresAt = const Value.absent(),
    this.status = const Value.absent(),
    this.isBurstDuplicate = const Value.absent(),
    this.contentHash = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : assetId = Value(assetId),
       category = Value(category),
       capturedAt = Value(capturedAt);
  static Insertable<TrackedScreenshot> custom({
    Expression<String>? assetId,
    Expression<String>? filePath,
    Expression<String>? category,
    Expression<String>? ocrText,
    Expression<String>? ocrPreview,
    Expression<Uint8List>? ocrCompressed,
    Expression<int>? fileSizeBytes,
    Expression<DateTime>? capturedAt,
    Expression<DateTime>? expiresAt,
    Expression<String>? status,
    Expression<bool>? isBurstDuplicate,
    Expression<String>? contentHash,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (assetId != null) 'asset_id': assetId,
      if (filePath != null) 'file_path': filePath,
      if (category != null) 'category': category,
      if (ocrText != null) 'ocr_text': ocrText,
      if (ocrPreview != null) 'ocr_preview': ocrPreview,
      if (ocrCompressed != null) 'ocr_compressed': ocrCompressed,
      if (fileSizeBytes != null) 'file_size_bytes': fileSizeBytes,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (status != null) 'status': status,
      if (isBurstDuplicate != null) 'is_burst_duplicate': isBurstDuplicate,
      if (contentHash != null) 'content_hash': contentHash,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackedScreenshotsCompanion copyWith({
    Value<String>? assetId,
    Value<String>? filePath,
    Value<String>? category,
    Value<String>? ocrText,
    Value<String>? ocrPreview,
    Value<Uint8List?>? ocrCompressed,
    Value<int>? fileSizeBytes,
    Value<DateTime>? capturedAt,
    Value<DateTime?>? expiresAt,
    Value<String>? status,
    Value<bool>? isBurstDuplicate,
    Value<String>? contentHash,
    Value<int>? rowid,
  }) {
    return TrackedScreenshotsCompanion(
      assetId: assetId ?? this.assetId,
      filePath: filePath ?? this.filePath,
      category: category ?? this.category,
      ocrText: ocrText ?? this.ocrText,
      ocrPreview: ocrPreview ?? this.ocrPreview,
      ocrCompressed: ocrCompressed ?? this.ocrCompressed,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      capturedAt: capturedAt ?? this.capturedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      status: status ?? this.status,
      isBurstDuplicate: isBurstDuplicate ?? this.isBurstDuplicate,
      contentHash: contentHash ?? this.contentHash,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (assetId.present) {
      map['asset_id'] = Variable<String>(assetId.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (ocrText.present) {
      map['ocr_text'] = Variable<String>(ocrText.value);
    }
    if (ocrPreview.present) {
      map['ocr_preview'] = Variable<String>(ocrPreview.value);
    }
    if (ocrCompressed.present) {
      map['ocr_compressed'] = Variable<Uint8List>(ocrCompressed.value);
    }
    if (fileSizeBytes.present) {
      map['file_size_bytes'] = Variable<int>(fileSizeBytes.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<DateTime>(capturedAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (isBurstDuplicate.present) {
      map['is_burst_duplicate'] = Variable<bool>(isBurstDuplicate.value);
    }
    if (contentHash.present) {
      map['content_hash'] = Variable<String>(contentHash.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackedScreenshotsCompanion(')
          ..write('assetId: $assetId, ')
          ..write('filePath: $filePath, ')
          ..write('category: $category, ')
          ..write('ocrText: $ocrText, ')
          ..write('ocrPreview: $ocrPreview, ')
          ..write('ocrCompressed: $ocrCompressed, ')
          ..write('fileSizeBytes: $fileSizeBytes, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('status: $status, ')
          ..write('isBurstDuplicate: $isBurstDuplicate, ')
          ..write('contentHash: $contentHash, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoryRulesTable extends CategoryRules
    with TableInfo<$CategoryRulesTable, CategoryRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoryRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _defaultTtlHoursMeta = const VerificationMeta(
    'defaultTtlHours',
  );
  @override
  late final GeneratedColumn<int> defaultTtlHours = GeneratedColumn<int>(
    'default_ttl_hours',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _autoKeepMeta = const VerificationMeta(
    'autoKeep',
  );
  @override
  late final GeneratedColumn<bool> autoKeep = GeneratedColumn<bool>(
    'auto_keep',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_keep" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [category, defaultTtlHours, autoKeep];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'category_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('default_ttl_hours')) {
      context.handle(
        _defaultTtlHoursMeta,
        defaultTtlHours.isAcceptableOrUnknown(
          data['default_ttl_hours']!,
          _defaultTtlHoursMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_defaultTtlHoursMeta);
    }
    if (data.containsKey('auto_keep')) {
      context.handle(
        _autoKeepMeta,
        autoKeep.isAcceptableOrUnknown(data['auto_keep']!, _autoKeepMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {category};
  @override
  CategoryRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryRule(
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      defaultTtlHours: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}default_ttl_hours'],
      )!,
      autoKeep: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_keep'],
      )!,
    );
  }

  @override
  $CategoryRulesTable createAlias(String alias) {
    return $CategoryRulesTable(attachedDatabase, alias);
  }
}

class CategoryRule extends DataClass implements Insertable<CategoryRule> {
  final String category;
  final int defaultTtlHours;
  final bool autoKeep;
  const CategoryRule({
    required this.category,
    required this.defaultTtlHours,
    required this.autoKeep,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['category'] = Variable<String>(category);
    map['default_ttl_hours'] = Variable<int>(defaultTtlHours);
    map['auto_keep'] = Variable<bool>(autoKeep);
    return map;
  }

  CategoryRulesCompanion toCompanion(bool nullToAbsent) {
    return CategoryRulesCompanion(
      category: Value(category),
      defaultTtlHours: Value(defaultTtlHours),
      autoKeep: Value(autoKeep),
    );
  }

  factory CategoryRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryRule(
      category: serializer.fromJson<String>(json['category']),
      defaultTtlHours: serializer.fromJson<int>(json['defaultTtlHours']),
      autoKeep: serializer.fromJson<bool>(json['autoKeep']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'category': serializer.toJson<String>(category),
      'defaultTtlHours': serializer.toJson<int>(defaultTtlHours),
      'autoKeep': serializer.toJson<bool>(autoKeep),
    };
  }

  CategoryRule copyWith({
    String? category,
    int? defaultTtlHours,
    bool? autoKeep,
  }) => CategoryRule(
    category: category ?? this.category,
    defaultTtlHours: defaultTtlHours ?? this.defaultTtlHours,
    autoKeep: autoKeep ?? this.autoKeep,
  );
  CategoryRule copyWithCompanion(CategoryRulesCompanion data) {
    return CategoryRule(
      category: data.category.present ? data.category.value : this.category,
      defaultTtlHours: data.defaultTtlHours.present
          ? data.defaultTtlHours.value
          : this.defaultTtlHours,
      autoKeep: data.autoKeep.present ? data.autoKeep.value : this.autoKeep,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRule(')
          ..write('category: $category, ')
          ..write('defaultTtlHours: $defaultTtlHours, ')
          ..write('autoKeep: $autoKeep')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(category, defaultTtlHours, autoKeep);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryRule &&
          other.category == this.category &&
          other.defaultTtlHours == this.defaultTtlHours &&
          other.autoKeep == this.autoKeep);
}

class CategoryRulesCompanion extends UpdateCompanion<CategoryRule> {
  final Value<String> category;
  final Value<int> defaultTtlHours;
  final Value<bool> autoKeep;
  final Value<int> rowid;
  const CategoryRulesCompanion({
    this.category = const Value.absent(),
    this.defaultTtlHours = const Value.absent(),
    this.autoKeep = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoryRulesCompanion.insert({
    required String category,
    required int defaultTtlHours,
    this.autoKeep = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : category = Value(category),
       defaultTtlHours = Value(defaultTtlHours);
  static Insertable<CategoryRule> custom({
    Expression<String>? category,
    Expression<int>? defaultTtlHours,
    Expression<bool>? autoKeep,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (category != null) 'category': category,
      if (defaultTtlHours != null) 'default_ttl_hours': defaultTtlHours,
      if (autoKeep != null) 'auto_keep': autoKeep,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoryRulesCompanion copyWith({
    Value<String>? category,
    Value<int>? defaultTtlHours,
    Value<bool>? autoKeep,
    Value<int>? rowid,
  }) {
    return CategoryRulesCompanion(
      category: category ?? this.category,
      defaultTtlHours: defaultTtlHours ?? this.defaultTtlHours,
      autoKeep: autoKeep ?? this.autoKeep,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (defaultTtlHours.present) {
      map['default_ttl_hours'] = Variable<int>(defaultTtlHours.value);
    }
    if (autoKeep.present) {
      map['auto_keep'] = Variable<bool>(autoKeep.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoryRulesCompanion(')
          ..write('category: $category, ')
          ..write('defaultTtlHours: $defaultTtlHours, ')
          ..write('autoKeep: $autoKeep, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppPreferencesTable extends AppPreferences
    with TableInfo<$AppPreferencesTable, AppPreference> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppPreferencesTable(this.attachedDatabase, [this._alias]);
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
  static const String $name = 'app_preferences';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppPreference> instance, {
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
  AppPreference map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppPreference(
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
  $AppPreferencesTable createAlias(String alias) {
    return $AppPreferencesTable(attachedDatabase, alias);
  }
}

class AppPreference extends DataClass implements Insertable<AppPreference> {
  final String key;
  final String value;
  const AppPreference({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppPreferencesCompanion toCompanion(bool nullToAbsent) {
    return AppPreferencesCompanion(key: Value(key), value: Value(value));
  }

  factory AppPreference.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppPreference(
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

  AppPreference copyWith({String? key, String? value}) =>
      AppPreference(key: key ?? this.key, value: value ?? this.value);
  AppPreference copyWithCompanion(AppPreferencesCompanion data) {
    return AppPreference(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppPreference(')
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
      (other is AppPreference &&
          other.key == this.key &&
          other.value == this.value);
}

class AppPreferencesCompanion extends UpdateCompanion<AppPreference> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppPreferencesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppPreferencesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppPreference> custom({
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

  AppPreferencesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppPreferencesCompanion(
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
    return (StringBuffer('AppPreferencesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $TrackedScreenshotsTable trackedScreenshots =
      $TrackedScreenshotsTable(this);
  late final $CategoryRulesTable categoryRules = $CategoryRulesTable(this);
  late final $AppPreferencesTable appPreferences = $AppPreferencesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    trackedScreenshots,
    categoryRules,
    appPreferences,
  ];
}

typedef $$TrackedScreenshotsTableCreateCompanionBuilder =
    TrackedScreenshotsCompanion Function({
      required String assetId,
      Value<String> filePath,
      required String category,
      Value<String> ocrText,
      Value<String> ocrPreview,
      Value<Uint8List?> ocrCompressed,
      Value<int> fileSizeBytes,
      required DateTime capturedAt,
      Value<DateTime?> expiresAt,
      Value<String> status,
      Value<bool> isBurstDuplicate,
      Value<String> contentHash,
      Value<int> rowid,
    });
typedef $$TrackedScreenshotsTableUpdateCompanionBuilder =
    TrackedScreenshotsCompanion Function({
      Value<String> assetId,
      Value<String> filePath,
      Value<String> category,
      Value<String> ocrText,
      Value<String> ocrPreview,
      Value<Uint8List?> ocrCompressed,
      Value<int> fileSizeBytes,
      Value<DateTime> capturedAt,
      Value<DateTime?> expiresAt,
      Value<String> status,
      Value<bool> isBurstDuplicate,
      Value<String> contentHash,
      Value<int> rowid,
    });

class $$TrackedScreenshotsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackedScreenshotsTable> {
  $$TrackedScreenshotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ocrText => $composableBuilder(
    column: $table.ocrText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ocrPreview => $composableBuilder(
    column: $table.ocrPreview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get ocrCompressed => $composableBuilder(
    column: $table.ocrCompressed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isBurstDuplicate => $composableBuilder(
    column: $table.isBurstDuplicate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TrackedScreenshotsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackedScreenshotsTable> {
  $$TrackedScreenshotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get assetId => $composableBuilder(
    column: $table.assetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ocrText => $composableBuilder(
    column: $table.ocrText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ocrPreview => $composableBuilder(
    column: $table.ocrPreview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get ocrCompressed => $composableBuilder(
    column: $table.ocrCompressed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isBurstDuplicate => $composableBuilder(
    column: $table.isBurstDuplicate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TrackedScreenshotsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackedScreenshotsTable> {
  $$TrackedScreenshotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get assetId =>
      $composableBuilder(column: $table.assetId, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get ocrText =>
      $composableBuilder(column: $table.ocrText, builder: (column) => column);

  GeneratedColumn<String> get ocrPreview => $composableBuilder(
    column: $table.ocrPreview,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get ocrCompressed => $composableBuilder(
    column: $table.ocrCompressed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fileSizeBytes => $composableBuilder(
    column: $table.fileSizeBytes,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get isBurstDuplicate => $composableBuilder(
    column: $table.isBurstDuplicate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => column,
  );
}

class $$TrackedScreenshotsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackedScreenshotsTable,
          TrackedScreenshot,
          $$TrackedScreenshotsTableFilterComposer,
          $$TrackedScreenshotsTableOrderingComposer,
          $$TrackedScreenshotsTableAnnotationComposer,
          $$TrackedScreenshotsTableCreateCompanionBuilder,
          $$TrackedScreenshotsTableUpdateCompanionBuilder,
          (
            TrackedScreenshot,
            BaseReferences<
              _$AppDatabase,
              $TrackedScreenshotsTable,
              TrackedScreenshot
            >,
          ),
          TrackedScreenshot,
          PrefetchHooks Function()
        > {
  $$TrackedScreenshotsTableTableManager(
    _$AppDatabase db,
    $TrackedScreenshotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackedScreenshotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackedScreenshotsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackedScreenshotsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> assetId = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> ocrText = const Value.absent(),
                Value<String> ocrPreview = const Value.absent(),
                Value<Uint8List?> ocrCompressed = const Value.absent(),
                Value<int> fileSizeBytes = const Value.absent(),
                Value<DateTime> capturedAt = const Value.absent(),
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> isBurstDuplicate = const Value.absent(),
                Value<String> contentHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackedScreenshotsCompanion(
                assetId: assetId,
                filePath: filePath,
                category: category,
                ocrText: ocrText,
                ocrPreview: ocrPreview,
                ocrCompressed: ocrCompressed,
                fileSizeBytes: fileSizeBytes,
                capturedAt: capturedAt,
                expiresAt: expiresAt,
                status: status,
                isBurstDuplicate: isBurstDuplicate,
                contentHash: contentHash,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String assetId,
                Value<String> filePath = const Value.absent(),
                required String category,
                Value<String> ocrText = const Value.absent(),
                Value<String> ocrPreview = const Value.absent(),
                Value<Uint8List?> ocrCompressed = const Value.absent(),
                Value<int> fileSizeBytes = const Value.absent(),
                required DateTime capturedAt,
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<bool> isBurstDuplicate = const Value.absent(),
                Value<String> contentHash = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackedScreenshotsCompanion.insert(
                assetId: assetId,
                filePath: filePath,
                category: category,
                ocrText: ocrText,
                ocrPreview: ocrPreview,
                ocrCompressed: ocrCompressed,
                fileSizeBytes: fileSizeBytes,
                capturedAt: capturedAt,
                expiresAt: expiresAt,
                status: status,
                isBurstDuplicate: isBurstDuplicate,
                contentHash: contentHash,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TrackedScreenshotsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackedScreenshotsTable,
      TrackedScreenshot,
      $$TrackedScreenshotsTableFilterComposer,
      $$TrackedScreenshotsTableOrderingComposer,
      $$TrackedScreenshotsTableAnnotationComposer,
      $$TrackedScreenshotsTableCreateCompanionBuilder,
      $$TrackedScreenshotsTableUpdateCompanionBuilder,
      (
        TrackedScreenshot,
        BaseReferences<
          _$AppDatabase,
          $TrackedScreenshotsTable,
          TrackedScreenshot
        >,
      ),
      TrackedScreenshot,
      PrefetchHooks Function()
    >;
typedef $$CategoryRulesTableCreateCompanionBuilder =
    CategoryRulesCompanion Function({
      required String category,
      required int defaultTtlHours,
      Value<bool> autoKeep,
      Value<int> rowid,
    });
typedef $$CategoryRulesTableUpdateCompanionBuilder =
    CategoryRulesCompanion Function({
      Value<String> category,
      Value<int> defaultTtlHours,
      Value<bool> autoKeep,
      Value<int> rowid,
    });

class $$CategoryRulesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get defaultTtlHours => $composableBuilder(
    column: $table.defaultTtlHours,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoKeep => $composableBuilder(
    column: $table.autoKeep,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CategoryRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get defaultTtlHours => $composableBuilder(
    column: $table.defaultTtlHours,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoKeep => $composableBuilder(
    column: $table.autoKeep,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoryRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoryRulesTable> {
  $$CategoryRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get defaultTtlHours => $composableBuilder(
    column: $table.defaultTtlHours,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get autoKeep =>
      $composableBuilder(column: $table.autoKeep, builder: (column) => column);
}

class $$CategoryRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoryRulesTable,
          CategoryRule,
          $$CategoryRulesTableFilterComposer,
          $$CategoryRulesTableOrderingComposer,
          $$CategoryRulesTableAnnotationComposer,
          $$CategoryRulesTableCreateCompanionBuilder,
          $$CategoryRulesTableUpdateCompanionBuilder,
          (
            CategoryRule,
            BaseReferences<_$AppDatabase, $CategoryRulesTable, CategoryRule>,
          ),
          CategoryRule,
          PrefetchHooks Function()
        > {
  $$CategoryRulesTableTableManager(_$AppDatabase db, $CategoryRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoryRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoryRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoryRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> category = const Value.absent(),
                Value<int> defaultTtlHours = const Value.absent(),
                Value<bool> autoKeep = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion(
                category: category,
                defaultTtlHours: defaultTtlHours,
                autoKeep: autoKeep,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String category,
                required int defaultTtlHours,
                Value<bool> autoKeep = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoryRulesCompanion.insert(
                category: category,
                defaultTtlHours: defaultTtlHours,
                autoKeep: autoKeep,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CategoryRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoryRulesTable,
      CategoryRule,
      $$CategoryRulesTableFilterComposer,
      $$CategoryRulesTableOrderingComposer,
      $$CategoryRulesTableAnnotationComposer,
      $$CategoryRulesTableCreateCompanionBuilder,
      $$CategoryRulesTableUpdateCompanionBuilder,
      (
        CategoryRule,
        BaseReferences<_$AppDatabase, $CategoryRulesTable, CategoryRule>,
      ),
      CategoryRule,
      PrefetchHooks Function()
    >;
typedef $$AppPreferencesTableCreateCompanionBuilder =
    AppPreferencesCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppPreferencesTableUpdateCompanionBuilder =
    AppPreferencesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppPreferencesTableFilterComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableFilterComposer({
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

class $$AppPreferencesTableOrderingComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableOrderingComposer({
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

class $$AppPreferencesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppPreferencesTable> {
  $$AppPreferencesTableAnnotationComposer({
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

class $$AppPreferencesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppPreferencesTable,
          AppPreference,
          $$AppPreferencesTableFilterComposer,
          $$AppPreferencesTableOrderingComposer,
          $$AppPreferencesTableAnnotationComposer,
          $$AppPreferencesTableCreateCompanionBuilder,
          $$AppPreferencesTableUpdateCompanionBuilder,
          (
            AppPreference,
            BaseReferences<_$AppDatabase, $AppPreferencesTable, AppPreference>,
          ),
          AppPreference,
          PrefetchHooks Function()
        > {
  $$AppPreferencesTableTableManager(
    _$AppDatabase db,
    $AppPreferencesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppPreferencesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppPreferencesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppPreferencesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) =>
                  AppPreferencesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppPreferencesCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppPreferencesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppPreferencesTable,
      AppPreference,
      $$AppPreferencesTableFilterComposer,
      $$AppPreferencesTableOrderingComposer,
      $$AppPreferencesTableAnnotationComposer,
      $$AppPreferencesTableCreateCompanionBuilder,
      $$AppPreferencesTableUpdateCompanionBuilder,
      (
        AppPreference,
        BaseReferences<_$AppDatabase, $AppPreferencesTable, AppPreference>,
      ),
      AppPreference,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$TrackedScreenshotsTableTableManager get trackedScreenshots =>
      $$TrackedScreenshotsTableTableManager(_db, _db.trackedScreenshots);
  $$CategoryRulesTableTableManager get categoryRules =>
      $$CategoryRulesTableTableManager(_db, _db.categoryRules);
  $$AppPreferencesTableTableManager get appPreferences =>
      $$AppPreferencesTableTableManager(_db, _db.appPreferences);
}
