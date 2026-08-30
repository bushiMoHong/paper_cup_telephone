import 'package:flutter/foundation.dart';
import 'package:paper_cup_telephone/src/rust/api/p2p/node.dart';

import 'models/selected_item.dart';

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  final List<SelectedItem> selectedItems = [];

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

  final P2PNode node = P2PNode.start();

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
}
