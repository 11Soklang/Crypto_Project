import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'network/ws_server.dart';
import 'streaming/frame_streamer.dart';
import 'session/session_manager.dart';
class DronePage extends StatefulWidget {
  const DronePage({super.key});

  @override
  State<DronePage> createState() => _DronePageState();
}

class _DronePageState extends State<DronePage> {
  CameraController? camera;
  final WsServer _server = WsServer();
  late final FrameStreamer _streamer;


  String ip = "Detecting...";
  bool streaming = false;
  bool clientConnected = false;

  @override
  void initState() {
    super.initState();
    _streamer = FrameStreamer(_server, _server.session);
    _setupCallbacks();
    _initCamera();
    _loadIP();
    _startServer();
  }

  void _setupCallbacks() {
    _server.onClientConnected = () {
      if (mounted) {
        setState(() => clientConnected = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Controller Connected!")),
        );
      }
    };
    
    _server.onClientDisconnected = () {
      if (mounted) {
        setState(() => clientConnected = false);
      }
    };
    
    _streamer.onStreamingStateChanged = (isStreaming) {
      if (mounted) {
        setState(() => streaming = isStreaming);
      }
    };
  }

  @override
  void dispose() {
    camera?.dispose();
    _server.stop();
    super.dispose();
  }

  Future<void> _loadIP() async {
    final info = NetworkInfo();
    String? wifiIP;
    try {
      wifiIP = await info.getWifiIP();
    } catch (e) {
      debugPrint("Error getting IP: $e");
    }
    
    if (mounted) {
      setState(() {
        ip = wifiIP ?? "No IP Found";
      });
    }
  }

  Future<void> _initCamera() async {
    final cams = await availableCameras();
    if (cams.isEmpty) return;
    
    camera = CameraController(
      cams.first, 
      ResolutionPreset.medium, 
      enableAudio: false,
    );
    await camera!.initialize();
    if (mounted) setState(() {});
  }

  Future<void> _startServer() async {
    try {
      await _server.start(port: 8080);
    } catch (e) {
      debugPrint("Failed to start server: $e");
    }
  }

  void _startStreaming() {
    if (camera != null) {
      _streamer.startStreaming(camera!);
    }
  }

  Future<void> _stopStreaming() async {
    if (camera != null) {
      await _streamer.stopStreaming(camera!);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (camera == null || !camera!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Drone Mode")),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.black87,
            width: double.infinity,
            child: Column(
              children: [
                Text(
                  "Drone IP: $ip",
                  style: const TextStyle(
                    color: Colors.green, 
                    fontSize: 18, 
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  clientConnected 
                    ? "Status: Connected" 
                    : "Status: Waiting for Controller...",
                  style: TextStyle(
                    color: clientConnected ? Colors.blue : Colors.orange,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: AspectRatio(
              aspectRatio: camera!.value.aspectRatio,
              child: CameraPreview(camera!),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: streaming ? null : _startStreaming,
                  icon: const Icon(Icons.videocam),
                  label: const Text("Start Stream"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: streaming ? _stopStreaming : null,
                  icon: const Icon(Icons.stop),
                  label: const Text("Stop Stream"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
