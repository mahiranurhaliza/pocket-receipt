import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'barchart.dart';

class StatisticColors {
  static const Color transportRed = Color(0xFFE53935);

  static const Color cashDarkGreen = Color(0xFF1B5E20);
  static const Color gopayCyan = Color(0xFF00ACC1);
  static const Color ovoLightPurple = Color(0xFFAB47BC);
  static const Color danaBlue = Color(0xFF1E88E5);
  static const Color shopeepayOrange = Color(0xFFFB8C00);
  static const Color bcaDarkPurple = Color(0xFF4A148C);
  static const Color bniPastelOrange = Color(0xFFFFCC80);
  static const Color briNavy = Color(0xFF0D1B4C);
  static const Color mandiriGold = Color(0xFFFBC02D);

  static Color resolve({
    String? category,
    String? pocket,
    Color fallback = const Color(0xFF607D8B),
  }) {
    final cat = (category ?? '').trim().toLowerCase();
    if (cat == 'transport' || cat == 'transportation') {
      return transportRed;
    }

    final pck = (pocket ?? '').trim().toLowerCase();
    switch (pck) {
      case 'cash':
        return cashDarkGreen;
      case 'gopay':
        return gopayCyan;
      case 'ovo':
        return ovoLightPurple;
      case 'dana':
        return danaBlue;
      case 'shopeepay':
        return shopeepayOrange;
      case 'bca':
        return bcaDarkPurple;
      case 'bni':
        return bniPastelOrange;
      case 'bri':
        return briNavy;
      case 'mandiri':
        return mandiriGold;
      default:
        return fallback;
    }
  }
}

class StatisticDayItem {
  const StatisticDayItem({
    required this.dateLabel,
    required this.transactions,
  });

  final String dateLabel;
  final List<StatisticTransactionItem> transactions;
}

class StatisticTransactionItem {
  const StatisticTransactionItem({
    required this.merchant,
    required this.amountText,
    required this.source,
    required this.color,
    this.category,
  });

  final String merchant;
  final String amountText;
  final String source;
  final Color color;
  final String? category;
}

class StatisticScreen extends StatefulWidget {
  const StatisticScreen({
    super.key,
    this.title = 'This week expense',
    this.totalExpense = 'Rp0',
    this.maxValue = 40000,
    this.weeklyItems = const [],
    this.dayCards = const [],
    this.dayCardsByWeek = const {},
    this.weekTitles = const [],
    this.weekTotals = const [],
    this.initialSelectedWeekIndex = 7,
  });

  final String title;
  final String totalExpense;
  final double maxValue;
  final List<BarChartDataData> weeklyItems;
  final List<StatisticDayItem> dayCards;
  final Map<int, List<StatisticDayItem>> dayCardsByWeek;
  final List<String> weekTitles;
  final List<String> weekTotals;
  final int initialSelectedWeekIndex;

  static const List<BarChartDataData> _defaultWeeklyData = [
    BarChartDataData(label: 'W2 Nov', value: 120000, isThisMonth: false),
    BarChartDataData(label: 'W3 Nov', value: 165000, isThisMonth: false),
    BarChartDataData(label: 'W4 Nov', value: 220000, isThisMonth: false),
    BarChartDataData(label: 'W5 Nov', value: 185000, isThisMonth: false),
    BarChartDataData(label: 'W1 Dec', value: 150000, isThisMonth: true),
    BarChartDataData(label: 'W2 Dec', value: 330000, isThisMonth: true),
    BarChartDataData(label: 'W3 Dec', value: 275000, isThisMonth: true),
    BarChartDataData(
      label: 'W4 Dec',
      value: 375000,
      isThisMonth: true,
      isSelected: true,
    ),
  ];

  static const List<StatisticTransactionItem> _defaultTransactions = [
    StatisticTransactionItem(
      merchant: 'KANTIN GEDUNG BIRU\nPPBS',
      amountText: 'Rp9.972.000',
      source: 'BNI',
      color: StatisticColors.bniPastelOrange,
    ),
    StatisticTransactionItem(
      merchant: 'KANTIN GEDUNG BIRU\nPPBS',
      amountText: 'Rp9.972.000',
      source: 'GoPay',
      color: StatisticColors.gopayCyan,
    ),
    StatisticTransactionItem(
      merchant: 'KANTIN GEDUNG BIRU\nPPBS',
      amountText: 'Rp9.972.000',
      source: 'ShopeePay',
      color: StatisticColors.shopeepayOrange,
    ),
  ];

