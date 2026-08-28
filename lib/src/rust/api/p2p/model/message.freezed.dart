// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'message.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
  'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models',
);

/// @nodoc
mixin _$MessageKind {
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String content) text,
    required TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )
    fileBlock,
    required TResult Function(String msgId) ack,
    required TResult Function(String fileId, String fileName, String localPath)
    fileReceived,
  }) => throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String content)? text,
    TResult? Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult? Function(String msgId)? ack,
    TResult? Function(String fileId, String fileName, String localPath)?
    fileReceived,
  }) => throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String content)? text,
    TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult Function(String msgId)? ack,
    TResult Function(String fileId, String fileName, String localPath)?
    fileReceived,
    required TResult orElse(),
  }) => throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(MessageKind_Text value) text,
    required TResult Function(MessageKind_FileBlock value) fileBlock,
    required TResult Function(MessageKind_Ack value) ack,
    required TResult Function(MessageKind_FileReceived value) fileReceived,
  }) => throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(MessageKind_Text value)? text,
    TResult? Function(MessageKind_FileBlock value)? fileBlock,
    TResult? Function(MessageKind_Ack value)? ack,
    TResult? Function(MessageKind_FileReceived value)? fileReceived,
  }) => throw _privateConstructorUsedError;
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(MessageKind_Text value)? text,
    TResult Function(MessageKind_FileBlock value)? fileBlock,
    TResult Function(MessageKind_Ack value)? ack,
    TResult Function(MessageKind_FileReceived value)? fileReceived,
    required TResult orElse(),
  }) => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $MessageKindCopyWith<$Res> {
  factory $MessageKindCopyWith(
    MessageKind value,
    $Res Function(MessageKind) then,
  ) = _$MessageKindCopyWithImpl<$Res, MessageKind>;
}

/// @nodoc
class _$MessageKindCopyWithImpl<$Res, $Val extends MessageKind>
    implements $MessageKindCopyWith<$Res> {
  _$MessageKindCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
}

/// @nodoc
abstract class _$$MessageKind_TextImplCopyWith<$Res> {
  factory _$$MessageKind_TextImplCopyWith(
    _$MessageKind_TextImpl value,
    $Res Function(_$MessageKind_TextImpl) then,
  ) = __$$MessageKind_TextImplCopyWithImpl<$Res>;
  @useResult
  $Res call({String content});
}

/// @nodoc
class __$$MessageKind_TextImplCopyWithImpl<$Res>
    extends _$MessageKindCopyWithImpl<$Res, _$MessageKind_TextImpl>
    implements _$$MessageKind_TextImplCopyWith<$Res> {
  __$$MessageKind_TextImplCopyWithImpl(
    _$MessageKind_TextImpl _value,
    $Res Function(_$MessageKind_TextImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? content = null}) {
    return _then(
      _$MessageKind_TextImpl(
        content: null == content
            ? _value.content
            : content // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc

class _$MessageKind_TextImpl extends MessageKind_Text {
  const _$MessageKind_TextImpl({required this.content}) : super._();

  @override
  final String content;

  @override
  String toString() {
    return 'MessageKind.text(content: $content)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$MessageKind_TextImpl &&
            (identical(other.content, content) || other.content == content));
  }

  @override
  int get hashCode => Object.hash(runtimeType, content);

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$MessageKind_TextImplCopyWith<_$MessageKind_TextImpl> get copyWith =>
      __$$MessageKind_TextImplCopyWithImpl<_$MessageKind_TextImpl>(
        this,
        _$identity,
      );

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String content) text,
    required TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )
    fileBlock,
    required TResult Function(String msgId) ack,
    required TResult Function(String fileId, String fileName, String localPath)
    fileReceived,
  }) {
    return text(content);
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String content)? text,
    TResult? Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult? Function(String msgId)? ack,
    TResult? Function(String fileId, String fileName, String localPath)?
    fileReceived,
  }) {
    return text?.call(content);
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String content)? text,
    TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult Function(String msgId)? ack,
    TResult Function(String fileId, String fileName, String localPath)?
    fileReceived,
    required TResult orElse(),
  }) {
    if (text != null) {
      return text(content);
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(MessageKind_Text value) text,
    required TResult Function(MessageKind_FileBlock value) fileBlock,
    required TResult Function(MessageKind_Ack value) ack,
    required TResult Function(MessageKind_FileReceived value) fileReceived,
  }) {
    return text(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(MessageKind_Text value)? text,
    TResult? Function(MessageKind_FileBlock value)? fileBlock,
    TResult? Function(MessageKind_Ack value)? ack,
    TResult? Function(MessageKind_FileReceived value)? fileReceived,
  }) {
    return text?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(MessageKind_Text value)? text,
    TResult Function(MessageKind_FileBlock value)? fileBlock,
    TResult Function(MessageKind_Ack value)? ack,
    TResult Function(MessageKind_FileReceived value)? fileReceived,
    required TResult orElse(),
  }) {
    if (text != null) {
      return text(this);
    }
    return orElse();
  }
}

