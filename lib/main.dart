import 'package:flutter/material.dart';

import '../database/database_service.dart';
import '../fitur_history/history_feature_page.dart';
import '../backend/fitur_portfolio.dart';
import '../fitur_scan/scan_feature_page.dart';
import '../backend/fitur_statistic.dart';
import '../UI/home.dart';
import '../database/auth_flow.dart';

import 'database/database_service.dart';
import 'fitur_history/history_feature_page.dart';
import 'backend/fitur_portfolio.dart';
import 'fitur_scan/scan_feature_page.dart';
import 'backend/fitur_statistic.dart';
import 'UI/home.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseService.instance.database;
  await AuthService().database;
  
  runApp(const PocketReceiptApp());
}

class PocketReceiptApp extends StatelessWidget {
  const PocketReceiptApp({super.key});

  static const String homeRoute = '/home';
  static const String historyRoute = '/history';
  static const String scanRoute = '/scan';
  static const String portfolioRoute = '/portfolio';
  static const String statisticRoute = '/statistic';

  static void _bindActiveUser(String? userId) {
    final cleanId = (userId ?? '').trim();
    DatabaseService.currentUserId = cleanId;
    AnalyticsSource.userId = cleanId;
  }

  static Widget _buildHome(
    BuildContext context, {
    String? userId,
    String userName = 'You',
    VoidCallback? onProfileTap,
  }) {
    _bindActiveUser(userId);
    return _UserHomeContainer(
      userId: (userId ?? '').trim(),
      userName: userName,
      onProfileTap: onProfileTap,
    );
  }

  static Widget _buildHomeFromNotifier(BuildContext context) {
    final snapshot = AuthService.activeSessionNotifier.value;
    final user = snapshot.user;
    final resolvedUserId =
        user?.id?.toString() ?? user?.email ?? AnalyticsSource.userId ?? '';
    final resolvedName =
        (user?.name.trim().isNotEmpty ?? false) ? user!.name.trim() : 'You';

    return _buildHome(
      context,
      userId: resolvedUserId,
      userName: resolvedName,
      onProfileTap: () {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (authContext) => AuthFlowScreen(
              initialSource: snapshot.entrySource ?? AuthEntrySource.login,
              onSignedOut: () => _bindActiveUser(null),
              onAuthenticated: (ctx, activeUser, onLogoutRequested) =>
                  _buildHome(
                ctx,
                userId: activeUser.id?.toString() ?? activeUser.email,
                userName: activeUser.name,
                onProfileTap: onLogoutRequested,
              ),
            ),
          ),
          (route) => false,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Pocket Receipt',
      theme: ThemeData(
        fontFamily: 'Bricolage Grotesque',
      ),

      home: AuthFlowScreen(
        onSignedOut: () => _bindActiveUser(null),
        onAuthenticated: (authContext, user, onLogoutRequested) => _buildHome(
          authContext,
          userId: user.id?.toString() ?? user.email,
          userName: user.name,
          onProfileTap: onLogoutRequested,
        ),
      ),
      routes: {
        homeRoute: (context) => _buildHomeFromNotifier(context),
        historyRoute: (_) => const HistoryFeaturePage(),
        scanRoute: (_) => const ScanFeaturePage(),
        portfolioRoute: (_) => FiturPortfolio(userId: AnalyticsSource.userId),
        statisticRoute: (_) => FiturStatistic(userId: AnalyticsSource.userId),
      },
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case homeRoute:
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (context) => _buildHomeFromNotifier(context),
            );
          case historyRoute:
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const HistoryFeaturePage(),
            );
          case scanRoute:
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const ScanFeaturePage(),
            );
          case portfolioRoute:
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => FiturPortfolio(userId: AnalyticsSource.userId),
            );
          case statisticRoute:
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => FiturStatistic(userId: AnalyticsSource.userId),
            );
          default:
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (fallbackContext) => AuthFlowScreen(
                onSignedOut: () => _bindActiveUser(null),
                onAuthenticated: (authContext, user, onLogoutRequested) =>
                    _buildHome(
                  authContext,
                  userId: user.id?.toString() ?? user.email,
                  userName: user.name,
                  onProfileTap: onLogoutRequested,
                ),
              ),
            );
        }
      },
    );
  }
}

class _UserHomeContainer extends StatefulWidget {
  const _UserHomeContainer({
    required this.userId,
    required this.userName,
    this.onProfileTap,
  });

  final String userId;
  final String userName;
  final VoidCallback? onProfileTap;

  @override
  State<_UserHomeContainer> createState() => _UserHomeContainerState();
}

class _UserHomeContainerState extends State<_UserHomeContainer> {
  int _monthlyExpense = 0;

  @override
  void initState() {
    super.initState();
    _refreshSummary();
  }

  @override
  void didUpdateWidget(covariant _UserHomeContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _refreshSummary();
    }
  }

  Future<void> _refreshSummary() async {
    final now = DateTime.now();
    final receipts = await DatabaseService.instance.getReceiptsByMonth(
      year: now.year,
      month: now.month,
      userId: widget.userId,
    );
    final total = receipts.fold<int>(
      0,
      (sum, r) =>
          sum +
          (r.totalAmount.isFinite && r.totalAmount > 0
              ? r.totalAmount.round()
              : 0),
    );
    if (!mounted) return;
    setState(() {
      _monthlyExpense = total;
    });
  }

  String _currentPeriodLabel() {
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final monthShort = monthNames[now.month - 1];
    return '1 $monthShort-$lastDay $monthShort ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      userName: widget.userName,
      period: _currentPeriodLabel(),
      expenses: rupiah(_monthlyExpense),
      onProfileTap: widget.onProfileTap,
      onHistory: () async {
        await Navigator.of(context).pushNamed(PocketReceiptApp.historyRoute);
        _refreshSummary();
      },
      onScan: () async {
        await Navigator.of(context).pushNamed(PocketReceiptApp.scanRoute);
        _refreshSummary();
      },
      onPortfolio: () async {
        await Navigator.of(context).pushNamed(PocketReceiptApp.portfolioRoute);
        _refreshSummary();
      },
      onStatistic: () async {
        await Navigator.of(context).pushNamed(PocketReceiptApp.statisticRoute);
        _refreshSummary();
      },

      home: Builder(
        builder: (context) => HomeScreen(
          onHistory: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const HistoryFeaturePage(),
              ),
            );
          },
          onScan: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ScanFeaturePage(),
              ),
            );
          },
          onPortfolio: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const FiturPortfolio(),
              ),
            );
          },
          onStatistic: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const FiturStatistic(),
              ),
            );
          },
        ),
      ),
    );
  }
}