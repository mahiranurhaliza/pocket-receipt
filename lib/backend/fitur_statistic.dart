import 'package:flutter/material.dart';

import '../UI/barchart.dart';
import '../UI/statistic.dart' as ui;
import 'fitur_portfolio.dart';

Color expenseColor(String name, {String? category}) {
  final cat = (category ?? '').trim().toLowerCase();
  if (cat == 'transport' || cat == 'transportation') {
    return const Color(0xFFE53935);
  }

  switch (name.trim().toLowerCase()) {
    case 'transport':
    case 'transportation':
      return const Color(0xFFE53935);
    case 'cash':
      return const Color(0xFF1B5E20);
    case 'gopay':
      return const Color(0xFF00ACC1);
    case 'ovo':
      return const Color(0xFFAB47BC);
    case 'dana':
      return const Color(0xFF1E88E5);
    case 'shopeepay':
      return const Color(0xFFFB8C00);
    case 'bca':
      return const Color(0xFF4A148C);
    case 'bni':
      return const Color(0xFFFFCC80);
    case 'bri':
      return const Color(0xFF0D1B4C);
    case 'mandiri':
      return const Color(0xFFFBC02D);
    case 'bills':
      return const Color(0xFFFFED7E);
    case 'top-ups':
      return const Color(0xFFD2BFEE);
    case 'food & beverages':
      return const Color(0xFFFF9FC6);
    case 'shopping':
      return const Color(0xFF70E5F2);
    default:
      return Colors.blueGrey;
  }
}

DateTime _parseReceiptDateFromNote(String note, DateTime fallback) {
  final text = note.trim();
  if (text.isEmpty) return fallback;

  const months = <String, int>{
    'jan': 1, 'januari': 1,
    'feb': 2, 'februari': 2,
    'mar': 3, 'maret': 3,
    'apr': 4, 'april': 4,
    'may': 5, 'mei': 5,
    'jun': 6, 'juni': 6,
    'jul': 7, 'juli': 7,
    'aug': 8, 'agu': 8, 'agustus': 8,
    'sep': 9, 'september': 9,
    'oct': 10, 'okt': 10, 'oktober': 10,
    'nov': 11, 'nop': 11, 'november': 11,
    'dec': 12, 'des': 12, 'desember': 12,
  };

  final isoMatch =
      RegExp(r'\b(\d{4})[-/](\d{1,2})[-/](\d{1,2})\b').firstMatch(text);
  if (isoMatch != null) {
    final y = int.tryParse(isoMatch.group(1)!);
    final m = int.tryParse(isoMatch.group(2)!);
    final d = int.tryParse(isoMatch.group(3)!);
    if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
      return DateTime(y, m, d);
    }
  }

  final dmyNumMatch =
      RegExp(r'\b(\d{1,2})[-/](\d{1,2})[-/](\d{4})\b').firstMatch(text);
  if (dmyNumMatch != null) {
    final d = int.tryParse(dmyNumMatch.group(1)!);
    final m = int.tryParse(dmyNumMatch.group(2)!);
    final y = int.tryParse(dmyNumMatch.group(3)!);
    if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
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

class AnalyticsLoader extends StatefulWidget {
  final Widget Function(BuildContext, List<ReceiptRecord>) builder;

  const AnalyticsLoader({super.key, required this.builder});

  @override
  State<AnalyticsLoader> createState() => _AnalyticsLoaderState();
}

class _AnalyticsLoaderState extends State<AnalyticsLoader> {
  late Future<List<ReceiptRecord>> _future;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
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
    final nextFuture = Future.sync(
      () => AnalyticsSource.repository.fetch(AnalyticsSource.userId),
    );
    if (notify && mounted) {
      setState(() => _future = nextFuture);
    } else {
      _future = nextFuture;
    }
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
          return widget.builder(context, snapshot.data ?? const []);
        },
      );
}

class _EightWeekSlot {
  const _EightWeekSlot({
    required this.start,
    required this.end,
    required this.label,
    required this.isThisMonth,
    required this.records,
  });

  final DateTime start;
  final DateTime end;
  final String label;
  final bool isThisMonth;
  final List<ReceiptRecord> records;

  int get total => records.fold<int>(0, (sum, r) => sum + r.amount);
}

class StatisticSnapshot {
  static const _monthShort = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  StatisticSnapshot(Iterable<ReceiptRecord> records, DateTime now)
      : _eightWeeks = _buildEightWeeks(records, now),
        weeks = List.unmodifiable(
          ReceiptAnalytics.weeks(
            records.where((r) => !_actualDate(r).isAfter(_day(now))),
            now,
          ),
        );

  final List<_EightWeekSlot> _eightWeeks;
  final List<ExpenseGroup> weeks;

