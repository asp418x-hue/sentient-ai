import 'package:flutter_test/flutter_test.dart';
import 'package:sentient_ai_app/models/sentient_models.dart';

void main() {
  test('StatusSnapshot parses FOV, agents, and history', () {
    final snapshot = StatusSnapshot.fromJson({
      'status': 'ok',
      'orchestrator_id': 7,
      'active_workers': 2,
      'fov': {
        'active_workers': 2,
        'temp_celsius': 51.5,
        'cpu_freq_mhz': 1800,
        'recent_success': 4,
        'recent_failure': 1,
      },
      'agents': [
        {
          'id': 3,
          'metadata': {'event': 'subagent_success', 'success': 'true'},
        },
      ],
      'history': [
        {
          'timestamp_ms': 123456,
          'orchestrator_id': 7,
          'subagent_id': 3,
          'event': 'subagent_success',
          'success': true,
          'detail': 'ok',
        },
      ],
    }, source: 'http');

    expect(snapshot.orchestratorId, 7);
    expect(snapshot.fov.tempCelsius, 51.5);
    expect(snapshot.agents.single.id, 3);
    expect(snapshot.history.single.detail, 'ok');
    expect(snapshot.source, 'http');
  });

  test('CbtEvaluateResult parses eliminated vectors', () {
    final res = CbtEvaluateResult.fromJson({
      'examination': {
        'raw_telemetry': 'load=3.2',
        'verified_facts': ['Parsed input length: 8 bytes'],
      },
      'selected': {
        'id': 'optimal',
        'description': 'throttle',
        'resource_cost': 10,
        'confidence_score': 0.9,
      },
      'synopsis': {
        'observed_state': 'load=3.2',
        'eliminated_vectors': [
          ['weak', 'below threshold'],
        ],
        'chosen_action': 'Executed path [optimal]: throttle',
        'result_summary': 'ok',
      },
    });

    expect(res.selected?.id, 'optimal');
    expect(res.synopsis?.eliminatedVectors.single.$1, 'weak');
  });

  test('AgentDispatchResult parses subjective timing', () {
    final res = AgentDispatchResult.fromJson({
      'task_id': 5,
      'success': true,
      'output': {'status': 'success'},
      'timing': {
        'objective_elapsed_ns': 1000000,
        'subjective_elapsed_ns': 2500000,
        'dilation_factor': 2.5,
      },
    });

    expect(res.taskId, 5);
    expect(res.timing.subjectiveElapsedNs, 2500000);
    expect(res.timing.dilationFactor, 2.5);
  });
}
