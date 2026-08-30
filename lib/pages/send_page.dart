import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:paper_cup_telephone/app_state.dart';
import 'package:paper_cup_telephone/db/database_helper.dart';
import 'package:paper_cup_telephone/src/rust/api/open_file.dart'
    as open_file_api;
import 'package:paper_cup_telephone/src/rust/api/p2p/model/message.dart';
import 'package:paper_cup_telephone/utils/multiaddr.dart';
import '../models/selected_item.dart';

enum _TargetMode { ip, peerId }

class SendPage extends StatefulWidget {
  const SendPage({super.key});

  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> {
  final _targetCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  final _picker = ImagePicker();
  _TargetMode _mode = _TargetMode.ip;
  List<String> _peers = [];
  String? _selectedPeer;

  static const int _chunkSize = 2 * 1024 * 1024;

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

  Future<void> _pickFiles() async {
    try {
      final files = await openFiles();
      if (files.isEmpty) return;
      final items = <SelectedItem>[];
      for (final f in files) {
        final size = await f.length();
        items.add(FileItem(name: f.name, path: f.path, size: size));
      }
      if (!mounted) return;
      setState(() => AppState.instance.selectedItems.addAll(items));
    } catch (e) {
      _toast('选择文件失败: $e');
    }
  }

  Future<void> _pickMedia() async {
    try {
      final files = await _picker.pickMultipleMedia();
      if (files.isEmpty) return;
      final items = <SelectedItem>[];
      for (final f in files) {
        final size = await f.length();
        items.add(MediaItem(name: f.name, path: f.path, size: size));
      }
      if (!mounted) return;
      setState(() => AppState.instance.selectedItems.addAll(items));
    } catch (e) {
      _toast('选择媒体失败: $e');
    }
  }

  Future<void> _pickText() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _TextDialog(),
    );
    final text = result?.trim();
    if (text == null || text.isEmpty) return;
    if (!mounted) return;
    setState(() {
      AppState.instance.selectedItems.add(
        TextItem(size: text.length, message: text),
      );
    });
  }

  Future<void> _testOpen() async {
    final files = AppState.instance.selectedItems.where((e) => e is! TextItem).toList();
    if (files.isEmpty) {
      _toast('请先选择文件');
      return;
    }
    final item = files.first as FileItem;
    try {
      final info = await open_file_api.openFile(path: item.path);
      _toast('打开成功: ${info.name}，大小 ${info.size} 字节');
    } catch (e) {
      _toast('打开失败: $e');
    }
  }

  Future<String?> _resolvePeer() async {
    final node = AppState.instance.node;
    if (_mode == _TargetMode.ip) {
      final target = _targetCtrl.text.trim();
      if (target.isEmpty) {
        _toast('请填写目标 IPv6 地址');
        return null;
      }
      await node.dial(addr: buildMultiaddr(target));
      final connected = await _waitForPeer();
      if (connected == null) {
        _toast('连接超时，未建立连接');
        return null;
      }
      return connected;
    }
    if (_selectedPeer == null) {
      _toast('请选择对端');
      return null;
    }
    return _selectedPeer;
  }

  Future<void> _send() async {
    final content = _contentCtrl.text.trim();
    final files = AppState.instance.selectedItems
        .where((e) => e is FileItem || e is MediaItem)
        .toList();
    if (content.isEmpty && files.isEmpty) {
      _toast('请填写消息内容或选择文件');
      return;
    }

    final node = AppState.instance.node;
    try {
      final peer = await _resolvePeer();
      if (peer == null) return;

      if (content.isNotEmpty) {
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
      }

      for (final item in files) {
        final path = switch (item) {
          FileItem(:final path) => path,
          MediaItem(:final path) => path,
          _ => '',
        };
        await node.shareFile(
          filePath: path,
          chunkSize: BigInt.from(_chunkSize),
          peer: peer,
        );
      }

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

  String _formatSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '$bytes B';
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
        child: ListView(
          children: [
            Text('文件选择', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFiles,
                    icon: const Icon(Icons.insert_drive_file),
                    label: const Text('文件'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickMedia,
                    icon: const Icon(Icons.photo_library),
                    label: const Text('媒体'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickText,
                    icon: const Icon(Icons.subject),
                    label: const Text('文本'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (AppState.instance.selectedItems.isEmpty)
              const Text('暂未选择文件')
            else
              ...AppState.instance.selectedItems.map(
                (item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(switch (item) {
                    TextItem() => Icons.subject,
                    FileItem() => Icons.description,
                    MediaItem() => Icons.description,
                  }),
                  title: Text(switch (item) {
                    TextItem() => '文本',
                    FileItem(:final name) => name,
                    MediaItem(:final name) => name,
                  }),
                  subtitle: Text(
                    switch (item) {
                      TextItem(:final message) => message,
                      FileItem(:final size) => _formatSize(size),
                      MediaItem(:final size) => _formatSize(size),
                    },
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => AppState.instance.selectedItems.remove(item)),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _testOpen,
              icon: const Icon(Icons.folder_open),
              label: const Text('测试打开'),
            ),
            const Divider(height: 32),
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
                      hint: Text(_peers.isEmpty ? '暂无已连接对端' : '选择已连接对端'),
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

class _TextDialog extends StatefulWidget {
  const _TextDialog();

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('输入文本'),
      content: TextField(controller: _ctrl, autofocus: true, maxLines: 3),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _ctrl.text),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
