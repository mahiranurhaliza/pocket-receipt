import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../backend/fitur_portfolio.dart';
import '../UI/home.dart';
import '../UI/login.dart';
import '../UI/signup.dart';
import '../UI/welcome.dart';
import 'auth_service.dart';
import 'database_service.dart';
import 'user_model.dart';

export 'auth_service.dart';
export 'user_model.dart';

typedef AuthenticatedHomeBuilder = Widget Function(
  BuildContext context,
  UserModel user,
  VoidCallback onLogoutRequested,
);

class AuthFlowScreen extends StatefulWidget {
  const AuthFlowScreen({
    super.key,
    this.authService,
    this.onAuthenticated,
    this.onSignedOut,
    this.initialSource,
    this.googleClientId,
    this.googleServerClientId = AuthService.defaultServerClientId,
  });

  final AuthService? authService;
  final AuthenticatedHomeBuilder? onAuthenticated;
  final VoidCallback? onSignedOut;
  final AuthEntrySource? initialSource;
  final String? googleClientId;
  final String googleServerClientId;

  @override
  State<AuthFlowScreen> createState() => _AuthFlowScreenState();
}

class _AuthFlowScreenState extends State<AuthFlowScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();
  late final Future<SessionSnapshot> _sessionFuture =
      _authService.loadSessionSnapshot();

  void _syncActiveUserContext(UserModel? user) {
    final firebaseUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    final fallbackId = user?.id?.toString().trim() ?? '';
    final resolvedId = firebaseUid.isNotEmpty ? firebaseUid : fallbackId;

    DatabaseService.currentUserId = resolvedId.isNotEmpty ? resolvedId : null;
    AnalyticsSource.userId = resolvedId;
  }

  void _clearActiveUserContext() {
    DatabaseService.currentUserId = null;
    AnalyticsSource.userId = '';
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleGoogleAuth(
    BuildContext routeContext, {
    required bool isSignup,
    required AuthEntrySource source,
  }) async {
    final result = await _authService.signInWithGoogle(
      isSignup: isSignup,
      entrySource: source,
      clientId: widget.googleClientId,
      serverClientId: widget.googleServerClientId,
    );
    if (!routeContext.mounted) return;
    if (result.success && result.user != null) {
      _syncActiveUserContext(result.user);
      _goToHome(routeContext, result.user!, source);
    } else {
      _showMessage(routeContext, result.message);
    }
  }

  Future<void> _submitSignup(
    BuildContext routeContext,
    String name,
    String email,
    String password,
  ) async {
    final result = await _authService.signUp(
      name: name,
      email: email,
      password: password,
    );
    if (!routeContext.mounted) return;
    if (result.success && result.user != null) {
      _syncActiveUserContext(result.user);
      _goToHome(routeContext, result.user!, AuthEntrySource.signup);
    } else {
      _showMessage(routeContext, result.message);
    }
  }

  Future<void> _submitLogin(
    BuildContext routeContext,
    String email,
    String password,
  ) async {
    final result = await _authService.login(
      email: email,
      password: password,
    );
    if (!routeContext.mounted) return;
    if (result.success && result.user != null) {
      _syncActiveUserContext(result.user);
      _goToHome(routeContext, result.user!, AuthEntrySource.login);
    } else {
      _showMessage(routeContext, result.message);
    }
  }

  Widget _buildSignupWidget(BuildContext routeContext) {
    return SignupScreen(
      onSubmitWithData: (name, email, password) =>
          _submitSignup(routeContext, name, email, password),
      onGoogleSignup: () => _handleGoogleAuth(
        routeContext,
        isSignup: true,
        source: AuthEntrySource.signup,
      ),
      onLogin: () => _openLogin(routeContext, replace: true),
    );
  }

  Widget _buildLoginWidget(BuildContext routeContext) {
    return LoginScreen(
      onSubmitWithData: (email, password) =>
          _submitLogin(routeContext, email, password),
      onGoogleLogin: () => _handleGoogleAuth(
        routeContext,
        isSignup: false,
        source: AuthEntrySource.login,
      ),
      onForgotPassword: () {
        _showMessage(
          routeContext,
          'Akun disimpan secara lokal; reset password via server belum tersedia.',
        );
      },
    );
  }

  Future<void> _showLogoutDialog(
    BuildContext homeContext,
    AuthEntrySource source,
  ) async {
    final shouldLogout = await showDialog<bool>(
      context: homeContext,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Konfirmasi Logout',
            style: TextStyle(fontFamily: 'Bricolage Grotesque'),
          ),
          content: const Text(
            'Apakah yakin ingin logout?',
            style: TextStyle(fontFamily: 'Bricolage Grotesque'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Cancel',
                style: TextStyle(fontFamily: 'Bricolage Grotesque'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(
                'Yes',
                style: TextStyle(fontFamily: 'Bricolage Grotesque'),
              ),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true || !homeContext.mounted) return;

    await _authService.logout();
    _clearActiveUserContext();
    widget.onSignedOut?.call();
    if (!homeContext.mounted) return;

    Navigator.of(homeContext).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (nextContext) => source == AuthEntrySource.signup
            ? _buildSignupWidget(nextContext)
            : _buildLoginWidget(nextContext),
      ),
      (route) => false,
    );
  }

  Widget _buildHomeForUser(
    BuildContext context,
    UserModel user,
    AuthEntrySource source,
  ) {
    _syncActiveUserContext(user);
    return widget.onAuthenticated?.call(
          context,
          user,
          () => _showLogoutDialog(context, source),
        ) ??
        HomeScreen(
          userName: user.name,
          onProfileTap: () => _showLogoutDialog(context, source),
        );
  }

  void _goToHome(
    BuildContext context,
    UserModel user,
    AuthEntrySource source,
  ) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (homeContext) => _buildHomeForUser(homeContext, user, source),
      ),
      (route) => false,
    );
  }

  void _openSignup(BuildContext context, {bool replace = false}) {
    final navigator = Navigator.of(context);
    final route = MaterialPageRoute<void>(builder: _buildSignupWidget);
    if (replace) {
      navigator.pushReplacement(route);
    } else {
      navigator.push(route);
    }
  }

  void _openLogin(BuildContext context, {bool replace = false}) {
    final navigator = Navigator.of(context);
    final route = MaterialPageRoute<void>(builder: _buildLoginWidget);
    if (replace) {
      navigator.pushReplacement(route);
    } else {
      navigator.push(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initialSource != null) {
      return widget.initialSource == AuthEntrySource.signup
          ? _buildSignupWidget(context)
          : _buildLoginWidget(context);
    }

    return FutureBuilder<SessionSnapshot>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFF8F8F8),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final activeUser = snapshot.data?.user;
        final resolvedSource =
            snapshot.data?.entrySource ?? AuthEntrySource.login;

        if (activeUser != null) {
          return _buildHomeForUser(context, activeUser, resolvedSource);
        }

        _clearActiveUserContext();
        return WelcomeScreen(
          onCreateAccount: () => _openSignup(context),
          onLogin: () => _openLogin(context),
        );
      },
    );
  }
}