import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import '../crypto/key_derivation.dart';
import '../crypto/secure_crypto.dart';
import 'replay_protection.dart';

/// Packet types for the secure protocol.
class PacketType {
  static const int hello = 0x10;       // Handshake: controller sends nonce
  static const int helloAck = 0x11;    // Handshake: drone sends nonce
  static const int verify = 0x12;      // Handshake: encrypted verify
  static const int verifyAck = 0x13;   // Handshake: encrypted verify ack
  static const int video = 0x01;       // Video frame data
  static const int control = 0x02;     // Control commands (future)
}

/// Session state.
enum SessionState {
  disconnected,
  awaitingHelloAck,
  awaitingVerify,
  awaitingVerifyAck,
  established,
}

/// Manages secure session state, keys, and packet handling.
class SessionManager {
  static const int protocolVersion = 0x01;

  SessionState _state = SessionState.disconnected;
  SecretKey? _sessionKey;
  final ReplayProtection _replayProtection = ReplayProtection();
  
  Uint8List? _localNonce;
  Uint8List? _remoteNonce;

  /// Callback when session is established.
  VoidCallback? onSessionEstablished;
  
  /// Callback when session fails.
  void Function(String reason)? onSessionFailed;

  SessionState get state => _state;
  bool get isEstablished => _state == SessionState.established;

  /// Starts a new session (controller side).
  /// Returns the HELLO packet to send.
  Uint8List initiateSession() {
    _reset();
    _localNonce = KeyDerivation.generateNonce();
    _state = SessionState.awaitingHelloAck;
    
    debugPrint('Session: Initiating handshake (controller)');
    return _buildHandshakePacket(PacketType.hello, _localNonce!);
  }

  /// Handles received HELLO packet (drone side).
  /// Returns HELLO_ACK packet to send.
  Uint8List? handleHello(Uint8List controllerNonce) {
    _reset();
    _remoteNonce = controllerNonce;
    _localNonce = KeyDerivation.generateNonce();
    _state = SessionState.awaitingVerify;
    
    debugPrint('Session: Received HELLO, sending HELLO_ACK (drone)');
    return _buildHandshakePacket(PacketType.helloAck, _localNonce!);
  }

  /// Handles received HELLO_ACK packet (controller side).
  /// Derives session key and returns encrypted VERIFY packet.
  Future<Uint8List?> handleHelloAck(Uint8List droneNonce) async {
    if (_state != SessionState.awaitingHelloAck) {
      debugPrint('Session: Unexpected HELLO_ACK in state $_state');
      return null;
    }

    _remoteNonce = droneNonce;
    
    // Derive session key
    _sessionKey = await KeyDerivation.deriveSessionKey(_localNonce!, _remoteNonce!);
    _state = SessionState.awaitingVerifyAck;
    
    debugPrint('Session: Received HELLO_ACK, sending VERIFY (controller)');
    
    // Send encrypted VERIFY with our identity
    final verifyData = Uint8List.fromList([0x43, 0x54, 0x52, 0x4C]); // "CTRL"
    return await createSecurePacket(PacketType.verify, verifyData, isHandshake: true);
  }

  /// Handles received VERIFY packet (drone side).
  /// Returns encrypted VERIFY_ACK packet.
  Future<Uint8List?> handleVerify(Uint8List packet) async {
    if (_state != SessionState.awaitingVerify) {
      debugPrint('Session: Unexpected VERIFY in state $_state');
      return null;
    }

    // Derive session key (drone side)
    // Note: For drone, controller nonce is remote, drone nonce is local
    _sessionKey = await KeyDerivation.deriveSessionKey(_remoteNonce!, _localNonce!);
    
    // Decrypt and validate VERIFY
    final decrypted = await parseSecurePacket(packet);
    if (decrypted == null) {
      _onFailed('VERIFY decryption failed');
      return null;
    }

    _state = SessionState.established;
    debugPrint('Session: VERIFY OK, sending VERIFY_ACK, session established (drone)');
    onSessionEstablished?.call();
    
    // Send encrypted VERIFY_ACK
    final verifyAckData = Uint8List.fromList([0x44, 0x52, 0x4E, 0x45]); // "DRNE"
    return await createSecurePacket(PacketType.verifyAck, verifyAckData, isHandshake: true);
  }

