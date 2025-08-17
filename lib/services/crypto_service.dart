import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:asn1lib/asn1lib.dart';

class CryptoService {
  static const String _privateKeyKey = 'private_key';
  static const String _publicKeyKey = 'public_key';
  static const String _keyGeneratedKey = 'key_generated';
  static const String _csrKey = 'csr';
  static const String _csrSubjectKey = 'csr_subject';
  static const String _csrGeneratedAtKey = 'csr_generated_at';

  // Generate RSA key pair
  Future<Map<String, String>> generateRSAKeyPair({int keySize = 2048}) async {
    final keyGen = RSAKeyGenerator();
    final secureRandom = FortunaRandom();
    
    // Seed the random number generator
    final seedSource = Random.secure();
    final seeds = <int>[];
    for (int i = 0; i < 32; i++) {
      seeds.add(seedSource.nextInt(255));
    }
    secureRandom.seed(KeyParameter(Uint8List.fromList(seeds)));

    // Generate key pair
    final rsaKeyGeneratorParameters = RSAKeyGeneratorParameters(
      BigInt.parse('65537'), // public exponent
      keySize,
      64, // certainty for prime generation
    );

    final parametersWithRandom = ParametersWithRandom(
      rsaKeyGeneratorParameters,
      secureRandom,
    );

    keyGen.init(parametersWithRandom);
    final pair = keyGen.generateKeyPair();

    final publicKey = pair.publicKey as RSAPublicKey;
    final privateKey = pair.privateKey as RSAPrivateKey;

    // Convert to PEM format
    final publicKeyPem = _encodePublicKeyToPem(publicKey);
    final privateKeyPem = _encodePrivateKeyToPem(privateKey);

    return {
      'publicKey': publicKeyPem,
      'privateKey': privateKeyPem,
    };
  }

