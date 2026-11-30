import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../data/models.dart';
import '../widgets/status_views.dart';

class CommandsScreen extends StatefulWidget {
  const CommandsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  CommandsScreenState createState() => CommandsScreenState();
}

class CommandsScreenState extends State<CommandsScreen> {
  late Future<ApiCollection<CommandInfo>> _future;
  bool _sending = false;

  bool get isSending => _sending;

  @override
  void initState() {
    super.initState();
    _future = widget.api.fetchCommands();
  }

  void _refresh() {
    final future = widget.api.fetchCommands();
    setState(() {
      _future = future;
    });
  }

  Future<void> _reload() async {
    _refresh();
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> showCreateDialog() async {
    final command = await showDialog<_NewCommand>(
      context: context,
      builder: (context) => const _CommandDialog(),
    );
    if (command != null && mounted) {
      await _create(command);
    }
  }

  Future<void> _create(_NewCommand command) async {
    setState(() => _sending = true);
    try {
      await widget.api.createCommand(
        actuator: command.actuator,
        action: command.action,
        durationSeconds: command.durationSeconds,
      );
      if (!mounted) {
        return;
      }
      _refresh();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Commande envoyée.')));
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'executed':
        return Colors.green;
      case 'failed':
      case 'expired':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ApiCollection<CommandInfo>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingView();
        }
        if (snapshot.hasError) {
          return ErrorView(
            message: apiErrorMessage(snapshot.error),
            onRetry: _refresh,
          );
        }
        final data = snapshot.data;
        if (data == null || data.isEmpty) {
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              children: const <Widget>[
                EmptyView(message: 'Aucune commande envoyée.'),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView.separated(
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 88,
            ),
            itemCount: data.items.length,
            separatorBuilder: (context, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final command = data.items[index];
              final details = <String>['Statut : ${command.status}'];
              final duration = command.durationSeconds;
              if (duration != null) {
                details.add('$duration s');
              }
              final created = command.createdAt;
              if (created != null) {
                details.add(created.toLocal().toString().substring(0, 16));
              }
              return Card(
                child: ListTile(
                  leading: Icon(
                    command.action == 'on'
                        ? Icons.power_settings_new
                        : Icons.power_off,
                    color: _statusColor(command.status),
                  ),
                  title: Text('${command.actuator} → ${command.action}'),
                  subtitle: Text(details.join(' • ')),
                  trailing: Text('#${command.id}'),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _NewCommand {
  const _NewCommand({
    required this.actuator,
    required this.action,
    required this.durationSeconds,
  });

  final String actuator;
  final String action;
  final int? durationSeconds;
}

class _CommandDialog extends StatefulWidget {
  const _CommandDialog();

  @override
  State<_CommandDialog> createState() => _CommandDialogState();
}

class _CommandDialogState extends State<_CommandDialog> {
  final _formKey = GlobalKey<FormState>();
  final _actuatorController = TextEditingController(text: 'led');
  final _durationController = TextEditingController();
  String _action = 'on';

  @override
  void dispose() {
    _actuatorController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final durationText = _durationController.text.trim();
    Navigator.of(context).pop(
      _NewCommand(
        actuator: _actuatorController.text.trim(),
        action: _action,
        durationSeconds:
            durationText.isEmpty ? null : int.tryParse(durationText),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvelle commande'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextFormField(
              controller: _actuatorController,
              decoration: const InputDecoration(labelText: 'Actionneur'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Renseignez un actionneur.'
                  : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _action,
              decoration: const InputDecoration(labelText: 'Action'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(value: 'on', child: Text('Marche')),
                DropdownMenuItem<String>(value: 'off', child: Text('Arrêt')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _action = value);
                }
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Durée (secondes, facultatif)',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return null;
                }
                final seconds = int.tryParse(value.trim());
                if (seconds == null || seconds <= 0) {
                  return 'Entrez un entier positif.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Envoyer')),
      ],
    );
  }
}
