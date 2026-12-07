import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../constants/colors.dart';
import '../services/api.dart';
import '../services/audio_service.dart';

class CallScreen extends StatefulWidget {
  final String companionId;

  const CallScreen({super.key, required this.companionId});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _waveController;

  Timer? _callTimer;
  Timer? _gemBillingTimer;
  int _callSeconds = 0;
  bool _isConnected = false;
  bool _isSpeaking = false;
  bool _isListening = false;
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  bool _isCallActive = true;

  String _statusText = 'Connecting...';
  String _lastMiraText = '';

  WebSocket? _ws;
  StreamSubscription<Uint8List>? _micSub;
  final List<int> _audioBuffer = [];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _initiateRealtimeCall();
  }

  @override
  void dispose() {
    _isCallActive = false;
    _pulseController.dispose();
    _waveController.dispose();
    _callTimer?.cancel();
    _gemBillingTimer?.cancel();
    _micSub?.cancel();
    _ws?.close();
    AudioService.stopAudio();
    AudioService.cancelRecording();
    super.dispose();
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _initiateRealtimeCall() async {
    try {
      final session = await ChatApi.createCallSession(widget.companionId);
      final clientSecret = session['client_secret'] as String?;
      if (clientSecret == null || !_isCallActive || !mounted) {
        throw Exception('Invalid session');
      }

      final model = (session['model'] as String?) ?? 'gpt-realtime-mini';
      _ws = await WebSocket.connect(
        'wss://api.openai.com/v1/realtime?model=$model',
        headers: {
          'Authorization': 'Bearer $clientSecret',
        },
      );

      if (!_isCallActive || !mounted) {
        _ws?.close();
        return;
      }

      setState(() {
        _isConnected = true;
        _isListening = true;
        _statusText = 'Live • Listening...';
      });

      _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _isCallActive) {
          setState(() => _callSeconds++);
        }
      });

      // Deduct 10 Gems per minute + boost Bond by 5%
      _gemBillingTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
        if (!_isCallActive || !mounted) return;
        try {
          await ChatApi.spendGems(widget.companionId, 10, 5);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Out of Gems 💎! Call ended.'),
                backgroundColor: Colors.redAccent,
              ),
            );
            _endCall();
          }
        }
      });

      _listenToRealtimeEvents();
      await _startMicStream();

      // Trigger Mira's initial greeting immediately on connect
      _ws?.add(jsonEncode({
        'type': 'response.create',
        'response': {
          'instructions': 'Say a short, warm, playful 1-sentence hello to start the phone call.',
        },
      }));
    } catch (e) {
      debugPrint('Realtime call error: $e');
      if (mounted) {
        final msg = e.toString().contains('INSUFFICIENT_GEMS')
            ? 'Need at least 10 💎 Gems for a live call'
            : 'Could not connect live call';
        setState(() => _statusText = msg);
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) context.pop();
      }
    }
  }

  void _listenToRealtimeEvents() {
    _ws?.listen(
      (raw) async {
        if (!_isCallActive || !mounted) return;
        try {
          final event = jsonDecode(raw as String);
          final type = event['type'] as String?;

          if (type == 'input_audio_buffer.speech_started') {
            _audioBuffer.clear();
            await AudioService.stopAudio();
            if (mounted) {
              setState(() {
                _isSpeaking = false;
                _isListening = true;
                _statusText = 'Listening to you...';
              });
            }
          } else if (type == 'response.audio_transcript.delta' || type == 'response.output_audio_transcript.delta') {
            final delta = event['delta'] as String? ?? '';
            if (mounted) {
              setState(() {
                _lastMiraText = (_lastMiraText + delta).trim();
              });
            }
          } else if (type == 'response.audio_transcript.done' || type == 'response.output_audio_transcript.done') {
            final transcript = event['transcript'] as String? ?? '';
            if (mounted && transcript.isNotEmpty) {
              setState(() => _lastMiraText = transcript);
            }
          } else if (type == 'response.audio.delta' || type == 'response.output_audio.delta') {
            final b64 = event['delta'] as String?;
            if (b64 != null) {
              _audioBuffer.addAll(base64Decode(b64));
              if (mounted && !_isSpeaking) {
                setState(() {
                  _isSpeaking = true;
                  _isListening = false;
                  _statusText = 'Mira is speaking...';
                });
              }
            }
          } else if (type == 'response.audio.done' || type == 'response.output_audio.done') {
            if (_audioBuffer.isNotEmpty) {
              final bytes = Uint8List.fromList(_audioBuffer);
              _audioBuffer.clear();
              await AudioService.playPcm16Bytes(bytes);
            }
            if (mounted) {
              setState(() {
                _isSpeaking = false;
                _isListening = !_isMuted;
                _statusText = _isMuted ? 'Microphone Muted' : 'Live • Listening...';
              });
            }
          }
        } catch (e) {
          debugPrint('WS parse error: $e');
        }
      },
      onDone: () {
        if (mounted && _isCallActive) _endCall();
      },
      onError: (err) {
        debugPrint('WS error: $err');
      },
    );
  }

  Future<void> _startMicStream() async {
    final stream = await AudioService.startPcmStream();
    if (stream == null) {
      if (mounted) setState(() => _statusText = 'Microphone permission required');
      return;
    }

    _micSub = stream.listen((chunk) {
      if (!_isCallActive || _isMuted || _ws == null) return;
      _ws!.add(jsonEncode({
        'type': 'input_audio_buffer.append',
        'audio': base64Encode(chunk),
      }));
    });
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      _isListening = !_isMuted && !_isSpeaking;
      _statusText = _isMuted ? 'Microphone Muted' : 'Live • Listening...';
    });
  }

  void _toggleSpeaker() {
    setState(() => _isSpeakerOn = !_isSpeakerOn);
  }

  void _endCall() {
    _isCallActive = false;
    _callTimer?.cancel();
    _gemBillingTimer?.cancel();
    _micSub?.cancel();
    _ws?.close();
    AudioService.stopAudio();
    AudioService.cancelRecording();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.primary, size: 30),
                    onPressed: _endCall,
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _isConnected ? AppColors.primary.withValues(alpha: 0.3) : AppColors.glassBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isConnected) ...[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Colors.greenAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          _isConnected ? 'LIVE  ${_formatDuration(_callSeconds)}' : 'CONNECTING...',
                          style: TextStyle(
                            color: _isConnected ? AppColors.text : AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 48),
                ],
              ),
            ),

            const Spacer(),

            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final pulse = (_isSpeaking || _isListening) ? _pulseController.value * 24 : 0.0;
                final glowColor = _isSpeaking ? AppColors.primary : Colors.greenAccent;
                return Container(
                  width: 175 + pulse,
                  height: 175 + pulse,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      if (_isSpeaking || _isListening)
                        BoxShadow(
                          color: glowColor.withValues(alpha: 0.35),
                          blurRadius: 40 + pulse,
                          spreadRadius: 8 + pulse / 2,
                        ),
                    ],
                  ),
                  child: child,
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _isSpeaking ? AppColors.primary : (_isListening ? Colors.greenAccent : AppColors.surfaceLight),
                    width: 3,
                  ),
                ),
                child: const CircleAvatar(
                  radius: 80,
                  backgroundColor: AppColors.surface,
                  child: Icon(Icons.person, size: 85, color: AppColors.primary),
                ),
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'M I R A',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 26,
                fontWeight: FontWeight.w300,
                letterSpacing: 8,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              _statusText,
              style: TextStyle(
                color: _isListening ? Colors.greenAccent : (_isSpeaking ? AppColors.primary : AppColors.textMuted),
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: 1.2,
              ),
            ),

            if (_lastMiraText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Text(
                    '"$_lastMiraText"',
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 13,
                      height: 1.4,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),

            const Spacer(),

            Padding(
              padding: const EdgeInsets.only(bottom: 40, left: 24, right: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildCallControlButton(
                    icon: _isMuted ? Icons.mic_off : Icons.mic,
                    label: _isMuted ? 'Unmute' : 'Mute',
                    isActive: _isMuted,
                    activeColor: Colors.redAccent,
                    onTap: _toggleMute,
                  ),
                  GestureDetector(
                    onTap: _endCall,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.red.withValues(alpha: 0.4),
                                blurRadius: 20,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.call_end, color: Colors.white, size: 32),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'End Call',
                          style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                  _buildCallControlButton(
                    icon: _isSpeakerOn ? Icons.volume_up : Icons.volume_down,
                    label: _isSpeakerOn ? 'Speaker' : 'Earpiece',
                    isActive: _isSpeakerOn,
                    activeColor: AppColors.primary,
                    onTap: _toggleSpeaker,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCallControlButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: isActive ? activeColor.withValues(alpha: 0.15) : AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: isActive ? activeColor : AppColors.glassBorder,
                width: 1.5,
              ),
            ),
            child: Icon(icon, color: isActive ? activeColor : AppColors.text, size: 26),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(color: isActive ? activeColor : AppColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}
