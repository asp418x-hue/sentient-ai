import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/dashboard/agent_activity_section.dart';
import '../widgets/dashboard/process_card.dart';
import '../widgets/dashboard/thermal_card.dart';
import '../widgets/editor_overlay.dart';
import '../services/dashboard_controller.dart';

class ToggleEditorIntent extends Intent {
  const ToggleEditorIntent();
}

class CoreDashboard extends StatefulWidget {
  final DashboardController? controller;
  const CoreDashboard({super.key, this.controller});

  @override
  State<CoreDashboard> createState() => _CoreDashboardState();
}

class _CoreDashboardState extends State<CoreDashboard> {
  late final DashboardController _controller;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = DashboardController();
      _ownsController = true;
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Widget _navCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String route,
    Color? accent,
  }) {
    final color = accent ?? Theme.of(context).colorScheme.primary;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pushNamed(context, route),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 30),
              const SizedBox(height: 12),
              Text(
                title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: <LogicalKeySet, Intent>{
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyE):
            const ToggleEditorIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          ToggleEditorIntent: CallbackAction<ToggleEditorIntent>(
            onInvoke: (ToggleEditorIntent intent) => _controller.toggleEditor(),
          ),
        },
        child: Focus(
          autofocus: true,
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _controller.backend]),
            builder: (context, child) {
              final backend = _controller.backend;
              final statusColor = _controller.connected
                  ? Colors.greenAccent
                  : Colors.orangeAccent;

              return Scaffold(
                appBar: AppBar(
                  title: const Text(
                    'Sentient-AI × Cothink',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  actions: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Chip(
                        avatar: Icon(Icons.circle, size: 10, color: statusColor),
                        label: Text(
                          backend.activeTransport,
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                        side: BorderSide(color: statusColor.withValues(alpha: 0.4)),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.settings),
                      tooltip: 'Configuration',
                      onPressed: () => Navigator.pushNamed(context, '/config'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.code),
                      tooltip: 'Toggle Editor (Ctrl+E)',
                      onPressed: _controller.toggleEditor,
                    ),
                  ],
                ),
                floatingActionButton: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FloatingActionButton.extended(
                      heroTag: 'toggle_editor_fab',
                      onPressed: _controller.toggleEditor,
                      icon: Icon(
                        _controller.showEditor ? Icons.close : Icons.terminal,
                      ),
                      label: Text(
                        _controller.showEditor ? 'Close Editor' : 'Open Editor',
                      ),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    ),
                    const SizedBox(height: 12),
                    FloatingActionButton.extended(
                      heroTag: 'dispatch_fab',
                      onPressed: () => Navigator.pushNamed(context, '/dispatch'),
                      icon: const Icon(Icons.rocket_launch),
                      label: const Text('Dispatch Agents'),
                      backgroundColor: Colors.deepPurpleAccent,
                      foregroundColor: Colors.white,
                    ),
                  ],
                ),
                body: Stack(
                  children: [
                    SafeArea(
                      child: ListView(
                        padding: const EdgeInsets.all(20.0),
                        children: [
                          const Text(
                            'Unified Control Plane',
                            style: TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'System Overview',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Wrap(
                                spacing: 24,
                                runSpacing: 12,
                                children: [
                                  _metric(
                                    'Workers',
                                    '${_controller.fov.activeWorkers}',
                                  ),
                                  _metric(
                                    'Temp',
                                    '${_controller.fov.tempCelsius.toStringAsFixed(1)}°C',
                                  ),
                                  _metric(
                                    'CPU',
                                    '${_controller.fov.cpuFreqMhz} MHz',
                                  ),
                                  _metric(
                                    'OK / Fail',
                                    '${_controller.fov.recentSuccess} / ${_controller.fov.recentFailure}',
                                  ),
                                  _metric(
                                    'Backend',
                                    _controller.connected
                                        ? 'Online (${backend.lastTransport})'
                                        : 'Standby',
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: ThermalMonitorCard(
                                  tempCelsius: _controller.fov.tempCelsius,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ProcessMonitorCard(
                                  activeWorkers: _controller.activeWorkers,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _navCard(
                                  icon: Icons.hub_outlined,
                                  title: 'Agent Dispatch',
                                  subtitle: 'Task IDs & time dilation',
                                  route: '/dispatch',
                                  accent: Colors.deepPurpleAccent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _navCard(
                                  icon: Icons.psychology_outlined,
                                  title: 'CBT Engine',
                                  subtitle: 'Examine, prune & synopsis',
                                  route: '/cbt',
                                  accent: Colors.tealAccent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _navCard(
                                  icon: Icons.enhanced_encryption_outlined,
                                  title: 'Crypto Suite',
                                  subtitle: 'Encrypt, hash & entropy',
                                  route: '/crypto',
                                  accent: Colors.amberAccent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _navCard(
                                  icon: Icons.auto_fix_high,
                                  title: 'Instruction Builder',
                                  subtitle: 'Swarm & host telemetry',
                                  route: '/instruction',
                                  accent: Colors.cyanAccent,
                                ),
                              ),
                            ],
                          ),
                          AgentActivitySection(
                            agents: _controller.agents,
                            activeWorkers: _controller.activeWorkers,
                          ),
                          const SizedBox(height: 120),
                        ],
                      ),
                    ),
                    if (_controller.showEditor)
                      Positioned.fill(
                        child: SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Material(
                              elevation: 24,
                              borderRadius: BorderRadius.circular(16.0),
                              clipBehavior: Clip.antiAlias,
                              child: NeovimEditorOverlay(
                                onClose: _controller.toggleEditor,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
