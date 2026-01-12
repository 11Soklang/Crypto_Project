import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:encrypt/encrypt.dart' as enc; // Alias to avoid conflict
import 'crypto/aes_util.dart';
import 'utils/image_utils.dart';
import 'package:image/image.dart' as img;

class DronePage extends StatefulWidget {
  const DronePage({super.key});

  @override
  State<DronePage> createState() => _DronePageState();
}

class _DronePageState extends State<DronePage> {
  CameraController? camera;
  HttpServer? server;
  WebSocket? client;
  String ip = "Detecting...";
  bool streaming = false;
  bool isProcessingFrame = false;

  @override
  void initState() {
    super.initState();
    initCamera();
    loadIP();
    startServer();
  }

  @override
  void dispose() {
    camera?.dispose();
    server?.close();
    super.dispose();
  }

  Future<void> loadIP() async {
    final info = NetworkInfo();
    String? wifiIP;
    try {
      wifiIP = await info.getWifiIP();
    } catch (e) {
      print("Error getting IP: $e");
    }
    
    if (mounted) {
      setState(() {
        ip = wifiIP ?? "No IP Found";
      });
    }
  }

  Future<void> initCamera() async {
    final cams = await availableCameras();
    if (cams.isEmpty) return;
    
    // Use medium resolution for better performance vs quality balance
    camera = CameraController(cams.first, ResolutionPreset.medium, enableAudio: false);
    await camera!.initialize();
    if (mounted) setState(() {});
  }

  Future<void> startServer() async {
    try {
      server = await HttpServer.bind(InternetAddress.anyIPv4, 8080);
      print("Server running on port 8080");
      server!.transform(WebSocketTransformer()).listen((ws) {
        client = ws;
        print("Controller connected");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Controller Connected!")),
        );
        
        ws.done.then((_) {
          print("Controller disconnected");
          client = null;
        });
      });
    } catch (e) {
      print("Server error: $e");
    }
  }

  void startStreaming() {
    if (camera == null || !camera!.value.isInitialized || streaming) return;

    debugPrint("STARTING STREAM...");
    setState(() {
      streaming = true;
    });

    int frameCounter = 0;
    
    // Throttle to roughly 10 FPS (assuming 30fps input, process every 3rd frame)
    // Adjust this modulus based on device performance.
    const int frameSkip = 3; 

    camera!.startImageStream((CameraImage image) async {
      if (client == null || client!.closeCode != null) return;

      frameCounter++;
      if (frameCounter % frameSkip != 0) return;
      
      if (isProcessingFrame) {
        debugPrint("Skipping frame, busy processing");
        return; 
      }
      isProcessingFrame = true;

      try {
        final stopwatch = Stopwatch()..start();

        // 1. Convert YUV to RGB Image
        // debugPrint("Converting frame: ${image.width}x${image.height} Format: ${image.format.group}");
        img.Image? convertedImage = ImageUtils.convertCameraImage(image);
        if (convertedImage == null) {
          debugPrint("ERROR: Image conversion failed for format ${image.format.group}");
          return;
        }
        
        // 2. Compress to JPEG
        // Lower quality to 40 for faster transmission and processing
        final jpegBytes = img.encodeJpg(convertedImage, quality: 40); 
        final rawBytes = Uint8List.fromList(jpegBytes);

        // 3. Encrypt
        final iv = enc.IV.fromSecureRandom(16);
        final encrypted = AESUtil.encrypt(rawBytes, iv);
        
        // 4. Hash (SHA-256 of the PLAINTEXT JPEG bytes)
        final hash = AESUtil.hash(rawBytes);

        // 5. Packet Construction: [IV (16)] + [Hash (32)] + [Encrypted Data]
        final packet = BytesBuilder()
          ..add(iv.bytes)
          ..add(hash)
          ..add(encrypted.bytes);

        final packetBytes = packet.toBytes();
        debugPrint("Sending packet: ${packetBytes.length} bytes (JPEG: ${rawBytes.length})");

        // 6. Send as binary
        client?.add(packetBytes);
      } catch (e, stack) {
        debugPrint("Streaming error: $e");
        debugPrint(stack.toString());
      } finally {
        isProcessingFrame = false;
      }
    });
  }

  Future<void> stopStreaming() async {
    if (!streaming) return;
    await camera!.stopImageStream();
    setState(() {
      streaming = false;
    });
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
                  style: const TextStyle(color: Colors.green, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  client != null ? "Status: Connected" : "Status: Waiting for Controller...",
                  style: TextStyle(color: client != null ? Colors.blue : Colors.orange),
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
                  onPressed: streaming ? null : startStreaming,
                  icon: const Icon(Icons.videocam),
                  label: const Text("Start Stream"),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                ),
                ElevatedButton.icon(
                  onPressed: streaming ? stopStreaming : null,
                  icon: const Icon(Icons.stop),
                  label: const Text("Stop Stream"),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


