  static const List<StatisticDayItem> _defaultDayCards = [
    StatisticDayItem(
      dateLabel: 'Tuesday, 20 Oct 2026',
      transactions: _defaultTransactions,
    ),
    StatisticDayItem(
      dateLabel: 'Tuesday, 20 Oct 2026',
      transactions: _defaultTransactions,
    ),
  ];

  @override
  State<StatisticScreen> createState() => _StatisticScreenState();
}

class _StatisticScreenState extends State<StatisticScreen> {
  late int _selectedWeekIndex;

  @override
  void initState() {
    super.initState();
    _selectedWeekIndex = widget.initialSelectedWeekIndex.clamp(0, 7);
  }

  @override
  void didUpdateWidget(covariant StatisticScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSelectedWeekIndex != widget.initialSelectedWeekIndex) {
      _selectedWeekIndex = widget.initialSelectedWeekIndex.clamp(0, 7);
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseWeeklyItems =
        widget.weeklyItems.isNotEmpty ? widget.weeklyItems : StatisticScreen._defaultWeeklyData;
    final safeIndex = _selectedWeekIndex.clamp(0, baseWeeklyItems.length - 1);

    final updatedWeeklyItems = List.generate(baseWeeklyItems.length, (i) {
      final item = baseWeeklyItems[i];
      return BarChartDataData(
        label: item.label,
        value: item.value,
        isThisMonth: item.isThisMonth,
        isSelected: i == safeIndex,
      );
    });

    final activeTitle = (safeIndex < widget.weekTitles.length)
        ? widget.weekTitles[safeIndex]
        : widget.title;

    final activeTotal = (safeIndex < widget.weekTotals.length)
        ? widget.weekTotals[safeIndex]
        : widget.totalExpense;

    final activeDayCards = widget.dayCardsByWeek.containsKey(safeIndex)
        ? widget.dayCardsByWeek[safeIndex]!
        : (widget.dayCards.isNotEmpty ? widget.dayCards : StatisticScreen._defaultDayCards);

    return Scaffold(
      backgroundColor: const Color(0xFFDDDDDD),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth =
              (constraints.maxWidth - 50).clamp(0.0, 355.0).toDouble();
          final contentLeft = (constraints.maxWidth - contentWidth) / 2;
          final pageHeight =
              constraints.maxHeight < 900 ? 900.0 : constraints.maxHeight;

          return SingleChildScrollView(
            child: SizedBox(
              width: constraints.maxWidth,
              height: pageHeight,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    left: constraints.maxWidth * 0.45,
                    top: -34,
                    child: Container(
                      width: constraints.maxWidth * 0.7,
                      height: constraints.maxWidth * 0.7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 0.5,
                          colors: [
                            Color(0xFFFFEC5C),
                            Color(0x00FFEC5C),
                          ],
                          stops: [0.0, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: constraints.maxWidth * 0.05,
                    top: -9,
                    child: Container(
                      width: constraints.maxWidth * 0.7,
                      height: constraints.maxWidth * 0.7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 0.5,
                          colors: [
                            Color(0xFFFFB357),
                            Color(0x00FFB357),
                          ],
                          stops: [0.0, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -constraints.maxWidth * 0.2,
                    top: -63,
                    child: Container(
                      width: constraints.maxWidth * 0.7,
                      height: constraints.maxWidth * 0.7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: 0.5,
                          colors: [
                            Color(0xFFB696E3),
                            Color(0x00B696E3),
                          ],
                          stops: [0.0, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    width: constraints.maxWidth,
                    height: pageHeight,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0x55F8F8F8),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -63,
                    left: (constraints.maxWidth - 578) / 2,
                    child: SvgPicture.asset(
                      'assets/8cb8f.svg',
                      width: 578,
                      height: 966,
                      fit: BoxFit.fill,
                    ),
                  ),
                  Positioned.fill(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        contentLeft,
                        40,
                        contentLeft,
                        40,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Header(
                            onBack: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(height: 10),
                          ResponsiveBarChart(
                            items: updatedWeeklyItems,
                            title: activeTitle,
                            totalExpense: activeTotal,
                            maxValue: widget.maxValue,
                            onItemSelected: (index) {
                              setState(() => _selectedWeekIndex = index);
                            },
                          ),
                          if (activeDayCards.isEmpty) ...[
                            const SizedBox(height: 25),
                            const _DayCard(
                              day: StatisticDayItem(
                                dateLabel: 'No receipts in this week',
                                transactions: [],
                              ),
                            ),
                          ] else
                            for (final day in activeDayCards) ...[
                              const SizedBox(height: 25),
                              _DayCard(day: day),
                            ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          SizedBox(
            width: 22,
            height: 40,
            child: InkWell(
              onTap: onBack,
              child: Center(
                child: SvgPicture.asset(
                  'assets/icons/back.svg',
                  width: 22,
                  height: 17,
                ),
              ),
            ),
          ),
          const SizedBox(width: 11),
          const Text(
            'Your statistic',
            style: TextStyle(
              color: Color(0xFF1E1E1E),
              fontFamily: 'Bricolage Grotesque',
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day});

  final StatisticDayItem day;

  @override
  Widget build(BuildContext context) {
    final rowCount = day.transactions.isEmpty ? 1 : day.transactions.length;
    final cardHeight = 41.0 + (rowCount * 69.6666666667);

    return Container(
      height: cardHeight,
      decoration: BoxDecoration(
        color: const Color(0xFFF8F8F8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(
                  day.dateLabel,
                  style: const TextStyle(
                    color: Color(0xFF1E1E1E),
                    fontFamily: 'Bricolage Grotesque',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          SvgPicture.asset(
            'assets/0029e.svg',
            width: 355,
            height: 1,
            fit: BoxFit.fill,
          ),
          if (day.transactions.isEmpty)
            const SizedBox(
              height: 69.6666666667,
              child: Center(
                child: Text(
                  'No transactions',
                  style: TextStyle(
                    color: Color(0xFF1E1E1E),
                    fontFamily: 'Bricolage Grotesque',
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            )
          else
            for (var index = 0; index < day.transactions.length; index++)
              _TransactionRow(
                transaction: day.transactions[index],
                showDivider: index != day.transactions.length - 1,
                dividerAsset:
                    index == 0 ? 'assets/e2b93.svg' : 'assets/8947c.svg',
              ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.transaction,
    required this.showDivider,
    required this.dividerAsset,
  });

  final StatisticTransactionItem transaction;
  final bool showDivider;
  final String dividerAsset;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = StatisticColors.resolve(
      category: transaction.category,
      pocket: transaction.source,
      fallback: transaction.color,
    );

    return SizedBox(
      height: 69.6666666667,
      child: Stack(
        children: [
          Positioned(
            left: 10,
            top: 12,
            child: SvgPicture.asset(
              'assets/3a2fc.svg',
              width: 43.205,
              height: 43.205,
            ),
          ),
          Positioned(
            left: 60,
            top: 14,
            width: 180,
            child: Text(
              transaction.merchant,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF1E1E1E),
                fontFamily: 'Bricolage Grotesque',
                fontSize: 15,
                fontWeight: FontWeight.w400,
                height: 1.2,
              ),
            ),
          ),
          Positioned(
            right: 11,
            top: 10,
            width: 100,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  transaction.amountText,
                  maxLines: 1,
                  style: const TextStyle(
                    color: Color(0xFF1E1E1E),
                    fontFamily: 'Bricolage Grotesque',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      width: 14.042,
                      height: 14.042,
                      color: resolvedColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      transaction.source,
                      style: const TextStyle(
                        color: Color(0xFF1E1E1E),
                        fontFamily: 'Bricolage Grotesque',
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (showDivider)
            Positioned(
              left: 57,
              right: 13,
              bottom: 0,
              child: SvgPicture.asset(
                dividerAsset,
                width: 285,
                height: 1,
                fit: BoxFit.fill,
              ),
            ),
        ],
      ),
    );
  }
}