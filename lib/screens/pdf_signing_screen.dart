import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../services/pdf_signing_service.dart';
import '../services/crypto_service.dart';

class PdfSigningScreen extends StatefulWidget {
  const PdfSigningScreen({super.key});

  @override
  State<PdfSigningScreen> createState() => _PdfSigningScreenState();
}

class _PdfSigningScreenState extends State<PdfSigningScreen> {
  final PdfSigningService _pdfSigningService = PdfSigningService();
  final CryptoService _cryptoService = CryptoService();
  
  bool _isLoading = false;
  bool _hasKeyPair = false;
  bool _hasPinSet = false;
  List<Map<String, dynamic>> _signedDocuments = [];

  @override
  void initState() {
    super.initState();
    _checkStatus();
    _loadSignedDocuments();
  }

  Future<void> _checkStatus() async {
    try {
      final hasKeys = await _cryptoService.hasKeyPair();
      final hasPin = await _pdfSigningService.hasPinSet();
      
      setState(() {
        _hasKeyPair = hasKeys;
        _hasPinSet = hasPin;
      });
    } catch (e) {
      _showErrorSnackBar('Error checking status: $e');
    }
  }

  Future<void> _loadSignedDocuments() async {
    try {
      final documents = await _pdfSigningService.getSignedDocuments();
      setState(() {
        _signedDocuments = documents.reversed.toList(); // Show newest first
      });
    } catch (e) {
      _showErrorSnackBar('Error loading signed documents: $e');
    }
  }

  Future<void> _setupPin() async {
    final pin = await _showPinSetupDialog();
    if (pin == null) return;

    try {
      await _pdfSigningService.setSigningPin(pin);
      setState(() {
        _hasPinSet = true;
      });
      _showSuccessSnackBar('PIN set successfully!');
    } catch (e) {
      _showErrorSnackBar('Error setting PIN: $e');
    }
  }

