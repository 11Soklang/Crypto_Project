import 'dart:convert';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../crypto/aes_util.dart';

class WebSocketClient {
  late WebSocketChannel _channel;
  bool _secureReady = false;

  /// Connect to drone WebSocket
  void connect(String ip, void Function(Uint8List) onFrame) {
    _channel = WebSocketChannel.connect(
      Uri.parse('ws://$ip:9001'),
    );

    _channel.stream.listen((data) {
      final bytes = base64.decode(data);

      // 🔐 First packet = handshake ACK
      if (!_secureReady) {
        _secureReady = true;
        return;
      }

      // 📦 Packet format:
      // [16 bytes IV][ciphertext]
      final iv = IV(bytes.sublist(0, 16));
      final encrypted = Encrypted(bytes.sublist(16));

      final decrypted = AESUtil.decrypt(encrypted, iv);

      onFrame(decrypted);
    });
  }

  /// Send encrypted video frame
  void sendFrame(Uint8List frame) {
    if (!_secureReady) return;

    final iv = IV.fromSecureRandom(16);
    final encrypted = AESUtil.encrypt(frame, iv);

    final packet = Uint8List.fromList(
      iv.bytes + encrypted.bytes,
    );

    _channel.sink.add(base64.encode(packet));
  }

  void dispose() {
    _channel.sink.close();
  }
}
