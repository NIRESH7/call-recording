import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/call_bridge.dart';

class PostCallScreen extends StatefulWidget {
  final CompletedCallEvent event;
  const PostCallScreen({super.key, required this.event});

  @override
  State<PostCallScreen> createState() => _PostCallScreenState();
}

class _PostCallScreenState extends State<PostCallScreen> {
  final _notesCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();
  final _player = AudioPlayer();

  String _status = 'Follow-Up';
  bool _saving = false;
  bool _playing = false;
  bool _audioExists = false;

  static const _statuses = [
    'Converted',
    'Follow-Up',
    'In Progress',
    'Not Interested',
  ];

  @override
  void initState() {
    super.initState();
    _checkAudio();
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  Future<void> _checkAudio() async {
    if (widget.event.audioPath.isNotEmpty) {
      final f = File(widget.event.audioPath);
      if (await f.exists() && await f.length() > 0) {
        if (mounted) setState(() => _audioExists = true);
      }
    }
  }

  Future<void> _togglePlay() async {
    if (!_audioExists) return;
    if (_playing) {
      await _player.pause();
      setState(() => _playing = false);
    } else {
      await _player.play(DeviceFileSource(widget.event.audioPath));
      setState(() => _playing = true);
    }
  }

  Future<void> _saveCall() async {
    setState(() => _saving = true);
    try {
      await ApiService.instance.uploadCallLog(
        leadId: widget.event.leadId,
        phoneNumber: widget.event.phone,
        durationSeconds: widget.event.durationSeconds,
        notes: _notesCtrl.text,
        remarks: _remarksCtrl.text,
        leadStatusAfter: _status,
        audioFilePath: _audioExists ? widget.event.audioPath : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Call recording & notes saved!'), backgroundColor: Colors.green),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save call: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    _notesCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mins = widget.event.durationSeconds ~/ 60;
    final secs = widget.event.durationSeconds % 60;
    final durationStr = '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(title: const Text('Post-Call Summary')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: const Color(0xFFEFF6FF),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF1E3A8A),
                  child: Icon(Icons.call_end, color: Colors.white),
                ),
                title: Text(widget.event.leadName, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${widget.event.phone}  •  Duration: $durationStr'),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    IconButton.filled(
                      onPressed: _audioExists ? _togglePlay : null,
                      icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Recorded Call Audio', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            _audioExists
                                ? (widget.event.audioPath.contains('hd_voice_call_')
                                    ? 'HD 2-Way VOICE_CALL Recording ready! (.wav)'
                                    : widget.event.audioPath.contains('oem_call_')
                                        ? '2-Way System Dialer Recording synced!'
                                        : widget.event.audioPath.contains('boost_call_')
                                            ? 'Cube ACR Raw + 3.5x Boost Recording ready (.wav)'
                                            : 'Mic + Speakerphone Recording ready (.m4a)')
                                : 'No audio captured (enable Wireless ADB HD 2-Way or Accessibility)',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Lead Outcome / Status', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _statuses.map((s) {
                final selected = _status == s;
                return ChoiceChip(
                  label: Text(s),
                  selected: selected,
                  selectedColor: s == 'Converted' ? Colors.green.shade200 : const Color(0xFFDBEAFE),
                  onSelected: (_) => setState(() => _status = s),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Call Notes',
                hintText: 'What did the customer discuss?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _remarksCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Remarks / Next Follow-Up',
                hintText: 'e.g., Interested in demo tomorrow at 4 PM',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _saving ? null : _saveCall,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_upload_outlined),
              label: Text(_saving ? 'Uploading...' : 'Save Call Recording & Notes'),
            ),
          ],
        ),
      ),
    );
  }
}
