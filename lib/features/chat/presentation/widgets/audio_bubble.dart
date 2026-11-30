import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AudioBubble extends StatefulWidget {
  final String audioUrl;
  final bool isMe;

  const AudioBubble({super.key, required this.audioUrl, required this.isMe});

  @override
  State<AudioBubble> createState() => _AudioBubbleState();
}

class _AudioBubbleState extends State<AudioBubble> {
  late final AudioPlayer _audioPlayer;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<Duration>? _positionSub;

  bool _isPlaying = false;
  bool _isCompleted = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();

    _stateSub = _audioPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state == PlayerState.playing;
        if (state == PlayerState.completed) {
          _isCompleted = true;
          _position = Duration.zero;
        }
      });
    });

    _durationSub = _audioPlayer.onDurationChanged.listen((newDuration) {
      if (!mounted) return;
      setState(() {
        _duration = newDuration;
        _isLoading = false;
      });
    });

    _positionSub = _audioPlayer.onPositionChanged.listen((newPosition) {
      if (!mounted) return;
      setState(() {
        _position = newPosition;
      });
    });

    _loadSource();
  }

  Future<void> _loadSource() async {
    if (widget.audioUrl.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
      return;
    }

    try {
      await _audioPlayer.setSourceUrl(widget.audioUrl);
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _durationSub?.cancel();
    _positionSub?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final twoDigitMinutes = twoDigits(d.inMinutes.remainder(60));
    final twoDigitSeconds = twoDigits(d.inSeconds.remainder(60));
    return '$twoDigitMinutes:$twoDigitSeconds';
  }

  Future<void> _togglePlayPause() async {
    if (_hasError) {
      setState(() {
        _isLoading = true;
        _hasError = false;
      });
      await _loadSource();
      return;
    }

    if (_isPlaying) {
      await _audioPlayer.pause();
    } else if (_isCompleted) {
      _isCompleted = false;
      await _audioPlayer.play(UrlSource(widget.audioUrl));
    } else {
      await _audioPlayer.resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fgColor = widget.isMe ? colorScheme.onPrimary : colorScheme.onSurface;
    final bgColor = widget.isMe ? colorScheme.primary : colorScheme.surfaceContainerHighest;

    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final posMs = _position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Container(
      width: 210,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: widget.isMe ? const Radius.circular(20) : const Radius.circular(4),
          bottomRight: widget.isMe ? const Radius.circular(4) : const Radius.circular(20),
        ),
        boxShadow: widget.isMe
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _isLoading ? null : _togglePlayPause,
            child: CircleAvatar(
              backgroundColor: widget.isMe
                  ? Colors.white24
                  : colorScheme.primary.withValues(alpha: 0.15),
              radius: 18,
              child: _isLoading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: fgColor, strokeWidth: 2),
                    )
                  : Icon(
                      _hasError
                          ? Icons.refresh_rounded
                          : (_isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      color: widget.isMe ? colorScheme.onPrimary : colorScheme.primary,
                    ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    trackHeight: 2,
                    activeTrackColor: widget.isMe ? colorScheme.onPrimary : colorScheme.primary,
                    inactiveTrackColor: widget.isMe
                        ? colorScheme.onPrimary.withValues(alpha: 0.35)
                        : colorScheme.outlineVariant,
                    thumbColor: widget.isMe ? colorScheme.onPrimary : colorScheme.primary,
                  ),
                  child: Slider(
                    min: 0,
                    max: maxMs,
                    value: posMs,
                    onChanged: _hasError || _duration.inMilliseconds <= 0
                        ? null
                        : (value) async {
                            final position = Duration(milliseconds: value.toInt());
                            await _audioPlayer.seek(position);
                          },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Text(
                    _hasError
                        ? 'Lỗi tải âm thanh'
                        : '${_formatDuration(_position)} / ${_formatDuration(_duration)}',
                    style: GoogleFonts.nunito(
                      color: widget.isMe
                          ? colorScheme.onPrimary.withValues(alpha: 0.8)
                          : colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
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
