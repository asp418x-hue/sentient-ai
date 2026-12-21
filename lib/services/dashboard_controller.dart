import 'dart:async';
import 'package:flutter/material.dart';
import '../models/sentient_models.dart';
import 'sentient_backend.dart';

class DashboardController extends ChangeNotifier {
  final SentientBackend backend;
  Timer? _statusTimer;

  List<AgentStatus> agents = [];
  List<HistoryRecord> history = [];
  FovData fov = const FovData(
    activeWorkers: 0,
    tempCelsius: 0.0,
    cpuFreqMhz: 0,
    recentSuccess: 0,
    recentFailure: 0,
  );
  int activeWorkers = 0;
  bool connected = false;
  bool showEditor = false;
  String? lastError;

  DashboardController({SentientBackend? backend, bool autoStart = true})
      : backend = backend ?? SentientBackend() {
    if (autoStart) {
      start();
    }
  }

  void start() {
    fetchStatus();
    _statusTimer ??=
        Timer.periodic(const Duration(seconds: 1), (_) => fetchStatus());
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  Future<void> fetchStatus() async {
    try {
      final snapshot = await backend.getStatus();
      agents = snapshot.agents;
      history = snapshot.history;
      fov = snapshot.fov;
      activeWorkers = snapshot.activeWorkers;
      connected = true;
      lastError = null;
      notifyListeners();
    } catch (e) {
      connected = false;
      lastError = e.toString();
      notifyListeners();
    }
  }

  void toggleEditor() {
    showEditor = !showEditor;
    notifyListeners();
  }
}
