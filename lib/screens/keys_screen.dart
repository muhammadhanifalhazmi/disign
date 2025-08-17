import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../services/crypto_service.dart';
import '../services/auth_service.dart';

class KeysScreen extends StatefulWidget {
  const KeysScreen({super.key});

  @override
  State<KeysScreen> createState() => _KeysScreenState();
}

class _KeysScreenState extends State<KeysScreen> {
  final CryptoService _cryptoService = CryptoService();
  final AuthService _authService = AuthService();
  
  bool _isLoading = false;
  bool _hasKeyPair = false;
  Map<String, String>? _keyPair;
  String? _publicKeyFingerprint;

  @override
  void initState() {
    super.initState();
    _checkExistingKeys();
  }

  Future<void> _checkExistingKeys() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final hasKeys = await _cryptoService.hasKeyPair();
      if (hasKeys) {
        final keyPair = await _cryptoService.getSavedKeyPair();
        if (keyPair != null) {
          final fingerprint = _cryptoService.getPublicKeyFingerprint(keyPair['publicKey']!);
          setState(() {
            _hasKeyPair = true;
            _keyPair = keyPair;
            _publicKeyFingerprint = fingerprint;
          });
        }
      }
    } catch (e) {
      _showErrorSnackBar('Error checking existing keys: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _generateKeyPair() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Generate new key pair
      final keyPair = await _cryptoService.generateRSAKeyPair();
      
      // Save to local storage
      await _cryptoService.saveKeyPair(keyPair['publicKey']!, keyPair['privateKey']!);
      
      // Update user profile in Firebase
      final user = _authService.currentUser;
      if (user != null) {
        await _authService.updateUserProfile(user.uid, {
          'hasKeyPair': true,
          'keyGeneratedAt': DateTime.now().toIso8601String(),
        });
      }

      // Get fingerprint
      final fingerprint = _cryptoService.getPublicKeyFingerprint(keyPair['publicKey']!);

      setState(() {
        _hasKeyPair = true;
        _keyPair = keyPair;
        _publicKeyFingerprint = fingerprint;
      });

      _showSuccessSnackBar('Key pair generated successfully!');
    } catch (e) {
      _showErrorSnackBar('Error generating key pair: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteKeyPair() async {
    final confirmed = await _showDeleteConfirmationDialog();
    if (!confirmed) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await _cryptoService.deleteKeyPair();
      
      // Update user profile in Firebase
      final user = _authService.currentUser;
      if (user != null) {
        await _authService.updateUserProfile(user.uid, {
          'hasKeyPair': false,
          'hasCertificate': false,
        });
      }

      setState(() {
        _hasKeyPair = false;
        _keyPair = null;
        _publicKeyFingerprint = null;
      });

      _showSuccessSnackBar('Key pair deleted successfully!');
    } catch (e) {
      _showErrorSnackBar('Error deleting key pair: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Key Management'),
        backgroundColor: const Color(0xFF39638D),
        foregroundColor: Colors.white,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const FaIcon(FontAwesomeIcons.arrowLeft),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Processing keys...'),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          FaIcon(
                            _hasKeyPair ? FontAwesomeIcons.circleCheck : FontAwesomeIcons.key,
                            size: 64,
                            color: _hasKeyPair ? Colors.green : const Color(0xFF39638D),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _hasKeyPair ? 'Key Pair Generated' : 'Generate Key Pair',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _hasKeyPair 
                                ? 'Your RSA key pair is ready for certificate generation.'
                                : 'Generate your public and private key pair for digital certificate creation.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 20),
                          
                          if (!_hasKeyPair)
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _generateKeyPair,
                                child: const Text('Generate Key Pair'),
                              ),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _deleteKeyPair,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.red,
                                      side: const BorderSide(color: Colors.red),
                                    ),
                                    child: const Text('Delete Keys'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: _showKeyDetails,
                                    child: const Text('View Details'),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),

                  if (_hasKeyPair && _publicKeyFingerprint != null) ...[
                    const SizedBox(height: 20),
                    Card(
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Key Information',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildInfoRow('Algorithm', 'RSA-2048'),
                            _buildInfoRow('Fingerprint', _publicKeyFingerprint!),
                            _buildInfoRow('Status', 'Active'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  void _showKeyDetails() {
    if (_keyPair == null) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Key Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Public Key:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  _keyPair!['publicKey']!,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _keyPair!['publicKey']!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Public key copied to clipboard')),
                        );
                      },
                      icon: const FaIcon(FontAwesomeIcons.copy),
                      label: const Text('Copy Public Key'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<bool> _showDeleteConfirmationDialog() async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Key Pair'),
        content: const Text(
          'Are you sure you want to delete your key pair? This action cannot be undone and will also invalidate your certificate.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ?? false;
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }
}