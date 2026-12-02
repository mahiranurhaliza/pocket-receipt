import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'database_service.dart';
import 'firestore_service.dart';
import 'receipt_model.dart';

class ReceiptSyncService {
  ReceiptSyncService({
    DatabaseService? databaseService,
    FirestoreService? firestoreService,
    FirebaseAuth? auth,
    Duration networkTimeout = const Duration(seconds: 3),
  })  : _db = databaseService ?? DatabaseService.instance,
        _firestore = firestoreService ?? FirestoreService(),
        _auth = auth ?? FirebaseAuth.instance,
        _networkTimeout = networkTimeout;

  static Future<void>? _activeSyncFuture;

  final DatabaseService _db;
  final FirestoreService _firestore;
  final FirebaseAuth _auth;
  final Duration _networkTimeout;

  String _resolveEffectiveUserId() {
    final authUid = _auth.currentUser?.uid.trim() ?? '';
    if (authUid.isNotEmpty) {
      DatabaseService.currentUserId = authUid;
      return authUid;
    }

    final cachedUid = DatabaseService.currentUserId?.trim() ?? '';
    if (cachedUid.isNotEmpty) {
      return cachedUid;
    }

    return 'local_guest';
  }

  bool get _hasFirebaseUser => _auth.currentUser?.uid != null;

  String _contentFingerprint(ReceiptModel r) {
    return '${r.storeName.trim().toLowerCase()}|${r.date.toUtc().millisecondsSinceEpoch}|${r.totalAmount.toStringAsFixed(0)}|${r.category.trim().toLowerCase()}|${r.sourceOfFunds.trim().toLowerCase()}';
  }

  Future<int> saveReceipt(ReceiptModel receipt) async {
    final userId = _resolveEffectiveUserId();
    final uniqueSyncId =
        '${DateTime.now().microsecondsSinceEpoch}_${receipt.storeName.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
    final prepared = receipt.copyWith(clientSyncId: uniqueSyncId);

    final localId = await _db.insertReceipt(
      prepared,
      userId: userId,
      clientSyncId: uniqueSyncId,
      isSynced: 0,
    );

    if (_hasFirebaseUser) {
      unawaited(
        _tryPushSingleReceipt(localId: localId, receipt: prepared),
      );
    }

    return localId;
  }

  Future<void> _tryPushSingleReceipt({
    required int localId,
    required ReceiptModel receipt,
  }) async {
    try {
      final existingCloud = await _firestore
          .getAllReceipts()
          .timeout(_networkTimeout);
      final targetSyncId = receipt.resolvedSyncId;
      final targetFingerprint = _contentFingerprint(receipt);

      ReceiptModel? matchedCloud;
      for (final c in existingCloud) {
        if ((c.clientSyncId != null && c.clientSyncId == targetSyncId) ||
            _contentFingerprint(c) == targetFingerprint) {
          matchedCloud = c;
          break;
        }
      }

      if (matchedCloud != null) {
        await _firestore
            .updateReceipt(receipt.copyWith(firestoreId: matchedCloud.id))
            .timeout(_networkTimeout);
        await _db.markSynced(
          localId: localId,
          firestoreId: matchedCloud.id,
          clientSyncId: targetSyncId,
          isSynced: 1,
        );
      } else {
        final docId = await _firestore
            .addReceipt(receipt)
            .timeout(_networkTimeout);
        await _db.markSynced(
          localId: localId,
          firestoreId: docId,
          clientSyncId: targetSyncId,
          isSynced: 1,
        );
      }
    } catch (_) {
      // Tetap tersimpan di SQLite dengan is_synced = 0.
    }
  }

  Future<List<ReceiptModel>> getLocalReceipts() async {
    final userId = _resolveEffectiveUserId();
    await _db.deduplicateLocalReceipts(userId: userId);
    return _db.getAllReceipts(userId: userId);
  }

  Future<List<ReceiptModel>> getReceiptsAndSync() async {
    final userId = _resolveEffectiveUserId();
    await _db.deduplicateLocalReceipts(userId: userId);
    final localBefore = await _db.getAllReceipts(userId: userId);

    if (!_hasFirebaseUser) {
      return localBefore;
    }

    if (_activeSyncFuture != null) {
      try {
        await _activeSyncFuture;
      } catch (_) {}
      await _db.deduplicateLocalReceipts(userId: userId);
      return _db.getAllReceipts(userId: userId);
    }

    final syncTask = _runSyncCycle(userId: userId);
    _activeSyncFuture = syncTask;

    try {
      await syncTask;
    } catch (_) {
      // Saat offline atau timeout, tetap gunakan data lokal.
    } finally {
      if (identical(_activeSyncFuture, syncTask)) {
        _activeSyncFuture = null;
      }
    }

    await _db.deduplicateLocalReceipts(userId: userId);
    return _db.getAllReceipts(userId: userId);
  }

  Future<void> _runSyncCycle({required String userId}) async {
    final cloudReceipts = await _firestore
        .getAllReceipts()
        .timeout(_networkTimeout);
    await pushPendingReceipts(
      userId: userId,
      knownCloudReceipts: cloudReceipts,
    ).timeout(_networkTimeout);

    final refreshedCloud = await _firestore
        .getAllReceipts()
        .timeout(_networkTimeout);
    await _mergeCloudReceiptsToLocal(refreshedCloud, userId: userId);
  }

