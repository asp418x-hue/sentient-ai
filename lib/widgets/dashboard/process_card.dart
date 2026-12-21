import 'dart:io';
import 'package:flutter/material.dart';
import '../../services/path_utils.dart';

class ProcessMonitorCard extends StatelessWidget {
  final int activeWorkers;
  const ProcessMonitorCard({super.key, this.activeWorkers = 0});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (!Platform.isAndroid &&
              File(PathUtils.scriptPath('pip_btop.sh')).existsSync()) {
            Process.run('bash', [PathUtils.scriptPath('pip_btop.sh'), 'start']);
          }
          Navigator.pushNamed(context, '/tasks');
        },
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.memory,
                color: Theme.of(context).colorScheme.primary,
                size: 32,
              ),
              const SizedBox(height: 14),
              const Text(
                'Task Manager',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '$activeWorkers active • logs & anomaly',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
