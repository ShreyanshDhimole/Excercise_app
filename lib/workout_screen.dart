import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'camera_utils.dart';
import 'pose_detector.dart';
import 'workout_tracker.dart';
import 'voice_assistant.dart';
import 'session_manager.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  CameraController? _cameraController;
  List<CameraDescription>? cameras;

  List<Map<String, double>> _landmarks = [];

  final VoiceAssistant _voiceAssistant = VoiceAssistant();
  late WorkoutTracker _tracker;

  String _voiceInputText = "";

  int _frameCount = 0;
  bool _isPoseValid = false;

  @override
  void initState() {
    super.initState();

    _tracker = WorkoutTracker();

    // 🔥 AI Coaching Hooks
    _tracker.onProactiveCoaching = (msg) {
      _voiceAssistant.speak(msg);
    };

    _tracker.onExerciseComplete = () {
      final sessionManager = Provider.of<SessionManager>(context, listen: false);

      if (sessionManager.currentSession != null &&
          sessionManager.currentExerciseIndex <
              sessionManager.currentSession!.exercises.length - 1) {

        _voiceAssistant.speak("Good job! Moving to next exercise.", force: true);
        _tracker.reset();
        sessionManager.nextExercise();

        _voiceAssistant.speak(
          "Get ready for ${sessionManager.currentExercise!.name}",
          force: true,
        );
      } else {
        _voiceAssistant.speak("Workout complete! Great job!", force: true);
        sessionManager.endSession();
        Navigator.pop(context);
      }
    };

    // 🔥 INIT POSE LISTENER (IMPORTANT)
    PoseDetector.initListener();

    PoseDetector.onPoseResult = (landmarks) {
      if (!mounted) return;

      // ✅ FILTER INVALID DETECTION
      int visible =
          landmarks.where((l) => l['visibility']! > 0.6).length;

      if (visible < 15) {
        _isPoseValid = false;
        return;
      }

      _isPoseValid = true;

      setState(() {
        _landmarks = landmarks;
      });

      final sessionManager =
          Provider.of<SessionManager>(context, listen: false);

      _tracker.processLandmarks(
        landmarks,
        sessionManager.currentExercise,
      );
    };

    _initialize();
  }

  Future<void> _initialize() async {
    await [Permission.camera, Permission.microphone].request();

    cameras = await availableCameras();

    if (cameras != null && cameras!.isNotEmpty) {
      final frontCamera = cameras!.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras!.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await _cameraController!.initialize();
      if (!mounted) return;

      // 🎤 Voice Init
      await _voiceAssistant.init();

      _voiceAssistant.onTranscriptionResult = (text) {
        setState(() {
          _voiceInputText = text;
        });
      };

      _voiceAssistant.startListeningContinuous();

      final sessionManager =
          Provider.of<SessionManager>(context, listen: false);

      _voiceAssistant.speak(
        "Starting ${sessionManager.currentSession?.title}. Get ready for ${sessionManager.currentExercise?.name}",
        force: true,
      );

      // 🎥 Camera stream
      _cameraController!.startImageStream((CameraImage image) {
        _frameCount++;

        // ✅ PROCESS EVERY 3RD FRAME (stability)
        if (_frameCount % 3 != 0) return;

        _processFrame(image);
      });

      setState(() {});
    }
  }

  Future<void> _processFrame(CameraImage image) async {
    try {
      final nv21 = convertYUV420ToNV21(image);
      final rotation = _cameraController!.description.sensorOrientation;

      // ✅ NO await (async pipeline)
      PoseDetector.detectPose(
        nv21,
        image.width,
        image.height,
        rotation,
      );
    } catch (e) {
      print("Frame error: $e");
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _voiceAssistant.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_cameraController == null ||
        !_cameraController!.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final sessionManager = context.watch<SessionManager>();

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(_cameraController!),

          // 🔥 Pose Overlay
          CustomPaint(
            painter: PosePainter(_landmarks, _isPoseValid),
          ),

          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 🔝 HUD
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: AnimatedBuilder(
                    animation: _tracker,
                    builder: (context, _) {
                      return Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                sessionManager.currentExercise?.name
                                        .toUpperCase() ??
                                    'DONE',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.tealAccent,
                                ),
                              ),
                              Text(
                                "Reps: ${_tracker.reps}",
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          Expanded(
                            child: Text(
                              _tracker.currentFeedback,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.greenAccent,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // 🔽 Bottom UI
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.transparent, Colors.black87],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_voiceInputText.isNotEmpty)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: 16),
                          child: Text(
                            "You: $_voiceInputText",
                            style: const TextStyle(
                              color: Colors.white70,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.mic,
                              color: Colors.tealAccent, size: 32),
                          const SizedBox(width: 8),
                          const Text(
                            "Listening...",
                            style: TextStyle(
                                color: Colors.white54,
                                fontSize: 16),
                          )
                        ],
                      ),
                    ],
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

// 🎯 IMPROVED PAINTER (NO RANDOM DOTS)
class PosePainter extends CustomPainter {
  final List<Map<String, double>> landmarks;
  final bool isValid;

  PosePainter(this.landmarks, this.isValid);

  @override
  void paint(Canvas canvas, Size size) {
    if (!isValid || landmarks.length < 33) return;

    final paint = Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 4.0
      ..style = PaintingStyle.fill;

    for (var lm in landmarks) {
      if (lm['visibility']! > 0.6) {
        canvas.drawCircle(
          Offset(lm['x']! * size.width, lm['y']! * size.height),
          5,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}