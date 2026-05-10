import 'dart:convert';
import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:http/http.dart' as http;

class VoiceAssistant {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  
  bool _isListening = false;
  bool _isSpeaking = false;
  
  Function(String)? onTranscriptionResult;
  Function(String)? onAIResponse;
  
  // For Cooldown System
  DateTime _lastSpokenTime = DateTime.now().subtract(const Duration(seconds: 10));

  final String _apiKey = "[ENCRYPTION_KEY]";

  Future<void> init() async {
    await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          _isListening = false;
          _restartListeningIfNeeded();
        }
      },
      onError: (val) {
        print('STT Error: $val');
        _isListening = false;
        _restartListeningIfNeeded();
      },
    );

    await _tts.setLanguage("en-US");
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
      _restartListeningIfNeeded();
    });
  }

  void _restartListeningIfNeeded() {
    if (!_isSpeaking && !_isListening) {
      startListeningContinuous();
    }
  }

  Future<void> startListeningContinuous() async {
    if (_isListening || _isSpeaking) return;
    
    bool available = await _speech.initialize();
    if (available) {
      _isListening = true;
      _speech.listen(
        onResult: (val) {
          if (val.hasConfidenceRating && val.confidence > 0) {
            if (onTranscriptionResult != null) {
              onTranscriptionResult!(val.recognizedWords);
            }
            if (val.finalResult) {
               _processWithAI(val.recognizedWords);
            }
          }
        },
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
      );
    }
  }

  Future<void> stopListening() async {
    if (_isListening) {
      await _speech.stop();
      _isListening = false;
    }
  }

  Future<void> _processWithAI(String text) async {
    if (text.isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          "model": "llama3-8b-8192",
          "messages": [
            {
              "role": "system",
              "content": "You are a highly motivating AI Home Workout Trainer. Respond concisely (1-2 sentences). You are helping the user workout."
            },
            {
              "role": "user",
              "content": text
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final aiText = data['choices'][0]['message']['content'];
        if (onAIResponse != null) {
          onAIResponse!(aiText);
        }
        await speak(aiText, force: true);
      }
    } catch (e) {
      print('AI Error: $e');
    }
  }

  // AI Proactive Coaching
  Future<void> speak(String text, {bool force = false}) async {
    // Cooldown logic (allow speaking if forced or if 5 seconds have passed)
    if (!force) {
      if (DateTime.now().difference(_lastSpokenTime).inSeconds < 5) {
        return; // In cooldown
      }
    }
    
    _lastSpokenTime = DateTime.now();
    _isSpeaking = true;
    await stopListening(); // Don't listen to TTS output
    
    await _tts.speak(text);
  }
}