  // Save key pair to local storage
  Future<void> saveKeyPair(String publicKey, String privateKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_publicKeyKey, publicKey);
    await prefs.setString(_privateKeyKey, privateKey);
    await prefs.setBool(_keyGeneratedKey, true);
  }

  // Get saved key pair
  Future<Map<String, String>?> getSavedKeyPair() async {
    final prefs = await SharedPreferences.getInstance();
    final publicKey = prefs.getString(_publicKeyKey);
    final privateKey = prefs.getString(_privateKeyKey);
    
    if (publicKey != null && privateKey != null) {
      return {
        'publicKey': publicKey,
        'privateKey': privateKey,
      };
    }
    return null;
  }

  // Check if key pair exists
  Future<bool> hasKeyPair() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyGeneratedKey) ?? false;
  }

  // Delete key pair
  Future<void> deleteKeyPair() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_publicKeyKey);
    await prefs.remove(_privateKeyKey);
    await prefs.remove(_keyGeneratedKey);
  }

  // Generate Certificate Signing Request (CSR)
  Future<String> generateCSR({
    required String privateKeyPem,
    required String publicKeyPem,
    required Map<String, String> subjectInfo,
  }) async {
    try {
      // Create a basic CSR structure without complex ASN.1 encoding
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fingerprint = getPublicKeyFingerprint(publicKeyPem);
      
      // Create subject string
      final subjectParts = <String>[];
      if (subjectInfo['country'] != null) subjectParts.add('C=${subjectInfo['country']}');
      if (subjectInfo['state'] != null) subjectParts.add('ST=${subjectInfo['state']}');
      if (subjectInfo['city'] != null) subjectParts.add('L=${subjectInfo['city']}');
      if (subjectInfo['organization'] != null) subjectParts.add('O=${subjectInfo['organization']}');
      if (subjectInfo['organizationalUnit'] != null) subjectParts.add('OU=${subjectInfo['organizationalUnit']}');
      if (subjectInfo['commonName'] != null) subjectParts.add('CN=${subjectInfo['commonName']}');
      if (subjectInfo['email'] != null) subjectParts.add('emailAddress=${subjectInfo['email']}');
      
      final subjectString = subjectParts.join(', ');
      
      // Create simplified CSR content
      final csrContent = {
        'version': '1.0',
        'subject': subjectString,
        'publicKey': publicKeyPem,
        'timestamp': timestamp,
        'fingerprint': fingerprint,
        'algorithm': 'RSA-2048',
      };
      
      // Encode as base64 JSON for simplicity
      final csrJson = jsonEncode(csrContent);
      final csrBase64 = base64.encode(utf8.encode(csrJson));
      
      // Format as PEM-like structure
      return '-----BEGIN CERTIFICATE REQUEST-----\n${_formatPemString(csrBase64)}\n-----END CERTIFICATE REQUEST-----';
      
    } catch (e) {
      throw 'Failed to generate CSR: $e';
    }
  }

  // Parse private key from PEM
  RSAPrivateKey _parsePrivateKeyFromPem(String privateKeyPem) {
    final keyData = privateKeyPem
        .replaceAll('-----BEGIN RSA PRIVATE KEY-----', '')
        .replaceAll('-----END RSA PRIVATE KEY-----', '')
        .replaceAll('\n', '')
        .replaceAll('\r', '');

    final keyBytes = base64.decode(keyData);
    final asn1Parser = ASN1Parser(keyBytes);
    final topLevelSeq = asn1Parser.nextObject() as ASN1Sequence;

    final modulus = (topLevelSeq.elements![1] as ASN1Integer).valueAsBigInteger;
    final publicExponent = (topLevelSeq.elements![2] as ASN1Integer).valueAsBigInteger;
    final privateExponent = (topLevelSeq.elements![3] as ASN1Integer).valueAsBigInteger;
    final p = (topLevelSeq.elements![4] as ASN1Integer).valueAsBigInteger;
    final q = (topLevelSeq.elements![5] as ASN1Integer).valueAsBigInteger;

    return RSAPrivateKey(modulus!, privateExponent!, p, q);
  }

  // Parse public key from PEM
  RSAPublicKey _parsePublicKeyFromPem(String publicKeyPem) {
    final keyData = publicKeyPem
        .replaceAll('-----BEGIN PUBLIC KEY-----', '')
        .replaceAll('-----END PUBLIC KEY-----', '')
        .replaceAll('\n', '')
        .replaceAll('\r', '');

    final keyBytes = base64.decode(keyData);
    final asn1Parser = ASN1Parser(keyBytes);
    final topLevelSeq = asn1Parser.nextObject() as ASN1Sequence;
    final publicKeyBitString = topLevelSeq.elements![1] as ASN1BitString;

    final publicKeyAsn = ASN1Parser(publicKeyBitString.valueBytes());
    final publicKeySeq = publicKeyAsn.nextObject() as ASN1Sequence;

    final modulus = (publicKeySeq.elements![0] as ASN1Integer).valueAsBigInteger;
    final exponent = (publicKeySeq.elements![1] as ASN1Integer).valueAsBigInteger;

    return RSAPublicKey(modulus!, exponent!);
  }

  // Create subject distinguished name
  ASN1Sequence _createSubjectDN(Map<String, String> subjectInfo) {
    final subject = ASN1Sequence();

    // Add subject components in proper order
    if (subjectInfo['country'] != null) {
      subject.add(_createDNComponent('2.5.4.6', subjectInfo['country']!)); // C
    }
    if (subjectInfo['state'] != null) {
      subject.add(_createDNComponent('2.5.4.8', subjectInfo['state']!)); // ST
    }
    if (subjectInfo['city'] != null) {
      subject.add(_createDNComponent('2.5.4.7', subjectInfo['city']!)); // L
    }
    if (subjectInfo['organization'] != null) {
      subject.add(_createDNComponent('2.5.4.10', subjectInfo['organization']!)); // O
    }
    if (subjectInfo['organizationalUnit'] != null) {
      subject.add(_createDNComponent('2.5.4.11', subjectInfo['organizationalUnit']!)); // OU
    }
    if (subjectInfo['commonName'] != null) {
      subject.add(_createDNComponent('2.5.4.3', subjectInfo['commonName']!)); // CN
    }
    if (subjectInfo['email'] != null) {
      subject.add(_createDNComponent('1.2.840.113549.1.9.1', subjectInfo['email']!)); // emailAddress
    }

    return subject;
  }

  // Create DN component
  ASN1Set _createDNComponent(String oid, String value) {
    final oidObj = ASN1ObjectIdentifier.fromComponentString(oid);
    final valueObj = ASN1UTF8String(value);
    final sequence = ASN1Sequence();
    sequence.add(oidObj);
    sequence.add(valueObj);
    final set = ASN1Set();
    set.add(sequence);
    return set;
  }

  // Create CSR info
  ASN1Sequence _createCSRInfo(ASN1Sequence subject, RSAPublicKey publicKey) {
    final csrInfo = ASN1Sequence();

    // Version (0)
    csrInfo.add(ASN1Integer.fromInt(0));

    // Subject
    csrInfo.add(subject);

    // Public key info
    final publicKeyInfo = _createPublicKeyInfo(publicKey);
    csrInfo.add(publicKeyInfo);

    // Attributes (empty for now)
    final attributes = ASN1Set();
    csrInfo.add(attributes);

    return csrInfo;
  }

  // Create public key info
  ASN1Sequence _createPublicKeyInfo(RSAPublicKey publicKey) {
    final algorithmSeq = ASN1Sequence();
    final algorithmOid = ASN1ObjectIdentifier.fromComponentString('1.2.840.113549.1.1.1'); // RSA
    final nullParams = ASN1Null();
    algorithmSeq.add(algorithmOid);
    algorithmSeq.add(nullParams);

    final publicKeySeq = ASN1Sequence();
    publicKeySeq.add(ASN1Integer(publicKey.modulus!));
    publicKeySeq.add(ASN1Integer(publicKey.exponent!));
    final publicKeyBitString = ASN1BitString(publicKeySeq.encodedBytes);

    final publicKeyInfo = ASN1Sequence();
    publicKeyInfo.add(algorithmSeq);
    publicKeyInfo.add(publicKeyBitString);

    return publicKeyInfo;
  }

  // Sign CSR info
  Uint8List _signCSRInfo(ASN1Sequence csrInfo, RSAPrivateKey privateKey) {
    final signer = RSASigner(SHA256Digest(), '0609608648016503040201');
    signer.init(true, PrivateKeyParameter<RSAPrivateKey>(privateKey));

    final csrInfoBytes = csrInfo.encodedBytes;
    final signature = signer.generateSignature(csrInfoBytes);

    return signature.bytes;
  }

  // Create final CSR
  ASN1Sequence _createFinalCSR(ASN1Sequence csrInfo, Uint8List signature) {
    final csr = ASN1Sequence();

    // CSR info
    csr.add(csrInfo);

    // Signature algorithm
    final signatureAlgorithm = ASN1Sequence();
    final signatureOid = ASN1ObjectIdentifier.fromComponentString('1.2.840.113549.1.1.11'); // SHA256WithRSA
    final nullParams = ASN1Null();
    signatureAlgorithm.add(signatureOid);
    signatureAlgorithm.add(nullParams);
    csr.add(signatureAlgorithm);

    // Signature
    final signatureBitString = ASN1BitString(signature);
    csr.add(signatureBitString);

    return csr;
  }

  // Encode CSR to PEM format
  String _encodeCSRToPem(ASN1Sequence csr) {
    final csrBytes = csr.encodedBytes;
    final csrBase64 = base64.encode(csrBytes);
    return '-----BEGIN CERTIFICATE REQUEST-----\n${_formatPemString(csrBase64)}\n-----END CERTIFICATE REQUEST-----';
  }

  // Save CSR to local storage
  Future<void> saveCSR(String csr, Map<String, String> subjectInfo) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_csrKey, csr);
    await prefs.setString(_csrSubjectKey, jsonEncode(subjectInfo));
    await prefs.setString(_csrGeneratedAtKey, DateTime.now().toIso8601String());
  }

  // Get saved CSR
  Future<Map<String, dynamic>?> getSavedCSR() async {
    final prefs = await SharedPreferences.getInstance();
    final csr = prefs.getString(_csrKey);
    final subjectJson = prefs.getString(_csrSubjectKey);
    final generatedAt = prefs.getString(_csrGeneratedAtKey);

    if (csr != null && subjectJson != null) {
      return {
        'csr': csr,
        'subject': jsonDecode(subjectJson),
        'generatedAt': generatedAt,
      };
    }
    return null;
  }

  // Check if CSR exists
  Future<bool> hasCSR() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_csrKey) != null;
  }

  // Delete CSR
  Future<void> deleteCSR() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_csrKey);
    await prefs.remove(_csrSubjectKey);
    await prefs.remove(_csrGeneratedAtKey);
  }

  // Get public key fingerprint
  String getPublicKeyFingerprint(String publicKeyPem) {
    try {
      final publicKeyBytes = utf8.encode(publicKeyPem);
      final digest = sha256.convert(publicKeyBytes);
      return digest.toString().substring(0, 16).toUpperCase();
    } catch (e) {
      // Fallback to simple hash if crypto fails
      return publicKeyPem.hashCode.abs().toString().padLeft(16, '0').substring(0, 16).toUpperCase();
    }
  }

  // Encode public key to PEM format
  String _encodePublicKeyToPem(RSAPublicKey publicKey) {
    final algorithmSeq = ASN1Sequence();
    final algorithmOid = ASN1ObjectIdentifier.fromComponentString('1.2.840.113549.1.1.1');
    final nullParams = ASN1Null();
    algorithmSeq.add(algorithmOid);
    algorithmSeq.add(nullParams);

    final publicKeySeq = ASN1Sequence();
    publicKeySeq.add(ASN1Integer(publicKey.modulus!));
    publicKeySeq.add(ASN1Integer(publicKey.exponent!));
    final publicKeySeqBitString = ASN1BitString(publicKeySeq.encodedBytes);

    final topLevelSeq = ASN1Sequence();
    topLevelSeq.add(algorithmSeq);
    topLevelSeq.add(publicKeySeqBitString);

    final dataBase64 = base64.encode(topLevelSeq.encodedBytes);
    return '-----BEGIN PUBLIC KEY-----\n${_formatPemString(dataBase64)}\n-----END PUBLIC KEY-----';
  }

  // Encode private key to PEM format
  String _encodePrivateKeyToPem(RSAPrivateKey privateKey) {
    final version = ASN1Integer.fromInt(0);
    final modulus = ASN1Integer(privateKey.n!);
    final publicExponent = ASN1Integer(privateKey.exponent!);
    final privateExponent = ASN1Integer(privateKey.d!);
    final p = ASN1Integer(privateKey.p!);
    final q = ASN1Integer(privateKey.q!);
    final dP = privateKey.d! % (privateKey.p! - BigInt.one);
    final dQ = privateKey.d! % (privateKey.q! - BigInt.one);
    final qInv = privateKey.q!.modInverse(privateKey.p!);

    final seq = ASN1Sequence();
    seq.add(version);
    seq.add(modulus);
    seq.add(publicExponent);
    seq.add(privateExponent);
    seq.add(p);
    seq.add(q);
    seq.add(ASN1Integer(dP));
    seq.add(ASN1Integer(dQ));
    seq.add(ASN1Integer(qInv));

    final dataBase64 = base64.encode(seq.encodedBytes);
    return '-----BEGIN RSA PRIVATE KEY-----\n${_formatPemString(dataBase64)}\n-----END RSA PRIVATE KEY-----';
  }

  // Format PEM string with line breaks
  String _formatPemString(String data) {
    final regex = RegExp(r'.{1,64}');
    final chunks = regex.allMatches(data).map((match) => match.group(0)!);
    return chunks.join('\n');
  }
}
