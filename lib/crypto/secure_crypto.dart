import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

class SecureCrypto {
  static final _aesGcm = AesGcm.with256bits();

  /// Encrypts data using AES-256-GCM.
  /// Returns: [nonce (12 bytes)][ciphertext][tag (16 bytes)]
  static Future<Uint8List> encrypt(
    Uint8List plaintext,
    SecretKey key, {
    Uint8List? nonce,
  }) async {
    final nonceBytes = nonce ?? secureRandomBytes(12);
    final secretBox = await _aesGcm.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonceBytes,
    );

    final result = BytesBuilder()
      ..add(secretBox.nonce)
      ..add(secretBox.cipherText)
      ..add(secretBox.mac.bytes);
    return result.toBytes();
  }

  /// Decrypts AES-256-GCM packet.
  static Future<Uint8List?> decrypt(
    Uint8List encryptedData,
    SecretKey key,
  ) async {
    if (encryptedData.length < 28) return null;

    try {
      final nonce = encryptedData.sublist(0, 12);
      final cipherText = encryptedData.sublist(12, encryptedData.length - 16);
      final mac = Mac(encryptedData.sublist(encryptedData.length - 16));

      final secretBox = SecretBox(
        cipherText,
        nonce: nonce,
        mac: mac,
      );

      final plaintext = await _aesGcm.decrypt(secretBox, secretKey: key);
      return Uint8List.fromList(plaintext);
    } on SecretBoxAuthenticationError {
      debugPrint('❌ Authentication failed - wrong key or tampered');
      return null;
    } catch (e) {
      debugPrint('Decryption error: $e');
      return null;
    }
  }

  static Uint8List secureRandomBytes(int length) {
    return Uint8List.fromList(
      List.generate(length, (_) => SecureRandom.fast.nextInt(256)),
    );
  }

  static final _random = SecureRandom.fast;
}
