import 'package:flutter_test/flutter_test.dart';
import 'package:sentient_ai_app/ffi/sentient_native.dart';
import 'package:sentient_ai_app/models/sentient_models.dart';

void main() {
  group('SentientNative FFI Tests', () {
    final native = SentientNative();

    test('Native library initializes or reports availability', () {
      if (!native.isAvailable) {
        expect(native.loadError, isNotNull);
        return;
      }
      final health = native.health();
      expect(health?['cothink_linked'], isTrue);
    });

    test('FOV, thermal, classify, and CBT work when native lib is loaded', () {
      if (!native.isAvailable) return;

      final fov = native.getFov(orchId: 1);
      expect(fov, isNotNull);

      final sample = native.getThermalSample(
        zoneId: 0,
        simulatedTemp: 55.0,
        criticalTemp: 75.0,
      );
      expect(sample, isNotNull);

      final anomaly = native.classify(10);
      expect(anomaly?.thresholdCrossed, isTrue);

      final cbt = native.evaluateCbt(
        inputStream: 'cpu=80%',
        candidates: const [
          CandidatePath(
            id: 'a',
            description: 'throttle',
            resourceCost: 10,
            confidenceScore: 0.9,
          ),
          CandidatePath(
            id: 'b',
            description: 'ignore',
            resourceCost: 1,
            confidenceScore: 0.2,
          ),
        ],
      );
      expect(cbt.selected?.id, 'a');
    });

    test('Crypto encrypt/decrypt roundtrip works when native lib is loaded', () {
      if (!native.isAvailable) return;

      final enc = native.cryptoEncrypt(
        plaintext: 'fusion test',
        password: 'pw',
        deterministic: true,
        foldDepth: 3,
        kdfIterations: 4,
      );
      final plain = native.cryptoDecrypt(
        ciphertextHex: enc.ciphertextHex,
        password: 'pw',
        foldDepth: 3,
        kdfIterations: 4,
      );
      expect(plain, 'fusion test');
    });
  });
}
