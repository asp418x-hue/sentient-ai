import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/sentient_models.dart';
import '../services/sentient_backend.dart';

class DispatchScreen extends StatefulWidget {
  const DispatchScreen({super.key});

  @override
  State<DispatchScreen> createState() => _DispatchScreenState();
}

class _DispatchScreenState extends State<DispatchScreen> {
  final _taskIdsController = TextEditingController(text: '1, 2');
  final _contextController = TextEditingController(
    text: 'inspect the requested input',
  );
  final _maxConcurrentController = TextEditingController(text: '8');
  final _timeDilationController = TextEditingController(text: '1.0');

  bool _busy = false;
  String? _error;
  List<AgentDispatchResult> _results = [];

  @override
  void dispose() {
    _taskIdsController.dispose();
    _contextController.dispose();
    _maxConcurrentController.dispose();
    _timeDilationController.dispose();
    super.dispose();
  }

  List<int> _parseTaskIds(String raw) {
    final parts = raw.split(',');
    final ids = <int>[];
    final seen = <int>{};
    for (final part in parts) {
      final parsed = int.tryParse(part.trim());
      if (parsed == null || parsed < 0) {
        throw const FormatException(
          'Task IDs must be comma-separated non-negative integers.',
        );
      }
      if (!seen.add(parsed)) {
        throw const FormatException('Task IDs must be unique.');
      }
      ids.add(parsed);
    }
    if (ids.isEmpty || ids.length > 256) {
      throw const FormatException('Enter between 1 and 256 task IDs.');
    }
    return ids;
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
      _results = [];
    });

    try {
      final taskIds = _parseTaskIds(_taskIdsController.text);
      final contextText = _contextController.text.trim();
      if (contextText.isEmpty) {
        throw const FormatException('Request context cannot be empty.');
      }
      final maxConcurrent =
          int.tryParse(_maxConcurrentController.text.trim()) ?? 8;
      if (maxConcurrent < 1 || maxConcurrent > 32) {
        throw const FormatException('Max concurrent must be between 1 and 32.');
      }
      final dilation =
          double.tryParse(_timeDilationController.text.trim()) ?? 1.0;
      if (!dilation.isFinite || dilation < 0.01 || dilation > 100.0) {
        throw const FormatException(
          'Macro time scale must be between 0.01 and 100.',
        );
      }

      final results = await SentientBackend().dispatchAgents(
        taskIds: taskIds,
        context: contextText,
        maxConcurrent: maxConcurrent,
        timeDilationFactor: dilation,
      );
      if (!mounted) return;
      setState(() => _results = results);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agent Dispatch')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _taskIdsController,
                    decoration: const InputDecoration(
                      labelText: 'Task IDs (comma separated)',
                      hintText: '1, 2, 3',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _contextController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Request Context',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _maxConcurrentController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Max Concurrent (1–32)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _timeDilationController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Time Dilation (0.01–100)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy ? null : _submit,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.rocket_launch),
                    label: Text(_busy ? 'Dispatching...' : 'Dispatch Agents'),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Card(
              color: Colors.red.withValues(alpha: 0.15),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            ),
          ],
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'Results (${_results.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            for (final r in _results)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            r.success ? Icons.check_circle : Icons.error,
                            color: r.success
                                ? Colors.greenAccent
                                : Colors.redAccent,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Task #${r.taskId}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'scale ${r.timing.dilationFactor}×',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Objective: ${(r.timing.objectiveElapsedNs / 1e6).toStringAsFixed(2)} ms • '
                        'Subjective: ${(r.timing.subjectiveElapsedNs / 1e6).toStringAsFixed(2)} ms',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      if (r.error != null) ...[
                        const SizedBox(height: 8),
                        SelectableText(
                          r.error!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ],
                      if (r.output != null) ...[
                        const SizedBox(height: 8),
                        SelectableText(
                          const JsonEncoder.withIndent('  ').convert(r.output),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: Colors.cyanAccent,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
