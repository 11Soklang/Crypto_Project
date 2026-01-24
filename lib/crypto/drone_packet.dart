import 'dart:typed_data';
import 'package:encrypt/encrypt.dart';
import 'package:flutter/foundation.dart';
import 'aes_util.dart';

/// Handles packet construction and parsing for encrypted drone video frames.
/// Packet format: [IV (16 bytes)] + [SHA-256 Hash (32 bytes)] + [Encrypted Data]
class DronePacket {
  static const int ivLength = 16;
  static const int hashLength = 32;
  static const int headerLength = ivLength + hashLength; // 48 bytes

  /// Creates an encrypted packet from raw frame data.
  /// Returns the complete packet as bytes.
  static Uint8List createPacket(Uint8List frameData) {
    // Generate random IV
    final iv = IV.fromSecureRandom(ivLength);
    
    // Encrypt the frame data
    final encrypted = AESUtil.encrypt(frameData, iv);
    
    // Hash the plaintext for integrity verification
    final hash = AESUtil.hash(frameData);

    // Build packet: [IV] + [Hash] + [Encrypted Data]
    final packet = BytesBuilder()
      ..add(iv.bytes)
      ..add(hash)
      ..add(encrypted.bytes);

    return packet.toBytes();
  }

  /// Parses and decrypts a received packet.
  /// Returns the decrypted frame data, or null if validation fails.
  static Uint8List? parsePacket(Uint8List packetBytes) {
    // Validate minimum packet size
    if (packetBytes.length < headerLength) {
      debugPrint("Packet too small to contain header: ${packetBytes.length}");
      return null;
    }

    try {
      // Extract components
      final ivBytes = packetBytes.sublist(0, ivLength);
      final receivedHash = packetBytes.sublist(ivLength, headerLength);
      final encryptedBytes = packetBytes.sublist(headerLength);

      final iv = IV(ivBytes);
      final encrypted = Encrypted(encryptedBytes);

      // Decrypt
      final decrypted = AESUtil.decrypt(encrypted, iv);

      // Verify integrity
      final calculatedHash = AESUtil.hash(decrypted);

      if (!listEquals(receivedHash, calculatedHash)) {
        debugPrint("❌ Integrity check failed - Packet Dropped");
        return null;
      }

      return decrypted;
    } catch (e) {
      debugPrint("Error parsing packet: $e");
      return null;
    }
  }
}
