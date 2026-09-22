import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:paper_cup_telephone/db/database_helper.dart';
import 'package:paper_cup_telephone/src/rust/api/p2p/node.dart';

/// 复用现有 ohos 插件注册的 channel 名。
const MethodChannel _downloadChannel = MethodChannel(
  'samples.flutter.dev/downloadplugin',
);

/// ohos 的每应用 Download 目录（与 bundleName 对应，保持不变）。
const String _ohosDownloadDir =
    '/storage/Users/currentUser/Download/com.bushimohong.paper_cup_telephone';

/// 安卓 channel 拿不到目录时的兜底。
const String _androidFallbackDir = '/storage/emulated/0/Download';

String? _cachedDefaultDir;

/// 平台默认下载目录，解析一次后缓存。
/// 不在本函数创建目录——Rust 落盘时由 create_dir_all 负责。
Future<String> resolveDefaultDownloadDirectory() async =>
    _cachedDefaultDir ??= await _resolveDefaultDir();

Future<String> _resolveDefaultDir() async {
  switch (Platform.operatingSystem) {
    case 'ohos':
      return _ohosDownloadDir;
    case 'android':
    case 'macos':
      try {
        final path = await _downloadChannel.invokeMethod<String>(
          'getDownloadsDirectory',
        );
        if (path != null && path.isNotEmpty) return path;
      } on MissingPluginException {
        // 平台侧未注册 handler，走兜底。
      } on PlatformException {
        // handler 返回错误，走兜底。
      }
      if (Platform.operatingSystem == 'android') return _androidFallbackDir;
      return _desktopDownloadsDir();
    default:
      return _desktopDownloadsDir();
  }
}

String _desktopDownloadsDir() {
  // Windows 的 shell 不一定导出 HOME，USERPROFILE 才是权威值。
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '';
  return home.isEmpty ? '' : '$home/Downloads';
}

/// 是否支持 SAF 自选保存目录（目前仅安卓）。
bool get supportsCustomSaveDir => Platform.operatingSystem == 'android';

/// 自定义保存目录（content:// tree URI）变化通知，供设置页展示。
final ValueNotifier<String?> saveLocationNotifier = ValueNotifier<String?>(
  null,
);

const _kSaveLocationUri = 'save_location_uri';

/// 启动时从数据库恢复自定义保存目录。
Future<void> initSaveLocation() async {
  final uri = await DatabaseHelper.instance.getSetting(_kSaveLocationUri);
  if (uri != null && uri.isNotEmpty) {
    saveLocationNotifier.value = uri;
  }
}

/// 当前自定义保存目录的 tree URI，未设置时为 null。
String? get customSaveDirUri => saveLocationNotifier.value;

/// 打开系统目录选择器（仅安卓），成功后持久化。
Future<void> pickSaveDirectory() async {
  final result = await _downloadChannel.invokeMethod<Map<Object?, Object?>>(
    'pickDirectory',
  );
  final uri = result?['uri'] as String?;
  if (uri == null || uri.isEmpty) {
    throw PlatformException(code: 'CANCELLED', message: '未选择目录');
  }
  await DatabaseHelper.instance.setSetting(_kSaveLocationUri, uri);
  saveLocationNotifier.value = uri;
}

/// 恢复默认下载目录。
Future<void> resetSaveLocation() async {
  await DatabaseHelper.instance.deleteSetting(_kSaveLocationUri);
  saveLocationNotifier.value = null;
}

/// 为待接收文件准备落盘目标：
/// 无自定义目录 → SaveTarget.default_()（Rust 用默认下载目录 + 原文件名）；
/// 有自定义目录 → SAF 创建文档，返回 fd。
Future<SaveTarget> prepareSaveTarget(String fileName) async {
  final treeUri = customSaveDirUri;
  if (treeUri == null) return const SaveTarget.default_();

  final safeName = _sanitizeFileName(fileName);
  final created = await _downloadChannel.invokeMethod<Map<Object?, Object?>>(
    'createFile',
    {
      'treeUri': treeUri,
      'fileName': safeName,
      'mimeType': _mimeForName(safeName),
    },
  );
  final fd = created?['fd'] as int?;
  final uri = created?['uri'] as String?;
  if (fd == null) {
    throw PlatformException(code: 'CREATE_FAILED', message: 'SAF 创建文档失败');
  }
  return SaveTarget.fd(fd: fd, displayPath: uri ?? '');
}

/// 对端提供的文件名不可信：只取 basename，去掉控制字符；结果为空时用占位名。
String _sanitizeFileName(String fileName) {
  var name = fileName.replaceAll(RegExp(r'[\\/]'), '_');
  name = name.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '');
  name = name.trim();
  if (name.isEmpty || name == '.' || name == '..') {
    name = 'unnamed';
  }
  return name;
}

/// 常见扩展名 → MIME，兜底 application/octet-stream。
String _mimeForName(String fileName) {
  final ext = fileName.contains('.')
      ? fileName.substring(fileName.lastIndexOf('.') + 1).toLowerCase()
      : '';
  return _mimeByExtension[ext] ?? 'application/octet-stream';
}

const Map<String, String> _mimeByExtension = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'svg': 'image/svg+xml',
  'mp4': 'video/mp4',
  'mkv': 'video/x-matroska',
  'mov': 'video/quicktime',
  'webm': 'video/webm',
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'flac': 'audio/flac',
  'aac': 'audio/aac',
  'pdf': 'application/pdf',
  'txt': 'text/plain',
  'md': 'text/markdown',
  'csv': 'text/csv',
  'json': 'application/json',
  'xml': 'application/xml',
  'zip': 'application/zip',
  'apk': 'application/vnd.android.package-archive',
  'doc': 'application/msword',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx':
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
};