abstract class MessageKind_Text extends MessageKind {
  const factory MessageKind_Text({required final String content}) =
      _$MessageKind_TextImpl;
  const MessageKind_Text._() : super._();

  String get content;

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$MessageKind_TextImplCopyWith<_$MessageKind_TextImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class _$$MessageKind_FileBlockImplCopyWith<$Res> {
  factory _$$MessageKind_FileBlockImplCopyWith(
    _$MessageKind_FileBlockImpl value,
    $Res Function(_$MessageKind_FileBlockImpl) then,
  ) = __$$MessageKind_FileBlockImplCopyWithImpl<$Res>;
  @useResult
  $Res call({String fileId, int blockIndex, int totalBlocks, Uint8List data});
}

/// @nodoc
class __$$MessageKind_FileBlockImplCopyWithImpl<$Res>
    extends _$MessageKindCopyWithImpl<$Res, _$MessageKind_FileBlockImpl>
    implements _$$MessageKind_FileBlockImplCopyWith<$Res> {
  __$$MessageKind_FileBlockImplCopyWithImpl(
    _$MessageKind_FileBlockImpl _value,
    $Res Function(_$MessageKind_FileBlockImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? fileId = null,
    Object? blockIndex = null,
    Object? totalBlocks = null,
    Object? data = null,
  }) {
    return _then(
      _$MessageKind_FileBlockImpl(
        fileId: null == fileId
            ? _value.fileId
            : fileId // ignore: cast_nullable_to_non_nullable
                  as String,
        blockIndex: null == blockIndex
            ? _value.blockIndex
            : blockIndex // ignore: cast_nullable_to_non_nullable
                  as int,
        totalBlocks: null == totalBlocks
            ? _value.totalBlocks
            : totalBlocks // ignore: cast_nullable_to_non_nullable
                  as int,
        data: null == data
            ? _value.data
            : data // ignore: cast_nullable_to_non_nullable
                  as Uint8List,
      ),
    );
  }
}

/// @nodoc

class _$MessageKind_FileBlockImpl extends MessageKind_FileBlock {
  const _$MessageKind_FileBlockImpl({
    required this.fileId,
    required this.blockIndex,
    required this.totalBlocks,
    required this.data,
  }) : super._();

  @override
  final String fileId;
  @override
  final int blockIndex;
  @override
  final int totalBlocks;
  @override
  final Uint8List data;

  @override
  String toString() {
    return 'MessageKind.fileBlock(fileId: $fileId, blockIndex: $blockIndex, totalBlocks: $totalBlocks, data: $data)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$MessageKind_FileBlockImpl &&
            (identical(other.fileId, fileId) || other.fileId == fileId) &&
            (identical(other.blockIndex, blockIndex) ||
                other.blockIndex == blockIndex) &&
            (identical(other.totalBlocks, totalBlocks) ||
                other.totalBlocks == totalBlocks) &&
            const DeepCollectionEquality().equals(other.data, data));
  }