  /// Handles received VERIFY_ACK packet (controller side).
  Future<bool> handleVerifyAck(Uint8List packet) async {
    if (_state != SessionState.awaitingVerifyAck) {
      debugPrint('Session: Unexpected VERIFY_ACK in state $_state');
      return false;
    }

    // Decrypt and validate VERIFY_ACK
    final decrypted = await parseSecurePacket(packet);
    if (decrypted == null) {
      _onFailed('VERIFY_ACK decryption failed');
      return false;
    }

    _state = SessionState.established;
    debugPrint('Session: VERIFY_ACK OK, session established (controller)');
    onSessionEstablished?.call();
    return true;
  }

  /// Creates a secure packet with the new format.
  /// Format: [Version 1B][Type 1B][Sequence 8B][Encrypted: nonce+ciphertext+tag]
  Future<Uint8List?> createSecurePacket(
    int type,
    Uint8List payload, {
    bool isHandshake = false,
  }) async {
    if (_sessionKey == null) {
      debugPrint('Session: Cannot create packet - no session key');
      return null;
    }

    final sequence = _replayProtection.getNextSequence();
    
    // Encrypt payload
    final encrypted = await SecureCrypto.encrypt(payload, _sessionKey!);
    
    // Build packet
    final packet = BytesBuilder()
      ..addByte(protocolVersion)
      ..addByte(type)
      ..add(_uint64Bytes(sequence))
      ..add(encrypted);
    
    return packet.toBytes();
  }

  /// Parses and decrypts a secure packet.
  /// Returns decrypted payload if valid, null if failed.
  Future<Uint8List?> parseSecurePacket(Uint8List packet) async {
  if (packet.length < 2) return null;

  final version = packet[0];
  final type = packet[1];

  if (version != protocolVersion) {
    debugPrint('Session: Bad protocol version');
    return null;
  }

  // Normal data packets (including handshake verify packets after key exchange)
  // Format: [Version 1B][Type 1B][Sequence 8B][Encrypted: nonce+ciphertext+tag]
  if (packet.length < 10) return null;

  final sequence = _bytesToUint64(packet.sublist(2, 10));
  final encrypted = packet.sublist(10);

  if (!_replayProtection.validateSequence(sequence)) {
    debugPrint('Session: Replay detected');
    return null;
  }

  if (_sessionKey == null) return null;

  return await SecureCrypto.decrypt(encrypted, _sessionKey!);
}

  /// Extracts packet type without full parsing.
  static int? getPacketType(Uint8List packet) {
    if (packet.length < 2) return null;
    return packet[1];
  }

  /// Extracts handshake nonce from HELLO/HELLO_ACK packet.
  static Uint8List? extractHandshakeNonce(Uint8List packet) {
    // Handshake packet format: [Version 1B][Type 1B][Nonce 32B]
    if (packet.length < 34) return null;
    return packet.sublist(2, 34);
  }

  Uint8List _buildHandshakePacket(int type, Uint8List nonce) {
    final packet = BytesBuilder()
      ..addByte(protocolVersion)
      ..addByte(type)
      ..add(nonce);
    return packet.toBytes();
  }

  void _reset() {
    _state = SessionState.disconnected;
    _sessionKey = null;
    _localNonce = null;
    _remoteNonce = null;
    _replayProtection.reset();
  }

  void _onFailed(String reason) {
    debugPrint('Session: Failed - $reason');
    _reset();
    onSessionFailed?.call(reason);
  }

  /// Disposes of session resources.
  void dispose() {
    _reset();
  }

  // Helper to convert int to 8-byte little-endian
  Uint8List _uint64Bytes(int value) {
    final bytes = Uint8List(8);
    for (int i = 0; i < 8; i++) {
      bytes[i] = (value >> (i * 8)) & 0xFF;
    }
    return bytes;
  }

  // Helper to convert 8-byte little-endian to int
  int _bytesToUint64(Uint8List bytes) {
    int value = 0;
    for (int i = 0; i < 8; i++) {
      value |= bytes[i] << (i * 8);
    }
    return value;
  }
}
