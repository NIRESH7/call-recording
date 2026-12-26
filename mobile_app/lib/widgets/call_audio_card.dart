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

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.showSalesRep
                            ? 'By: ${c['sales_user_name'] ?? ''}  •  ${c['phone_number'] ?? ''}'
                            : '${c['phone_number'] ?? ''}  •  ${c['duration_seconds'] ?? 0}s',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                Chip(
                  label: Text(status, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                  backgroundColor: status == 'Converted' ? Colors.green.shade100 : const Color(0xFFE0E7FF),
                  visualDensity: VisualDensity.compact,
                ),
                if (widget.onEdit != null)
                  IconButton(
                    icon: const Icon(Icons.edit_note),
                    tooltip: 'Edit Notes & Status',
                    onPressed: widget.onEdit,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: _hasAudio
                  ? Row(
                      children: [
                        IconButton.filled(
                          onPressed: _isLoading ? null : _togglePlay,
                          style: IconButton.styleFrom(backgroundColor: const Color(0xFF1E3A8A)),
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : Icon(_isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white),
                        ),
                        IconButton(
                          onPressed: _isLoading ? null : _replay,
                          tooltip: 'Replay from start',
                          icon: const Icon(Icons.replay, color: Color(0xFF1E3A8A)),
                        ),
                        Expanded(
                          child: Slider(
                            value: posMs,
                            min: 0,
                            max: maxMs,
                            onChanged: (v) async {
                              await _player.seek(Duration(milliseconds: v.toInt()));
                            },
                          ),
                        ),
                        Text(
                          '${_fmt(_position)} / ${_fmt(_duration)}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    )
                  : const Padding(
                      padding: EdgeInsets.all(6),
                      child: Text('No audio attached to this call.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    ),
            ),
            if (((c['notes'] as String?) ?? '').isNotEmpty || ((c['remarks'] as String?) ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              if (((c['notes'] as String?) ?? '').isNotEmpty)
                Text('Notes: ${c['notes']}', style: const TextStyle(fontSize: 13)),
              if (((c['remarks'] as String?) ?? '').isNotEmpty)
                Text('Remarks: ${c['remarks']}', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
            ],
          ],
        ),
      ),
    );
  }
}