  static DateTime _day(DateTime dt) {
    final l = dt.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static DateTime _actualDate(ReceiptRecord r) {
    final parsed = _parseReceiptDateFromNote(r.note, r.date);
    return _day(parsed);
  }

  static List<_EightWeekSlot> _buildEightWeeks(
    Iterable<ReceiptRecord> records,
    DateTime now,
  ) {
    final today = _day(now);
    final valid =
        records.where((r) => !_actualDate(r).isAfter(today)).toList();

    final reversed = <_EightWeekSlot>[];
    var cursorEnd = today;

    while (reversed.length < 8) {
      final monthStart = DateTime(cursorEnd.year, cursorEnd.month, 1);
      final mondayBasedStart =
          cursorEnd.subtract(Duration(days: cursorEnd.weekday - DateTime.monday));
      final weekStart =
          mondayBasedStart.isBefore(monthStart) ? monthStart : mondayBasedStart;

      final weekNum = ((weekStart.day - 1) ~/ 7) + 1;
      final startDay = DateTime(weekStart.year, weekStart.month, weekStart.day);
      final endDay = DateTime(cursorEnd.year, cursorEnd.month, cursorEnd.day);

      final weekRecords = valid.where((r) {
        final d = _actualDate(r);
        return !d.isBefore(startDay) && !d.isAfter(endDay);
      }).toList();

      reversed.add(
        _EightWeekSlot(
          start: startDay,
          end: endDay,
          label: 'W$weekNum ${_monthShort[cursorEnd.month]}',
          isThisMonth:
              cursorEnd.year == today.year && cursorEnd.month == today.month,
          records: weekRecords,
        ),
      );

      cursorEnd = weekStart.subtract(const Duration(days: 1));
    }

    return reversed.reversed.toList();
  }

  List<BarChartDataData> get barItems => List.generate(
        _eightWeeks.length,
        (i) => BarChartDataData(
          label: _eightWeeks[i].label,
          value: _eightWeeks[i].total.toDouble(),
          isThisMonth: _eightWeeks[i].isThisMonth,
          isSelected: i == _eightWeeks.length - 1,
        ),
      );

  List<String> get weekLabels =>
      _eightWeeks.map((w) => '${w.label} expense').toList();

  List<String> get weekTotals =>
      _eightWeeks.map((w) => rupiah(w.total)).toList();

  Map<int, List<ui.StatisticDayItem>> get dayCardsByWeek {
    final map = <int, List<ui.StatisticDayItem>>{};
    for (var i = 0; i < _eightWeeks.length; i++) {
      final slot = _eightWeeks[i];
      final sorted = slot.records.toList()
        ..sort((a, b) => _actualDate(b).compareTo(_actualDate(a)));
      final grouped = <DateTime, List<ReceiptRecord>>{};
      for (final r in sorted) {
        grouped.putIfAbsent(_actualDate(r), () => []).add(r);
      }

      map[i] = grouped.entries.map((entry) {
        final d = entry.key.toLocal();
        return ui.StatisticDayItem(
          dateLabel: dateLabel(d),
          transactions: entry.value
              .map(
                (r) => ui.StatisticTransactionItem(
                  merchant: r.merchant,
                  amountText: rupiah(r.amount),
                  source: r.pocket,
                  color: expenseColor(r.pocket, category: r.category),
                  category: r.category,
                ),
              )
              .toList(),
        );
      }).toList();
    }
    return map;
  }

  int get total => _eightWeeks.last.total;

  Map<DateTime, List<ReceiptRecord>> get days {
    final sorted = _eightWeeks.last.records.toList()
      ..sort((a, b) => _actualDate(b).compareTo(_actualDate(a)));
    final grouped = <DateTime, List<ReceiptRecord>>{};
    for (final r in sorted) {
      grouped.putIfAbsent(_actualDate(r), () => []).add(r);
    }
    return grouped;
  }

  double get maxValue {
    final max = _eightWeeks.fold<int>(0, (m, w) => w.total > m ? w.total : m);
    return max == 0 ? 40000.0 : (max / 40000).ceil() * 40000.0;
  }
}

class FiturStatistic extends StatefulWidget {
  const FiturStatistic({
    super.key,
    this.repository,
    this.userId,
    this.onCalculated,
  });

  final ReceiptRepository? repository;
  final String? userId;
  final ValueChanged<StatisticSnapshot>? onCalculated;

  @override
  State<FiturStatistic> createState() => _FiturStatisticState();
}

class _FiturStatisticState extends State<FiturStatistic> {
  late Future<StatisticSnapshot> _future;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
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
    final nextFuture = Future.sync(() async {
      final records = await repository.fetch(userId);
      final data = StatisticSnapshot(records, DateTime.now());
      if (mounted) widget.onCalculated?.call(data);
      return data;
    });

    if (notify && mounted) {
      setState(() => _future = nextFuture);
    } else {
      _future = nextFuture;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<StatisticSnapshot>(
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

          final data = snapshot.data!;
          final byWeek = data.dayCardsByWeek;
          final lastIndex = data.barItems.length - 1;

          return ui.StatisticScreen(
            totalExpense: rupiah(data.total),
            maxValue: data.maxValue,
            weeklyItems: data.barItems,
            dayCards: byWeek[lastIndex] ?? const [],
            dayCardsByWeek: byWeek,
            weekTitles: data.weekLabels,
            weekTotals: data.weekTotals,
            initialSelectedWeekIndex: lastIndex,
          );
        },
      );
}