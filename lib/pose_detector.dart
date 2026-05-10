import 'dart:typed_data';
import 'package:flutter/services.dart';

class PoseDetector {
static const MethodChannel _channel =
MethodChannel('com.example.excercise_app/pose');

// Callback to send pose data to UI
static Function(List<Map<String, double>>)? onPoseResult;

// Initialize listener for async results from native
static void initListener() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == "poseResult") {
        final List<dynamic> raw = call.arguments;

        final landmarks = raw.map((e) {
          return {
            'x': (e['x'] as num).toDouble(),
            'y': (e['y'] as num).toDouble(),
            'z': (e['z'] as num).toDouble(),
            'visibility': (e['visibility'] as num).toDouble(),
          };
        }).toList();

        // Send processed landmarks to UI
        if (onPoseResult != null) {
          onPoseResult!(landmarks);
        }
      }

      // Optional: handle native errors
      if (call.method == "poseError") {
        print("Pose Detection Error: ${call.arguments}");
      }
    });

}

// Send frame to native for processing (async)
static Future<void> detectPose(
Uint8List nv21,
int width,
int height,
int rotation,
) async {
try {
await _channel.invokeMethod('detectPose', {
'nv21': nv21,
'width': width,
'height': height,
'rotation': rotation,
});
} catch (e) {
print('Error sending frame to native: $e');
}
}
}
