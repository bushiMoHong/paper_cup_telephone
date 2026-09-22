import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:paper_cup_telephone/app_state.dart';
import 'package:paper_cup_telephone/src/rust/api/create_file.dart';
import 'package:paper_cup_telephone/src/rust/api/get_ipv6.dart';
import 'package:paper_cup_telephone/utils/multiaddr.dart';
import 'package:paper_cup_telephone/utils/save_location.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _connectCtrl = TextEditingController();

  @override
  void dispose() {
    _connectCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _copyAddress(String address) async {
    await Clipboard.setData(ClipboardData(text: address));
    _toast('已复制: $address');
  }

  Future<void> _startListening() async {
    try {
      await AppState.instance.node.startListening(addrs: listenMultiaddrs());
      AppState.instance.setBound('所有本机 IPv6 地址');
      _toast('开始监听成功');
    } catch (e) {
      _toast('开始监听失败: $e');
    }
  }

  Future<void> _stopListening() async {
    try {
      await AppState.instance.node.stopListening();
      AppState.instance.setBound('');
      _toast('停止监听成功');
    } catch (e) {
      _toast('停止监听失败: $e');
    }
  }

  Future<void> _connect() async {
    final addr = buildMultiaddr(_connectCtrl.text);
    if (addr.isEmpty) {
      _toast('请输入对端地址');
      return;
    }
    final node = AppState.instance.node;
    try {
      final before = (await node.connectedPeers()).toSet();
      await node.dial(addr: addr);
      final peer = await _waitForNewPeer(before);
      if (peer == null) {
        _toast('连接超时，未建立连接');
      } else {
        _toast('连接成功');
      }
    } catch (e) {
      _toast('连接失败: $e');
    }
  }

  Future<String?> _waitForNewPeer(Set<String> before) async {
    final node = AppState.instance.node;
    for (var i = 0; i < 25; i++) {
      try {
        final peers = await node.connectedPeers();
        for (final p in peers) {
          if (!before.contains(p)) return p;
        }
      } catch (_) {
        // 节点尚未就绪，继续等待
      }
      await Future.delayed(const Duration(milliseconds: 200));
    }
    return null;
  }

  Future<void> _showPeers() async {
    try {
      final peers = await AppState.instance.node.connectedPeers();
      _toast('已连接 ${peers.length} 个节点');
    } catch (e) {
      _toast('查询失败: $e');
    }
  }

  Future<void> _testFile() async {
    try {
      final dir = await resolveDefaultDownloadDirectory();
      await testFile(dir: dir);
      _toast('Rust 写入下载目录成功');
    } catch (e) {
      _toast('写入下载目录失败: $e');
    }
  }

  Future<void> _pickSaveDir() async {
    try {
      await pickSaveDirectory();
      _toast('保存位置已更新');
    } catch (e) {
      _toast('选择目录失败: $e');
    }
  }

  Future<void> _resetSaveDir() async {
    await resetSaveLocation();
    _toast('已恢复默认下载目录');
  }

  Future<void> _showListenAddrs() async {
    try {
      final addrs = await AppState.instance.node.listenAddrs();
      if (addrs.isEmpty) {
        _toast('当前没有监听地址（未开始监听）');
      } else {
        _toast('监听地址:\n${addrs.join('\n')}');
      }
    } catch (e) {
      _toast('查询失败: $e');
    }
  }

  Future<void> _ping() async {
    final node = AppState.instance.node;
    try {
      final target = _connectCtrl.text.trim();
      final String peer;
      if (target.isNotEmpty) {
        // 测试能否连上某个地址：先拨号，等连接建立，再 ping
        final before = (await node.connectedPeers()).toSet();
        await node.dial(addr: buildMultiaddr(target));
        final p = await _waitForNewPeer(before);
        if (p == null) {
          _toast('连接超时，无法连上');
          return;
        }
        peer = p;
      } else {
        final peers = await node.connectedPeers();
        if (peers.isEmpty) {
          _toast('无已连接对端，请在上方输入对端地址');
          return;
        }
        peer = peers.first;
      }
      final rtt = await node.ping(peer: peer);
      _toast('Ping 成功: $rtt ms');
    } catch (e) {
      _toast('Ping 失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final addresses = getLocalIpv6Addresses();

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('本机 IPv6 地址', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (addresses.isEmpty)
            const Text('未找到非回环 IPv6 地址')
          else ...[
            Text(
              '长按地址可复制',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            ...addresses.map(
                  (a) => InkWell(
                onLongPress: () => _copyAddress(a),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(a)),
                      const SizedBox(width: 8),
                      const Icon(Icons.copy, size: 16),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const Divider(height: 32),
          Text('监听', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _startListening,
                  child: const Text('开始监听'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: _stopListening,
                  child: const Text('停止监听'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _showListenAddrs,
            child: const Text('查看监听地址'),
          ),
          const Divider(height: 32),
          TextField(
            controller: _connectCtrl,
            decoration: const InputDecoration(
              labelText: '对端地址 (IPv6)',
              helperText: '端口固定 1145',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _connect, child: const Text('连接对端')),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _showPeers, child: const Text('查看已连接节点')),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _ping, child: const Text('Ping 测试连接')),
          const Divider(height: 32),
          Text('文件写入', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ElevatedButton(onPressed: _testFile, child: const Text('测试写入下载目录')),
          const Divider(height: 32),
          Text('保存位置', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ValueListenableBuilder<String?>(
            valueListenable: saveLocationNotifier,
            builder: (context, uri, _) {
              final isCustom = uri != null && uri.isNotEmpty;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isCustom ? '自定义目录: $uri' : '默认下载目录',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (supportsCustomSaveDir) ...[
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _pickSaveDir,
                            child: const Text('选择文件夹'),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isCustom ? _resetSaveDir : null,
                          child: const Text('恢复默认'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}