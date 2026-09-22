import 'package:flutter/foundation.dart';
import 'package:paper_cup_telephone/db/database_helper.dart';
import 'package:paper_cup_telephone/src/rust/api/p2p/node.dart';
import 'package:paper_cup_telephone/utils/save_location.dart';

import 'models/file_record.dart';
import 'models/selected_item.dart';

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  late final P2PNode node;

  /// 解析平台下载目录并启动 p2p 节点。main() 中在 runApp 前 await 一次。
  Future<void> init() async {
    final downloadDir = await resolveDefaultDownloadDirectory();
    node = P2PNode.start(downloadDir: downloadDir);
    refreshConnectedPeers();
  }

  final List<SelectedItem> selectedItems = [];

  /// 传输中的文件进度（fileId → 最新进度，UI 只读展示）。
  final Map<String, TransferProgress> transferProgress = {};
  final Set<String> _completedTransfers = {};

  List<String> _connectedPeers = [];
  List<String> get connectedPeers => _connectedPeers;

  Future<void> refreshConnectedPeers() async {
    try {
      final peers = await node.connectedPeers();
      if (!_listEquals(_connectedPeers, peers)) {
        _connectedPeers = peers;
        notifyListeners();
      }
    } catch (_) {
      // 节点未就绪，忽略
    }
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void addSelectedItem(SelectedItem item) {
    selectedItems.add(item);
    notifyListeners();
  }

  void addSelectedItems(List<SelectedItem> items) {
    selectedItems.addAll(items);
    notifyListeners();
  }

  void removeSelectedItem(SelectedItem item) {
    selectedItems.remove(item);
    notifyListeners();
  }

  void clearSelectedItems() {
    selectedItems.clear();
    notifyListeners();
  }

  String _boundAddr = '';
  String get boundAddr => _boundAddr;

  void setBound(String addr) {
    _boundAddr = addr;
    notifyListeners();
  }

  /// 持续读取 Rust 侧回传的连接事件，打印到 Flutter 日志。
  void startEventLogging() {
    _pollEvents();
  }

  Future<void> _pollEvents() async {
    while (true) {
      final event = await node.nextEvent();
      if (event == null) {
        await Future.delayed(const Duration(milliseconds: 100));
        continue;
      }
      debugPrint('[p2p] $event');
    }
  }

  /// 持续读取 Rust 侧回传的文件传输完成事件，保存到数据库。
  void startFileEventLogging() {
    _pollFileEvents();
  }

  Future<void> _pollFileEvents() async {
    while (true) {
      final event = await node.nextFileEvent();
      if (event == null) {
        await Future.delayed(const Duration(milliseconds: 100));
        continue;
      }
      // 完成：从进度展示中移除，并防止迟到的进度事件重新插回
      _completedTransfers.add(event.fileId);
      transferProgress.remove(event.fileId);
      notifyListeners();

      final record = FileRecord(
        fileId: event.fileId,
        fileName: event.fileName,
        size: event.size.toInt(),
        peer: event.peer,
        direction: event.direction == TransferDirection.send
            ? FileDirection.send
            : FileDirection.receive,
        timestamp: event.timestamp.toInt(),
        localPath: event.localPath,
      );
      try {
        await DatabaseHelper.instance.insertFileRecord(record);
        debugPrint(
          '[p2p-file] ${record.direction.dbValue}: ${record.fileName} '
          '(${record.size} B) peer=${record.peer} path=${record.localPath}',
        );
      } catch (e) {
        debugPrint('[p2p-file] insert failed: $e');
      }
    }
  }

  /// 持续读取 Rust 侧节流上报的传输进度，供 UI 展示（不落库）。
  void startTransferProgressLogging() {
    _pollTransferProgress();
  }

  Future<void> _pollTransferProgress() async {
    while (true) {
      final p = await node.nextTransferProgress();
      if (p == null) {
        await Future.delayed(const Duration(milliseconds: 100));
        continue;
      }
      if (_completedTransfers.contains(p.fileId)) continue;
      transferProgress[p.fileId] = p;
      notifyListeners();
    }
  }

  /// 持续消费 Rust 的待落盘文件请求，自动决定保存目标并回填
  /// （默认下载目录，或安卓 SAF 目录下的新建文档 fd）。
  void startPendingFileLogging() {
    _pollPendingFiles();
  }

  Future<void> _pollPendingFiles() async {
    while (true) {
      final req = await node.nextPendingFile();
      if (req == null) {
        await Future.delayed(const Duration(milliseconds: 100));
        continue;
      }
      try {
        final target = await prepareSaveTarget(req.fileName);
        await node.respondFileTarget(fileId: req.fileId, target: target);
      } catch (e) {
        debugPrint('[p2p-file] prepare/respond save target failed: $e');
        try {
          await node.respondFileTarget(
            fileId: req.fileId,
            target: const SaveTarget.fail(),
          );
        } catch (_) {
          // 目标可能已超时清理，忽略
        }
      }
    }
  }
}
