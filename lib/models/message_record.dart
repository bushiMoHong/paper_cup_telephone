/// 一条聊天消息的持久化记录。
/// 只存文本消息；文件传输不落库（文件由 Rust 端落盘）。
class MessageRecord {
  final String from;
  final String to;
  final int timestamp;
  final String content;

  const MessageRecord({
    required this.from,
    required this.to,
    required this.timestamp,
    required this.content,
  });
}
