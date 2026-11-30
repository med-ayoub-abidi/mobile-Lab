import 'package:material_ui/material_ui.dart';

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

  @override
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
