import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:asn1lib/asn1lib.dart';
import 'crypto_service.dart';

class PdfSigningService {
  final CryptoService _cryptoService = CryptoService();
  static const String _signedDocumentsKey = 'signed_documents';
  static const String _pinKey = 'signing_pin';

  // Set signing PIN
  Future<void> setSigningPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final hashedPin = sha256.convert(utf8.encode(pin)).toString();
    await prefs.setString(_pinKey, hashedPin);
  }

  // Verify signing PIN
  Future<bool> verifySigningPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final storedHashedPin = prefs.getString(_pinKey);
    if (storedHashedPin == null) return false;
    
    final hashedPin = sha256.convert(utf8.encode(pin)).toString();
    return hashedPin == storedHashedPin;
  }

  // Check if PIN is set
  Future<bool> hasPinSet() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pinKey) != null;
  }

  // Sign PDF document
  Future<String> signPdfDocument({
    required String pdfPath,
    required String pin,
    required String signerName,
    required String reason,
    required String location,
  }) async {
    try {
      // Verify PIN
      final isPinValid = await verifySigningPin(pin);
      if (!isPinValid) {
        throw 'Invalid PIN';
      }

      // Check if key pair exists
      final keyPair = await _cryptoService.getSavedKeyPair();
      if (keyPair == null) {
        throw 'Key pair not found. Please generate keys first.';
      }

      // Read original PDF
      final originalFile = File(pdfPath);
      if (!await originalFile.exists()) {
        throw 'PDF file not found';
      }

      final originalBytes = await originalFile.readAsBytes();

      // Create signature
      final signature = await _createDigitalSignature(
        originalBytes,
        keyPair['privateKey']!,
        signerName,
        reason,
        location,
      );

      // Create signed PDF
      final signedPdfBytes = await _createSignedPdf(
        originalBytes,
        signature,
        signerName,
        reason,
        location,
      );

      // Save signed PDF
      final signedPdfPath = await _saveSignedPdf(
        signedPdfBytes,
        originalFile.path.split('/').last,
      );

      // Store signing record
      await _storeSigningRecord({
        'originalPath': pdfPath,
        'signedPath': signedPdfPath,
        'signerName': signerName,
        'reason': reason,
        'location': location,
        'signedAt': DateTime.now().toIso8601String(),
        'fileSize': signedPdfBytes.length,
      });

      return signedPdfPath;
    } catch (e) {
      throw 'Failed to sign PDF: $e';
    }
  }

  // Create digital signature
  Future<Map<String, dynamic>> _createDigitalSignature(
    Uint8List pdfBytes,
    String privateKeyPem,
    String signerName,
    String reason,
    String location,
  ) async {
    // Parse private key
    final privateKey = _parsePrivateKeyFromPem(privateKeyPem);

    // Create document hash
    final documentHash = sha256.convert(pdfBytes);

    // Create signature data
    final signatureData = {
      'documentHash': documentHash.toString(),
      'signerName': signerName,
      'reason': reason,
      'location': location,
      'signedAt': DateTime.now().toIso8601String(),
    };

    final signatureJson = jsonEncode(signatureData);
    final signatureBytes = utf8.encode(signatureJson);

    // Sign the signature data
    final signer = RSASigner(SHA256Digest(), '0609608648016503040201');
    signer.init(true, PrivateKeyParameter<RSAPrivateKey>(privateKey));
    final signature = signer.generateSignature(signatureBytes);

    return {
      'signatureData': signatureData,
      'signature': base64.encode(signature.bytes),
      'algorithm': 'SHA256withRSA',
    };
  }

  // Create signed PDF with signature information
  Future<Uint8List> _createSignedPdf(
    Uint8List originalBytes,
    Map<String, dynamic> signature,
    String signerName,
    String reason,
    String location,
  ) async {
    // For now, we'll create a new PDF with signature information
    // In a real implementation, you'd modify the original PDF
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'DIGITALLY SIGNED DOCUMENT',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Text('Original document has been digitally signed.'),
              pw.SizedBox(height: 20),
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'DIGITAL SIGNATURE',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 10),
                    pw.Text('Signed by: $signerName'),
                    pw.Text('Reason: $reason'),
                    pw.Text('Location: $location'),
                    pw.Text('Date: ${DateTime.now().toString()}'),
                    pw.SizedBox(height: 10),
                    pw.Text(
                      'Algorithm: ${signature['algorithm']}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      'Document Hash: ${signature['signatureData']['documentHash']}',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                'Note: This is a simplified implementation. In production, the signature would be embedded in the original PDF.',
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          );
        },
      ),
    );

    return await pdf.save();
  }

  // Save signed PDF to device storage
  Future<String> _saveSignedPdf(Uint8List pdfBytes, String originalFileName) async {
    final directory = await getApplicationDocumentsDirectory();
    final signedDocsDir = Directory('${directory.path}/signed_documents');
    
    if (!await signedDocsDir.exists()) {
      await signedDocsDir.create(recursive: true);
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'signed_${timestamp}_$originalFileName';
    final filePath = '${signedDocsDir.path}/$fileName';
    
    final file = File(filePath);
    await file.writeAsBytes(pdfBytes);
    
    return filePath;
  }

  // Store signing record
  Future<void> _storeSigningRecord(Map<String, dynamic> record) async {
    final prefs = await SharedPreferences.getInstance();
    final existingRecords = prefs.getStringList(_signedDocumentsKey) ?? [];
    
    existingRecords.add(jsonEncode(record));
    await prefs.setStringList(_signedDocumentsKey, existingRecords);
  }

  // Get signed documents history
  Future<List<Map<String, dynamic>>> getSignedDocuments() async {
    final prefs = await SharedPreferences.getInstance();
    final recordStrings = prefs.getStringList(_signedDocumentsKey) ?? [];
    
    return recordStrings.map((recordString) {
      return Map<String, dynamic>.from(jsonDecode(recordString));
    }).toList();
  }

  // Delete signed document
  Future<void> deleteSignedDocument(String signedPath) async {
    try {
      // Delete file
      final file = File(signedPath);
      if (await file.exists()) {
        await file.delete();
      }

      // Remove from records
      final prefs = await SharedPreferences.getInstance();
      final recordStrings = prefs.getStringList(_signedDocumentsKey) ?? [];
      
      final updatedRecords = recordStrings.where((recordString) {
        final record = jsonDecode(recordString);
        return record['signedPath'] != signedPath;
      }).toList();
      
      await prefs.setStringList(_signedDocumentsKey, updatedRecords);
    } catch (e) {
      throw 'Failed to delete signed document: $e';
    }
  }

  // Parse private key from PEM (simplified version)
  RSAPrivateKey _parsePrivateKeyFromPem(String privateKeyPem) {
    final keyData = privateKeyPem
        .replaceAll('-----BEGIN RSA PRIVATE KEY-----', '')
        .replaceAll('-----END RSA PRIVATE KEY-----', '')
        .replaceAll('\n', '')
        .replaceAll('\r', '');

    final keyBytes = base64.decode(keyData);
    final asn1Parser = ASN1Parser(keyBytes);
    final topLevelSeq = asn1Parser.nextObject() as ASN1Sequence;

    final modulus = (topLevelSeq.elements[1] as ASN1Integer).valueAsBigInteger;
    final publicExponent = (topLevelSeq.elements[2] as ASN1Integer).valueAsBigInteger;
    final privateExponent = (topLevelSeq.elements[3] as ASN1Integer).valueAsBigInteger;
    final p = (topLevelSeq.elements[4] as ASN1Integer).valueAsBigInteger;
    final q = (topLevelSeq.elements[5] as ASN1Integer).valueAsBigInteger;

    return RSAPrivateKey(modulus, privateExponent, p, q);
  }

  // Get signed documents directory
  Future<String> getSignedDocumentsDirectory() async {
    final directory = await getApplicationDocumentsDirectory();
    return '${directory.path}/signed_documents';
  }
}
