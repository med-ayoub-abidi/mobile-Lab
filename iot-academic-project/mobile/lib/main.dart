import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'core/config/api_config.dart';
import 'core/theme/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/main_navigation.dart';
import 'services/auth_api.dart';
import 'services/greenhouse_api.dart';
import 'services/session_store.dart';

void main() {
  runApp(const GreenhouseApp());
}

class GreenhouseApp extends StatefulWidget {
  const GreenhouseApp({super.key});

  @override
  State<GreenhouseApp> createState() => _GreenhouseAppState();
}

class _GreenhouseAppState extends State<GreenhouseApp> {
  late final Uri _baseUrl = _parseBaseUrl(ApiConfig.baseUrl);
  late final AuthApi _authApi = AuthApi(baseUrl: _baseUrl);
  final SessionStore _sessionStore = SecureSessionStore();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  String? _accessToken;
  Object? _sessionError;
  bool _isRestoring = true;
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final token = await _sessionStore.readToken();
      if (mounted) setState(() => _accessToken = token);
    } catch (error) {
      if (mounted) setState(() => _sessionError = error);
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _signIn(String token) async {
    await _sessionStore.saveToken(token);
    if (mounted) setState(() => _accessToken = token);
  }

  Future<void> _signOut() async {
    try {
      await _sessionStore.clear();
      if (mounted) setState(() => _accessToken = null);
    } catch (error) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('Could not securely clear the session: $error')),
      );
    }
  }

  Uri _parseBaseUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !const {'http', 'https'}.contains(uri.scheme)) {
      throw FormatException('Invalid API_BASE_URL: $value');
    }
    return uri;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Greenhouse',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      home: _isRestoring
          ? const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: Color(0xFF1F4D3A)),
              ),
            )
          : _sessionError != null
          ? _SessionRestoreError(
              error: _sessionError!,
              onRetry: () {
                setState(() {
                  _sessionError = null;
                  _isRestoring = true;
                });
                _restoreSession();
              },
            )
          : _accessToken == null
          ? LoginScreen(api: _authApi, onAuthenticated: _signIn)
          : MainNavigation(
              api: GreenhouseApi(
                baseUrl: _baseUrl,
                accessToken: _accessToken,
                onUnauthorized: _signOut,
              ),
              onSignOut: _signOut,
              userEmail: _emailFromToken(_accessToken),
              apiBaseUrl: _baseUrl.toString(),
              themeMode: _themeMode,
              onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
            ),
    );
  }
}

String? _emailFromToken(String? token) {
  if (token == null) return null;
  final parts = token.split('.');
  if (parts.length != 3) return null;

  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map<String, dynamic>) return null;
    for (final claim in ['email', 'username', 'userIdentifier']) {
      final value = payload[claim];
      if (value is String && value.trim().isNotEmpty) return value;
    }
  } on FormatException {
    return null;
import 'core/api_client.dart';
import 'core/config.dart';
import 'core/session.dart';
import 'screens/login_screen.dart';
import 'widgets/main_shell.dart';

void main() => runApp(const IotApp());

class IotApp extends StatefulWidget {
  const IotApp({
    super.key,
    this.api,
    this.session,
  });

  final ApiClient? api;
  final AppSession? session;

  @override
  State<IotApp> createState() => _IotAppState();
}

class _IotAppState extends State<IotApp> {
  late final AppSession _session;
  late final ApiClient _api;
  late final bool _ownsClient;

  @override
  void initState() {
    super.initState();
    _session = widget.session ?? AppSession();
    _ownsClient = widget.api == null;
    _api = widget.api ??
        ApiClient(
          baseUrl: AppConfig.defaultBaseUrl,
          tokenProvider: () => _session.token,
          onUnauthorized: _session.signOut,
        );
  }

  @override
  void dispose() {
    if (_ownsClient) {
      _api.close();
    }
    super.dispose();
  }
  return null;
}

class _SessionRestoreError extends StatelessWidget {
  const _SessionRestoreError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded, size: 36),
            const SizedBox(height: 12),
            const Text('Could not restore your secure session.'),
            const SizedBox(height: 8),
            Text('$error', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    ),
  );
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: AnimatedBuilder(
        animation: _session,
        builder: (context, _) => _session.isAuthenticated
            ? MainShell(api: _api, session: _session)
            : LoginScreen(api: _api, session: _session),
      ),
    );
  }
}
