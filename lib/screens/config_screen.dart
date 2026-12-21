import 'dart:io';
import 'package:flutter/material.dart';
import '../models/sentient_models.dart';
import '../services/path_utils.dart';
import '../services/sentient_backend.dart';

class ConfigScreen extends StatefulWidget {
  const ConfigScreen({super.key});

  @override
  State<ConfigScreen> createState() => _ConfigScreenState();
}

class _ConfigScreenState extends State<ConfigScreen> {
  final _backend = SentientBackend();
  late final TextEditingController _urlController;
  String? _healthOutput;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: _backend.apiUrl);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    _backend.setApiUrl(_urlController.text);
    setState(() {
      _checking = true;
      _healthOutput = null;
    });
    try {
      final res = await _backend.checkHealth();
      if (!mounted) return;
      setState(() => _healthOutput = 'OK: $res');
    } catch (e) {
      if (!mounted) return;
      setState(() => _healthOutput = 'Error: $e');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _backend,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Configuration')),
        body: ListView(
          padding: const EdgeInsets.all(20.0),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Backend Transport',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _backend.isFfiAvailable
                          ? 'Native library libsentient_ai loaded.'
                          : 'Native library unavailable — HTTP fallback available.',
                      style: TextStyle(
                        fontSize: 12,
                        color: _backend.isFfiAvailable
                            ? Colors.greenAccent
                            : Colors.orangeAccent,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<BackendMode>(
                      segments: [
                        for (final m in BackendMode.values)
                          ButtonSegment(value: m, label: Text(m.name.toUpperCase())),
                      ],
                      selected: {_backend.mode},
                      onSelectionChanged: (s) => _backend.setMode(s.first),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _urlController,
                      decoration: const InputDecoration(
                        labelText: 'HTTP API URL',
                        hintText: 'http://127.0.0.1:8080',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: _backend.setApiUrl,
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _checking ? null : _testConnection,
                      icon: const Icon(Icons.health_and_safety),
                      label:
                          Text(_checking ? 'Checking...' : 'Check Health'),
                    ),
                    if (_healthOutput != null) ...[
                      const SizedBox(height: 10),
                      SelectableText(
                        _healthOutput!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'System Tools',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    ListTile(
                      leading: const Icon(Icons.memory),
                      title: const Text('Resource Monitor'),
                      subtitle: const Text('Floating btop window (desktop)'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        final script = PathUtils.scriptPath('pip_btop.sh');
                        if (!Platform.isAndroid && File(script).existsSync()) {
                          Process.run('bash', [script, 'start']);
                        }
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.analytics_outlined),
                      title: const Text('Task Manager'),
                      subtitle: const Text('Live history & anomaly stream'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(context, '/tasks'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.hub_outlined),
                      title: const Text('Agent Dispatch'),
                      subtitle: const Text('Run multi-agent tasks'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pushNamed(context, '/dispatch'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
