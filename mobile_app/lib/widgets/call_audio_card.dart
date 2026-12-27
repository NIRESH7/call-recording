import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class CallAudioCard extends StatefulWidget {
  final Map<String, dynamic> call;
  final bool showSalesRep;
  final VoidCallback? onEdit;

  const CallAudioCard({
    super.key,
    required this.call,
    this.showSalesRep = false,
    this.onEdit,
  });

  @override
  State<CallAudioCard> createState() => _CallAudioCardState();
}

class _CallAudioCardState extends State<CallAudioCard> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  bool _isLoading = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<PlayerState>? _stateSub;

  String get _playableUrl {
    final rawUrl = ((widget.call['audio_url'] as String?) ?? '').trim();
    final filename = ((widget.call['audio_filename'] as String?) ?? '').trim();
    if (rawUrl.startsWith('https://') && !rawUrl.contains('127.0.0.1') && !rawUrl.contains('testserver')) {
      return rawUrl; // AWS S3 presigned URL
    }
    if (filename.isNotEmpty) {
      return '${ApiService.instance.baseUrl}/recordings/$filename';
    }
    return rawUrl;
  }

  bool get _hasAudio => _playableUrl.isNotEmpty;

  @override
  void initState() {
    super.initState();
    final sec = (widget.call['duration_seconds'] as num?)?.toInt() ?? 0;
    if (sec > 0) _duration = Duration(seconds: sec);

    _posSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (mounted && d.inMilliseconds > 0) setState(() => _duration = d);
    });
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() {
        _isPlaying = s == PlayerState.playing;
        if (s == PlayerState.completed) {
          _isPlaying = false;
          _position = Duration.zero;
        }
      });
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (!_hasAudio) return;
    try {
      if (_isPlaying) {
        await _player.pause();
      } else {
        setState(() => _isLoading = true);
        if (_position > Duration.zero && _position < _duration) {
          await _player.resume();
        } else {
          await _player.play(UrlSource(_playableUrl));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Audio playback error: $e'), backgroundColor: Colors.red.shade700),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _replay() async {
    if (!_hasAudio) return;
    try {
      setState(() {
        _isLoading = true;
        _position = Duration.zero;
      });
      await _player.stop();
      await _player.play(UrlSource(_playableUrl));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Replay error: $e'), backgroundColor: Colors.red.shade700),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.call;
    final status = (c['lead_status_after'] as String?) ?? 'Follow-Up';
    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final posMs = _position.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();

    const border = Color(0xFFE2E8F0);
    const primary = Color(0xFF2B5BB5);
    const ink = Color(0xFF0F172A);
    const muted = Color(0xFF64748B);

    final Color accent = switch (status) {
      'Converted' => const Color(0xFF16A34A),
      'Not Interested' => const Color(0xFFDC2626),
      _ => primary,
    };

    final notes = ((c['notes'] as String?) ?? '').trim();
    final remarks = ((c['remarks'] as String?) ?? '').trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${c['lead_name'] ?? 'Lead'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.showSalesRep
                                    ? '${c['sales_user_name'] ?? ''}  •  ${c['phone_number'] ?? ''}'
                                    : '${c['phone_number'] ?? ''}  •  ${_fmt(_duration)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          status,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                        if (widget.onEdit != null)
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18, color: muted),
                            tooltip: 'Edit Notes & Status',
                            visualDensity: VisualDensity.compact,
                            onPressed: widget.onEdit,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: border),
                      ),
                      child: _hasAudio
                          ? Row(
                              children: [
                                SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: IconButton(
                                    onPressed: _isLoading ? null : _togglePlay,
                                    padding: EdgeInsets.zero,
                                    style: IconButton.styleFrom(
                                      backgroundColor: primary,
                                      disabledBackgroundColor: primary,
                                      shape: const CircleBorder(),
                                    ),
                                    icon: _isLoading
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2.2,
                                            ),
                                          )
                                        : Icon(
                                            _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                            size: 20,
                                            color: Colors.white,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 3,
                                      activeTrackColor: primary,
                                      inactiveTrackColor: const Color(0xFFDBEAFE),
                                      thumbColor: primary,
                                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                                    ),
                                    child: Slider(
                                      value: posMs,
                                      min: 0,
                                      max: maxMs,
                                      onChanged: (v) async {
                                        await _player.seek(Duration(milliseconds: v.toInt()));
                                      },
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_fmt(_position)} / ${_fmt(_duration)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: muted,
                                  ),
                                ),
                                SizedBox(
                                  width: 30,
                                  height: 30,
                                  child: IconButton(
                                    onPressed: _isLoading ? null : _replay,
                                    padding: EdgeInsets.zero,
                                    tooltip: 'Replay',
                                    icon: const Icon(Icons.replay_rounded, size: 17, color: primary),
                                  ),
                                ),
                              ],
                            )
                          : const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'No audio attached',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ),
                    ),
                    if (notes.isNotEmpty || remarks.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      if (notes.isNotEmpty)
                        Text(
                          'Notes: $notes',
                          style: const TextStyle(fontSize: 12.5, color: ink),
                        ),
                      if (remarks.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Remarks: $remarks',
                            style: const TextStyle(fontSize: 12.5, color: muted),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
