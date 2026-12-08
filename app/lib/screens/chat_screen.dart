import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/colors.dart';
import '../constants/mira_features.dart';
import '../services/api.dart';
import '../services/audio_service.dart';

/// Animated three-dot typing indicator like WhatsApp/Instagram
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) => AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    ));
    _animations = _controllers.map((c) =>
      Tween<double>(begin: 0, end: -8).animate(
        CurvedAnimation(parent: c, curve: Curves.easeInOut),
      )).toList();

    for (int i = 0; i < 3; i++) {
      Future.delayed(Duration(milliseconds: i * 150), () {
        if (mounted) {
          _controllers[i].repeat(reverse: true);
        }
      });
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 24),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.glassBorder),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            return AnimatedBuilder(
              animation: _animations[i],
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(0, _animations[i].value),
                  child: Container(
                    margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            );
          }),
        ),
      ),
    );
  }
}

/// WhatsApp-style Voice Note Audio Bubble
class VoiceNoteBubble extends StatefulWidget {
  final String messageId;
  final String? audioSource;
  final String text;
  final bool isUser;
  final String timestamp;

  const VoiceNoteBubble({
    super.key,
    required this.messageId,
    this.audioSource,
    required this.text,
    required this.isUser,
    required this.timestamp,
  });

  @override
  State<VoiceNoteBubble> createState() => _VoiceNoteBubbleState();
}

class _VoiceNoteBubbleState extends State<VoiceNoteBubble> {
  bool _isPlaying = false;
  bool _isLoading = false;
  Duration _duration = const Duration(seconds: 4);
  Duration _position = Duration.zero;
  StreamSubscription? _posSub;
  StreamSubscription? _durSub;
  StreamSubscription? _compSub;

  @override
  void initState() {
    super.initState();
    _posSub = AudioService.player.onPositionChanged.listen((pos) {
      if (mounted && _isPlaying) {
        setState(() => _position = pos);
      }
    });

    _durSub = AudioService.player.onDurationChanged.listen((dur) {
      if (mounted && _isPlaying && dur.inMilliseconds > 0) {
        setState(() => _duration = dur);
      }
    });

    _compSub = AudioService.player.onPlayerComplete.listen((_) {
      if (mounted && _isPlaying) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _compSub?.cancel();
    super.dispose();
  }

  String _formatTime(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      await AudioService.stopAudio();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? audioToPlay = widget.audioSource;
      if (audioToPlay == null || audioToPlay.isEmpty) {
        audioToPlay = await ChatApi.speakText(widget.text);
      }

      if (audioToPlay != null && mounted) {
        setState(() {
          _isLoading = false;
          _isPlaying = true;
        });
        await AudioService.playAudio(audioToPlay);
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isPlaying = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.isUser ? AppColors.background : AppColors.primary;
    final inactiveColor = widget.isUser ? Colors.black26 : AppColors.surfaceLight;
    final textColor = widget.isUser ? Colors.black54 : AppColors.textMuted;

    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final curMs = _position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return SizedBox(
      width: 230,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Play/Pause icon
              GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: widget.isUser ? Colors.black.withValues(alpha: 0.15) : AppColors.background,
                    shape: BoxShape.circle,
                  ),
                  child: _isLoading
                      ? Center(
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: activeColor),
                          ),
                        )
                      : Icon(
                          _isPlaying ? Icons.pause : Icons.play_arrow,
                          color: activeColor,
                          size: 24,
                        ),
                ),
              ),
              const SizedBox(width: 4),

