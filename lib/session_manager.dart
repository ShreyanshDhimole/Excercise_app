import 'package:flutter/foundation.dart';

enum ExerciseType { pushups, plank, squats, lunges, jumpSquats, shoulderTaps }

class WorkoutSession {
  final String id;
  final String title;
  final String description;
  final List<ExerciseType> exercises;

  WorkoutSession({required this.id, required this.title, required this.description, required this.exercises});
}

class SessionManager extends ChangeNotifier {
  final List<WorkoutSession> sessions = [
    WorkoutSession(
      id: 'upper_body',
      title: 'Upper Body',
      description: 'Focus on your chest, shoulders, and core.',
      exercises: [ExerciseType.pushups, ExerciseType.plank, ExerciseType.shoulderTaps],
    ),
    WorkoutSession(
      id: 'lower_body',
      title: 'Lower Body',
      description: 'Build leg strength and stability.',
      exercises: [ExerciseType.squats, ExerciseType.lunges, ExerciseType.jumpSquats],
    ),
    WorkoutSession(
      id: 'full_body',
      title: 'Full Body',
      description: 'Overall strength and conditioning.',
      exercises: [ExerciseType.squats, ExerciseType.pushups, ExerciseType.plank],
    ),
  ];

  WorkoutSession? _currentSession;
  int _currentExerciseIndex = 0;
  bool _isWorkoutActive = false;

  WorkoutSession? get currentSession => _currentSession;
  int get currentExerciseIndex => _currentExerciseIndex;
  bool get isWorkoutActive => _isWorkoutActive;
  
  ExerciseType? get currentExercise {
    if (_currentSession == null || _currentExerciseIndex >= _currentSession!.exercises.length) return null;
    return _currentSession!.exercises[_currentExerciseIndex];
  }

  void startSession(WorkoutSession session) {
    _currentSession = session;
    _currentExerciseIndex = 0;
    _isWorkoutActive = true;
    notifyListeners();
  }

  void nextExercise() {
    if (_currentSession != null && _currentExerciseIndex < _currentSession!.exercises.length - 1) {
      _currentExerciseIndex++;
      notifyListeners();
    } else {
      endSession();
    }
  }

  void endSession() {
    _isWorkoutActive = false;
    notifyListeners();
  }
}
