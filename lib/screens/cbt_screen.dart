import 'package:flutter/material.dart';
import '../models/sentient_models.dart';
import '../services/sentient_backend.dart';

class CbtScreen extends StatefulWidget {
  const CbtScreen({super.key});

  @override
  State<CbtScreen> createState() => _CbtScreenState();
}

class _CandidateDraft {
  final TextEditingController id;
  final TextEditingController description;
  final TextEditingController cost;
  double confidence;

  _CandidateDraft({
    required String id,
    required String description,
    required int cost,
    required this.confidence,
  })  : id = TextEditingController(text: id),
        description = TextEditingController(text: description),
        cost = TextEditingController(text: '$cost');

  CandidatePath toCandidate() => CandidatePath(
        id: id.text.trim(),
        description: description.text.trim(),
        resourceCost: int.tryParse(cost.text.trim()) ?? 0,
        confidenceScore: confidence,
      );

  void dispose() {
    id.dispose();
    description.dispose();
    cost.dispose();
  }
}

class _CbtScreenState extends State<CbtScreen> {
  final _telemetryController = TextEditingController(
    text: 'cpu_load=3.8 mem_usage=0.62 thermal_zone0=68.5C',
  );
  final List<_CandidateDraft> _drafts = [
    _CandidateDraft(
      id: 'throttle_low_prio',
      description: 'Renice background subagents to reduce load',
      cost: 12,
      confidence: 0.88,
    ),
    _CandidateDraft(
      id: 'full_restart',
      description: 'Restart entire orchestrator pool',
      cost: 75,
      confidence: 0.92,
    ),
    _CandidateDraft(
      id: 'blind_drop',
      description: 'Drop queued tasks without checkpointing',
      cost: 3,
      confidence: 0.42,
    ),
  ];

  bool _busy = false;
  String? _error;
  CbtEvaluateResult? _result;

  @override
  void dispose() {
    _telemetryController.dispose();
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  void _addCandidate() {
    setState(() {
      _drafts.add(
        _CandidateDraft(
          id: 'path_${_drafts.length + 1}',
          description: 'Describe candidate action',
          cost: 20,
          confidence: 0.75,
        ),
      );
    });
  }

  Future<void> _evaluate() async {
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final candidates = _drafts
          .map((d) => d.toCandidate())
          .where((c) => c.id.isNotEmpty)
          .toList();
      final res = await SentientBackend().evaluateCbt(
        inputStream: _telemetryController.text,
        candidates: candidates,
      );
      if (!mounted) return;
      setState(() => _result = res);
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
      appBar: AppBar(title: const Text('CBT Engine')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Stage 1: Examine (Telemetry Input)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _telemetryController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Observed telemetry stream',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                'Stage 2: Candidate Paths',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _addCandidate,
                icon: const Icon(Icons.add),
                label: const Text('Add Path'),
              ),
            ],
          ),
          for (int i = 0; i < _drafts.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _drafts[i].id,
                            decoration: const InputDecoration(
                              labelText: 'Path ID',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 100,
                          child: TextField(
                            controller: _drafts[i].cost,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Cost',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: _drafts.length <= 1
                              ? null
                              : () {
                                  setState(() {
                                    _drafts[i].dispose();
                                    _drafts.removeAt(i);
                                  });
                                },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _drafts[i].description,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          'Confidence: ${(_drafts[i].confidence * 100).toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: 12,
                            color: _drafts[i].confidence >= 0.70
                                ? Colors.greenAccent
                                : Colors.orangeAccent,
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            value: _drafts[i].confidence,
                            onChanged: (v) =>
                                setState(() => _drafts[i].confidence = v),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _evaluate,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.psychology),
            label: Text(_busy ? 'Evaluating...' : 'Run CBT Pipeline'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
          if (_result != null) ...[
            const SizedBox(height: 20),
            _buildResultCard(_result!),
          ],
        ],
      ),
    );
  }

  Widget _buildResultCard(CbtEvaluateResult res) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Stage 3: OEM Synopsis',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Verified Facts:',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            for (final f in res.examination.verifiedFacts)
              Text('• $f', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            if (res.error != null)
              Text(
                res.error!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            if (res.synopsis != null) ...[
              Text(
                res.synopsis!.chosenAction,
                style: const TextStyle(
                  color: Colors.greenAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (res.synopsis!.eliminatedVectors.isNotEmpty) ...[
                const Text(
                  'Eliminated Vectors:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final (id, reason) in res.synopsis!.eliminatedVectors)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '✗ $id — $reason',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.orangeAccent,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              Text(
                res.synopsis!.resultSummary,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
