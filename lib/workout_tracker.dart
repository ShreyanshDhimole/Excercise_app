import 'dart:math';
import 'package:flutter/foundation.dart';
import 'session_manager.dart';

class WorkoutTracker extends ChangeNotifier {
  int reps = 0;

  bool _isDown = false;
  bool _isWorkoutComplete = false;

  String currentFeedback = "Get ready...";

  Function(String)? onProactiveCoaching;
  Function()? onExerciseComplete;

  // 🔒 Prevent noisy triggers
  int _stableFrameCount = 0;
  static const int _requiredStableFrames = 5;

  void processLandmarks(
      List<Map<String, double>> landmarks, ExerciseType? type) {
    if (landmarks.length < 33 || type == null || _isWorkoutComplete) return;

    // ✅ Visibility filter
    int visible =
        landmarks.where((l) => l['visibility']! > 0.6).length;
    if (visible < 15) return;

    _stableFrameCount++;

    if (_stableFrameCount < _requiredStableFrames) {
      currentFeedback = "Hold steady...";
      notifyListeners();
      return;
    }

    switch (type) {
      case ExerciseType.squats:
      case ExerciseType.jumpSquats:
      case ExerciseType.lunges:
        _processSquat(landmarks);
        break;

      case ExerciseType.pushups:
      case ExerciseType.shoulderTaps:
        _processPushup(landmarks);
        break;

      case ExerciseType.plank:
        _processPlank(landmarks);
        break;

      default:
        currentFeedback = "Tracking ${type.name}";
        notifyListeners();
    }
  }

  // =============================
  // 🧠 ANGLE CALCULATION
  // =============================
  double _calculateAngle(
      Map<String, double> a,
      Map<String, double> b,
      Map<String, double> c) {
    final ab = [a['x']! - b['x']!, a['y']! - b['y']!];
    final cb = [c['x']! - b['x']!, c['y']! - b['y']!];

    final dot = ab[0] * cb[0] + ab[1] * cb[1];
    final magAB = sqrt(ab[0] * ab[0] + ab[1] * ab[1]);
    final magCB = sqrt(cb[0] * cb[0] + cb[1] * cb[1]);

    if (magAB == 0 || magCB == 0) return 0;

    final angle = acos(dot / (magAB * magCB));
    return angle * 180 / pi;
  }

  // =============================
  // 🏋️ SQUAT LOGIC (FIXED)
  // =============================
  void _processSquat(List<Map<String, double>> lm) {
    final hip = lm[24];
    final knee = lm[26];
    final ankle = lm[28];

    double kneeAngle = _calculateAngle(hip, knee, ankle);

    if (kneeAngle < 90) {
      if (!_isDown) {
        _isDown = true;
        currentFeedback = "Good depth. Now stand up.";
        notifyListeners();
      }
    } else if (kneeAngle > 160) {
      if (_isDown) {
        _isDown = false;
        reps++;

        currentFeedback = "Nice squat!";
        notifyListeners();

        _handleMilestones("Keep your core tight!");
      }
    }

    // Posture check
    double shoulderX = lm[12]['x']!;
    double hipX = lm[24]['x']!;
    if ((shoulderX - hipX).abs() > 0.15) {
      currentFeedback = "Keep your back straight!";
      onProactiveCoaching?.call("Straighten your back.");
      notifyListeners();
    }
  }

  // =============================
  // 💪 PUSHUP LOGIC (FIXED)
  // =============================
  void _processPushup(List<Map<String, double>> lm) {
    final shoulder = lm[12];
    final elbow = lm[14];
    final wrist = lm[16];

    double elbowAngle = _calculateAngle(shoulder, elbow, wrist);

    if (elbowAngle < 90) {
      if (!_isDown) {
        _isDown = true;
        currentFeedback = "Push up!";
        notifyListeners();
      }
    } else if (elbowAngle > 160) {
      if (_isDown) {
        _isDown = false;
        reps++;

        currentFeedback = "Good rep!";
        notifyListeners();

        _handleMilestones("Keep going strong!");
      }
    }
  }

  // =============================
  // 🧘 PLANK LOGIC (IMPROVED)
  // =============================
  void _processPlank(List<Map<String, double>> lm) {
    final shoulder = lm[12];
    final hip = lm[24];
    final ankle = lm[28];

    double bodyAngle = _calculateAngle(shoulder, hip, ankle);

    if (bodyAngle < 160) {
      currentFeedback = "Keep your body straight!";
      onProactiveCoaching?.call("Align your shoulders, hips, and ankles.");
    } else {
      currentFeedback = "Perfect plank!";
    }

    notifyListeners();
  }

  // =============================
  // 🎯 MILESTONE + COMPLETION
  // =============================
  void _handleMilestones(String message) {
    if (reps == 5) {
      onProactiveCoaching?.call("Halfway there!");
    } else if (reps >= 10) {
      onProactiveCoaching?.call("Exercise complete!");

      _isWorkoutComplete = true;
      onExerciseComplete?.call();
    } else {
      onProactiveCoaching?.call(message);
    }
  }

  // =============================
  // 🔄 RESET
  // =============================
  void reset() {
    reps = 0;
    _isDown = false;
    _isWorkoutComplete = false;
    _stableFrameCount = 0;
    currentFeedback = "Ready!";
    notifyListeners();
  }
}