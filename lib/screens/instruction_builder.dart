import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/sentient_backend.dart';

class InstructionBuilderScreen extends StatefulWidget {
  const InstructionBuilderScreen({super.key});

  @override
  State<InstructionBuilderScreen> createState() =>
      _InstructionBuilderScreenState();
}

class _InstructionBuilderScreenState extends State<InstructionBuilderScreen> {
  final TextEditingController _agentsController =
      TextEditingController(text: '4');
  final TextEditingController _delayController =
      TextEditingController(text: '100');
  final TextEditingController _payloadController =
      TextEditingController(text: '42,0.95');

  bool _isExecuting = false;

  @override
  void dispose() {
    _agentsController.dispose();
    _delayController.dispose();
    _payloadController.dispose();
    super.dispose();
  }

  Future<void> _executeInstruction() async {
    setState(() => _isExecuting = true);
    try {
      final count = (int.tryParse(_agentsController.text) ?? 4).clamp(1, 32);
      final delayMs = int.tryParse(_delayController.text) ?? 100;
      final payload = _payloadController.text;
      final backend = SentientBackend();

      await backend.recordEvent(
        subagentId: 0,
        event: 'instruction_submitted',
        success: true,
        detail: 'agents=$count delay_ms=$delayMs payload=$payload',
      );

      final response = await backend.executePayload(
        jsonEncode({
          'max_children': count,
          'base_delay_ms': delayMs,
          'payload': payload,
        }),
      );

      if (!mounted) return;
      if (response['status'] == 'success') {
        if (response['threshold_exceeded'] == true) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text(
                'Anomaly Detected',
                style: TextStyle(color: Colors.redAccent),
              ),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Score: ${response['score']}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '[DIAGNOSTIC]:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.orangeAccent,
                      ),
                    ),
                    Text('${response['diagnostic']}'),
                    if (response.containsKey('solution')) ...[
                      const SizedBox(height: 12),
                      const Text(
                        '[SUGGESTED SOLUTION]:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.greenAccent,
                        ),
                      ),
                      Text('${response['solution']}'),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Acknowledge'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Payload OK — Score ${response['score']}'),
              backgroundColor: Colors.green.shade900,
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Execution error: ${response['error']}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to execute instruction: $e')),
      );
    } finally {
      if (mounted) setState(() => _isExecuting = false);
    }
  }

  Widget _buildInlineInput(
    TextEditingController controller,
    double width,
    String hint,
  ) {
    return Container(
      width: width,
      margin: const EdgeInsets.symmetric(horizontal: 8.0),
      child: TextField(
        controller: controller,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.cyanAccent,
          fontWeight: FontWeight.bold,
          fontSize: 22,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white30),
          filled: true,
          fillColor: Colors.white10,
          contentPadding:
              const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Instruction Builder')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Deploy ', style: TextStyle(fontSize: 22)),
                  _buildInlineInput(_agentsController, 76, '4'),
                  const Text(
                    ' anomaly detection agents',
                    style: TextStyle(fontSize: 22),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('with base delay ', style: TextStyle(fontSize: 22)),
                  _buildInlineInput(_delayController, 96, '100'),
                  const Text(' ms', style: TextStyle(fontSize: 22)),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'for telemetry payload:',
                    style: TextStyle(fontSize: 22),
                  ),
                  _buildInlineInput(_payloadController, 190, '42,0.95'),
                ],
              ),
              const SizedBox(height: 48),
              ElevatedButton.icon(
                onPressed: _isExecuting ? null : _executeInstruction,
                icon: _isExecuting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.rocket_launch, size: 24),
                label: const Text(
                  'EXECUTE INSTRUCTION',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 36, vertical: 20),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(32),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
