import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';

/// WebSocket client for the Controller to connect to the Drone.
class WsClient {
  IOWebSocketChannel? _channel;
  
  /// Callback when data is received
  void Function(Uint8List data)? onDataReceived;
  
  /// Callback when connected
  VoidCallback? onConnected;
  
  /// Callback when disconnected
  void Function(String reason)? onDisconnected;
  
  /// Callback when an error occurs
  void Function(dynamic error)? onError;

  /// Returns true if connected
  bool get isConnected => _channel != null;

  /// Connects to the WebSocket server at the specified IP and port.
  void connect(String ip, {int port = 8080}) {
    try {
      final uri = "ws://$ip:$port";
      debugPrint("Connecting to $uri");
      
      _channel = IOWebSocketChannel.connect(uri);
      bool hasReceivedFirstMessage = false;

      _channel!.stream.listen((data) {
        if (!hasReceivedFirstMessage) {
          hasReceivedFirstMessage = true;
          debugPrint("WebSocket Connected!");
          onConnected?.call();
        }
        
        if (data is! String) {
          onDataReceived?.call(Uint8List.fromList(data));
        } else {
          debugPrint("Received unexpected string data: $data");
        }
      }, onError: (error) {
        debugPrint("WebSocket Error: $error");
        onError?.call(error);
        disconnect();
      }, onDone: () {
        debugPrint("WebSocket Closed by server");
        final wasConnected = isConnected;
        _channel = null;
        if (wasConnected) {
          onDisconnected?.call("Remote Closed");
        }
      });
    } catch (e) {
      debugPrint("Connection exception: $e");
      onError?.call(e);
    }
  }

  /// Disconnects from the server.
  void disconnect() {
    _channel?.sink.close();
    _channel = null;
  }
}
