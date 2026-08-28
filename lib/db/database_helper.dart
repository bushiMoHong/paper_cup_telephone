import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'package:paper_cup_telephone/src/rust/api/p2p/model/message.dart';

/// 消息持久化：只存元数据，不存文件二进制（文件由 Rust 端落盘，这里只记路径）。
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _dbName = 'paper_cup_telephone.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _init();
    return _db!;
  }

  Future<Database> _init() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            from_addr TEXT NOT NULL,
            to_addr TEXT NOT NULL,
            timestamp INTEGER NOT NULL,
            kind TEXT NOT NULL,
            content TEXT,
            file_id TEXT,
            msg_id TEXT,
            file_name TEXT,
            local_path TEXT,
            block_index INTEGER,
            total_blocks INTEGER
          )
        ''');
      },
    );
  }

  Future<int> insertMessageRecord(Message m) async {
    final db = await database;
    return db.insert('messages', _toRow(m));
  }

  Future<List<Map<String, dynamic>>> getMessages() async {
    final db = await database;
    return db.query('messages', orderBy: 'timestamp DESC');
  }

  Future<int> clear() async {
    final db = await database;
    return db.delete('messages');
  }

  Map<String, dynamic> _toRow(Message m) {
    final row = <String, dynamic>{
      'from_addr': m.from,
      'to_addr': m.to,
      'timestamp': m.timestamp,
    };
    m.kind.when(
      text: (content) {
        row['kind'] = 'text';
        row['content'] = content;
      },
      fileBlock: (fileId, blockIndex, totalBlocks, _) {
        row['kind'] = 'file_block';
        row['file_id'] = fileId;
        row['block_index'] = blockIndex;
        row['total_blocks'] = totalBlocks;
      },
      ack: (msgId) {
        row['kind'] = 'ack';
        row['msg_id'] = msgId;
      },
      fileReceived: (fileId, fileName, localPath) {
        row['kind'] = 'file_received';
        row['file_id'] = fileId;
        row['file_name'] = fileName;
        row['local_path'] = localPath;
      },
    );
    return row;
  }
}
