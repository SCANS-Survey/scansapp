import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'settings_service.dart';
import 'package:record/record.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'mqttprot.dart';

final recorder = AudioRecorder();

final int sampleRate = 8000;
final int nChannels = 1;

final recordConfig = RecordConfig(
  encoder: AudioEncoder.pcm16bits,
  sampleRate: 8000,
  numChannels: 1,
  autoGain: true,
  echoCancel: true,
  noiseSuppress: true,
  streamBufferSize: 800,
);

//https://docs.flutter.dev/cookbook/audio/record
class LoggerAudio {

  final SettingsService settingsService;

  final MQTTNetProt mqttInterface;

  Future<void>? _playbackSetup;
  Future<void> _playbackQueue = Future<void>.value();
  int? _pendingAudioByte;

  LoggerAudio({required this.settingsService, required this.mqttInterface}) {
    mqttInterface.onDRVoice = playReceivedAudio;
  }

  void playReceivedAudio(Uint8List audioData) {
    if (audioData.isEmpty) return;

    final pendingByte = _pendingAudioByte;
    final combinedData = Uint8List(audioData.length + (pendingByte == null ? 0 : 1));
    var dataOffset = 0;
    if (pendingByte != null) {
      combinedData[0] = pendingByte;
      dataOffset = 1;
    }
    combinedData.setRange(dataOffset, combinedData.length, audioData);

    final completeByteCount = combinedData.length & ~1;
    _pendingAudioByte = completeByteCount < combinedData.length
        ? combinedData.last
        : null;
    if (completeByteCount == 0) return;

    final pcmBytes = Uint8List.sublistView(combinedData, 0, completeByteCount);
    final pcm = PcmArrayInt16(bytes: ByteData.sublistView(pcmBytes));
    _playbackQueue = _playbackQueue
        .then((_) async {
          _playbackSetup ??= FlutterPcmSound.setup(
            sampleRate: sampleRate,
            channelCount: nChannels,
          );
          await _playbackSetup;
          await FlutterPcmSound.feed(pcm);
        })
        .catchError((Object error, StackTrace stackTrace) {
          print('Failed to play received audio: $error');
        });
  }

  Future<void> playBeep() async {
    const beepDurationSeconds = 0.15;
    const beepFrequency = 600;
    /*
     if this is PCM16, then full scale is 32767. Want to be quieter than that on a scale of 1:10
     so make a scale that's 0:10 x 3276 and have the x as a user parameter. 
     Be a bit cleverer and make it a log scale so that the user can set it to 1 and get a very quiet beep, or set it to 10 and get a loud beep.

     */
    int setVol = settingsService.getBeepVolume();
    if (setVol < 1) {
      return; // Don't play beep if volume is set to 0
    }
    // User-defined volume level (1-10) assume a log scale, 2^9 = 512, so can have values between
    // 64 and 3276.8. So use 2^(vol+5) to get a range of 64 to 32768, then take off 1.
    final amplitude = math.pow(2, setVol + 5).toInt()-1; // Max amplitude for PCM16
    final sampleCount = (sampleRate * beepDurationSeconds).round();
    final pcmBytes = Uint8List(sampleCount * 2);
    final pcmByteData = ByteData.sublistView(pcmBytes);

    for (var i = 0; i < sampleCount; i++) {
      final time = i / sampleRate;
      final fadeLength = sampleRate * 0.05;
      final fadeIn = (i / fadeLength).clamp(0.0, 1.0);
      final fadeOut = ((sampleCount - i) / fadeLength).clamp(0.0, 1.0);
      final envelope = fadeIn * fadeOut;
      // print(envelope);
      final sample =
          (amplitude * envelope * math.sin(2 * math.pi * beepFrequency * time))
              .toInt();
      pcmByteData.setInt16(i * 2, sample, Endian.little);
    }

    final pcm = PcmArrayInt16(bytes: pcmByteData);
    _playbackQueue = _playbackQueue.then((_) async {
      _playbackSetup ??= FlutterPcmSound.setup(
        sampleRate: sampleRate,
        channelCount: nChannels,
      );
      await _playbackSetup;
      await FlutterPcmSound.feed(pcm);
    }).catchError((Object error, StackTrace stackTrace) {
      print('Failed to play beep: $error');
    });
  }

  // Placeholder for audio capture and sending logic
  Future<void> startAudioCapture() async {
    
    if (await recorder.hasPermission()) {
      print('Permission granted for audio recording.');
    } else {
      print('Permission denied for audio recording.');
      return;
    }

    // Start recording
    await recorder.startStream(recordConfig);
    print('Audio recording started.');

    // Listen to the audio stream
    final stream = await recorder.startStream(recordConfig);
    stream.listen((data) {
      // Handle audio data (Uint8List)
      // Send the audio data to the base station
      // print('Audio data sent: ${data.length} bytes is ${data.buffer.lengthInBytes}');
      var goodData = data.sublist(0, data.lengthInBytes);
      mqttInterface.sendData("Logger/AudioData", '', goodData.buffer);
    });
  }

  Future<void> stopAudioCapture() async {
    // Stop recording
    await recorder.stop();
    print('Audio recording stopped.');
  }

  Future<void> toggleAudioCapture() async {
    bool isRecording = await recorder.isRecording();
    if (isRecording) {
      await stopAudioCapture();
    } else {
      await startAudioCapture();
    }
  }

  Future<void> stoporstart() async {
    bool isRec = await recorder.isRecording();
    if (settingsService.getCaptureAudio() && !isRec) {
      startAudioCapture();
    } else {
      stopAudioCapture();
    }
  }

}
