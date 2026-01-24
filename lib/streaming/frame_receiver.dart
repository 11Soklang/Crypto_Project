import 'package:flutter/foundation.dart';
import '../crypto/drone_packet.dart';
import '../network/ws_client.dart';

/// Handles receiving, decrypting, and decoding video frames from the drone.
class FrameReceiver {
  final WsClient _client;
  
  /// Callback when a new frame is received and decoded
  void Function(Uint8List frameData)? onFrameReceived;
  
  /// Callback when connection state changes
  void Function(bool isConnected)? onConnectionStateChanged;
  
  /// Callback when an error occurs
  void Function(String error)? onError;

  FrameReceiver(this._client) {
    _setupCallbacks();
  }

  /// Returns true if connected to the drone
  bool get isConnected => _client.isConnected;

  void _setupCallbacks() {
    _client.onDataReceived = _processPacket;
    
    _client.onConnected = () {
      onConnectionStateChanged?.call(true);
    };
    
    _client.onDisconnected = (reason) {
      onConnectionStateChanged?.call(false);
    };
    
    _client.onError = (error) {
      onError?.call(error.toString());
    };
  }

  /// Connects to the drone at the specified IP address.
  void connect(String ip, {int port = 8080}) {
    _client.connect(ip, port: port);
  }

  /// Disconnects from the drone.
  void disconnect() {
    _client.disconnect();
    onConnectionStateChanged?.call(false);
  }

  void _processPacket(Uint8List packetBytes) {
    try {
      // Parse and decrypt the packet
      final frameData = DronePacket.parsePacket(packetBytes);
      
      if (frameData != null) {
        onFrameReceived?.call(frameData);
      }
    } catch (e) {
      debugPrint("Error processing frame: $e");
    }
  }
}
