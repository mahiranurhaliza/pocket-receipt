import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../database/database_service.dart';
import '../database/receipt_model.dart';
import '../database/receipt_sync_service.dart';
import '../UI/portfolio.dart' as ui;

DateTime parseReceiptDateFromNote(String note, DateTime fallback) {
  final text = note.trim();
  if (text.isEmpty) return fallback;

  const months = <String, int>{
    'jan': 1,
    'januari': 1,
    'feb': 2,
    'februari': 2,
    'mar': 3,
    'maret': 3,
    'apr': 4,
    'april': 4,
    'may': 5,
    'mei': 5,
    'jun': 6,
    'juni': 6,
    'jul': 7,
    'juli': 7,
    'aug': 8,
    'agu': 8,
    'agustus': 8,
    'sep': 9,
    'september': 9,
    'oct': 10,
    'okt': 10,
    'oktober': 10,
    'nov': 11,
    'nop': 11,
    'november': 11,
    'dec': 12,
    'des': 12,
    'desember': 12,
  };

  final isoMatch =
      RegExp(r'\b(\d{4})[-/](\d{1,2})[-/](\d{1,2})\b').firstMatch(text);
  if (isoMatch != null) {
    final y = int.tryParse(isoMatch.group(1)!);
    final m = int.tryParse(isoMatch.group(2)!);
    final d = int.tryParse(isoMatch.group(3)!);
    if (y != null &&
        m != null &&
        d != null &&
        m >= 1 &&
        m <= 12 &&
        d >= 1 &&
        d <= 31) {
      return DateTime(y, m, d);
    }
  }

  final dmyNumMatch =
      RegExp(r'\b(\d{1,2})[-/](\d{1,2})[-/](\d{4})\b').firstMatch(text);
  if (dmyNumMatch != null) {
    final d = int.tryParse(dmyNumMatch.group(1)!);
    final m = int.tryParse(dmyNumMatch.group(2)!);
    final y = int.tryParse(dmyNumMatch.group(3)!);
    if (y != null &&
        m != null &&
        d != null &&
        m >= 1 &&
        m <= 12 &&
        d >= 1 &&
        d <= 31) {
      return DateTime(y, m, d);
    }
  }

  final dmyWordMatch = RegExp(
    r'\b(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})\b',
    caseSensitive: false,
  ).firstMatch(text);
  if (dmyWordMatch != null) {
    final d = int.tryParse(dmyWordMatch.group(1)!);
    final m = months[dmyWordMatch.group(2)!.toLowerCase()];
    final y = int.tryParse(dmyWordMatch.group(3)!);
    if (y != null && m != null && d != null && d >= 1 && d <= 31) {
      return DateTime(y, m, d);
    }
  }

  return fallback;
}

/// Database-independent analytics. Amounts are integer Indonesian rupiah.
class ReceiptRecord {
  final String id, userId, merchant, pocket, category, note;
  final DateTime date;
  final int amount;

  ReceiptRecord({
    required this.id,
    required this.userId,
    required this.merchant,
    required this.pocket,
    required this.category,
    required this.date,
    required this.amount,
    this.note = '',
  }) {
    if (amount < 0) throw ArgumentError.value(amount, 'amount');
  }

  static ReceiptRecord fromReceiptModel(
    ReceiptModel model, {
    String userId = '',
  }) {
    final safeAmount = model.totalAmount.isFinite && model.totalAmount > 0
        ? model.totalAmount.round()
        : 0;
    final idStr = model.id.isNotEmpty
        ? model.id
        : '${model.date.microsecondsSinceEpoch}_${model.storeName.hashCode}';

    return ReceiptRecord(
      id: idStr,
      userId: userId,
      merchant:
          model.storeName.trim().isEmpty ? 'Merchant' : model.storeName.trim(),
      pocket: model.sourceOfFunds.trim().isEmpty
          ? 'Cash'
          : model.sourceOfFunds.trim(),
      category: model.category.trim().isEmpty
          ? 'Uncategorized'
          : model.category.trim(),
      date: model.date.toLocal(),
      amount: safeAmount,
      note: model.note,
    );
  }
}

abstract class ReceiptRepository {
  Future<List<ReceiptRecord>> fetch(String userId);
}

class MemoryReceiptRepository implements ReceiptRepository {
  final List<ReceiptRecord> _records;

  MemoryReceiptRepository(Iterable<ReceiptRecord> records)
      : _records = List.of(records);

  @override
  Future<List<ReceiptRecord>> fetch(String userId) async =>
      _records.where((r) => r.userId == userId).toList();

  void upsert(ReceiptRecord record) {
    _records.removeWhere((r) => r.id == record.id && r.userId == record.userId);
    _records.add(record);
  }

  void delete(String userId, String id) =>
      _records.removeWhere((r) => r.userId == userId && r.id == id);
}

class DatabaseReceiptRepository implements ReceiptRepository {
  DatabaseReceiptRepository({
    DatabaseService? databaseService,
    ReceiptSyncService? syncService,
  })  : _db = databaseService ?? DatabaseService.instance,
        _syncService = syncService ?? ReceiptSyncService();

