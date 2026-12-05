import 'package:material_ui/material_ui.dart';

import '../models/greenhouse_snapshot.dart';
import '../services/greenhouse_api.dart';
import 'alerts_screen.dart';
import 'control_screen.dart';
import 'devices_screen.dart';
import 'greenhouse_dashboard.dart';
import 'statistics_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({
    super.key,
    required this.api,
    required this.onSignOut,
    required this.userEmail,
    required this.apiBaseUrl,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final GreenhouseApi api;
  final Future<void> Function() onSignOut;
  final String? userEmail;
  final String apiBaseUrl;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  GreenhouseSnapshot? _snapshot;
  Object? _snapshotError;
  bool _isRefreshingSnapshot = false;

  void _onSnapshotUpdated(GreenhouseSnapshot snapshot) {
    if (!mounted) return;
    setState(() {
      _snapshot = snapshot;
      _snapshotError = null;
    });
  }

  void _onSnapshotError(Object error) {
    if (!mounted) return;
    setState(() => _snapshotError = error);
  }

  Future<void> _refreshSnapshot() async {
    if (_isRefreshingSnapshot) return;
    _isRefreshingSnapshot = true;
    try {
      _onSnapshotUpdated(await widget.api.fetchSnapshot());
    } catch (error) {
      _onSnapshotError(error);
    } finally {
      _isRefreshingSnapshot = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            GreenhouseDashboard(
              api: widget.api,
              onSnapshotUpdated: _onSnapshotUpdated,
              onSnapshotError: _onSnapshotError,
            ),
            StatisticsScreen(
              snapshot: _snapshot,
              error: _snapshotError,
              isLoading: _snapshot == null && _snapshotError == null,
              onRefresh: _refreshSnapshot,
            ),
            ControlScreen(api: widget.api),
            AlertsScreen(api: widget.api),
            _ProfileTab(
              api: widget.api,
              userEmail: widget.userEmail,
              apiBaseUrl: widget.apiBaseUrl,
              apiConnected: _snapshot != null && _snapshotError == null,
              apiError: _snapshotError != null,
              themeMode: widget.themeMode,
              onThemeModeChanged: widget.onThemeModeChanged,
              onSignOut: widget.onSignOut,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Statistics',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune_rounded),
            label: 'Control',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            selectedIcon: Icon(Icons.notifications_rounded),
            label: 'Alerts',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({
    required this.api,
    required this.userEmail,
    required this.apiBaseUrl,
    required this.apiConnected,
    required this.apiError,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onSignOut,
  });

  final GreenhouseApi api;
  final String? userEmail;
  final String apiBaseUrl;
  final bool apiConnected;
  final bool apiError;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          'Profile',
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 26,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Account and app settings.',
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: const Icon(Icons.person_outline_rounded),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userEmail ?? 'Account information unavailable',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Authenticated session',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.devices_other_rounded),
                title: const Text('Devices & sensors'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DevicesScreen(api: api),
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.palette_outlined),
                title: const Text('Appearance'),
                subtitle: Text('Theme: ${_themeModeLabel(themeMode)}'),
                trailing: DropdownButtonHideUnderline(
                  child: DropdownButton<ThemeMode>(
                    value: themeMode,
                    onChanged: (mode) {
                      if (mode != null) onThemeModeChanged(mode);
                    },
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('API connection'),
                subtitle: Text(
                  apiError
                      ? 'Connection issue · $apiBaseUrl'
                      : apiConnected
                      ? 'Connected · $apiBaseUrl'
                      : 'Checking connection · $apiBaseUrl',
                ),
                isThreeLine: true,
              ),
              const Divider(height: 1),
              const ListTile(
                leading: Icon(Icons.notifications_none_rounded),
                title: Text('Notifications'),
                subtitle: Text(
                  'No notification endpoint or push service is configured.',
                ),
                isThreeLine: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => onSignOut(),
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out'),
        ),
      ],
    );
  }
}

String _themeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.system => 'System',
  ThemeMode.light => 'Light',
  ThemeMode.dark => 'Dark',
};
