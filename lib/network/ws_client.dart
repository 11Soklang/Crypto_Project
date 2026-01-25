import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';
import '../session/session_manager.dart';

/// WebSocket client with secure session handshake for the Controller.
class WsClient {
  IOWebSocketChannel? _channel;
  final SessionManager _session = SessionManager();
  
  /// Callback when secure session is established.
  VoidCallback? onSessionEstablished;
  
  /// Callback when connected (before handshake).
  VoidCallback? onConnected;
  
  /// Callback when disconnected.
  void Function(String reason)? onDisconnected;
  
  /// Callback when an error occurs.
  void Function(dynamic error)? onError;

  /// Callback for received data (decrypted frames).
  void Function(Uint8List data)? onDataReceived;

  /// Returns true if connected with established session.
  bool get isSecurelyConnected => _channel != null && _session.isEstablished;
  
  /// Returns true if connected (may still be in handshake).
  bool get isConnected => _channel != null;

  /// Access to session manager.
  SessionManager get session => _session;

  WsClient() {
    _session.onSessionEstablished = () {
      debugPrint('WsClient: Secure session established');
      onSessionEstablished?.call();
    };
    
    _session.onSessionFailed = (reason) {
      debugPrint('WsClient: Session failed - $reason');
      disconnect();
      onError?.call('Session failed: $reason');
    };
  }

  /// Connects to the WebSocket server and initiates secure handshake.
  void connect(String ip, {int port = 8080}) {
    try {
      final uri = "ws://$ip:$port";
      debugPrint("Connecting to $uri");
      
      _channel = IOWebSocketChannel.connect(uri);
      bool hasConnected = false;

      _channel!.stream.listen((data) {
        if (!hasConnected) {
          hasConnected = true;
          debugPrint("WebSocket connected, initiating handshake...");
          onConnected?.call();
          _initiateHandshake();
        } else {
          _handleMessage(data);
        }
      }, onError: (error) {
        debugPrint("WebSocket Error: $error");
        onError?.call(error);
        disconnect();
      }, onDone: () {
        debugPrint("WebSocket Closed by server");
        final wasConnected = isConnected;
        _channel = null;
        _session.dispose();
        if (wasConnected) {
          onDisconnected?.call("Remote Closed");
        }
      });
      
      // Send first message to trigger connection
      // Wait briefly then initiate handshake
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_channel != null && !hasConnected) {
          hasConnected = true;
          onConnected?.call();
          _initiateHandshake();
        }
      });
    } catch (e) {
      debugPrint("Connection exception: $e");
      onError?.call(e);
    }
  }

  void _initiateHandshake() {
    final helloPacket = _session.initiateSession();
    _channel?.sink.add(helloPacket);
    debugPrint('WsClient: Sent HELLO packet');
  }

  void _handleMessage(dynamic data) async {
    if (data is! List<int>) {
      debugPrint('WsClient: Received non-binary data');
      return;
    }

    final packet = Uint8List.fromList(data);
    final type = SessionManager.getPacketType(packet);

    if (type == null) {
      debugPrint('WsClient: Invalid packet');
      return;
    }

    switch (type) {
      case PacketType.helloAck:
        // Drone responding to our HELLO
        final nonce = SessionManager.extractHandshakeNonce(packet);
        if (nonce != null) {
          final verifyPacket = await _session.handleHelloAck(nonce);
          if (verifyPacket != null) {
            _channel?.sink.add(verifyPacket);
            debugPrint('WsClient: Sent VERIFY packet');
          }
        }
        break;

      case PacketType.verifyAck:
        // Drone confirming our identity
        await _session.handleVerifyAck(packet);
        break;

      
      case PacketType.video:
        if (_session.isEstablished) {
          final decrypted = await _session.parseSecurePacket(packet);
          if (decrypted != null) {
            debugPrint("WsClient: Video frame received (${decrypted.length} bytes)");
            onDataReceived?.call(decrypted);
          }
        }
        break;

      case PacketType.control:
        // Data packet - only process if session established
        if (_session.isEstablished) {
          final decrypted = await _session.parseSecurePacket(packet);
          if (decrypted != null) {
            onDataReceived?.call(decrypted);
          }
        }
        break;

      default:
        debugPrint('WsClient: Unknown packet type: $type');
    }
  }

  /// Sends encrypted data to the server.
  Future<void> sendSecure(int type, Uint8List data) async {
    if (!isSecurelyConnected) {
      debugPrint('WsClient: No secure connection');
      return;
    }

    final packet = await _session.createSecurePacket(type, data);
    if (packet != null) {
      _channel?.sink.add(packet);
    }
  }

  /// Disconnects from the server.
  void disconnect() {
    _session.dispose();
    _channel?.sink.close();
    _channel = null;
  }
}