  final DatabaseService _db;
  final ReceiptSyncService _syncService;

  String _resolveUserId(String userId) {
    final trimmed = userId.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final authUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    if (authUid.isNotEmpty) {
      DatabaseService.currentUserId = authUid;
      AnalyticsSource.userId = authUid;
      return authUid;
    }
    final dbUid = DatabaseService.currentUserId?.trim() ?? '';
    if (dbUid.isNotEmpty) return dbUid;
    return '';
  }

  @override
  Future<List<ReceiptRecord>> fetch(String userId) async {
    final resolvedUserId = _resolveUserId(userId);
    if (resolvedUserId.isEmpty) {
      return const <ReceiptRecord>[];
    }

    DatabaseService.currentUserId = resolvedUserId;
    final receipts = await _syncService.getReceiptsAndSync();
    final localReceipts = receipts.isNotEmpty
        ? receipts
        : await _db.getAllReceipts(userId: resolvedUserId);

    return localReceipts
        .map((r) => ReceiptRecord.fromReceiptModel(r, userId: resolvedUserId))
        .toList();
  }
}

class ExpenseGroup {
  final String name;
  final List<ReceiptRecord> records;

  ExpenseGroup(this.name, Iterable<ReceiptRecord> records)
      : records = List.unmodifiable(records);

  int get total => ReceiptAnalytics.total(records);
  int get count => records.length;
}

