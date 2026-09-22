import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'package:paper_cup_telephone/models/file_record.dart';
import 'package:paper_cup_telephone/models/message_record.dart';

/// 消息持久化：只存文本聊天记录和文件传输记录，不存文件二进制（文件由 Rust 端落盘）。
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _dbName = 'paper_cup_telephone.db';
  static const _dbVersion = 4;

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
      onCreate: _createTable,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _createTable(Database db, int version) async {
    await db.execute('''
      CREATE TABLE messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        from_addr TEXT NOT NULL,
        to_addr TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        content TEXT NOT NULL
      )
    ''');
    await _createFileTransfersTable(db);
    await _createSettingsTable(db);
  }

  Future<void> _createFileTransfersTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS file_transfers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        file_id TEXT NOT NULL,
        file_name TEXT NOT NULL,
        size INTEGER NOT NULL,
        peer TEXT NOT NULL,
        direction TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        local_path TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v1 表结构包含未使用的文件/ACK 字段，重建为纯文本结构并迁移文本记录。
      await db.execute('ALTER TABLE messages RENAME TO messages_old');
      await _createTable(db, newVersion);
      await db.execute('''
        INSERT INTO messages (id, from_addr, to_addr, timestamp, content)
        SELECT id, from_addr, to_addr, timestamp, content FROM messages_old
      ''');
      await db.execute('DROP TABLE messages_old');
    }
    if (oldVersion < 3) {
      await _createFileTransfersTable(db);
    }
    if (oldVersion < 4) {
      await _createSettingsTable(db);
    }
  }

  Future<int> insertMessage(MessageRecord m) async {
    final db = await database;
    return db.insert('messages', {
      'from_addr': m.from,
      'to_addr': m.to,
      'timestamp': m.timestamp,
      'content': m.content,
    });
  }

  Future<List<MessageRecord>> getMessages() async {
    final db = await database;
    final rows = await db.query('messages', orderBy: 'timestamp DESC');
    return [
      for (final r in rows)
        MessageRecord(
          from: r['from_addr'] as String,
          to: r['to_addr'] as String,
          timestamp: r['timestamp'] as int,
          content: r['content'] as String,
        ),
    ];
  }

  Future<int> clear() async {
    final db = await database;
    return db.delete('messages');
  }

  Future<int> insertFileRecord(FileRecord r) async {
    final db = await database;
    return db.insert('file_transfers', {
      'file_id': r.fileId,
      'file_name': r.fileName,
      'size': r.size,
      'peer': r.peer,
      'direction': r.direction.dbValue,
      'timestamp': r.timestamp,
      'local_path': r.localPath,
    });
  }

  Future<List<FileRecord>> getFileRecords() async {
    final db = await database;
    final rows = await db.query('file_transfers', orderBy: 'timestamp DESC');
    return [
      for (final r in rows)
        FileRecord(
          fileId: r['file_id'] as String,
          fileName: r['file_name'] as String,
          size: r['size'] as int,
          peer: r['peer'] as String,
          direction: FileDirection.fromDb(r['direction'] as String),
          timestamp: r['timestamp'] as int,
          localPath: r['local_path'] as String,
        ),
    ];
  }

  Future<int> clearFileRecords() async {
    final db = await database;
    return db.delete('file_transfers');
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSetting(String key) async {
    final db = await database;
    await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
  }
}
