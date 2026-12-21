import 'dart:async';
import 'package:flutter/material.dart';
import '../services/sentient_backend.dart';

class TaskManagerScreen extends StatefulWidget {
  const TaskManagerScreen({super.key});

  @override
  State<TaskManagerScreen> createState() => _TaskManagerScreenState();
}

class _TaskManagerScreenState extends State<TaskManagerScreen> {
  final List<String> _logs = [];
  final ScrollController _scrollController = ScrollController();
  final Set<String> _seen = {};
  Timer? _pollingTimer;
  int _nextFrameId = 1;

  @override
  void initState() {
    super.initState();
    _poll();
    _pollingTimer = Timer.periodic(const Duration(seconds: 1), (_) => _poll());
  }

  Future<void> _poll() async {
    try {
      final status = await SentientBackend().getStatus();
      if (!mounted) return;
      var added = false;
      setState(() {
        for (final entry in status.history) {
          final key = '${entry.timestampMs}_${entry.subagentId}_${entry.event}';
          if (_seen.add(key)) {
            _logs.add(
              '[${entry.success ? 'INFO' : 'CRITICAL'}] Agent ${entry.subagentId} '
              '${entry.event}: ${entry.detail}',
            );
            added = true;
          }
        }
        if (_logs.length > 500) _logs.removeRange(0, _logs.length - 500);
      });
      if (added && _scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (!mounted) return;
      final msg = '[CRITICAL] Polling failed: $e';
      if (_seen.add(msg)) {
        setState(() => _logs.add(msg));
      }
    }
  }

  Future<void> _classifyNextFrame() async {
    try {
      final res = await SentientBackend().classify(_nextFrameId++);
      if (!mounted) return;
      setState(() {
        _logs.add(
          res.thresholdCrossed
              ? '[CRITICAL] $res'
              : '[INFO] $res',
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _logs.add('[CRITICAL] classify failed: $e'));
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Manager'),
        actions: [
          IconButton(
            tooltip: 'Classify next frame',
            icon: const Icon(Icons.radar),
            onPressed: _classifyNextFrame,
          ),
        ],
      ),
      body: Container(
        color: const Color(0xFF1E1E1E),
        padding: const EdgeInsets.all(16.0),
        child: _logs.isEmpty
            ? const Center(
                child: Text(
                  'No events recorded yet. Dispatch agents or tap the radar icon to classify a frame.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              )
            : ListView.builder(
                controller: _scrollController,
                itemCount: _logs.length,
                itemBuilder: (context, index) {
                  final log = _logs[index];
                  Color textColor = Colors.cyanAccent;
                  if (log.contains('[INFO')) textColor = Colors.greenAccent;
                  if (log.contains('[CRITICAL')) textColor = Colors.redAccent;
                  if (log.contains('Agent')) textColor = Colors.amberAccent;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2.0),
                    child: Text(
                      log,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: textColor,
                        fontSize: 13,
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
