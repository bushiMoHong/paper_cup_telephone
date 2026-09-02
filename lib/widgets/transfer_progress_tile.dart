import 'package:flutter/material.dart';
import 'package:paper_cup_telephone/src/rust/api/p2p/node.dart';

/// 单个传输任务的实时进度条。
class TransferProgressTile extends StatelessWidget {
  final TransferProgress progress;
  const TransferProgressTile({super.key, required this.progress});

  String _formatSize(int bytes) {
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
    final total = progress.total.toInt();
    final transferred = progress.transferred.toInt();
    final ratio = total == 0 ? 0.0 : (transferred / total).clamp(0.0, 1.0).toDouble();
    final isSend = progress.direction == TransferDirection.send;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(isSend ? Icons.upload : Icons.download),
      title: Text(
        progress.fileName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(value: ratio),
          const SizedBox(height: 4),
          Text('${_formatSize(transferred)} / ${_formatSize(total)}'),
        ],
      ),
    );
  }
}
