import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import '../utils/image_utils.dart';
import '../network/ws_server.dart';
import '../session/session_manager.dart';

/// Handles camera frame capture, processing, encryption, and streaming.
class FrameStreamer {
  final WsServer _server;
  final SessionManager _session;

  bool _isStreaming = false;
  bool _isProcessingFrame = false;
  int _frameCounter = 0;

  /// Callback when streaming state changes
  void Function(bool isStreaming)? onStreamingStateChanged;

  /// Number of frames to skip (for throttling).
  int frameSkip;

  /// JPEG quality (0–100)
  int jpegQuality;

  FrameStreamer(
    this._server,
    this._session, {
    this.frameSkip = 3,
    this.jpegQuality = 40,
  });

  bool get isStreaming => _isStreaming;

  void startStreaming(CameraController camera) {
    if (!camera.value.isInitialized || _isStreaming) return;

    debugPrint("STARTING STREAM...");
    _isStreaming = true;
    _frameCounter = 0;
    onStreamingStateChanged?.call(true);

    camera.startImageStream(_processFrame);
  }

  Future<void> stopStreaming(CameraController camera) async {
    if (!_isStreaming) return;

    await camera.stopImageStream();
    _isStreaming = false;
    onStreamingStateChanged?.call(false);
  }

  void _processFrame(CameraImage image) async {
    if (!_server.hasClient || !_session.isEstablished) return;

    _frameCounter++;
    if (_frameCounter % frameSkip != 0) return;

    if (_isProcessingFrame) return;
    _isProcessingFrame = true;

    try {
      final converted = ImageUtils.convertCameraImage(image);
      if (converted == null) return;

      final jpeg = img.encodeJpg(converted, quality: jpegQuality);
      final rawBytes = Uint8List.fromList(jpeg);

      final packet = await _session.createSecurePacket(
        PacketType.video,
        rawBytes,
      );

      if (packet != null) {
        debugPrint("Sending secure VIDEO packet (${packet.length} bytes)");
        _server.send(packet);
      }
    } catch (e, stack) {
      debugPrint("Streaming error: $e");
      debugPrint(stack.toString());
    } finally {
      _isProcessingFrame = false;
    }
  }
}
