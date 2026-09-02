import 'dart:async';
import 'package:flutter/material.dart';
import 'package:paper_cup_telephone/app_state.dart';
import 'package:paper_cup_telephone/db/database_helper.dart';
import 'package:paper_cup_telephone/models/message_record.dart';
import 'package:paper_cup_telephone/pages/history_page.dart';
import 'package:paper_cup_telephone/src/rust/api/p2p/node.dart';
import 'package:paper_cup_telephone/utils/multiaddr.dart';
import '../widgets/transfer_progress_tile.dart';

class ReceivePage extends StatefulWidget {
  const ReceivePage({super.key});

  @override
  State<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<ReceivePage> {
  final List<MessageRecord> _messages = [];

  @override
  void initState() {
    super.initState();
    _startReceiving();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _startReceiving() async {
    final node = AppState.instance.node;
    while (mounted) {
      final req = await node.nextMessage();
      if (!mounted || req == null) return;

      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final from = await _currentPeerId();
      final msg = MessageRecord(
        from: from,
        to: 'local',
        timestamp: now,
        content: req.message,
      );
      await DatabaseHelper.instance.insertMessage(msg);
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

  /// 跳转到历史记录页。
  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HistoryPage()),
    );
  }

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
      appBar: AppBar(
        title: const Text('接收'),
        actions: [
          IconButton(
            onPressed: _openHistory,
            icon: const Icon(Icons.history),
            tooltip: '历史记录',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildBindBar(),
          _buildPeersBar(),
          ListenableBuilder(
            listenable: AppState.instance,
            builder: (context, _) {
              final items = AppState.instance.transferProgress.values
                  .where((p) => p.direction == TransferDirection.receive)
                  .toList();
              if (items.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    for (final p in items) TransferProgressTile(progress: p),
                  ],
                ),
              );
            },
          ),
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
                  title: Text(m.content),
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
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final peers = AppState.instance.connectedPeers;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: scheme.surfaceContainerHighest,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '已连接对端 (${peers.length})',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              if (peers.isEmpty)
                Text('未连接', style: TextStyle(color: scheme.outline))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final p in peers)
                      Chip(
                        label: Text(_shortPeerId(p)),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}