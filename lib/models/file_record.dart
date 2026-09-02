/// 文件传输方向。
enum FileDirection {
  send('send'),
  receive('receive');

  const FileDirection(this.dbValue);
  final String dbValue;

  static FileDirection fromDb(String v) =>
      v == 'receive' ? FileDirection.receive : FileDirection.send;
}

/// 一条文件传输完成的持久化记录。
/// 只存元数据；文件本身由 Rust 端落盘。
class FileRecord {
  final String fileId;
  final String fileName;
  final int size;
  final String peer;
  final FileDirection direction;
  final int timestamp; // unix 秒
  final String localPath;

  const FileRecord({
    required this.fileId,
    required this.fileName,
    required this.size,
    required this.peer,
    required this.direction,
    required this.timestamp,
    required this.localPath,
  });
}