              // Waveform slider
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3.0,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                    activeTrackColor: activeColor,
                    inactiveTrackColor: inactiveColor,
                    thumbColor: activeColor,
                  ),
                  child: Slider(
                    min: 0.0,
                    max: maxMs,
                    value: curMs,
                    onChanged: (val) {
                      if (_isPlaying) {
                        AudioService.player.seek(Duration(milliseconds: val.toInt()));
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 44, right: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatTime(_isPlaying ? _position : _duration),
                  style: TextStyle(color: textColor, fontSize: 11),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.timestamp,
                      style: TextStyle(color: textColor, fontSize: 11),
                    ),
                    if (widget.isUser) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.done_all, color: Colors.blue.shade600, size: 14),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  final String companionId;

  const ChatScreen({super.key, required this.companionId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static final Map<String, List<Map<String, dynamic>>> _memoryCache = {};

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  
  List<Map<String, dynamic>> messages = [];
  bool isTyping = false;
  bool isRecording = false;
  bool _initialLoading = true;
  Timer? _recordTimer;
  int _recordSeconds = 0;
  String? selectedImageUri;
  String? selectedImageBase64;
  Map<String, dynamic>? replyToMessage;
  int _gems = 50;
  int _bondScore = 15;
  int _relationshipStage = 1;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);

    // Instant zero-lag cache restore
    if (_memoryCache.containsKey(widget.companionId)) {
      messages = List.from(_memoryCache[widget.companionId]!);
      _initialLoading = false;
    }

    _loadHistory();
    _loadGems();
  }

  Future<void> _loadGems() async {
    try {
      final profile = await AuthApi.getProfile();
      if (mounted && profile['user'] != null) {
        setState(() {
          _gems = (profile['user']['gems'] as num?)?.toInt() ?? 50;
        });
      }
    } catch (_) {}
  }

  void _onTextChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    _recordTimer?.cancel();
    AudioService.stopAudio();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery, 
        imageQuality: 50,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (image != null) {
        final bytes = await File(image.path).readAsBytes();
        final base64 = base64Encode(bytes);
        setState(() {
          selectedImageUri = image.path;
          selectedImageBase64 = 'data:image/jpeg;base64,$base64';
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Future<void> _loadHistory() async {
    // If not in memory, restore from persistent storage immediately
    if (messages.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final cached = prefs.getString('chat_cache_${widget.companionId}');
        if (cached != null && messages.isEmpty && mounted) {
          final List list = jsonDecode(cached);
          setState(() {
            messages = list.map((e) => Map<String, dynamic>.from(e)).toList();
            _initialLoading = false;
          });
          _scrollToBottom();
        }
      } catch (_) {}
    }

    try {
      final historyData = await ChatApi.getChatHistoryFull(widget.companionId);
      final List history = historyData['messages'] ?? [];
      if (mounted) {
        _bondScore = (historyData['bondScore'] as num?)?.toInt() ?? _bondScore;
        _relationshipStage = (historyData['relationshipStage'] as num?)?.toInt() ?? _relationshipStage;
        final parsed = history.map((msg) {
          final rawContent = (msg['content'] as String?) ?? '';
          final isVoice = rawContent.startsWith('[voice]:');
          final cleanContent = isVoice ? rawContent.substring(8).trim() : rawContent;

          return {
            'id': msg['id'],
            'text': cleanContent,
            'isUser': msg['sender'] == 'USER',
            'isVoice': isVoice,
            'timestamp': _formatTime(DateTime.parse(msg['createdAt']).toLocal()),
            'replyToId': msg['replyToId'],
            if (msg['image'] != null) 'imageUri': msg['image'],
          };
        }).toList();

        setState(() {
          messages = parsed;
          _initialLoading = false;
        });
        _memoryCache[widget.companionId] = List.from(parsed);
        _scrollToBottom();

        // Save to SharedPreferences for instant load next time
        final prefs = await SharedPreferences.getInstance();
        prefs.setString('chat_cache_${widget.companionId}', jsonEncode(parsed));
      }
    } catch (e) {
      debugPrint('Error loading history: $e');
      if (mounted) setState(() => _initialLoading = false);
    }
  }

  static String _formatTime(DateTime time) {
    return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
  }

  static String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildImage(String uri) {
    if (uri.startsWith('data:image')) {
      final base64String = uri.split(',').last;
      return Image.memory(base64Decode(base64String), width: 200, height: 200, fit: BoxFit.cover);
    } else if (uri.startsWith('http')) {
      return Image.network(uri, width: 200, height: 200, fit: BoxFit.cover);
    } else {
      return Image.file(File(uri), width: 200, height: 200, fit: BoxFit.cover);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _startRecording() async {
    final ok = await AudioService.startRecording();
    if (ok && mounted) {
      setState(() {
        isRecording = true;
        _recordSeconds = 0;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission required to send voice notes')),
        );
      }
    }
  }

  Future<void> _stopAndSendRecording() async {
    _recordTimer?.cancel();
    final audioBase64 = await AudioService.stopRecording();
    if (mounted) setState(() => isRecording = false);
    if (audioBase64 != null) {
      await _handleSendAudio(audioBase64);
    }
  }

  Future<void> _cancelRecording() async {
    _recordTimer?.cancel();
    await AudioService.cancelRecording();
    if (mounted) setState(() => isRecording = false);
  }

  Future<void> _handleSendAudio(String base64Audio) async {
    final userMessage = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'text': 'Voice note',
      'isUser': true,
      'isVoice': true,
      'audioData': base64Audio,
      'timestamp': _formatTime(DateTime.now()),
    };

    setState(() {
      messages.add(userMessage);
      isTyping = true;
    });
    _scrollToBottom();

    try {
      final userId = AuthApi.getUserId() ?? 'user';
      final response = await ChatApi.sendMessage(
        userId,
        widget.companionId,
        'Voice note',
        audioBase64: base64Audio,
        wantAudio: true,
      );

      final isVoiceReply = response['isVoice'] == true || response['audioData'] != null;
      final rawReply = response['message']?['content'] ?? '...';
      final cleanReply = rawReply.startsWith('[voice]:') ? rawReply.substring(8).trim() : rawReply;

      final aiMessage = {
        'id': response['message']?['id'] ?? (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        'text': cleanReply,
        'isUser': false,
        'isVoice': isVoiceReply,
        'audioData': response['audioData'],
        'timestamp': _formatTime(DateTime.now()),
      };

      if (mounted) {
        setState(() {
          messages.add(aiMessage);
        });
        _memoryCache[widget.companionId] = List.from(messages);
        _scrollToBottom();

        // Update persistent cache
        final prefs = await SharedPreferences.getInstance();
        prefs.setString('chat_cache_${widget.companionId}', jsonEncode(messages));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          messages.add({
            'id': (DateTime.now().millisecondsSinceEpoch + 1).toString(),
            'text': 'Sorry... I could not process your voice note right now 🥺',
            'isUser': false,
            'isVoice': false,
            'timestamp': _formatTime(DateTime.now()),
          });
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) {
        setState(() {
          isTyping = false;
        });
      }
    }
  }

  Future<void> _handleSend() async {
    final text = _textController.text.trim();
    if (text.isEmpty && selectedImageBase64 == null) return;

    final currentReplyToId = replyToMessage?['id'];
    final imageToUpload = selectedImageBase64;
    final localImageUri = selectedImageUri;

    final userMessage = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'text': text,
      'isUser': true,
      'isVoice': false,
      'timestamp': _formatTime(DateTime.now()),
      'replyToId': currentReplyToId,
      if (localImageUri != null) 'imageUri': localImageUri,
    };

    setState(() {
      messages.add(userMessage);
      _textController.clear();
      selectedImageUri = null;
      selectedImageBase64 = null;
      replyToMessage = null;
      isTyping = true;
    });
    _scrollToBottom();

    try {
      final userId = AuthApi.getUserId() ?? 'user';
      final response = await ChatApi.sendMessage(
        userId, 
        widget.companionId, 
        text, 
        replyToId: currentReplyToId,
        imageBase64: imageToUpload,
      );
      
      final isVoiceReply = response['isVoice'] == true || response['audioData'] != null;
      final rawReply = response['message']?['content'] ?? '...';
      final cleanReply = rawReply.startsWith('[voice]:') ? rawReply.substring(8).trim() : rawReply;

      final aiMessage = {
        'id': response['message']?['id'] ?? (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        'text': cleanReply,
        'isUser': false,
        'isVoice': isVoiceReply,
        'audioData': response['audioData'],
        'timestamp': _formatTime(DateTime.now()),
      };

      if (mounted) {
        setState(() {
          messages.add(aiMessage);
        });
        _memoryCache[widget.companionId] = List.from(messages);
        _scrollToBottom();

        // Update persistent cache
        final prefs = await SharedPreferences.getInstance();
        prefs.setString('chat_cache_${widget.companionId}', jsonEncode(messages));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          messages.add({
            'id': (DateTime.now().millisecondsSinceEpoch + 1).toString(),
            'text': 'Sorry... I am having trouble connecting right now 🥺',
            'isUser': false,
            'isVoice': false,
            'timestamp': _formatTime(DateTime.now()),
          });
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) {
        setState(() {
          isTyping = false;
        });
      }
    }
  }

  Future<bool> _spendGemsAndUpdate(int gemCost, int bondBoost) async {
    try {
      final res = await ChatApi.spendGems(widget.companionId, gemCost, bondBoost);
      if (mounted) {
        setState(() {
          _gems = (res['gems'] as num?)?.toInt() ?? _gems;
          _bondScore = (res['bondScore'] as num?)?.toInt() ?? _bondScore;
          _relationshipStage = (res['relationshipStage'] as num?)?.toInt() ?? _relationshipStage;
        });
      }
      return true;
    } catch (e) {
      if (mounted) {
        final msg = e.toString().contains('INSUFFICIENT_GEMS')
            ? 'Not enough Gems 💎! You have $_gems Gems.'
            : 'Could not process Gems right now.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg, style: const TextStyle(color: Colors.white)),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }
  }

  Future<void> _handleRequestPhoto() async {
    final ok = await _spendGemsAndUpdate(MiraFeatures.photoGemCost, MiraFeatures.photoBondBoost);
    if (!ok || !mounted) return;

    // Pick an unrepeated photo from MiraFeatures.photoAssets
    final prefs = await SharedPreferences.getInstance();
    final used = prefs.getStringList('mira_used_photos_${widget.companionId}') ?? [];
    var remaining = MiraFeatures.photoAssets.where((p) => !used.contains(p)).toList();
    if (remaining.isEmpty) {
      await prefs.remove('mira_used_photos_${widget.companionId}');
      remaining = List.from(MiraFeatures.photoAssets);
    }
    final chosenAsset = remaining.first;
    await prefs.setStringList('mira_used_photos_${widget.companionId}', [...used, chosenAsset]);

    setState(() {
      messages.add({
        'id': 'user_photo_req_${DateTime.now().millisecondsSinceEpoch}',
        'text': 'Send me a private photo of you 📸',
        'isUser': true,
        'isVoice': false,
        'timestamp': _formatTime(DateTime.now()),
      });
      isTyping = true;
    });
    _scrollToBottom();

    try {
      final userId = AuthApi.getUserId() ?? 'user';
      final res = await ChatApi.sendMessage(
        userId,
        widget.companionId,
        'I just spent Gems to ask for a private selfie/photo of you! Send a short, sweet, flirty 1-sentence caption for the photo you just sent me.',
      );
      if (mounted) {
        setState(() {
          messages.add({
            'id': res['message']?['id'] ?? 'mira_photo_${DateTime.now().millisecondsSinceEpoch}',
            'text': res['message']?['content'] ?? 'Just for you 😘✨',
            'isUser': false,
            'isVoice': false,
            'assetPhoto': chosenAsset,
            'timestamp': _formatTime(DateTime.now()),
          });
        });
        _scrollToBottom();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          messages.add({
            'id': 'mira_photo_${DateTime.now().millisecondsSinceEpoch}',
            'text': 'Just for you 😘✨',
            'isUser': false,
            'isVoice': false,
            'assetPhoto': chosenAsset,
            'timestamp': _formatTime(DateTime.now()),
          });
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) setState(() => isTyping = false);
    }
  }

  Future<void> _startStory(MiraStory story) async {
    Navigator.pop(context);
    final ok = await _spendGemsAndUpdate(story.gemCost, story.bondBoost);
    if (!ok || !mounted) return;

    setState(() {
      messages.add({
        'id': 'story_${DateTime.now().millisecondsSinceEpoch}',
        'text': '${story.emoji} Started Story: ${story.title}',
        'isUser': true,
        'isVoice': false,
        'timestamp': _formatTime(DateTime.now()),
      });
      isTyping = true;
    });
    _scrollToBottom();

    try {
      final userId = AuthApi.getUserId() ?? 'user';
      final res = await ChatApi.sendMessage(userId, widget.companionId, story.prompt);
      if (mounted) {
        setState(() {
          messages.add({
            'id': res['message']?['id'] ?? 'ai_${DateTime.now().millisecondsSinceEpoch}',
            'text': res['message']?['content'] ?? 'Let\'s begin our story ✨',
            'isUser': false,
            'isVoice': false,
            'timestamp': _formatTime(DateTime.now()),
          });
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) setState(() => isTyping = false);
    }
  }

  Future<void> _sendGift(MiraGift gift) async {
    Navigator.pop(context);
    final ok = await _spendGemsAndUpdate(gift.gemCost, gift.bondBoost);
    if (!ok || !mounted) return;

    setState(() {
      messages.add({
        'id': 'gift_${DateTime.now().millisecondsSinceEpoch}',
        'text': '${gift.emoji} Sent Gift: ${gift.name}',
        'isUser': true,
        'isVoice': false,
        'timestamp': _formatTime(DateTime.now()),
      });
      isTyping = true;
    });
    _scrollToBottom();

    try {
      final userId = AuthApi.getUserId() ?? 'user';
      final res = await ChatApi.sendMessage(userId, widget.companionId, gift.prompt);
      if (mounted) {
        setState(() {
          messages.add({
            'id': res['message']?['id'] ?? 'ai_${DateTime.now().millisecondsSinceEpoch}',
            'text': res['message']?['content'] ?? 'Aww thank you so much! 💖',
            'isUser': false,
            'isVoice': false,
            'timestamp': _formatTime(DateTime.now()),
          });
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) setState(() => isTyping = false);
    }
  }

  void _showStoriesSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        children: [
          const SizedBox(height: 12),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.textMuted, borderRadius: BorderRadius.circular(2))),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Interactive Stories 📖', style: TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: MiraFeatures.stories.length,
              itemBuilder: (_, i) {
                final s = MiraFeatures.stories[i];
                return ListTile(
                  leading: Text(s.emoji, style: const TextStyle(fontSize: 28)),
                  title: Text(s.title, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
                  subtitle: Text('${s.description} (+${s.bondBoost}% Bond)', style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primary),
                    ),
                    child: Text('💎 ${s.gemCost}', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                  onTap: () => _startStory(s),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showGiftsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        children: [
          const SizedBox(height: 12),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.textMuted, borderRadius: BorderRadius.circular(2))),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Send a Gift to Mira 🎁', style: TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.85,
              ),
              itemCount: MiraFeatures.gifts.length,
              itemBuilder: (_, i) {
                final g = MiraFeatures.gifts[i];
                return GestureDetector(
                  onTap: () => _sendGift(g),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.glassBorder),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(g.emoji, style: const TextStyle(fontSize: 30)),
                        const SizedBox(height: 6),
                        Text(g.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.text, fontSize: 11, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 4),
                        Text('💎 ${g.gemCost}  •  +${g.bondBoost}%', style: const TextStyle(color: AppColors.primary, fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$feature is coming soon! ✨',
          style: const TextStyle(color: AppColors.background, fontWeight: FontWeight.w600),
        ),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.primary),
          onPressed: () => context.pop(),
        ),
        title: Column(
          children: [
            const Text(
              'M I R A',
              style: TextStyle(
                color: AppColors.text,
                fontSize: 14,
                letterSpacing: 4,
              ),
            ),
            Text(
              '❤️ $_bondScore% Bond',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          Center(
            child: GestureDetector(
              onTap: () => context.push('/paywall'),
              child: Container(
                margin: const EdgeInsets.only(right: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
                ),
                child: Text(
                  '💎 $_gems',
                  style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.call, color: AppColors.primary),
            onPressed: () => context.push('/call/${widget.companionId}'),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.surfaceLight, height: 1),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _initialLoading && messages.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 1.5),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(20),
                    itemCount: messages.length + (isTyping ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == messages.length && isTyping) {
                        return const TypingIndicator();
                      }

                      final msg = messages[index];
                      final isUser = msg['isUser'] as bool;
                      final isVoice = msg['isVoice'] == true;
                      
                      String? repliedText;
                      if (msg['replyToId'] != null) {
                        final repliedMsg = messages.cast<Map<String,dynamic>?>().firstWhere(
                          (m) => m?['id'] == msg['replyToId'],
                          orElse: () => null,
                        );
                        if (repliedMsg != null) repliedText = repliedMsg['text'] as String?;
                      }
                      
                      return Dismissible(
                        key: Key(msg['id']),
                        direction: isUser ? DismissDirection.endToStart : DismissDirection.startToEnd,
                        confirmDismiss: (direction) async {
                          setState(() {
                            replyToMessage = msg;
                          });
                          return false;
                        },
                        background: Container(
                          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: const Icon(Icons.reply, color: AppColors.primary),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Align(
                            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              padding: isVoice 
                                  ? const EdgeInsets.all(10)
                                  : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: isUser ? AppColors.primary : AppColors.surface,
                                border: Border.all(
                                  color: isUser ? AppColors.primary : AppColors.glassBorder,
                                ),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                                  bottomRight: Radius.circular(isUser ? 4 : 16),
                                ),
                              ),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (repliedText != null && repliedText.isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                        border: const Border(left: BorderSide(color: AppColors.textMuted, width: 3)),
                                      ),
                                      child: Text(
                                        repliedText,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: isUser ? AppColors.background.withValues(alpha: 0.8) : AppColors.textMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  if (msg['assetPhoto'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.asset(
                                          msg['assetPhoto'],
                                          width: 220,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                  if (msg['imageUri'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: _buildImage(msg['imageUri']),
                                      ),
                                    ),

                                  // If message is a voice note, render WhatsApp-style Voice Note Player Bubble
                                  if (isVoice)
                                    VoiceNoteBubble(
                                      messageId: msg['id'],
                                      audioSource: msg['audioData'],
                                      text: msg['text'] ?? '',
                                      isUser: isUser,
                                      timestamp: msg['timestamp'],
                                    )
                                  else ...[
                                    if (msg['text'] != null && (msg['text'] as String).isNotEmpty)
                                      Text(
                                        msg['text'],
                                        style: TextStyle(
                                          color: isUser ? AppColors.background : AppColors.text,
                                          fontSize: 15,
                                          height: 1.4,
                                          fontWeight: isUser ? FontWeight.w500 : FontWeight.w300,
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Text(
                                      msg['timestamp'],
                                      style: TextStyle(
                                        color: isUser ? Colors.black54 : AppColors.textMuted,
                                        fontSize: 10,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (replyToMessage != null)
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(8),
                  border: const Border(left: BorderSide(color: AppColors.primary, width: 4)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            replyToMessage!['isUser'] ? 'Replying to yourself' : 'Replying to M I R A',
                            style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            replyToMessage!['text'] ?? 'Image',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.textMuted, size: 20),
                      onPressed: () {
                        setState(() {
                          replyToMessage = null;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (selectedImageUri != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(File(selectedImageUri!), width: 80, height: 80, fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: -8,
                            right: -8,
                            child: IconButton(
                              icon: const Icon(Icons.cancel, color: Colors.white, size: 24),
                              onPressed: () => setState(() {
                                selectedImageUri = null;
                                selectedImageBase64 = null;
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isRecording)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.fiber_manual_record, color: Colors.red, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Recording ${_formatDuration(_recordSeconds)}',
                            style: const TextStyle(color: Colors.red, fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _cancelRecording,
                            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _stopAndSendRecording,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.send, color: AppColors.background, size: 18),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Quick Action Bar: Photo, Stories, Gifts
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildQuickActionChip('📸 Photo', '💎 ${MiraFeatures.photoGemCost}', _handleRequestPhoto),
                              _buildQuickActionChip('📖 Stories', '12', _showStoriesSheet),
                              _buildQuickActionChip('🎁 Gifts', '12', _showGiftsSheet),
                            ],
                          ),
                        ),
                        Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.add_photo_alternate, color: AppColors.primary),
                          onPressed: _pickImage,
                        ),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.surfaceLight),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                              controller: _textController,
                              style: const TextStyle(color: AppColors.text),
                              decoration: const InputDecoration(
                                hintText: 'Type a message...',
                                hintStyle: TextStyle(color: AppColors.textMuted),
                                border: InputBorder.none,
                              ),
                              maxLines: null,
                              keyboardType: TextInputType.multiline,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (_textController.text.trim().isEmpty && selectedImageBase64 == null)
                          GestureDetector(
                            onTap: _startRecording,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppColors.primary.withValues(alpha: 0.6)),
                              ),
                              child: const Icon(Icons.mic, color: AppColors.primary, size: 20),
                            ),
                          )
                        else
                          GestureDetector(
                            onTap: _handleSend,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.send, color: AppColors.background, size: 18),
                            ),
                          ),
                      ],
                    ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionChip(String label, String badge, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w500)),
            const SizedBox(width: 6),
            Text(badge, style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
