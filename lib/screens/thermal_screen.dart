import 'dart:async';
import 'package:flutter/material.dart';
import '../services/sentient_backend.dart';

class ThermalScreen extends StatefulWidget {
  const ThermalScreen({super.key});

  @override
  State<ThermalScreen> createState() => _ThermalScreenState();
}

class _ThermalScreenState extends State<ThermalScreen> {
  final List<String> _logs = [];
  final ScrollController _scrollController = ScrollController();
  Timer? _timer;
  double _simTemp = 42.0;

  @override
  void initState() {
    super.initState();
    _sample();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _sample());
  }

  Future<void> _sample() async {
    try {
      _simTemp = _simTemp >= 82.0 ? 45.0 : _simTemp + 3.5;
      final sample = await SentientBackend().getThermalSample(
        zoneId: 0,
        simulatedTemp: _simTemp,
        criticalTemp: 75.0,
      );
      if (!mounted) return;
      setState(() {
        _logs.add(sample.toString());
        if (_logs.length > 500) _logs.removeRange(0, _logs.length - 500);
      });
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _logs.add('Critical: thermal read failed — $e');
        if (_logs.length > 500) _logs.removeRange(0, _logs.length - 500);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thermal Monitor')),
      body: Container(
        color: Colors.black87,
        padding: const EdgeInsets.all(16.0),
        child: ListView.builder(
          controller: _scrollController,
          itemCount: _logs.length,
          itemBuilder: (context, index) {
            final log = _logs[index];
            Color textColor = Colors.greenAccent;
            if (log.contains('WARNING') || log.contains('Throttling')) {
              textColor = Colors.orangeAccent;
            }
            if (log.contains('Critical') || log.contains('Exceeded')) {
              textColor = Colors.redAccent;
            }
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
