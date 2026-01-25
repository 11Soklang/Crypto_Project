import 'package:flutter/foundation.dart';
import '../network/ws_client.dart';

/// Handles receiving, decrypting, and decoding video frames from the drone.
class FrameReceiver {
  final WsClient _client;

  void Function(Uint8List frameData)? onFrameReceived;
  void Function(bool isConnected)? onConnectionStateChanged;
  void Function(String error)? onError;

  FrameReceiver(this._client) {
    _setupCallbacks();
  }

  bool get isConnected => _client.isConnected;

  void _setupCallbacks() {
    _client.onDataReceived = _processPacket;

    _client.onConnected = () => onConnectionStateChanged?.call(true);
    _client.onDisconnected = (_) => onConnectionStateChanged?.call(false);
    _client.onError = (error) => onError?.call(error.toString());
  }

  void connect(String ip, {int port = 8080}) {
    _client.connect(ip, port: port);
  }

  void disconnect() {
    _client.disconnect();
    onConnectionStateChanged?.call(false);
  }

  void _processPacket(Uint8List frameData) {
    try {
      // WsClient already decrypts the frame before calling this callback
      onFrameReceived?.call(frameData);
    } catch (e) {
      debugPrint("Error processing frame: $e");
    }
  }
}