  @override
  int get hashCode => Object.hash(
    runtimeType,
    fileId,
    blockIndex,
    totalBlocks,
    const DeepCollectionEquality().hash(data),
  );

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$MessageKind_FileBlockImplCopyWith<_$MessageKind_FileBlockImpl>
  get copyWith =>
      __$$MessageKind_FileBlockImplCopyWithImpl<_$MessageKind_FileBlockImpl>(
        this,
        _$identity,
      );

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String content) text,
    required TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )
    fileBlock,
    required TResult Function(String msgId) ack,
    required TResult Function(String fileId, String fileName, String localPath)
    fileReceived,
  }) {
    return fileBlock(fileId, blockIndex, totalBlocks, data);
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String content)? text,
    TResult? Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult? Function(String msgId)? ack,
    TResult? Function(String fileId, String fileName, String localPath)?
    fileReceived,
  }) {
    return fileBlock?.call(fileId, blockIndex, totalBlocks, data);
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String content)? text,
    TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult Function(String msgId)? ack,
    TResult Function(String fileId, String fileName, String localPath)?
    fileReceived,
    required TResult orElse(),
  }) {
    if (fileBlock != null) {
      return fileBlock(fileId, blockIndex, totalBlocks, data);
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(MessageKind_Text value) text,
    required TResult Function(MessageKind_FileBlock value) fileBlock,
    required TResult Function(MessageKind_Ack value) ack,
    required TResult Function(MessageKind_FileReceived value) fileReceived,
  }) {
    return fileBlock(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(MessageKind_Text value)? text,
    TResult? Function(MessageKind_FileBlock value)? fileBlock,
    TResult? Function(MessageKind_Ack value)? ack,
    TResult? Function(MessageKind_FileReceived value)? fileReceived,
  }) {
    return fileBlock?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(MessageKind_Text value)? text,
    TResult Function(MessageKind_FileBlock value)? fileBlock,
    TResult Function(MessageKind_Ack value)? ack,
    TResult Function(MessageKind_FileReceived value)? fileReceived,
    required TResult orElse(),
  }) {
    if (fileBlock != null) {
      return fileBlock(this);
    }
    return orElse();
  }
}

abstract class MessageKind_FileBlock extends MessageKind {
  const factory MessageKind_FileBlock({
    required final String fileId,
    required final int blockIndex,
    required final int totalBlocks,
    required final Uint8List data,
  }) = _$MessageKind_FileBlockImpl;
  const MessageKind_FileBlock._() : super._();