class ReceiptAnalytics {
  static DateTime day(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static DateTime actualReceiptDate(ReceiptRecord r) =>
      day(parseReceiptDateFromNote(r.note, r.date));

  static DateTime shift(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  static DateTime monday(DateTime d) => shift(day(d), 1 - day(d).weekday);

  static int total(Iterable<ReceiptRecord> records) =>
      records.fold(0, (sum, r) => sum + r.amount);

  static List<ReceiptRecord> range(
    Iterable<ReceiptRecord> records,
    DateTime start,
    DateTime end,
  ) {
    final startDay = day(start);
    final endDay = day(end);
    return records
        .where((r) {
          final d = actualReceiptDate(r);
          return !d.isBefore(startDay) && d.isBefore(endDay);
        })
        .toList()
      ..sort((a, b) => actualReceiptDate(b).compareTo(actualReceiptDate(a)));
  }

  static List<ExpenseGroup> groups(
    Iterable<ReceiptRecord> records, {
    required bool byPocket,
  }) {
    final map = <String, List<ReceiptRecord>>{};
    for (final r in records) {
      final name = (byPocket ? r.pocket : r.category).trim();
      (map[name.isEmpty ? 'Uncategorized' : name] ??= []).add(r);
    }
    return map.entries.map((e) => ExpenseGroup(e.key, e.value)).toList()
      ..sort((a, b) {
        final c = b.total.compareTo(a.total);
        return c == 0 ? a.name.compareTo(b.name) : c;
      });
  }

  static Map<DateTime, List<ReceiptRecord>> daily(
    Iterable<ReceiptRecord> records,
  ) {
    final sorted = records.toList()
      ..sort((a, b) => actualReceiptDate(b).compareTo(actualReceiptDate(a)));
    final result = <DateTime, List<ReceiptRecord>>{};
    for (final r in sorted) {
      (result[actualReceiptDate(r)] ??= []).add(r);
    }
    return result;
  }

  static List<ExpenseGroup> weeks(
    Iterable<ReceiptRecord> records,
    DateTime now,
  ) {
    final current = monday(now);
    return List.generate(6, (i) {
      final start = shift(current, (i - 5) * 7);
      final end = shift(start, 7);
      return ExpenseGroup(
        '${start.day}-${shift(end, -1).day}',
        range(records, start, end),
      );
    });
  }
}

String rupiah(int n) =>
    'Rp${n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';

const monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String dateLabel(DateTime d) => '${d.day} ${monthNames[d.month - 1]} ${d.year}';

/// Reads from local database (`pocket_receipt.db`) and syncs with Cloud Firestore.
class AnalyticsSource {
  static String userId = '';
  static ReceiptRepository repository = DatabaseReceiptRepository();
}

/// Controller-facing monthly snapshot, independent of the original UI.
class PortfolioSnapshot {
  PortfolioSnapshot(this.period, Iterable<ReceiptRecord> all)
      : records = List.unmodifiable(
          ReceiptAnalytics.range(
            all,
            DateTime(period.year, period.month),
            DateTime(period.year, period.month + 1),
          ),
        );

  final DateTime period;
  final List<ReceiptRecord> records;

  int get total => records.isEmpty ? 0 : ReceiptAnalytics.total(records);
  List<ExpenseGroup> get pockets =>
      records.isEmpty ? const [] : ReceiptAnalytics.groups(records, byPocket: true);
  List<ExpenseGroup> get categories =>
      records.isEmpty ? const [] : ReceiptAnalytics.groups(records, byPocket: false);

  String get label =>
      '1 ${monthNames[period.month - 1]}-${dateLabel(DateTime(period.year, period.month + 1, 0))}';
}

/// Entry point: navigate here instead of directly to PortfolioScreen.
class FiturPortfolio extends StatefulWidget {
  const FiturPortfolio({
    super.key,
    this.repository,
    this.userId,
    this.initialPeriod,
    this.maxMonthsBack = 6,
  });

  final ReceiptRepository? repository;
  final String? userId;
  final DateTime? initialPeriod;
  final int maxMonthsBack;

  @override
  State<FiturPortfolio> createState() => _FiturPortfolioState();
}

class _FiturPortfolioState extends State<FiturPortfolio> {
  static const int _monthSpan = 6;

  late DateTime _maxPeriod;
  late DateTime _minPeriod;
  late DateTime _period;
  late Future<List<ReceiptRecord>> _future;
  bool _initialized = false;

  DateTime _normalizeMonth(DateTime date) => DateTime(date.year, date.month);

  DateTime _addMonths(DateTime month, int offset) =>
      DateTime(month.year, month.month + offset);

  int _monthIndexDiff(DateTime a, DateTime b) =>
      (a.year - b.year) * 12 + (a.month - b.month);

  DateTime _clampPeriod(DateTime target) {
    final normalized = _normalizeMonth(target);
    if (normalized.isBefore(_minPeriod)) return _minPeriod;
    if (normalized.isAfter(_maxPeriod)) return _maxPeriod;
    return normalized;
  }

  @override
  void initState() {
    super.initState();
    final nowMonth = _normalizeMonth(DateTime.now());
    _maxPeriod = nowMonth;
    _minPeriod = _addMonths(nowMonth, -(_monthSpan - 1));
    _period = _clampPeriod(widget.initialPeriod ?? nowMonth);
    _load(notify: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      return;
    }
    _load(notify: true);
  }

  void _load({bool notify = true}) {
    final repository = widget.repository ?? AnalyticsSource.repository;
    final userId = widget.userId ?? AnalyticsSource.userId;
    final nextFuture = Future.sync(() => repository.fetch(userId));
    if (notify && mounted) {
      setState(() => _future = nextFuture);
    } else {
      _future = nextFuture;
    }
  }

  void _move(int offset) => setState(() {
        _period = _clampPeriod(_addMonths(_period, offset));
      });

  void _selectMonthIndex(int index) {
    final clampedIndex = index.clamp(0, _monthSpan - 1);
    setState(() {
      _period = _addMonths(_minPeriod, clampedIndex);
    });
  }

  List<String> get _availableMonths => List.generate(
        _monthSpan,
        (i) {
          final m = _addMonths(_minPeriod, i);
          return monthNames[m.month - 1];
        },
      );

  int get _selectedMonthIndex =>
      _monthIndexDiff(_period, _minPeriod).clamp(0, _monthSpan - 1);

  List<ui.PortfolioDisplayItem> _toDisplayItems(List<ExpenseGroup> groups) {
    return groups
        .map(
          (g) => ui.PortfolioDisplayItem(
            name: g.name,
            amount: rupiah(g.total),
            numericValue: g.total.toDouble(),
            transactions: 'From ${g.count} transactions',
            color: Colors.transparent,
          ),
        )
        .toList();
  }

  void _seeAll(PortfolioSnapshot data, String name) {
    final groups = [...data.pockets, ...data.categories]
        .where((g) => g.name == name);
    final matches = <String, ReceiptRecord>{};
    for (final group in groups) {
      for (final record in group.records) {
        matches[record.id] = record;
      }
    }
    final records = matches.values.toList()
      ..sort(
        (a, b) => ReceiptAnalytics.actualReceiptDate(b)
            .compareTo(ReceiptAnalytics.actualReceiptDate(a)),
      );

    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          children: [
            ListTile(
              title: Text(name),
              subtitle: Text(rupiah(ReceiptAnalytics.total(records))),
            ),
            Expanded(
              child: records.isEmpty
                  ? const Center(child: Text('No transactions in this period'))
                  : ListView.builder(
                      itemCount: records.length,
                      itemBuilder: (context, i) {
                        final r = records[i];
                        return ListTile(
                          title: Text(r.merchant),
                          subtitle:
                              Text(dateLabel(ReceiptAnalytics.actualReceiptDate(r))),
                          trailing: Text(rupiah(r.amount)),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<ReceiptRecord>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Scaffold(
              appBar: AppBar(),
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to load transactions'),
                    TextButton(
                      onPressed: () => _load(notify: true),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          final data = PortfolioSnapshot(
            _period,
            snapshot.data ?? const <ReceiptRecord>[],
          );
          return ui.PortfolioScreen(
            period: data.label,
            expenses: rupiah(data.total),
            categories: _toDisplayItems(data.categories),
            pockets: _toDisplayItems(data.pockets),
            months: _availableMonths,
            selectedMonthIndex: _selectedMonthIndex,
            onMonthSelected: _selectMonthIndex,
            onPreviousPeriod:
                _period.isAfter(_minPeriod) ? () => _move(-1) : null,
            onNextPeriod:
                _period.isBefore(_maxPeriod) ? () => _move(1) : null,
            onSeeAll: (name) => _seeAll(data, name),
          );
        },
      );
}