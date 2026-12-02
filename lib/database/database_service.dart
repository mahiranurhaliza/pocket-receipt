import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'receipt_model.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  static Database? _database;
  static String? currentUserId;

  DatabaseService._internal();

  static const String _dbName = 'pocket_receipt.db';
  static const int _dbVersion = 8;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE receipts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT NOT NULL DEFAULT '',
        firestore_id TEXT,
        client_sync_id TEXT,
        is_synced INTEGER NOT NULL DEFAULT 0,
        store_name TEXT NOT NULL,
        date TEXT NOT NULL,
        total_amount REAL NOT NULL,
        category TEXT NOT NULL DEFAULT 'Makanan',
        source_of_funds TEXT NOT NULL DEFAULT 'Cash',
        image_path TEXT,
        note TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE receipt_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        price REAL NOT NULL DEFAULT 0,
        FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      await db.execute('DROP TABLE IF EXISTS receipt_items');
      await db.execute('DROP TABLE IF EXISTS receipts');
      await _createDB(db, newVersion);
      return;
    }

    if (oldVersion < 4) {
      await db.execute(
        "ALTER TABLE receipts ADD COLUMN note TEXT NOT NULL DEFAULT ''",
      );
    }

    if (oldVersion < 5) {
      await db.execute(
        "ALTER TABLE receipts ALTER COLUMN category SET DEFAULT 'Makanan'",
      ).catchError((_) async {});
    }

    if (oldVersion < 6) {
      await db.execute(
        "ALTER TABLE receipts ADD COLUMN user_id TEXT NOT NULL DEFAULT ''",
      ).catchError((_) async {});
    }

    if (oldVersion < 7) {
      await db.execute(
        'ALTER TABLE receipts ADD COLUMN firestore_id TEXT',
      ).catchError((_) async {});
      await db.execute(
        'ALTER TABLE receipts ADD COLUMN is_synced INTEGER NOT NULL DEFAULT 0',
      ).catchError((_) async {});
    }

    if (oldVersion < 8) {
      await db.execute(
        'ALTER TABLE receipts ADD COLUMN client_sync_id TEXT',
      ).catchError((_) async {});
    }
  }

  Future<int> insertReceipt(
    ReceiptModel receipt, {
    String? userId,
    String? firestoreId,
    String? clientSyncId,
    int isSynced = 0,
  }) async {
    final db = await database;
    final resolvedUserId = (userId ?? currentUserId ?? '').trim();
    final resolvedFirestoreId = firestoreId ?? receipt.firestoreId;
    final resolvedSyncId =
        (clientSyncId ?? receipt.clientSyncId ?? receipt.resolvedSyncId).trim();

    return db.transaction((txn) async {
      final data = <String, Object?>{
        'user_id': resolvedUserId,
        'firestore_id': resolvedFirestoreId,
        'client_sync_id': resolvedSyncId,
        'is_synced': isSynced,
        'store_name': receipt.storeName,
        'date': receipt.date.toIso8601String(),
        'total_amount': receipt.totalAmount,
        'category': receipt.category,
        'source_of_funds': receipt.sourceOfFunds,
        'image_path': receipt.imagePath,
        'note': receipt.note,
      };

      final receiptId = await txn.insert('receipts', data);
      for (final item in receipt.items) {
        await txn.insert('receipt_items', {
          'receipt_id': receiptId,
          'name': item.name,
          'quantity': item.quantity,
          'price': item.price,
        });
      }
      return receiptId;
    });
  }

  Future<List<ReceiptModel>> getAllReceipts({String? userId}) async {
    final db = await database;
    final resolvedUserId = (userId ?? currentUserId ?? '').trim();

    if (resolvedUserId.isEmpty) {
      return [];
    }

    final rows = await db.query(
      'receipts',
      where: 'user_id = ?',
      whereArgs: [resolvedUserId],
      orderBy: 'date DESC, id DESC',
    );

    final List<ReceiptModel> receipts = [];
    for (final row in rows) {
      final localId = row['id'] as int;
      final itemRows = await db.query(
        'receipt_items',
        where: 'receipt_id = ?',
        whereArgs: [localId],
        orderBy: 'id ASC',
      );
      final items = itemRows.map(ReceiptItem.fromMap).toList();
      final mappedRow = Map<String, dynamic>.from(row)
        ..['id'] = localId.toString();
      receipts.add(ReceiptModel.fromMap(mappedRow, items: items));
    }
    return receipts;
  }

  Future<List<ReceiptModel>> getUnsyncedReceipts({String? userId}) async {
    final db = await database;
    final resolvedUserId = (userId ?? currentUserId ?? '').trim();

    final rows = await db.query(
      'receipts',
      where: resolvedUserId.isEmpty
          ? 'is_synced = 0'
          : 'user_id = ? AND is_synced = 0',
      whereArgs: resolvedUserId.isEmpty ? null : [resolvedUserId],
      orderBy: 'id ASC',
    );

    final List<ReceiptModel> receipts = [];
    for (final row in rows) {
      final localId = row['id'] as int;
      final itemRows = await db.query(
        'receipt_items',
        where: 'receipt_id = ?',
        whereArgs: [localId],
        orderBy: 'id ASC',
      );
      final items = itemRows.map(ReceiptItem.fromMap).toList();
      final mappedRow = Map<String, dynamic>.from(row)
        ..['id'] = localId.toString();
      receipts.add(ReceiptModel.fromMap(mappedRow, items: items));
    }
    return receipts;
  }

  Future<void> markSynced({
    required int localId,
    String? firestoreId,
    String? clientSyncId,
    int isSynced = 1,
  }) async {
    final db = await database;
    await db.update(
      'receipts',
      {
        if (firestoreId != null && firestoreId.isNotEmpty)
          'firestore_id': firestoreId,
        if (clientSyncId != null && clientSyncId.isNotEmpty)
          'client_sync_id': clientSyncId,
        'is_synced': isSynced,
      },
      where: 'id = ?',
      whereArgs: [localId],
    );
  }

  Future<void> deduplicateLocalReceipts({required String userId}) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) return;

    final all = await getAllReceipts(userId: cleanUserId);
    final Map<String, ReceiptModel> keepByKey = {};
    final List<int> duplicateIds = [];

    for (final item in all) {
      final localId = int.tryParse(item.id);
      if (localId == null) continue;

      final key = (item.firestoreId != null && item.firestoreId!.isNotEmpty)
          ? 'fs_${item.firestoreId}'
          : (item.clientSyncId != null && item.clientSyncId!.isNotEmpty)
              ? 'cs_${item.clientSyncId}'
              : 'fb_${item.storeName.trim().toLowerCase()}_${item.date.toUtc().millisecondsSinceEpoch}_${item.totalAmount.toStringAsFixed(0)}';

      final existing = keepByKey[key];
      if (existing == null) {
        keepByKey[key] = item;
      } else {
        final existingId = int.tryParse(existing.id) ?? 0;
        final existingSynced = (existing.firestoreId?.isNotEmpty == true) ? 1 : 0;
        final currentSynced = (item.firestoreId?.isNotEmpty == true) ? 1 : 0;

        if (currentSynced > existingSynced ||
            (currentSynced == existingSynced && localId > existingId)) {
          duplicateIds.add(existingId);
          keepByKey[key] = item;
        } else {
          duplicateIds.add(localId);
        }
      }
    }

    for (final dupId in duplicateIds) {
      if (dupId > 0) {
        await deleteReceipt(dupId.toString());
      }
    }
  }

  Future<List<ReceiptModel>> getReceiptsByMonth({
    required int year,
    required int month,
    String? userId,
  }) async {
    final all = await getAllReceipts(userId: userId);
    return all
        .where((r) => r.date.year == year && r.date.month == month)
        .toList();
  }

  Future<int> updateReceipt({
    String? id,
    String? firestoreId,
    String? clientSyncId,
    int? isSynced,
    String? storeName,
    double? totalAmount,
    String? category,
    String? sourceOfFunds,
    String? note,
    String? imagePath,
    List<ReceiptItem>? items,
    ReceiptModel? model,
  }) async {
    final targetIdStr = (model?.id.isNotEmpty == true ? model!.id : id) ?? '';
    final targetId = int.tryParse(targetIdStr);
    if (targetId == null) return 0;

    final db = await database;
    final resolvedFirestoreId = firestoreId ?? model?.firestoreId;
    final resolvedClientSyncId = clientSyncId ?? model?.clientSyncId;
    final resolvedStore = model?.storeName ?? storeName;
    final resolvedTotal = model?.totalAmount ?? totalAmount;
    final resolvedCategory = model?.category ?? category;
    final resolvedSource = model?.sourceOfFunds ?? sourceOfFunds;
    final resolvedNote = model?.note ?? note;
    final resolvedImage = model?.imagePath ?? imagePath;
    final resolvedItems = model?.items ?? items;

    return db.transaction((txn) async {
      final values = <String, Object?>{
        if (resolvedFirestoreId != null) 'firestore_id': resolvedFirestoreId,
        if (resolvedClientSyncId != null) 'client_sync_id': resolvedClientSyncId,
        if (isSynced != null) 'is_synced': isSynced,
        if (resolvedStore != null) 'store_name': resolvedStore,
        if (resolvedTotal != null) 'total_amount': resolvedTotal,
        if (resolvedCategory != null) 'category': resolvedCategory,
        if (resolvedSource != null) 'source_of_funds': resolvedSource,
        if (resolvedNote != null) 'note': resolvedNote,
        if (resolvedImage != null) 'image_path': resolvedImage,
      };

      int updated = 0;
      if (values.isNotEmpty) {
        updated = await txn.update(
          'receipts',
          values,
          where: 'id = ?',
          whereArgs: [targetId],
        );
      }

      if (resolvedItems != null) {
        await txn.delete(
          'receipt_items',
          where: 'receipt_id = ?',
          whereArgs: [targetId],
        );

        for (final item in resolvedItems) {
          await txn.insert('receipt_items', {
            'receipt_id': targetId,
            'name': item.name,
            'quantity': item.quantity,
            'price': item.price,
          });
        }
      }

      return updated;
    });
  }

  Future<int> deleteReceipt(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId == null) return 0;

    final db = await database;
    return db.transaction((txn) async {
      await txn.delete(
        'receipt_items',
        where: 'receipt_id = ?',
        whereArgs: [parsedId],
      );
      return txn.delete(
        'receipts',
        where: 'id = ?',
        whereArgs: [parsedId],
      );
    });
  }

  Future<Map<String, double>> getTotalByCategory({String? userId}) async {
    final receipts = await getAllReceipts(userId: userId);
    final Map<String, double> totals = {};
    for (final receipt in receipts) {
      totals[receipt.category] =
          (totals[receipt.category] ?? 0.0) + receipt.totalAmount;
    }
    return totals;
  }
}