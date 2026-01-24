import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'network/ws_client.dart';
import 'streaming/frame_receiver.dart';

class ControllerPage extends StatefulWidget {
  const ControllerPage({super.key});

  @override
  State<ControllerPage> createState() => _ControllerPageState();
}

class _ControllerPageState extends State<ControllerPage> {
  Uint8List? frame;
  final WsClient _client = WsClient();
  late final FrameReceiver _receiver;
  final ipCtrl = TextEditingController();
  
  bool isConnected = false;
  String status = "Disconnected";

  @override
  void initState() {
    super.initState();
    _receiver = FrameReceiver(_client);
    _setupCallbacks();
  }

  void _setupCallbacks() {
    _receiver.onFrameReceived = (frameData) {
      if (mounted) {
        setState(() => frame = frameData);
      }
    };
    
    _receiver.onConnectionStateChanged = (connected) {
      if (mounted) {
        setState(() {
          isConnected = connected;
          status = connected ? "Connected" : "Disconnected";
          if (!connected) frame = null;
        });
      }
    };
    
    _receiver.onError = (error) {
      if (mounted) {
        setState(() {
          status = "Connection Error: $error";
        });
      }
    };
  }

  @override
  void dispose() {
    _client.disconnect();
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

    _receiver.connect(ipCtrl.text);
  }

  void disconnect() {
    _receiver.disconnect();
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
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.blue),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      status,
                      style: TextStyle(
                        color: isConnected 
                          ? Colors.greenAccent 
                          : Colors.orangeAccent,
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
                          Text(
                            "No Video Stream", 
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  : Image.memory(
                      frame!,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