  String get fileId;
  int get blockIndex;
  int get totalBlocks;
  Uint8List get data;

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$MessageKind_FileBlockImplCopyWith<_$MessageKind_FileBlockImpl>
  get copyWith => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class _$$MessageKind_AckImplCopyWith<$Res> {
  factory _$$MessageKind_AckImplCopyWith(
    _$MessageKind_AckImpl value,
    $Res Function(_$MessageKind_AckImpl) then,
  ) = __$$MessageKind_AckImplCopyWithImpl<$Res>;
  @useResult
  $Res call({String msgId});
}

/// @nodoc
class __$$MessageKind_AckImplCopyWithImpl<$Res>
    extends _$MessageKindCopyWithImpl<$Res, _$MessageKind_AckImpl>
    implements _$$MessageKind_AckImplCopyWith<$Res> {
  __$$MessageKind_AckImplCopyWithImpl(
    _$MessageKind_AckImpl _value,
    $Res Function(_$MessageKind_AckImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? msgId = null}) {
    return _then(
      _$MessageKind_AckImpl(
        msgId: null == msgId
            ? _value.msgId
            : msgId // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc

class _$MessageKind_AckImpl extends MessageKind_Ack {
  const _$MessageKind_AckImpl({required this.msgId}) : super._();

  @override
  final String msgId;

  @override
  String toString() {
    return 'MessageKind.ack(msgId: $msgId)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$MessageKind_AckImpl &&
            (identical(other.msgId, msgId) || other.msgId == msgId));
  }

  @override
  int get hashCode => Object.hash(runtimeType, msgId);

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$MessageKind_AckImplCopyWith<_$MessageKind_AckImpl> get copyWith =>
      __$$MessageKind_AckImplCopyWithImpl<_$MessageKind_AckImpl>(
        this,
        _$identity,
      );

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String content) text,
    required TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )
    fileBlock,
    required TResult Function(String msgId) ack,
    required TResult Function(String fileId, String fileName, String localPath)
    fileReceived,
  }) {
    return ack(msgId);
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String content)? text,
    TResult? Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult? Function(String msgId)? ack,
    TResult? Function(String fileId, String fileName, String localPath)?
    fileReceived,
  }) {
    return ack?.call(msgId);
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String content)? text,
    TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult Function(String msgId)? ack,
    TResult Function(String fileId, String fileName, String localPath)?
    fileReceived,
    required TResult orElse(),
  }) {
    if (ack != null) {
      return ack(msgId);
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(MessageKind_Text value) text,
    required TResult Function(MessageKind_FileBlock value) fileBlock,
    required TResult Function(MessageKind_Ack value) ack,
    required TResult Function(MessageKind_FileReceived value) fileReceived,
  }) {
    return ack(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(MessageKind_Text value)? text,
    TResult? Function(MessageKind_FileBlock value)? fileBlock,
    TResult? Function(MessageKind_Ack value)? ack,
    TResult? Function(MessageKind_FileReceived value)? fileReceived,
  }) {
    return ack?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(MessageKind_Text value)? text,
    TResult Function(MessageKind_FileBlock value)? fileBlock,
    TResult Function(MessageKind_Ack value)? ack,
    TResult Function(MessageKind_FileReceived value)? fileReceived,
    required TResult orElse(),
  }) {
    if (ack != null) {
      return ack(this);
    }
    return orElse();
  }
}

abstract class MessageKind_Ack extends MessageKind {
  const factory MessageKind_Ack({required final String msgId}) =
      _$MessageKind_AckImpl;
  const MessageKind_Ack._() : super._();

