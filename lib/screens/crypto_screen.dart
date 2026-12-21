import 'package:flutter/material.dart';
import '../models/sentient_models.dart';
import '../services/sentient_backend.dart';

class CryptoScreen extends StatefulWidget {
  const CryptoScreen({super.key});

  @override
  State<CryptoScreen> createState() => _CryptoScreenState();
}

class _CryptoScreenState extends State<CryptoScreen> {
  final _plaintextController = TextEditingController(text: 'sentient payload');
  final _passwordController = TextEditingController(text: 'local-key');
  final _ciphertextController = TextEditingController();
  final _hashInputController = TextEditingController(text: 'sentient payload');
  final _primaryHexController = TextEditingController();
  final _secondaryHexController = TextEditingController();
  final _iterationsController = TextEditingController(text: '1000');
  final _foldDepthController = TextEditingController(text: '5');

  String _hashAlgo = 'sha256';
  bool _deterministic = false;
  bool _busy = false;
  String? _error;
  CryptoEncryptResult? _encryptResult;
  String? _decryptedText;
  CryptoHashResult? _hashResult;
  CryptoAnalyzeResult? _analyzeResult;

  @override
  void dispose() {
    _plaintextController.dispose();
    _passwordController.dispose();
    _ciphertextController.dispose();
    _hashInputController.dispose();
    _primaryHexController.dispose();
    _secondaryHexController.dispose();
    _iterationsController.dispose();
    _foldDepthController.dispose();
    super.dispose();
  }

  int get _iterations =>
      (int.tryParse(_iterationsController.text.trim()) ?? 1000)
          .clamp(1, 250000);
  int get _foldDepth =>
      (int.tryParse(_foldDepthController.text.trim()) ?? 5).clamp(1, 32);

  Future<void> _encrypt() async {
    setState(() {
      _busy = true;
      _error = null;
      _encryptResult = null;
    });
    try {
      final res = await SentientBackend().cryptoEncrypt(
        plaintext: _plaintextController.text,
        password: _passwordController.text,
        deterministic: _deterministic,
        hashAlgo: _hashAlgo,
        foldDepth: _foldDepth,
        kdfIterations: _iterations,
      );
      if (!mounted) return;
      setState(() {
        _encryptResult = res;
        _ciphertextController.text = res.ciphertextHex;
        _primaryHexController.text = res.ciphertextHex;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decrypt() async {
    setState(() {
      _busy = true;
      _error = null;
      _decryptedText = null;
    });
    try {
      final plain = await SentientBackend().cryptoDecrypt(
        ciphertextHex: _ciphertextController.text.trim(),
        password: _passwordController.text,
        hashAlgo: _hashAlgo,
        foldDepth: _foldDepth,
        kdfIterations: _iterations,
      );
      if (!mounted) return;
      setState(() => _decryptedText = plain);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hash() async {
    setState(() {
      _busy = true;
      _error = null;
      _hashResult = null;
    });
    try {
      final res = await SentientBackend().cryptoHash(
        data: _hashInputController.text,
        hashAlgo: _hashAlgo,
        foldDepth: _foldDepth,
      );
      if (!mounted) return;
      setState(() {
        _hashResult = res;
        if (_primaryHexController.text.isEmpty) {
          _primaryHexController.text = res.digestHex;
        } else {
          _secondaryHexController.text = res.digestHex;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _analyze() async {
    setState(() {
      _busy = true;
      _error = null;
      _analyzeResult = null;
    });
    try {
      final res = await SentientBackend().cryptoAnalyze(
        primaryHex: _primaryHexController.text.trim(),
        secondaryHex: _secondaryHexController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _analyzeResult = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Crypto Suite'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Encrypt / Decrypt'),
              Tab(text: 'Hash / Analyze'),
            ],
          ),
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: Colors.amber.withValues(alpha: 0.12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: const Text(
                'Legacy cothink compatibility suite (AES-256-CTR + HMAC-SHA256 + InFoldingRhash). '
                'Deterministic salt mode is not recommended for new protocols.',
                style: TextStyle(fontSize: 11, color: Colors.amberAccent),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _hashAlgo,
                      decoration: const InputDecoration(
                        labelText: 'Hash Algo',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'sha256', child: Text('SHA-256')),
                        DropdownMenuItem(value: 'sha512', child: Text('SHA-512')),
                        DropdownMenuItem(value: 'sha3_256', child: Text('SHA3-256')),
                        DropdownMenuItem(value: 'sha3_512', child: Text('SHA3-512')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _hashAlgo = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 84,
                    child: TextField(
                      controller: _foldDepthController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Depth',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      controller: _iterationsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'KDF Iters',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [_buildCipherTab(), _buildHashAnalyzeTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCipherTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _passwordController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Password',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _plaintextController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Plaintext',
            border: OutlineInputBorder(),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Deterministic salt (legacy mode)'),
          value: _deterministic,
          onChanged: (v) => setState(() => _deterministic = v),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _encrypt,
          icon: const Icon(Icons.lock),
          label: const Text('Encrypt'),
        ),
        if (_encryptResult != null) ...[
          const SizedBox(height: 10),
          Text(
            'Size: ${_encryptResult!.plaintextSize}B → ${_encryptResult!.ciphertextSize}B '
            '(${_encryptResult!.expansionRatio.toStringAsFixed(2)}×) • '
            'Entropy: ${_encryptResult!.entropyBitsPerByte.toStringAsFixed(3)} b/B',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _ciphertextController,
          maxLines: 4,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: const InputDecoration(
            labelText: 'Ciphertext (hex)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : _decrypt,
          icon: const Icon(Icons.lock_open),
          label: const Text('Decrypt'),
        ),
        if (_decryptedText != null) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SelectableText(
                _decryptedText!,
                style: const TextStyle(color: Colors.greenAccent),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHashAnalyzeTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _hashInputController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Data to Hash (InFoldingRhash)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _busy ? null : _hash,
          icon: const Icon(Icons.tag),
          label: const Text('Compute Digest'),
        ),
        if (_hashResult != null) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    _hashResult!.digestHex,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Colors.cyanAccent,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Entropy: ${_hashResult!.entropyBitsPerByte.toStringAsFixed(3)} b/B • '
                    'Unique bytes: ${_hashResult!.uniqueBytes}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _primaryHexController,
          maxLines: 2,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: const InputDecoration(
            labelText: 'Primary Hex Buffer',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _secondaryHexController,
          maxLines: 2,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: const InputDecoration(
            labelText: 'Secondary Hex Buffer (optional avalanche compare)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : _analyze,
          icon: const Icon(Icons.analytics),
          label: const Text('Analyze Entropy / Avalanche'),
        ),
        if (_analyzeResult != null) ...[
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_analyzeResult!.entropy != null)
                    Text(
                      'Entropy: ${_analyzeResult!.entropy!.toStringAsFixed(4)} bits/byte '
                      '(${_analyzeResult!.uniqueBytes}/${_analyzeResult!.totalBytes} unique/total bytes)',
                    ),
                  if (_analyzeResult!.lengthMatch != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _analyzeResult!.lengthMatch!
                          ? 'Bit diff: ${_analyzeResult!.differentBits} '
                              '(${((_analyzeResult!.bitDifferenceRatio ?? 0) * 100).toStringAsFixed(1)}%) '
                              '— ${_analyzeResult!.avalancheEffect}'
                          : 'Length mismatch — cannot compute bit avalanche ratio.',
                      style: const TextStyle(color: Colors.amberAccent),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
