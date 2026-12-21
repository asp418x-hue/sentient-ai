import 'package:flutter/material.dart';

class ThermalMonitorCard extends StatelessWidget {
  final double? tempCelsius;
  const ThermalMonitorCard({super.key, this.tempCelsius});

  @override
  Widget build(BuildContext context) {
    final subtitle = tempCelsius != null && tempCelsius! > 0
        ? '${tempCelsius!.toStringAsFixed(1)}°C • live telemetry'
        : 'System temps & throttling';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pushNamed(context, '/thermal'),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.thermostat,
                color: Theme.of(context).colorScheme.primary,
                size: 32,
              ),
              const SizedBox(height: 14),
              const Text(
                'Thermal Monitor',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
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
}
