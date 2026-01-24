import 'dart:io';
import 'package:flutter/foundation.dart';

/// WebSocket server for the Drone to accept controller connections.
class WsServer {
  HttpServer? _server;
  WebSocket? _client;
  
  /// Callback when a client connects
  VoidCallback? onClientConnected;
  
  /// Callback when a client disconnects
  VoidCallback? onClientDisconnected;

  /// Returns true if a client is connected
  bool get hasClient => _client != null && _client!.closeCode == null;

  /// Starts the WebSocket server on the specified port.
  Future<void> start({int port = 8080}) async {
    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
      debugPrint("WebSocket server running on port $port");

      _server!.transform(WebSocketTransformer()).listen((WebSocket ws) {
        _client = ws;
        debugPrint("Controller connected");
        onClientConnected?.call();

        ws.done.then((_) {
          debugPrint("Controller disconnected");
          _client = null;
          onClientDisconnected?.call();
        });
      });
    } catch (e) {
      debugPrint("Server error: $e");
      rethrow;
    }
  }

  /// Sends binary data to the connected client.
  void send(Uint8List data) {
    if (hasClient) {
      _client!.add(data);
    }
  }

  /// Stops the server and closes any client connection.
  Future<void> stop() async {
    await _server?.close();
    _server = null;
    _client = null;
  }
}
