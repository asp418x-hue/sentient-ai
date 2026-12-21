import 'dart:convert';
import 'dart:io';
import '../models/sentient_models.dart';

/// Pure `dart:io` HTTP client for the unified Sentient-AI Axum API (`:8080`).
class SentientHttpClient {
  String baseUrl;

  SentientHttpClient({this.baseUrl = 'http://127.0.0.1:8080'});

  Uri _uri(String path, [Map<String, String>? query]) {
    final cleaned = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final uri = Uri.parse('$cleaned$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Future<dynamic> _get(String path, {Map<String, String>? query}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final request = await client.getUrl(_uri(path, query));
      final response = await request.close().timeout(const Duration(seconds: 5));
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}: $body');
      }
      return jsonDecode(body);
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> _post(
    String path,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final request = await client.postUrl(_uri(path));
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(payload));
      final response = await request.close().timeout(timeout);
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}: $body');
      }
      return jsonDecode(body);
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> health() async {
    final res = await _get('/v1/health');
    return res as Map<String, dynamic>;
  }

  Future<StatusSnapshot> getStatus({int orchId = 1}) async {
    final res = await _get('/v1/status', query: {'orchestrator_id': '$orchId'});
    return StatusSnapshot.fromJson(res as Map<String, dynamic>, source: 'http');
  }

  Future<ThermalSample> getThermalSample({
    int zoneId = 0,
    double simulatedTemp = 45.0,
    double criticalTemp = 75.0,
  }) async {
    final res = await _get('/v1/thermal', query: {
      'zone_id': '$zoneId',
      'simulated_temp': '$simulatedTemp',
      'critical_temp': '$criticalTemp',
    });
    return ThermalSample.fromJson(res as Map<String, dynamic>);
  }

  Future<AnomalyResult> classify(int frameId) async {
    final res = await _get('/v1/classify', query: {'frame_id': '$frameId'});
    return AnomalyResult.fromJson(res as Map<String, dynamic>);
  }

  Future<void> recordEvent({
    int orchId = 1,
    int subagentId = 0,
    required String event,
    bool success = true,
    String detail = '',
  }) async {
    await _post('/v1/events', {
      'orchestrator_id': orchId,
      'subagent_id': subagentId,
      'event': event,
      'success': success,
      'detail': detail,
    });
  }

  Future<Map<String, dynamic>> executePayload(String payloadJson) async {
    final res = await _post('/v1/payload', {'payload_json': payloadJson});
    return res as Map<String, dynamic>;
  }

  Future<List<AgentDispatchResult>> dispatchAgents({
    required List<int> taskIds,
    required String context,
    int maxConcurrent = 8,
    double timeDilationFactor = 1.0,
  }) async {
    final res = await _post(
      '/v1/dispatch',
      {
        'task_ids': taskIds,
        'context': context,
        'max_concurrent': maxConcurrent,
        'time_dilation_factor': timeDilationFactor,
      },
      timeout: const Duration(minutes: 10),
    );
    return (res as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(AgentDispatchResult.fromJson)
        .toList();
  }

  Future<CbtEvaluateResult> evaluateCbt({
    required String inputStream,
    required List<CandidatePath> candidates,
  }) async {
    final res = await _post('/v1/cbt/evaluate', {
      'input_stream': inputStream,
      'candidates': candidates.map((c) => c.toJson()).toList(),
    });
    return CbtEvaluateResult.fromJson(res as Map<String, dynamic>);
  }

  Future<CryptoEncryptResult> cryptoEncrypt({
    required String plaintext,
    required String password,
    bool deterministic = false,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    int kdfIterations = 100000,
    String? saltHex,
  }) async {
    final res = await _post('/v1/crypto/encrypt', {
      'plaintext': plaintext,
      'password': password,
      'deterministic': deterministic,
      'hash_algo': hashAlgo,
      'fold_depth': foldDepth,
      'kdf_iterations': kdfIterations,
      if (saltHex != null && saltHex.trim().isNotEmpty) 'salt_hex': saltHex,
    });
    return CryptoEncryptResult.fromJson(res as Map<String, dynamic>);
  }

  Future<String> cryptoDecrypt({
    required String ciphertextHex,
    required String password,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    int kdfIterations = 100000,
  }) async {
    final res = await _post('/v1/crypto/decrypt', {
      'ciphertext_hex': ciphertextHex,
      'password': password,
      'hash_algo': hashAlgo,
      'fold_depth': foldDepth,
      'kdf_iterations': kdfIterations,
    });
    return (res as Map<String, dynamic>)['plaintext'] as String? ?? '';
  }

  Future<CryptoHashResult> cryptoHash({
    required String data,
    String hashAlgo = 'sha256',
    int foldDepth = 5,
    String? saltHex,
    int? counter,
  }) async {
    final res = await _post('/v1/crypto/hash', {
      'data': data,
      'hash_algo': hashAlgo,
      'fold_depth': foldDepth,
      if (saltHex != null && saltHex.trim().isNotEmpty) 'salt_hex': saltHex,
      if (counter != null) 'counter': counter,
    });
    return CryptoHashResult.fromJson(res as Map<String, dynamic>);
  }

  Future<CryptoAnalyzeResult> cryptoAnalyze({
    required String primaryHex,
    String? secondaryHex,
  }) async {
    final res = await _post('/v1/crypto/analyze', {
      'primary_hex': primaryHex,
      if (secondaryHex != null && secondaryHex.trim().isNotEmpty)
        'secondary_hex': secondaryHex,
    });
    return CryptoAnalyzeResult.fromJson(res as Map<String, dynamic>);
  }
}
