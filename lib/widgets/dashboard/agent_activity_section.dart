import 'package:flutter/material.dart';
import '../../models/sentient_models.dart';

class AgentActivitySection extends StatelessWidget {
  final List<AgentStatus> agents;
  final int activeWorkers;

  const AgentActivitySection({
    super.key,
    required this.agents,
    required this.activeWorkers,
  });

  @override
  Widget build(BuildContext context) {
    if (agents.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Row(
          children: [
            const Text(
              'Subagent Activity',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
            const Spacer(),
            if (activeWorkers > 0)
              Chip(
                label: Text(
                  '$activeWorkers Active',
                  style: const TextStyle(fontSize: 12),
                ),
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.15),
                side: BorderSide.none,
              ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: agents.map((agent) {
            final output = agent.metadata['output'] ?? '';
            final event = agent.metadata['event'] ?? '';
            final ok = agent.metadata['success'] != 'false';
            final isDone =
                output.isNotEmpty || event.contains('success') || event.contains('fail');
            final isAnomaly = !ok || output.contains('Threshold crossed: true');

            final Color iconColor = !isDone
                ? Colors.grey
                : isAnomaly
                    ? Colors.redAccent
                    : Colors.greenAccent;

            return Container(
              width: 170,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: iconColor.withValues(alpha: isDone ? 0.35 : 0.15),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isDone
                            ? (isAnomaly ? Icons.warning : Icons.check_circle)
                            : Icons.pending,
                        color: iconColor,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Agent ${agent.id}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    event.isNotEmpty
                        ? event
                        : (isDone
                            ? (isAnomaly ? 'Issue / Anomaly' : 'Completed')
                            : 'Running...'),
                    style: TextStyle(
                      fontSize: 12,
                      color: iconColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
