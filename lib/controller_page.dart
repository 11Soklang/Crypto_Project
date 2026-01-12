import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/io.dart';
import 'package:encrypt/encrypt.dart' as enc; // Alias to avoid conflict
import 'crypto/aes_util.dart';

class ControllerPage extends StatefulWidget {
  const ControllerPage({super.key});

  @override
  State<ControllerPage> createState() => _ControllerPageState();
}

class _ControllerPageState extends State<ControllerPage> {
  Uint8List? frame;
  IOWebSocketChannel? channel;
  final ipCtrl = TextEditingController();
  bool isConnected = false;
  String status = "Disconnected";

  @override
  void dispose() {
    channel?.sink.close();
    super.dispose();
  }

  void connect() {
    if (ipCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter Drone IP")),
      );
      return;
    }

    setState(() {
      status = "Connecting...";
    });

    try {
      debugPrint("Connecting to ws://${ipCtrl.text}:8080");
      // Connect to the WebSocket
      channel = IOWebSocketChannel.connect("ws://${ipCtrl.text}:8080");

      channel!.stream.listen((data) {
        if (!isConnected) {
          debugPrint("WebSocket Connected!");
          setState(() {
            isConnected = true;
            status = "Connected";
          });
        }
        processPacket(data);
      }, onError: (error) {
        debugPrint("WebSocket Error: $error");
        disconnect();
        setState(() {
          status = "Connection Error: $error";
        });
      }, onDone: () {
        debugPrint("WebSocket Closed by server");
        disconnect();
        if (mounted) {
           setState(() {
            status = "Disconnected (Remote Closed)";
          });
        }
      });
    } catch (e) {
      debugPrint("Connection exception: $e");
      setState(() {
        status = "Error: $e";
      });
    }
  }

  void disconnect() {
    channel?.sink.close();
    channel = null;
    if (mounted) {
      setState(() {
        isConnected = false;
        frame = null;
        status = "Disconnected";
      });
    }
  }

  void processPacket(dynamic data) {
    try {
      if (data is String) {
        debugPrint("Received String data (unexpected): $data");
        return; // We expect binary
      }

      final bytes = Uint8List.fromList(data);
      // debugPrint("Received packet: ${bytes.length} bytes");
      
      // Basic validation
      if (bytes.length < 48) {
        debugPrint("Packet too small to contain header: ${bytes.length}");
        return; 
      }

      final ivBytes = bytes.sublist(0, 16);
      final receivedHash = bytes.sublist(16, 48);
      final encryptedBytes = bytes.sublist(48);

      final iv = enc.IV(ivBytes);
      final encrypted = enc.Encrypted(encryptedBytes);

      // Decrypt
      // final stopwatch = Stopwatch()..start();
      final decrypted = AESUtil.decrypt(encrypted, iv);
      // debugPrint("Decryption took: ${stopwatch.elapsedMilliseconds}ms");

      // Verify Integrity (Hash of Plaintext)
      final calcHash = AESUtil.hash(decrypted);

      if (!listEquals(receivedHash, calcHash)) {
        debugPrint("❌ Integrity failed - Packet Dropped");
        return;
      }
      
      // debugPrint("✅ Integrity OK. Frame size: ${decrypted.length}");

      // Update UI with new frame
      setState(() {
        frame = decrypted;
      });
      
    } catch (e) {
      debugPrint("Error processing frame: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Controller Mode")),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.blueGrey[900],
            child: Column(
              children: [
                TextField(
                  controller: ipCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: "Drone IP Address",
                    labelStyle: TextStyle(color: Colors.white70),
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.wifi, color: Colors.white70),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.blue)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      status,
                      style: TextStyle(
                        color: isConnected ? Colors.greenAccent : Colors.orangeAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: isConnected ? disconnect : connect,
                      icon: Icon(isConnected ? Icons.link_off : Icons.link),
                      label: Text(isConnected ? "Disconnect" : "Connect"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isConnected ? Colors.red : Colors.blue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              color: Colors.black,
              width: double.infinity,
              child: frame == null
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.tv_off, size: 60, color: Colors.grey),
                          SizedBox(height: 10),
                          Text("No Video Stream", style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    )
                  : Image.memory(
                      frame!,
                      fit: BoxFit.contain,
                      gaplessPlayback: true, // Prevents flickering
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
