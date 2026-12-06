import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records audio locally into the app's documents directory while SOS is active.
class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentFilePath;

  String? get currentFilePath => _currentFilePath;

  Future<String?> startRecording(String sessionId) async {
    try {
      if (!await _recorder.hasPermission()) {
        debugPrint('[Audio] Microphone permission denied');
        return null;
      }

      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }

      final baseDir = await getApplicationDocumentsDirectory();
      final recordingsDir = Directory('${baseDir.path}/sos_recordings');
      if (!await recordingsDir.exists()) {
        await recordingsDir.create(recursive: true);
      }

      final ts = DateTime.now().millisecondsSinceEpoch;
      final filePath = '${recordingsDir.path}/sos_${sessionId}_$ts.m4a';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 22050,
        ),
        path: filePath,
      );

      _currentFilePath = filePath;
      debugPrint('[Audio] Recording started: $filePath');
      return filePath;
    } catch (e) {
      debugPrint('[Audio] Failed to start recording: $e');
      return null;
    }
  }

  Future<String?> stopRecording() async {
    try {
      if (!await _recorder.isRecording()) return _currentFilePath;
      final path = await _recorder.stop();
      debugPrint('[Audio] Recording saved: $path');
      _currentFilePath = null;
      return path;
    } catch (e) {
      debugPrint('[Audio] Failed to stop recording: $e');
      return null;
    }
  }

  Future<void> dispose() async {
    try {
      await _recorder.dispose();
    } catch (e) {
      debugPrint('[Audio] Dispose error: $e');
    }
  }
}
