import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';

class AudioService {
  static final AudioRecorder _recorder = AudioRecorder();
  static final AudioPlayer _player = AudioPlayer();
  static bool _isRecording = false;
  static String? _currentRecordPath;

  static bool get isRecording => _isRecording;
  static AudioPlayer get player => _player;

  /// Check and request microphone permission natively via recorder
  static Future<bool> requestPermission() async {
    return await _recorder.hasPermission();
  }

  /// Amplitude monitoring stream for Voice Activity Detection (VAD)
  static Stream<Amplitude> onAmplitudeChanged(Duration interval) {
    return _recorder.onAmplitudeChanged(interval);
  }

  /// Get current amplitude in dBFS
  static Future<Amplitude> getAmplitude() async {
    return await _recorder.getAmplitude();
  }

  /// Start recording voice note / call speech
  static Future<bool> startRecording() async {
    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        return false;
      }

      final tempDir = Directory.systemTemp;
      _currentRecordPath = '${tempDir.path}/mira_audio_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: _currentRecordPath!,
      );

      _isRecording = true;
      return true;
    } catch (e) {
      debugPrint('Error starting recording: $e');
      _isRecording = false;
      return false;
    }
  }

  /// Stop recording and return base64 encoded audio
  static Future<String?> stopRecording() async {
    try {
      if (!_isRecording) return null;
      final path = await _recorder.stop();
      _isRecording = false;

      final filePath = path ?? _currentRecordPath;
      if (filePath == null) return null;

      final file = File(filePath);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        try {
          await file.delete();
        } catch (_) {}
        return base64Encode(bytes);
      }
      return null;
    } catch (e) {
      debugPrint('Error stopping recording: $e');
      _isRecording = false;
      return null;
    }
  }

  /// Cancel recording without saving
  static Future<void> cancelRecording() async {
    try {
      if (_isRecording) {
        final path = await _recorder.stop();
        _isRecording = false;
        if (path != null) {
          final file = File(path);
          if (await file.exists()) await file.delete();
        }
      }
    } catch (_) {
      _isRecording = false;
    }
  }

  /// Play audio from base64 string or URL
  static Future<void> playAudio(String audioSource) async {
    try {
      await _player.stop();
      if (audioSource.startsWith('data:audio') || !audioSource.startsWith('http')) {
        final base64Data = audioSource.contains(',') ? audioSource.split(',').last : audioSource;
        final bytes = base64Decode(base64Data);
        await _player.play(BytesSource(bytes));
      } else {
        await _player.play(UrlSource(audioSource));
      }
    } catch (e) {
      debugPrint('Error playing audio: $e');
    }
  }

  /// Play audio and wait until playback finishes or completes
  static Future<void> playAudioAndWait(String audioSource) async {
    try {
      await playAudio(audioSource);
      final completer = Completer<void>();
      late StreamSubscription sub;
      sub = _player.onPlayerComplete.listen((_) {
        if (!completer.isCompleted) completer.complete();
        sub.cancel();
      });

      // Wait for audio to complete or safety timeout (e.g. 25 seconds)
      await completer.future.timeout(
        const Duration(seconds: 25),
        onTimeout: () {
          sub.cancel();
        },
      );
    } catch (e) {
      debugPrint('Error in playAudioAndWait: $e');
    }
  }

  /// Start raw PCM16 24kHz mono audio stream for OpenAI Realtime API
  static Future<Stream<Uint8List>?> startPcmStream() async {
    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) return null;
      _isRecording = true;
      return await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 24000,
          numChannels: 1,
        ),
      );
    } catch (e) {
      debugPrint('Error starting PCM stream: $e');
      _isRecording = false;
      return null;
    }
  }

  /// Wrap raw PCM16 24kHz mono bytes in a 44-byte WAV header and play
  static Future<void> playPcm16Bytes(Uint8List pcmBytes) async {
    try {
      const sampleRate = 24000;
      const numChannels = 1;
      const bitsPerSample = 16;
      const byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
      const blockAlign = numChannels * (bitsPerSample ~/ 8);
      final dataSize = pcmBytes.length;
      final fileSize = 36 + dataSize;

      final header = ByteData(44);
      // "RIFF"
      header.setUint8(0, 0x52); header.setUint8(1, 0x49); header.setUint8(2, 0x46); header.setUint8(3, 0x46);
      header.setUint32(4, fileSize, Endian.little);
      // "WAVE"
      header.setUint8(8, 0x57); header.setUint8(9, 0x41); header.setUint8(10, 0x56); header.setUint8(11, 0x45);
      // "fmt "
      header.setUint8(12, 0x66); header.setUint8(13, 0x6D); header.setUint8(14, 0x74); header.setUint8(15, 0x20);
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little); // PCM
      header.setUint16(22, numChannels, Endian.little);
      header.setUint32(24, sampleRate, Endian.little);
      header.setUint32(28, byteRate, Endian.little);
      header.setUint16(32, blockAlign, Endian.little);
      header.setUint16(34, bitsPerSample, Endian.little);
      // "data"
      header.setUint8(36, 0x64); header.setUint8(37, 0x61); header.setUint8(38, 0x74); header.setUint8(39, 0x61);
      header.setUint32(40, dataSize, Endian.little);

      final wav = Uint8List(44 + dataSize);
      wav.setRange(0, 44, header.buffer.asUint8List());
      wav.setRange(44, 44 + dataSize, pcmBytes);

      final tempFile = File('${Directory.systemTemp.path}/mira_rt_${DateTime.now().millisecondsSinceEpoch}.wav');
      await tempFile.writeAsBytes(wav, flush: true);
      await _player.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          audioFocus: AndroidAudioFocus.none,
          usageType: AndroidUsageType.voiceCommunication,
        ),
      ));
      await _player.play(DeviceFileSource(tempFile.path), volume: 1.0);
    } catch (e) {
      debugPrint('Error playing PCM16 WAV: $e');
    }
  }

  /// Stop playing audio
  static Future<void> stopAudio() async {
    try {
      await _player.stop();
    } catch (_) {}
  }
}