  Future<void> pushPendingReceipts({
    String? userId,
    List<ReceiptModel>? knownCloudReceipts,
  }) async {
    if (!_hasFirebaseUser) return;
    final resolvedUserId = (userId ?? _resolveEffectiveUserId()).trim();
    if (resolvedUserId.isEmpty) return;

    final unsynced = await _db.getUnsyncedReceipts(userId: resolvedUserId);
    if (unsynced.isEmpty) return;

    final cloudList = knownCloudReceipts ??
        await _firestore.getAllReceipts().timeout(_networkTimeout);

    for (final item in unsynced) {
      final localId = int.tryParse(item.id);
      if (localId == null) continue;

      try {
        final targetSyncId = item.resolvedSyncId;
        final targetFingerprint = _contentFingerprint(item);

        ReceiptModel? matchedCloud;
        for (final c in cloudList) {
          if ((c.firestoreId != null &&
                  item.firestoreId != null &&
                  c.firestoreId == item.firestoreId) ||
              (c.clientSyncId != null && c.clientSyncId == targetSyncId) ||
              _contentFingerprint(c) == targetFingerprint) {
            matchedCloud = c;
            break;
          }
        }

        if (matchedCloud != null) {
          await _firestore
              .updateReceipt(item.copyWith(firestoreId: matchedCloud.id))
              .timeout(_networkTimeout);
          await _db.markSynced(
            localId: localId,
            firestoreId: matchedCloud.id,
            clientSyncId: targetSyncId,
            isSynced: 1,
          );
        } else {
          final createdId = await _firestore
              .addReceipt(item)
              .timeout(_networkTimeout);
          await _db.markSynced(
            localId: localId,
            firestoreId: createdId,
            clientSyncId: targetSyncId,
            isSynced: 1,
          );
        }
      } catch (_) {
        break;
      }
    }
  }

  Future<void> _mergeCloudReceiptsToLocal(
    List<ReceiptModel> cloudReceipts, {
    required String userId,
  }) async {
    final localReceipts = await _db.getAllReceipts(userId: userId);
    final Map<String, ReceiptModel> byFirestoreId = {};
    final Map<String, ReceiptModel> byClientSyncId = {};
    final Map<String, ReceiptModel> byFingerprint = {};

    for (final local in localReceipts) {
      final fid = local.firestoreId;
      if (fid != null && fid.isNotEmpty) {
        byFirestoreId[fid] = local;
      }
      final csid = local.clientSyncId;
      if (csid != null && csid.isNotEmpty) {
        byClientSyncId[csid] = local;
      }
      byFingerprint[_contentFingerprint(local)] = local;
    }

    for (final cloud in cloudReceipts) {
      final existingLocal = byFirestoreId[cloud.id] ??
          (cloud.clientSyncId != null ? byClientSyncId[cloud.clientSyncId!] : null) ??
          byFingerprint[_contentFingerprint(cloud)];

      if (existingLocal == null) {
        final newLocalId = await _db.insertReceipt(
          cloud,
          userId: userId,
          firestoreId: cloud.id,
          clientSyncId: cloud.resolvedSyncId,
          isSynced: 1,
        );
        final inserted = cloud.copyWith(
          id: newLocalId.toString(),
          firestoreId: cloud.id,
          clientSyncId: cloud.resolvedSyncId,
        );
        byFirestoreId[cloud.id] = inserted;
        byClientSyncId[cloud.resolvedSyncId] = inserted;
        byFingerprint[_contentFingerprint(cloud)] = inserted;
      } else {
        await _db.updateReceipt(
          id: existingLocal.id,
          firestoreId: cloud.id,
          clientSyncId: cloud.resolvedSyncId,
          isSynced: 1,
          storeName: cloud.storeName,
          totalAmount: cloud.totalAmount,
          category: cloud.category,
          sourceOfFunds: cloud.sourceOfFunds,
          note: cloud.note,
          imagePath: cloud.imagePath ?? existingLocal.imagePath,
          items: cloud.items,
        );
      }
    }
  }

  Future<void> updateReceipt(ReceiptModel receipt) async {
    _resolveEffectiveUserId();
    await _db.updateReceipt(
      model: receipt,
      isSynced: 0,
    );

    if (_hasFirebaseUser) {
      unawaited(_tryUpdateCloudReceipt(receipt));
    }
  }

  Future<void> _tryUpdateCloudReceipt(ReceiptModel receipt) async {
    try {
      final cloudId = receipt.effectiveCloudId;
      if (cloudId.isNotEmpty && int.tryParse(cloudId) == null) {
        await _firestore
            .updateReceipt(receipt.copyWith(firestoreId: cloudId))
            .timeout(_networkTimeout);
        final localId = int.tryParse(receipt.id);
        if (localId != null) {
          await _db.markSynced(
            localId: localId,
            firestoreId: cloudId,
            clientSyncId: receipt.resolvedSyncId,
            isSynced: 1,
          );
        }
      } else {
        await _tryPushSingleReceipt(
          localId: int.tryParse(receipt.id) ?? 0,
          receipt: receipt,
        );
      }
    } catch (_) {
      // Tetap tersimpan di SQLite; akan disinkronkan saat online.
    }
  }

  Future<void> deleteReceipt(ReceiptModel receipt) async {
    if (receipt.id.isNotEmpty) {
      await _db.deleteReceipt(receipt.id);
    }

    final cloudId = receipt.effectiveCloudId;
    if (cloudId.isNotEmpty &&
        int.tryParse(cloudId) == null &&
        _hasFirebaseUser) {
      unawaited(_tryDeleteCloudReceipt(cloudId));
    }
  }

  Future<void> _tryDeleteCloudReceipt(String cloudId) async {
    try {
      await _firestore.deleteReceipt(cloudId).timeout(_networkTimeout);
    } catch (_) {
      // Penghapusan lokal sudah selesai.
    }
  }
}