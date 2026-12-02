import 'package:cloud_firestore/cloud_firestore.dart';

class ReceiptItem {
  final String name;
  final int quantity;
  final double price;

  const ReceiptItem({
    required this.name,
    required this.quantity,
    required this.price,
  });

  double get subtotal => price * quantity;

  ReceiptItem copyWith({
    String? name,
    int? quantity,
    double? price,
  }) {
    return ReceiptItem(
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      price: price ?? this.price,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'quantity': quantity,
      'price': price,
    };
  }

  factory ReceiptItem.fromMap(Map<String, dynamic> map) {
    return ReceiptItem(
      name: (map['name'] ?? '').toString(),
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ReceiptModel {
  final String id;
  final String? firestoreId;
  final String? clientSyncId;
  final String storeName;
  final DateTime date;
  final double totalAmount;
  final String category;
  final String sourceOfFunds;
  final String? imagePath;
  final String note;
  final List<ReceiptItem> items;

  const ReceiptModel({
    this.id = '',
    this.firestoreId,
    this.clientSyncId,
    required this.storeName,
    required this.date,
    required this.totalAmount,
    this.category = 'Food & Beverages',
    this.sourceOfFunds = 'Cash',
    this.imagePath,
    this.note = '',
    this.items = const [],
  });

  String get effectiveCloudId {
    if (firestoreId != null && firestoreId!.isNotEmpty) {
      return firestoreId!;
    }
    return id;
  }

  String get resolvedSyncId {
    if (clientSyncId != null && clientSyncId!.trim().isNotEmpty) {
      return clientSyncId!.trim();
    }
    if (firestoreId != null && firestoreId!.trim().isNotEmpty) {
      return firestoreId!.trim();
    }
    return '${date.toUtc().millisecondsSinceEpoch}_${storeName.trim().toLowerCase()}_${totalAmount.toStringAsFixed(0)}';
  }

  ReceiptModel copyWith({
    String? id,
    String? firestoreId,
    String? clientSyncId,
    String? storeName,
    DateTime? date,
    double? totalAmount,
    String? category,
    String? sourceOfFunds,
    String? imagePath,
    String? note,
    List<ReceiptItem>? items,
  }) {
    return ReceiptModel(
      id: id ?? this.id,
      firestoreId: firestoreId ?? this.firestoreId,
      clientSyncId: clientSyncId ?? this.clientSyncId,
      storeName: storeName ?? this.storeName,
      date: date ?? this.date,
      totalAmount: totalAmount ?? this.totalAmount,
      category: category ?? this.category,
      sourceOfFunds: sourceOfFunds ?? this.sourceOfFunds,
      imagePath: imagePath ?? this.imagePath,
      note: note ?? this.note,
      items: items ?? this.items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'firestore_id': firestoreId,
      'client_sync_id': resolvedSyncId,
      'store_name': storeName,
      'date': date.toIso8601String(),
      'total_amount': totalAmount,
      'category': category,
      'source_of_funds': sourceOfFunds,
      'image_path': imagePath,
      'note': note,
      'items': items.map((item) => item.toMap()).toList(),
    };
  }

  factory ReceiptModel.fromMap(
    Map<String, dynamic> map, {
    List<ReceiptItem> items = const [],
  }) {
    final rawItems = map['items'] as List<dynamic>?;
    final parsedItems = items.isNotEmpty
        ? items
        : (rawItems ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(ReceiptItem.fromMap)
              .toList();

    final parsedFirestoreId = map['firestore_id']?.toString();
    final parsedClientSyncId = map['client_sync_id']?.toString();
    final rawId = (map['id'] ?? '').toString();

    return ReceiptModel(
      id: rawId,
      firestoreId: (parsedFirestoreId != null && parsedFirestoreId.isNotEmpty)
          ? parsedFirestoreId
          : (int.tryParse(rawId) == null && rawId.isNotEmpty ? rawId : null),
      clientSyncId:
          (parsedClientSyncId != null && parsedClientSyncId.isNotEmpty)
              ? parsedClientSyncId
              : null,
      storeName: (map['store_name'] ?? 'Merchant').toString(),
      date: DateTime.tryParse((map['date'] ?? '').toString()) ?? DateTime.now(),
      totalAmount: (map['total_amount'] as num?)?.toDouble() ?? 0.0,
      category: (map['category'] ?? 'Food & Beverages').toString(),
      sourceOfFunds: (map['source_of_funds'] ?? 'Cash').toString(),
      imagePath: map['image_path']?.toString(),
      note: (map['note'] ?? '').toString(),
      items: parsedItems,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'client_sync_id': resolvedSyncId,
      'store_name': storeName,
      'date': Timestamp.fromDate(date),
      'total_amount': totalAmount,
      'category': category,
      'source_of_funds': sourceOfFunds,
      'image_path': imagePath,
      'note': note,
      'items': items.map((item) => item.toMap()).toList(),
    };
  }

  factory ReceiptModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final rawDate = data['date'];

    DateTime parsedDate;
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    final rawItems = data['items'] as List<dynamic>? ?? const [];
    final parsedItems = rawItems
        .whereType<Map<String, dynamic>>()
        .map(ReceiptItem.fromMap)
        .toList();

    final rawClientSyncId = data['client_sync_id']?.toString().trim();

    return ReceiptModel(
      id: doc.id,
      firestoreId: doc.id,
      clientSyncId: (rawClientSyncId != null && rawClientSyncId.isNotEmpty)
          ? rawClientSyncId
          : doc.id,
      storeName: (data['store_name'] ?? 'Merchant').toString(),
      date: parsedDate,
      totalAmount: (data['total_amount'] as num?)?.toDouble() ?? 0.0,
      category: (data['category'] ?? 'Food & Beverages').toString(),
      sourceOfFunds: (data['source_of_funds'] ?? 'Cash').toString(),
      imagePath: data['image_path']?.toString(),
      note: (data['note'] ?? '').toString(),
      items: parsedItems,
    );
  }
}