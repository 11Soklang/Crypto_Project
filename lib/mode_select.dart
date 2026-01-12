import 'package:flutter/material.dart';
import 'drone_page.dart';
import 'controller_page.dart';

class ModeSelectPage extends StatelessWidget {
  const ModeSelectPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Drone System")),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              child: const Text("Drone"),
              onPressed: () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const DronePage()));
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              child: const Text("Controller"),
              onPressed: () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ControllerPage()));
              },
            ),
          ],
        ),
      ),
    );
  }
}
