import 'dart:io';
import 'package:flutter/foundation.dart';
import '../session/session_manager.dart';
import '../crypto/secure_crypto.dart';

/// WebSocket server with secure session handshake for the Drone.
class WsServer {
  HttpServer? _server;
  WebSocket? _client;
  final SessionManager _session = SessionManager();
  
  VoidCallback? onSessionEstablished;
  VoidCallback? onClientConnected;
  VoidCallback? onClientDisconnected;
  void Function(Uint8List data)? onDataReceived;

  bool get hasSecureClient => _client != null && _session.isEstablished;
  bool get hasClient => _client != null;
  SessionManager get session => _session;

  WsServer() {
    _session.onSessionEstablished = () {
      debugPrint('WsServer: Secure session established');
      onSessionEstablished?.call();
    };
  }

  Future<void> start({int port = 8080}) async {
    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
      debugPrint("WebSocket server running on port $port");

      _server!.transform(WebSocketTransformer()).listen((WebSocket ws) {
        _client = ws;
        debugPrint("Client connected, awaiting handshake...");
        onClientConnected?.call();

        ws.listen(
          (data) => _handleMessage(data),
          onDone: () {
            debugPrint("Client disconnected");
            _client = null;
            _session.dispose();
            onClientDisconnected?.call();
          },
          onError: (e) {
            debugPrint("WebSocket error: $e");
          },
        );
      });
    } catch (e) {
      debugPrint("Server error: $e");
      rethrow;
    }
  }

  void _handleMessage(dynamic data) async {
    if (data is! List<int>) {
      debugPrint('WsServer: Received non-binary data');
      return;
    }

    final packet = Uint8List.fromList(data);
    final type = SessionManager.getPacketType(packet);
    if (type == null) return;

    switch (type) {
      case PacketType.hello:
        final nonce = SessionManager.extractHandshakeNonce(packet);
        if (nonce != null) {
          final response = _session.handleHello(nonce);
          if (response != null) _client?.add(response);
        }
        break;

      case PacketType.verify:
        final response = await _session.handleVerify(packet);
        if (response != null) _client?.add(response);
        break;

      case PacketType.video:
      case PacketType.control:
        if (_session.isEstablished) {
          final decrypted = await _session.parseSecurePacket(packet);
          if (decrypted != null) onDataReceived?.call(decrypted);
        }
        break;

      default:
        debugPrint('WsServer: Unknown packet type: $type');
    }
  }

  /// Send video frame using AES-GCM + session key
  Future<void> sendVideoFrame(Uint8List frameData) async {
    if (!_session.isEstablished || _client == null) return;

    final packet = await _session.createSecurePacket(PacketType.video, frameData);
    if (packet != null) _client!.add(packet);
  }

  Future<void> sendSecure(int type, Uint8List data) async {
    if (!_session.isEstablished || _client == null) return;

    final packet = await _session.createSecurePacket(type, data);
    if (packet != null) _client!.add(packet);
  }

  void send(Uint8List data) {
    if (_client != null) _client!.add(data);
  }

  Future<void> stop() async {
    _session.dispose();
    await _server?.close();
    _server = null;
    _client = null;
  }
}
