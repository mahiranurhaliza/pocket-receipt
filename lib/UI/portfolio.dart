import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'piechart.dart';

class PortfolioColors {
  static const Color transportRed = Color(0xFFE53935); // Merah
  static const Color billsYellow = Color(0xFFFFED7E);
  static const Color topUpsPurple = Color(0xFFD2BFEE);
  static const Color foodBeveragesPink = Color(0xFFFF9FC6);
  static const Color shoppingCyan = Color(0xFF70E5F2);

  static const Color cashDarkGreen = Color(0xFF1B5E20); // Hijau Tua
  static const Color gopayCyan = Color(0xFF00ACC1); // Cyan
  static const Color ovoLightPurple = Color(0xFFAB47BC); // Ungu Muda
  static const Color danaBlue = Color(0xFF1E88E5); // Biru
  static const Color shopeepayOrange = Color(0xFFFB8C00); // Jingga
  static const Color bcaDarkPurple = Color(0xFF4A148C); // Ungu Tua
  static const Color bniPastelOrange = Color(0xFFFFCC80); // Jingga Pastel
  static const Color briNavy = Color(0xFF0D1B4C); // Navy
  static const Color mandiriGold = Color(0xFFFBC02D); // Kuning Keemasan
  static const Color defaultNeutral = Color(0xFF90A4AE);

  static Color? forCategory(String name) {
    switch (name.trim().toLowerCase()) {
      case 'transport':
      case 'transportation':
        return transportRed;
      case 'bills':
        return billsYellow;
      case 'top-ups':
      case 'top ups':
      case 'topup':
      case 'top up':
        return topUpsPurple;
      case 'food & beverages':
      case 'food and beverages':
      case 'food & beverage':
      case 'food':
        return foodBeveragesPink;
      case 'shopping':
        return shoppingCyan;
      default:
        return null;
    }
  }

  static Color? forPocket(String name) {
    switch (name.trim().toLowerCase()) {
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
        return null;
    }
  }

  static Color resolve(String name, Color fallback, {required bool isPocket}) {
    final safeFallback = fallback == Colors.transparent ? defaultNeutral : fallback;
    if (isPocket) {
      return forPocket(name) ?? forCategory(name) ?? safeFallback;
    }
    return forCategory(name) ?? forPocket(name) ?? safeFallback;
  }
}

class PortfolioDisplayItem {
  const PortfolioDisplayItem({
    required this.name,
    required this.amount,
    required this.numericValue,
    required this.transactions,
    required this.color,
  });

  final String name;
  final String amount;
  final double numericValue;
  final String transactions;
  final Color color;
}

