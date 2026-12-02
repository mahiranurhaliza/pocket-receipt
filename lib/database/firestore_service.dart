import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'receipt_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _receiptsRef() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Pengguna belum login.');
    }
    return _firestore.collection('users').doc(uid).collection('receipts');
  }

  Future<String> addReceipt(ReceiptModel receipt) async {
    final docRef = await _receiptsRef().add(receipt.toFirestore());
    return docRef.id;
  }

  Future<List<ReceiptModel>> getAllReceipts() async {
    final snapshot = await _receiptsRef()
        .orderBy('date', descending: true)
        .get();
    return snapshot.docs
        .map((doc) => ReceiptModel.fromFirestore(doc))
        .toList();
  }

  Stream<List<ReceiptModel>> watchReceipts() {
    return _receiptsRef()
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => ReceiptModel.fromFirestore(doc))
              .toList(),
        );
  }

  Future<void> updateReceipt(ReceiptModel receipt) async {
    final targetId = receipt.effectiveCloudId;
    if (targetId.isEmpty) {
      throw ArgumentError('ID dokumen struk tidak boleh kosong saat update.');
    }
    await _receiptsRef().doc(targetId).update(receipt.toFirestore());
  }

  Future<void> deleteReceipt(String receiptId) async {
    if (receiptId.isEmpty) return;
    await _receiptsRef().doc(receiptId).delete();
  }
}