  Future<void> _selectAndSignPdf() async {
    if (!_hasKeyPair) {
      _showErrorSnackBar('Please generate key pair first');
      return;
    }

    if (!_hasPinSet) {
      _showErrorSnackBar('Please set up your signing PIN first');
      return;
    }

    // Select PDF file
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.single.path != null) {
      final pdfPath = result.files.single.path!;
      await _signPdfDocument(pdfPath);
    }
  }

  Future<void> _signPdfDocument(String pdfPath) async {
    final signingInfo = await _showSigningInfoDialog();
    if (signingInfo == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final signedPath = await _pdfSigningService.signPdfDocument(
        pdfPath: pdfPath,
        pin: signingInfo['pin']!,
        signerName: signingInfo['signerName']!,
        reason: signingInfo['reason']!,
        location: signingInfo['location']!,
      );

      await _loadSignedDocuments(); // Refresh the list
      _showSuccessSnackBar('PDF signed successfully!');
    } catch (e) {
      _showErrorSnackBar('Error signing PDF: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('PDF Signing'),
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
                  Text('Signing PDF document...'),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PDF Digital Signing',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Prerequisites check
                  if (!_hasKeyPair || !_hasPinSet) ...[
                    Card(
                      elevation: 2,
                      color: Colors.orange.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                FaIcon(FontAwesomeIcons.triangleExclamation, color: Colors.orange.shade600),
                                const SizedBox(width: 12),
                                const Text(
                                  'Setup Required',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (!_hasKeyPair)
                              const Text('• Generate key pair in the Keys tab'),
                            if (!_hasPinSet)
                              const Text('• Set up your signing PIN'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Main signing card
                  Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.filePdf,
                            size: 64,
                            color: Color(0xFF39638D),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Sign PDF Documents',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Select and digitally sign PDF documents with your certificate.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 20),
                          
                          if (!_hasPinSet)
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _hasKeyPair ? _setupPin : null,
                                icon: const FaIcon(FontAwesomeIcons.lock),
                                label: const Text('Setup Signing PIN'),
                              ),
                            )
                          else
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _hasKeyPair && _hasPinSet ? _selectAndSignPdf : null,
                                icon: const FaIcon(FontAwesomeIcons.upload),
                                label: const Text('Select PDF to Sign'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  // Signed documents history
                  if (_signedDocuments.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'Signed Documents',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _signedDocuments.length,
                      itemBuilder: (context, index) {
                        final doc = _signedDocuments[index];
                        return Card(
                          elevation: 2,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const FaIcon(
                              FontAwesomeIcons.filePdf,
                              color: Colors.red,
                            ),
                            title: Text(
                              doc['signedPath'].split('/').last,
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Signed: ${_formatDate(doc['signedAt'])}'),
                                Text('Size: ${_formatFileSize(doc['fileSize'])}'),
                              ],
                            ),
                            trailing: PopupMenuButton(
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'view',
                                  child: Row(
                                    children: [
                                      FaIcon(FontAwesomeIcons.eye),
                                      SizedBox(width: 8),
                                      Text('View Details'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      FaIcon(FontAwesomeIcons.trash, color: Colors.red),
                                      SizedBox(width: 8),
                                      Text('Delete', style: TextStyle(color: Colors.red)),
                                    ],
                                  ),
                                ),
                              ],
                              onSelected: (value) {
                                if (value == 'view') {
                                  _showDocumentDetails(doc);
                                } else if (value == 'delete') {
                                  _deleteSignedDocument(doc);
                                }
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Future<String?> _showPinSetupDialog() async {
    final formKey = GlobalKey<FormState>();
    final pinController = TextEditingController();
    final confirmPinController = TextEditingController();

    return await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Setup Signing PIN'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Create a 6-digit PIN to secure your document signing.',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: pinController,
                decoration: const InputDecoration(
                  labelText: 'PIN',
                  prefixIcon: FaIcon(FontAwesomeIcons.lock),
                ),
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                validator: (value) {
                  if (value?.length != 6) return 'PIN must be 6 digits';
                  if (!RegExp(r'^\d+$').hasMatch(value!)) return 'PIN must contain only numbers';
                  return null;
                },
              ),
              TextFormField(
                controller: confirmPinController,
                decoration: const InputDecoration(
                  labelText: 'Confirm PIN',
                  prefixIcon: FaIcon(FontAwesomeIcons.lockOpen),
                ),
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: true,
                validator: (value) {
                  if (value != pinController.text) return 'PINs do not match';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              pinController.dispose();
              confirmPinController.dispose();
              Navigator.of(context).pop();
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                final pin = pinController.text;
                pinController.dispose();
                confirmPinController.dispose();
                Navigator.of(context).pop(pin);
              }
            },
            child: const Text('Set PIN'),
          ),
        ],
      ),
    );
  }

  Future<Map<String, String>?> _showSigningInfoDialog() async {
    final formKey = GlobalKey<FormState>();
    final controllers = {
      'pin': TextEditingController(),
      'signerName': TextEditingController(),
      'reason': TextEditingController(),
      'location': TextEditingController(),
    };

    // Pre-fill some fields
    controllers['reason']!.text = 'Document approval';
    controllers['location']!.text = 'Mobile Device';

    return await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Signing Information'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: controllers['pin'],
                  decoration: const InputDecoration(
                    labelText: 'Signing PIN',
                    prefixIcon: FaIcon(FontAwesomeIcons.lock),
                  ),
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  obscureText: true,
                  validator: (value) {
                    if (value?.length != 6) return 'Enter 6-digit PIN';
                    return null;
                  },
                ),
                TextFormField(
                  controller: controllers['signerName'],
                  decoration: const InputDecoration(
                    labelText: 'Signer Name',
                    prefixIcon: FaIcon(FontAwesomeIcons.user),
                  ),
                  validator: (value) => value?.isEmpty == true ? 'Required' : null,
                ),
                TextFormField(
                  controller: controllers['reason'],
                  decoration: const InputDecoration(
                    labelText: 'Reason for Signing',
                    prefixIcon: FaIcon(FontAwesomeIcons.fileText),
                  ),
                  validator: (value) => value?.isEmpty == true ? 'Required' : null,
                ),
                TextFormField(
                  controller: controllers['location'],
                  decoration: const InputDecoration(
                    labelText: 'Location',
                    prefixIcon: FaIcon(FontAwesomeIcons.locationDot),
                  ),
                  validator: (value) => value?.isEmpty == true ? 'Required' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              for (var controller in controllers.values) {
                controller.dispose();
              }
              Navigator.of(context).pop();
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                final result = <String, String>{};
                for (var entry in controllers.entries) {
                  result[entry.key] = entry.value.text.trim();
                }
                
                for (var controller in controllers.values) {
                  controller.dispose();
                }
                
                Navigator.of(context).pop(result);
              }
            },
            child: const Text('Sign Document'),
          ),
        ],
      ),
    );
  }

  void _showDocumentDetails(Map<String, dynamic> doc) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Document Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('File Name', doc['signedPath'].split('/').last),
            _buildDetailRow('Signer', doc['signerName']),
            _buildDetailRow('Reason', doc['reason']),
            _buildDetailRow('Location', doc['location']),
            _buildDetailRow('Signed Date', _formatDate(doc['signedAt'])),
            _buildDetailRow('File Size', _formatFileSize(doc['fileSize'])),
          ],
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSignedDocument(Map<String, dynamic> doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Signed Document'),
        content: const Text('Are you sure you want to delete this signed document?'),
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
    );

    if (confirmed == true) {
      try {
        await _pdfSigningService.deleteSignedDocument(doc['signedPath']);
        await _loadSignedDocuments();
        _showSuccessSnackBar('Document deleted successfully');
      } catch (e) {
        _showErrorSnackBar('Error deleting document: $e');
      }
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown';
    try {
      DateTime date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Unknown';
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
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