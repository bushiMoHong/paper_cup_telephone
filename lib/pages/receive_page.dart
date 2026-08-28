import 'dart:async';

import 'package:flutter/material.dart';
import 'package:paper_cup_telephone/app_state.dart';
import 'package:paper_cup_telephone/db/database_helper.dart';
import 'package:paper_cup_telephone/src/rust/api/p2p/model/message.dart';
import 'package:paper_cup_telephone/utils/multiaddr.dart';

class ReceivePage extends StatefulWidget {
  const ReceivePage({super.key});

  @override
  State<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<ReceivePage> {
  final List<Message> _messages = [];
  List<String> _peers = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startReceiving();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refreshPeers());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startReceiving() async {
    final node = AppState.instance.node;
    while (mounted) {
      final req = await node.nextMessage();
      if (!mounted || req == null) return;

      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final from = await _currentPeerId();
      final msg = Message(
        from: from,
        to: 'local',
        timestamp: now,
        kind: MessageKind.text(content: req.message),
      );
      await DatabaseHelper.instance.insertMessageRecord(msg);
      if (mounted) setState(() => _messages.add(msg));
    }
  }

  Future<String> _currentPeerId() async {
    try {
      final peers = await AppState.instance.node.connectedPeers();
      return peers.isNotEmpty ? peers.first : '未知对端';
    } catch (_) {
      return '未知对端';
    }
  }

  Future<void> _refreshPeers() async {
    try {
      final peers = await AppState.instance.node.connectedPeers();
      if (mounted) setState(() => _peers = peers);
    } catch (_) {
      // 节点尚未就绪或已停止，忽略
    }
  }

  Future<void> _toggleListening() async {
    final bound = AppState.instance.boundAddr;
    final node = AppState.instance.node;
    try {
      if (bound.isEmpty) {
        await node.startListening(addrs: listenMultiaddrs());
        AppState.instance.setBound('所有本机 IPv6 地址');
        _toast('已开始监听所有本机 IPv6 地址');
      } else {
        await node.stopListening(addrs: listenMultiaddrs());
        AppState.instance.setBound('');
        _toast('已停止监听');
      }
    } catch (e) {
      _toast('操作失败: $e');
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _kindText(MessageKind kind) => kind.when(
        text: (content) => content,
        fileBlock: (fileId, blockIndex, totalBlocks, _) =>
            '文件块 $fileId ($blockIndex/$totalBlocks)',
        ack: (msgId) => 'ACK: $msgId',
        fileReceived: (_, fileName, _) => '收到文件: $fileName',
      );

  String _time(int ts) {
    final t = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final s = t.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _shortPeerId(String peerId) {
    return peerId.length > 14 ? '${peerId.substring(0, 14)}…' : peerId;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('接收')),
      body: Column(
        children: [
          _buildBindBar(),
          _buildPeersBar(),
          const Divider(height: 1),
          Expanded(
            child: _messages.isEmpty
                ? const Center(child: Text('暂无消息'))
                : ListView.builder(
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[i];
                      return ListTile(
                        leading: const Icon(Icons.mail_outline),
                        title: Text(_kindText(m.kind)),
                        subtitle: Text(m.from),
                        trailing: Text(_time(m.timestamp)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBindBar() {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final bound = AppState.instance.boundAddr;
        return InkWell(
          onTap: _toggleListening,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            color: scheme.surface,
            child: Row(
              children: [
                const Icon(Icons.link),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    bound.isEmpty ? '点击开始监听' : '已监听: $bound',
                    style: bound.isEmpty
                        ? TextStyle(color: scheme.outline)
                        : const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPeersBar() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: scheme.surfaceContainerHighest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '已连接对端 (${_peers.length})',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          if (_peers.isEmpty)
            Text('未连接', style: TextStyle(color: scheme.outline))
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final p in _peers)
                  Chip(
                    label: Text(_shortPeerId(p)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
