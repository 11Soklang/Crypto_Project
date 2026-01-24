import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import '../utils/image_utils.dart';
import '../crypto/drone_packet.dart';
import '../network/ws_server.dart';

/// Handles camera frame capture, processing, encryption, and streaming.
class FrameStreamer {
  final WsServer _server;
  bool _isStreaming = false;
  bool _isProcessingFrame = false;
  int _frameCounter = 0;
  
  /// Callback when streaming state changes
  void Function(bool isStreaming)? onStreamingStateChanged;

  /// Number of frames to skip (for throttling). Default skips 2 out of 3.
  int frameSkip;
  
  /// JPEG quality (0-100). Lower = smaller file size.
  int jpegQuality;

  FrameStreamer(
    this._server, {
    this.frameSkip = 3,
    this.jpegQuality = 40,
  });

  /// Returns true if currently streaming
  bool get isStreaming => _isStreaming;

  /// Starts streaming frames from the camera.
  void startStreaming(CameraController camera) {
    if (!camera.value.isInitialized || _isStreaming) return;

    debugPrint("STARTING STREAM...");
    _isStreaming = true;
    _frameCounter = 0;
    onStreamingStateChanged?.call(true);

    camera.startImageStream(_processFrame);
  }

  /// Stops streaming frames.
  Future<void> stopStreaming(CameraController camera) async {
    if (!_isStreaming) return;
    
    await camera.stopImageStream();
    _isStreaming = false;
    onStreamingStateChanged?.call(false);
  }

  void _processFrame(CameraImage image) async {
    if (!_server.hasClient) return;

    _frameCounter++;
    if (_frameCounter % frameSkip != 0) return;

    if (_isProcessingFrame) {
      debugPrint("Skipping frame, busy processing");
      return;
    }
    _isProcessingFrame = true;

    try {
      // 1. Convert camera image to RGB
      img.Image? convertedImage = ImageUtils.convertCameraImage(image);
      if (convertedImage == null) {
        debugPrint("ERROR: Image conversion failed for format ${image.format.group}");
        return;
      }

      // 2. Compress to JPEG
      final jpegBytes = img.encodeJpg(convertedImage, quality: jpegQuality);
      final rawBytes = Uint8List.fromList(jpegBytes);

      // 3. Create encrypted packet
      final packetBytes = DronePacket.createPacket(rawBytes);

      debugPrint("Sending packet: ${packetBytes.length} bytes (JPEG: ${rawBytes.length})");

      // 4. Send via WebSocket
      _server.send(packetBytes);
    } catch (e, stack) {
      debugPrint("Streaming error: $e");
      debugPrint(stack.toString());
    } finally {
      _isProcessingFrame = false;
    }
  }
}
