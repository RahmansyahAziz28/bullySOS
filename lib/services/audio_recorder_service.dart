import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Records audio while SOS is active and saves the result to Download/SYLVA.
class AudioRecorderService {
  static const MethodChannel _storageChannel =
      MethodChannel('id.safealert.bullyfy/storage');

  final AudioRecorder _recorder = AudioRecorder();
  String? _currentFilePath;
  String? _currentFileName;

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

      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'sos_${sessionId}_$ts.m4a';
      final filePath = '${tempDir.path}/$fileName';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 22050,
        ),
        path: filePath,
      );

      _currentFilePath = filePath;
      _currentFileName = fileName;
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
      final tempPath = await _recorder.stop();
      final fileName = _currentFileName;
      _currentFilePath = null;
      _currentFileName = null;

      if (tempPath == null || fileName == null) return tempPath;

      if (!kIsWeb && Platform.isAndroid) {
        try {
          final savedPath = await _storageChannel.invokeMethod<String>(
            'saveRecordingToDownloads',
            {'sourcePath': tempPath, 'fileName': fileName},
          );
          if (savedPath != null) {
            try {
              await File(tempPath).delete();
            } catch (_) {}
            debugPrint('[Audio] Recording saved to Downloads: $savedPath');
            return savedPath;
          }
        } catch (e) {
          debugPrint('[Audio] Failed saving to Downloads, keeping fallback: $e');
        }
      }

      // Fallback: persist inside app documents directory
      final docsDir = await getApplicationDocumentsDirectory();
      final fallbackDir = Directory('${docsDir.path}/sos_recordings');
      if (!await fallbackDir.exists()) {
        await fallbackDir.create(recursive: true);
      }
      final fallbackFile = await File(tempPath).copy('${fallbackDir.path}/$fileName');
      try {
        await File(tempPath).delete();
      } catch (_) {}
      debugPrint('[Audio] Recording saved to fallback: ${fallbackFile.path}');
      return fallbackFile.path;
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