class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({
    super.key,
    this.period = '',
    this.expenses = 'Rp0',
    this.categories = const [],
    this.pockets = const [],
    this.months = const [],
    this.selectedMonthIndex = 0,
    this.onMonthSelected,
    this.onPreviousPeriod,
    this.onNextPeriod,
    this.onSeeAll,
  });

  final String period;
  final String expenses;
  final List<PortfolioDisplayItem> categories;
  final List<PortfolioDisplayItem> pockets;
  final List<String> months;
  final int selectedMonthIndex;
  final ValueChanged<int>? onMonthSelected;
  final VoidCallback? onPreviousPeriod;
  final VoidCallback? onNextPeriod;
  final ValueChanged<String>? onSeeAll;

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen> {
  final _pageController = PageController();
  int _selectedIndex = 0;

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoryItems = widget.categories;
    final pocketItems = widget.pockets;
    final hasMonthSelector =
        widget.months.isNotEmpty && widget.onMonthSelected != null;

    return Scaffold(
      backgroundColor: const Color(0xFFDDDDDD),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final pageHeight = constraints.maxHeight < 900
              ? 900.0
              : constraints.maxHeight;
          final contentWidth =
              (constraints.maxWidth - 50).clamp(0.0, 440.0).toDouble();
          final contentLeft = (constraints.maxWidth - contentWidth) / 2;
          final bodyWidth = contentWidth.clamp(0.0, 350.0).toDouble();

          const monthSelectorTop = 200.0;
          final tabsTop = hasMonthSelector ? 242.0 : 200.0;
          final contentTop = hasMonthSelector ? 292.0 : 270.0;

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
                    top: 40,
                    left: contentLeft,
                    width: contentWidth,
                    child: _Header(
                      onBack: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  Positioned(
                    top: 90,
                    left: contentLeft,
                    width: contentWidth,
                    child: _PeriodCard(
                      period: widget.period,
                      expenses: widget.expenses,
                      onPrevious: widget.onPreviousPeriod,
                      onNext: widget.onNextPeriod,
                    ),
                  ),
                  if (hasMonthSelector)
                    Positioned(
                      top: monthSelectorTop,
                      left: contentLeft,
                      width: contentWidth,
                      height: 30,
                      child: _PortfolioMonthSelector(
                        months: widget.months,
                        selectedIndex: widget.selectedMonthIndex,
                        onSelected: widget.onMonthSelected!,
                      ),
                    ),
                  Positioned(
                    top: tabsTop,
                    left: contentLeft,
                    width: contentWidth,
                    child: _SlidingTabs(
                      selectedIndex: _selectedIndex,
                      onSelected: _selectTab,
                    ),
                  ),
                  Positioned(
                    top: contentTop,
                    left: contentLeft + (contentWidth - bodyWidth) / 2,
                    width: bodyWidth,
                    height: 630,
                    child: ClipRect(
                      child: PageView(
                        controller: _pageController,
                        onPageChanged: (index) {
                          if (_selectedIndex != index) {
                            setState(() => _selectedIndex = index);
                          }
                        },
                        children: [
                          _PortfolioContent(
                            items: categoryItems,
                            isPocket: false,
                            onSeeAll: widget.onSeeAll,
                          ),
                          _PortfolioContent(
                            items: pocketItems,
                            isPocket: true,
                            onSeeAll: widget.onSeeAll,
                          ),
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

class _PortfolioMonthSelector extends StatelessWidget {
  const _PortfolioMonthSelector({
    required this.months,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> months;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < months.length; i++) ...[
            _PortfolioMonthPill(
              label: months[i],
              selected: i == selectedIndex,
              onPressed: () => onSelected(i),
            ),
            if (i != months.length - 1) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

class _PortfolioMonthPill extends StatelessWidget {
  const _PortfolioMonthPill({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFD2BFEE) : const Color(0xFFF8F8F8),
      borderRadius: BorderRadius.circular(100),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(100),
        child: SizedBox(
          width: 58,
          height: 30,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF1E1E1E),
                fontFamily: 'Bricolage Grotesque',
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ),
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
            'Your portfolio',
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

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.period,
    required this.expenses,
    this.onPrevious,
    this.onNext,
  });

  final String period;
  final String expenses;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 100,
      padding: const EdgeInsets.fromLTRB(5, 4, 5, 5),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(248, 248, 248, 0.87),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 45,
            child: Row(
              children: [
                _PeriodArrow(
                  asset: 'assets/0da99.svg',
                  onPressed: onPrevious,
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Period',
                        style: TextStyle(
                          color: Color(0xFF1E1E1E),
                          fontFamily: 'Bricolage Grotesque',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.05,
                        ),
                      ),
                      Text(
                        period,
                        style: const TextStyle(
                          color: Color(0xFF1E1E1E),
                          fontFamily: 'Bricolage Grotesque',
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          height: 1.05,
                        ),
                      ),
                    ],
                  ),
                ),
                _PeriodArrow(
                  asset: 'assets/d88c0.svg',
                  onPressed: onNext,
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFBDBDB),
              border: Border.all(color: const Color(0xFFE42525)),
              borderRadius: BorderRadius.circular(40),
            ),
            child: Text(
              expenses,
              style: const TextStyle(
                color: Color(0xFFE42525),
                fontFamily: 'Bricolage Grotesque',
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodArrow extends StatelessWidget {
  const _PeriodArrow({required this.asset, this.onPressed});

  final String asset;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(20),
        child: Center(
          child: SvgPicture.asset(asset, width: 12, height: 9),
        ),
      ),
    );
  }
}

class _SlidingTabs extends StatelessWidget {
  const _SlidingTabs({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(248, 248, 248, 0.87),
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pillWidth = (constraints.maxWidth - 10) / 2;
          return Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
                alignment: selectedIndex == 0
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  width: pillWidth,
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color.fromRGBO(255, 179, 87, 0.8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
              Row(
                children: [
                  _TabButton(
                    label: 'Category',
                    onPressed: () => onSelected(0),
                  ),
                  _TabButton(
                    label: 'Pocket',
                    onPressed: () => onSelected(1),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(20),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF1E1E1E),
              fontFamily: 'Bricolage Grotesque',
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _PortfolioContent extends StatelessWidget {
  const _PortfolioContent({
    required this.items,
    required this.isPocket,
    this.onSeeAll,
  });

  final List<PortfolioDisplayItem> items;
  final bool isPocket;
  final ValueChanged<String>? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final coloredItems = items
        .map(
          (item) => PortfolioDisplayItem(
            name: item.name,
            amount: item.amount,
            numericValue: item.numericValue,
            transactions: item.transactions,
            color: PortfolioColors.resolve(
              item.name,
              item.color,
              isPocket: isPocket,
            ),
          ),
        )
        .toList();

    final pieData = coloredItems.isNotEmpty
        ? coloredItems
            .map(
              (item) => PieCategoryData(
                label: item.name,
                value: item.numericValue,
                color: item.color,
              ),
            )
            .toList()
        : [
            PieCategoryData(
              label: '',
              value: 1,
              color: const Color(0xFFE5E5E5),
            ),
          ];

    return Column(
      children: [
        ResponsivePieChart(
          categories: pieData,
          chartSize: 200,
        ),
        const SizedBox(height: 30),
        ...List.generate(
          coloredItems.length,
          (index) => _PortfolioRow(
            item: coloredItems[index],
            showTopBorder: index != 0,
            onSeeAll: onSeeAll == null
                ? null
                : () => onSeeAll!(coloredItems[index].name),
          ),
        ),
      ],
    );
  }
}

class _PortfolioRow extends StatelessWidget {
  const _PortfolioRow({
    required this.item,
    required this.showTopBorder,
    this.onSeeAll,
  });

  final PortfolioDisplayItem item;
  final bool showTopBorder;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        border: showTopBorder
            ? const Border(top: BorderSide(color: Color(0xFF1E1E1E)))
            : null,
      ),
      padding: const EdgeInsets.fromLTRB(12, 6, 9, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 15,
            height: 15,
            margin: const EdgeInsets.only(top: 5),
            color: item.color,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: Color(0xFF1E1E1E),
                    fontFamily: 'Bricolage Grotesque',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                Text(
                  item.amount,
                  style: _detailStyle,
                ),
                Text(
                  item.transactions,
                  style: _detailStyle,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF1E1E1E),
              padding: const EdgeInsets.fromLTRB(8, 18, 0, 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'See all',
              style: TextStyle(
                fontFamily: 'Bricolage Grotesque',
                fontSize: 15,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _detailStyle = TextStyle(
    color: Color(0xFF1E1E1E),
    fontFamily: 'Bricolage Grotesque',
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );
}