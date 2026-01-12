import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart';

import '../crypto/aes_util.dart';

class WebSocketServer {
  HttpServer? _server;

  Future<void> start(void Function(Uint8List) onFrame) async {
    _server = await HttpServer.bind(
      InternetAddress.anyIPv4,
      9001,
    );

    print("📡 Secure WebSocket server running on port 9001");

    await for (HttpRequest req in _server!) {
      if (!WebSocketTransformer.isUpgradeRequest(req)) continue;

      final socket = await WebSocketTransformer.upgrade(req);
      print("🔗 Controller connected");

      // 🔐 Handshake ACK (client expects first message)
      socket.add("OK");

      socket.listen((data) {
        try {
          final bytes = base64.decode(data);

          // 📦 Packet format:
          // [16 bytes IV][ciphertext]
          final iv = IV(bytes.sublist(0, 16));
          final encrypted = Encrypted(bytes.sublist(16));

          final frame = AESUtil.decrypt(encrypted, iv);

          // Send frame to UI / stream handler
          onFrame(frame);

        } catch (e) {
          print("❌ Decryption error: $e");
        }
      },
      onDone: () {
        print("🔌 Controller disconnected");
      });
    }
  }

  Future<void> stop() async {
    await _server?.close();
  }
}