  String get msgId;

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$MessageKind_AckImplCopyWith<_$MessageKind_AckImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class _$$MessageKind_FileReceivedImplCopyWith<$Res> {
  factory _$$MessageKind_FileReceivedImplCopyWith(
    _$MessageKind_FileReceivedImpl value,
    $Res Function(_$MessageKind_FileReceivedImpl) then,
  ) = __$$MessageKind_FileReceivedImplCopyWithImpl<$Res>;
  @useResult
  $Res call({String fileId, String fileName, String localPath});
}

/// @nodoc
class __$$MessageKind_FileReceivedImplCopyWithImpl<$Res>
    extends _$MessageKindCopyWithImpl<$Res, _$MessageKind_FileReceivedImpl>
    implements _$$MessageKind_FileReceivedImplCopyWith<$Res> {
  __$$MessageKind_FileReceivedImplCopyWithImpl(
    _$MessageKind_FileReceivedImpl _value,
    $Res Function(_$MessageKind_FileReceivedImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? fileId = null,
    Object? fileName = null,
    Object? localPath = null,
  }) {
    return _then(
      _$MessageKind_FileReceivedImpl(
        fileId: null == fileId
            ? _value.fileId
            : fileId // ignore: cast_nullable_to_non_nullable
                  as String,
        fileName: null == fileName
            ? _value.fileName
            : fileName // ignore: cast_nullable_to_non_nullable
                  as String,
        localPath: null == localPath
            ? _value.localPath
            : localPath // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc

class _$MessageKind_FileReceivedImpl extends MessageKind_FileReceived {
  const _$MessageKind_FileReceivedImpl({
    required this.fileId,
    required this.fileName,
    required this.localPath,
  }) : super._();

  @override
  final String fileId;
  @override
  final String fileName;
  @override
  final String localPath;

  @override
  String toString() {
    return 'MessageKind.fileReceived(fileId: $fileId, fileName: $fileName, localPath: $localPath)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$MessageKind_FileReceivedImpl &&
            (identical(other.fileId, fileId) || other.fileId == fileId) &&
            (identical(other.fileName, fileName) ||
                other.fileName == fileName) &&
            (identical(other.localPath, localPath) ||
                other.localPath == localPath));
  }

  @override
  int get hashCode => Object.hash(runtimeType, fileId, fileName, localPath);

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$MessageKind_FileReceivedImplCopyWith<_$MessageKind_FileReceivedImpl>
  get copyWith =>
      __$$MessageKind_FileReceivedImplCopyWithImpl<
        _$MessageKind_FileReceivedImpl
      >(this, _$identity);

  @override
  @optionalTypeArgs
  TResult when<TResult extends Object?>({
    required TResult Function(String content) text,
    required TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )
    fileBlock,
    required TResult Function(String msgId) ack,
    required TResult Function(String fileId, String fileName, String localPath)
    fileReceived,
  }) {
    return fileReceived(fileId, fileName, localPath);
  }

  @override
  @optionalTypeArgs
  TResult? whenOrNull<TResult extends Object?>({
    TResult? Function(String content)? text,
    TResult? Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult? Function(String msgId)? ack,
    TResult? Function(String fileId, String fileName, String localPath)?
    fileReceived,
  }) {
    return fileReceived?.call(fileId, fileName, localPath);
  }

  @override
  @optionalTypeArgs
  TResult maybeWhen<TResult extends Object?>({
    TResult Function(String content)? text,
    TResult Function(
      String fileId,
      int blockIndex,
      int totalBlocks,
      Uint8List data,
    )?
    fileBlock,
    TResult Function(String msgId)? ack,
    TResult Function(String fileId, String fileName, String localPath)?
    fileReceived,
    required TResult orElse(),
  }) {
    if (fileReceived != null) {
      return fileReceived(fileId, fileName, localPath);
    }
    return orElse();
  }

  @override
  @optionalTypeArgs
  TResult map<TResult extends Object?>({
    required TResult Function(MessageKind_Text value) text,
    required TResult Function(MessageKind_FileBlock value) fileBlock,
    required TResult Function(MessageKind_Ack value) ack,
    required TResult Function(MessageKind_FileReceived value) fileReceived,
  }) {
    return fileReceived(this);
  }

  @override
  @optionalTypeArgs
  TResult? mapOrNull<TResult extends Object?>({
    TResult? Function(MessageKind_Text value)? text,
    TResult? Function(MessageKind_FileBlock value)? fileBlock,
    TResult? Function(MessageKind_Ack value)? ack,
    TResult? Function(MessageKind_FileReceived value)? fileReceived,
  }) {
    return fileReceived?.call(this);
  }

  @override
  @optionalTypeArgs
  TResult maybeMap<TResult extends Object?>({
    TResult Function(MessageKind_Text value)? text,
    TResult Function(MessageKind_FileBlock value)? fileBlock,
    TResult Function(MessageKind_Ack value)? ack,
    TResult Function(MessageKind_FileReceived value)? fileReceived,
    required TResult orElse(),
  }) {
    if (fileReceived != null) {
      return fileReceived(this);
    }
    return orElse();
  }
}

abstract class MessageKind_FileReceived extends MessageKind {
  const factory MessageKind_FileReceived({
    required final String fileId,
    required final String fileName,
    required final String localPath,
  }) = _$MessageKind_FileReceivedImpl;
  const MessageKind_FileReceived._() : super._();

  String get fileId;
  String get fileName;
  String get localPath;

  /// Create a copy of MessageKind
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$MessageKind_FileReceivedImplCopyWith<_$MessageKind_FileReceivedImpl>
  get copyWith => throw _privateConstructorUsedError;
}
