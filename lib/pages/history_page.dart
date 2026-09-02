import 'package:flutter/material.dart';
import 'package:paper_cup_telephone/db/database_helper.dart';
import 'package:paper_cup_telephone/models/file_record.dart';
import 'package:paper_cup_telephone/models/message_record.dart';

/// 历史记录页：合并展示 DB 中的文本消息与文件传输记录，按时间倒序。
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<MessageRecord> _messages = [];
  List<FileRecord> _files = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final messages = await DatabaseHelper.instance.getMessages();
      final files = await DatabaseHelper.instance.getFileRecords();
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _files = files;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '加载失败: $e';
        _loading = false;
      });
    }
  }

  static String _fmtTime(int ts) {
    final t = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    final now = DateTime.now();
    final hhmmss = '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
    final sameDay =
        t.year == now.year && t.month == now.month && t.day == now.day;
    if (sameDay) return hhmmss;
    return '${t.month.toString().padLeft(2, '0')}-'
        '${t.day.toString().padLeft(2, '0')} $hhmmss';
  }

  static String _fmtSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '$bytes B';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('历史记录'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _load, child: const Text('重试')),
          ],
        ),
      );
    }

    final entries = <(int, Widget)>[
      for (final m in _messages) (m.timestamp, _messageTile(m)),
      for (final f in _files) (f.timestamp, _fileTile(f)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    if (entries.isEmpty) {
      return const Center(child: Text('暂无记录'));
    }
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) => entries[i].$2,
    );
  }

  Widget _messageTile(MessageRecord m) {
    return ListTile(
      leading: const Icon(Icons.mail_outline),
      title: Text(m.content, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text('${m.from} · ${_fmtTime(m.timestamp)}'),
    );
  }

  Widget _fileTile(FileRecord f) {
    final isSend = f.direction == FileDirection.send;
    return ListTile(
      leading: Icon(isSend ? Icons.upload : Icons.download),
      title: Text(f.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${isSend ? '发送' : '接收'} · ${_fmtSize(f.size)} · ${_fmtTime(f.timestamp)}',
      ),
    );
  }
}
