import 'package:flutter/material.dart';
import 'package:paper_cup_telephone/app_state.dart';
import 'package:paper_cup_telephone/db/database_helper.dart';
import 'package:paper_cup_telephone/src/rust/api/p2p/model/message.dart';
import 'package:paper_cup_telephone/utils/multiaddr.dart';

enum _TargetMode { ip, peerId }

class SendPage extends StatefulWidget {
  const SendPage({super.key});

  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> {
  final _targetCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  _TargetMode _mode = _TargetMode.ip;
  List<String> _peers = [];
  String? _selectedPeer;

  @override
  void initState() {
    super.initState();
    _refreshPeers();
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshPeers() async {
    try {
      final peers = await AppState.instance.node.connectedPeers();
      if (!mounted) return;
      setState(() {
        _peers = peers;
        if (_selectedPeer != null && !peers.contains(_selectedPeer)) {
          _selectedPeer = null;
        }
      });
    } catch (_) {
      // 节点尚未就绪，忽略
    }
  }

  Future<void> _send() async {
    final content = _contentCtrl.text.trim();
    if (content.isEmpty) {
      _toast('请填写消息内容');
      return;
    }

    final node = AppState.instance.node;
    try {
      final String peer;
      if (_mode == _TargetMode.ip) {
        final target = _targetCtrl.text.trim();
        if (target.isEmpty) {
          _toast('请填写目标 IPv6 地址');
          return;
        }
        await node.dial(addr: buildMultiaddr(target));
        final connected = await _waitForPeer();
        if (connected == null) {
          _toast('连接超时，未建立连接');
          return;
        }
        peer = connected;
      } else {
        if (_selectedPeer == null) {
          _toast('请选择对端');
          return;
        }
        peer = _selectedPeer!;
      }

      await node.sendMessage(peer: peer, message: content);

      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await DatabaseHelper.instance.insertMessageRecord(
        Message(
          from: 'local',
          to: peer,
          timestamp: now,
          kind: MessageKind.text(content: content),
        ),
      );
      _toast('发送成功');
    } catch (e) {
      _toast('发送失败: $e');
    }
  }

  Future<String?> _waitForPeer() async {
    final node = AppState.instance.node;
    for (var i = 0; i < 25; i++) {
      try {
        final peers = await node.connectedPeers();
        if (peers.isNotEmpty) return peers.first;
      } catch (_) {
        // 节点尚未就绪，继续等待
      }
      await Future.delayed(const Duration(milliseconds: 200));
    }
    return null;
  }

  String _shortPeerId(String peerId) {
    return peerId.length > 14 ? '${peerId.substring(0, 14)}…' : peerId;
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final isIp = _mode == _TargetMode.ip;
    return Scaffold(
      appBar: AppBar(title: const Text('发送')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<_TargetMode>(
              segments: const [
                ButtonSegment(
                  value: _TargetMode.ip,
                  label: Text('IP 地址'),
                  icon: Icon(Icons.language),
                ),
                ButtonSegment(
                  value: _TargetMode.peerId,
                  label: Text('PeerId'),
                  icon: Icon(Icons.fingerprint),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (s) {
                setState(() => _mode = s.first);
                if (s.first == _TargetMode.peerId) _refreshPeers();
              },
            ),
            const SizedBox(height: 16),
            if (isIp)
              TextField(
                controller: _targetCtrl,
                decoration: const InputDecoration(
                  labelText: '目标 IPv6 地址',
                  helperText: '端口固定 1145',
                  border: OutlineInputBorder(),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedPeer,
                      isExpanded: true,
                      hint: Text(
                        _peers.isEmpty ? '暂无已连接对端' : '选择已连接对端',
                      ),
                      decoration: const InputDecoration(
                        labelText: '已连接对端',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final p in _peers)
                          DropdownMenuItem(
                            value: p,
                            child: Text(
                              _shortPeerId(p),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedPeer = v),
                    ),
                  ),
                  IconButton(
                    onPressed: _refreshPeers,
                    icon: const Icon(Icons.refresh),
                    tooltip: '刷新对端列表',
                  ),
                ],
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentCtrl,
              decoration: const InputDecoration(
                labelText: '消息内容',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _send, child: const Text('发送')),
          ],
        ),
      ),
    );
  }
}
