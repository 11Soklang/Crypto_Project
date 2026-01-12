import 'dart:typed_data';
import 'package:web_socket_channel/web_socket_channel.dart';

class WS {
  late WebSocketChannel channel;

  void connect(String ip) {
    channel = WebSocketChannel.connect(
      Uri.parse('ws://$ip:8080'),
    );
  }

  void send(Uint8List data) {
    channel.sink.add(data);
  }

  Stream get stream => channel.stream;

  void close() {
    channel.sink.close();
  }
}
