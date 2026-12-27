import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../services/call_bridge.dart';
import '../widgets/call_audio_card.dart';
import 'login_screen.dart';
import 'post_call_screen.dart';

class SalesHomeScreen extends StatefulWidget {
  const SalesHomeScreen({super.key});

  @override
  State<SalesHomeScreen> createState() => _SalesHomeScreenState();
}

class _SalesHomeScreenState extends State<SalesHomeScreen> {
  int _tab = 0;
  bool _loading = true;
  bool _accessibilityOn = false;
  bool _overlayOn = false;
  bool _storageOn = false;

  // Dual-Mode Calling: 'sim' (Free Cube ACR Engine) or 'cloud' (Twilio HD 2-Way)
  String _callEngine = 'sim';
  String _audioMode = 'raw_boost';
  bool _cloudConfigured = false;
  String _salesPhone = '';

  List<dynamic> _leads = [];
  List<dynamic> _calls = [];

  StreamSubscription<CompletedCallEvent>? _callSub;

  static const _audioModeLabels = <String, String>{
    'raw_boost': 'Raw Mic + 3.5x Boost (Cube ACR)',
    'voice_rec': 'Voice Recognition (Vivo / iQOO)',
    'camcorder': 'Camcorder Mic (Skip AEC)',
    'mic': 'Standard Mic',
  };

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _loadAll();
    _checkNativeSetup();
    _callSub = CallBridge.instance.onCallEnded.listen((event) async {
      if (!mounted) return;
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => PostCallScreen(event: event)),
      );
      if (saved == true) _loadAll();
    });
  }

  @override
  void dispose() {
    _callSub?.cancel();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final userPhone = (ApiService.instance.currentUser?['phone'] as String?) ?? '';
    if (!mounted) return;
    setState(() {
      _callEngine = prefs.getString('call_engine') ?? 'sim';
      _audioMode = prefs.getString('audio_mode') ?? 'raw_boost';
      _salesPhone = prefs.getString('sales_cloud_phone') ?? userPhone;
    });
  }

  Future<void> _setCallEngine(String engine) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('call_engine', engine);
    if (mounted) setState(() => _callEngine = engine);
  }

  Future<void> _setAudioMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('audio_mode', mode);
    if (mounted) setState(() => _audioMode = mode);
  }

  Future<void> _checkNativeSetup() async {
    final acc = await CallBridge.instance.isAccessibilityEnabled();
    final ov = await CallBridge.instance.hasOverlayPermission();
    final st = await CallBridge.instance.hasStoragePermission();
    final cloud = await ApiService.instance.getCloudCallStatus();
    if (mounted) {
      setState(() {
        _accessibilityOn = acc;
        _overlayOn = ov;
        _storageOn = st;
        _cloudConfigured = cloud['configured'] == true;
      });
    }
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.instance.getMyLeads(),
        ApiService.instance.getCallHistory(),
      ]);
      if (!mounted) return;
      setState(() {
        _leads = results[0];
        _calls = results[1];
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startFreeSimCall(Map<String, dynamic> lead) async {
    final perms = await [
      Permission.phone,
      Permission.microphone,
      Permission.notification,
    ].request();

    if (!perms[Permission.phone]!.isGranted || !perms[Permission.microphone]!.isGranted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone & Microphone permissions are required to call & record.')),
      );
      return;
    }

    await CallBridge.instance.startDirectCallAndRecord(
      leadId: lead['id'] as int,
      leadName: (lead['name'] as String?) ?? '',
      phone: (lead['phone'] as String?) ?? '',
      audioMode: _audioMode,
    );
  }

  Future<void> _callLead(Map<String, dynamic> lead) async {
    // Cloud HD (Twilio) mode with automatic fallback to Free SIM (Cube ACR)
    if (_callEngine == 'cloud') {
      if (!_cloudConfigured) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Twilio keys not added on AWS yet — auto-falling back to Free SIM (Cube ACR)!'),
            ),
          );
        }
        await _startFreeSimCall(lead);
        return;
      }

      if (_salesPhone.trim().isEmpty) {
        await _editSalesPhoneDialog();
        if (_salesPhone.trim().isEmpty) return;
      }

      try {
        final res = await ApiService.instance.startCloudCall(
          leadId: lead['id'] as int,
          salesPhone: _salesPhone,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']?.toString() ?? 'Cloud Call initiated! Answer your phone now.'),
            backgroundColor: Colors.green.shade700,
            duration: const Duration(seconds: 5),
          ),
        );
        _loadAll();
        return;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cloud Call failed ($e) — auto-falling back to Free SIM!')),
          );
        }
        await _startFreeSimCall(lead);
        return;
      }
    }

    // Default: Free SIM Call (Cube ACR Engine + Built-in Dialer Auto-Sync)
    await _startFreeSimCall(lead);
  }

  Future<void> _editSalesPhoneDialog() async {
    final ctrl = TextEditingController(text: _salesPhone);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your Mobile Number (Cloud Call)'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Salesperson Phone (e.g. 9876543210)',
            hintText: 'Twilio rings this number first',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('sales_cloud_phone', ctrl.text.trim());
              if (mounted) setState(() => _salesPhone = ctrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _editCallDialog(Map<String, dynamic> call) async {
    final notesCtrl = TextEditingController(text: call['notes'] ?? '');
    final remarksCtrl = TextEditingController(text: call['remarks'] ?? '');
    String status = (call['lead_status_after'] as String?) ?? 'Follow-Up';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Update Notes — ${call['lead_name']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: status,
                  items: ['Converted', 'Follow-Up', 'In Progress', 'Not Interested']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) => setS(() => status = v ?? status),
                  decoration: const InputDecoration(labelText: 'Lead Status'),
                ),
                TextField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes')),
                TextField(controller: remarksCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Remarks')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                await ApiService.instance.updateCallLog(
                  callId: call['id'] as int,
                  notes: notesCtrl.text,
                  remarks: remarksCtrl.text,
                  leadStatusAfter: status,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userName = ApiService.instance.currentUser?['name'] ?? 'Sales';
    return Scaffold(
      appBar: AppBar(
        title: Text('Sales — $userName'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _checkNativeSetup();
              _loadAll();
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await ApiService.instance.logout();
              if (!mounted) return;
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tab,
              children: [
                _buildMyLeadsTab(),
                _buildCallHistoryTab(),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.assignment_ind_outlined), label: 'My Leads'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Call History'),
        ],
      ),
    );
  }

  Widget _buildEngineSelectorCard() {
    return Card(
      color: const Color(0xFFEFF6FF),
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 4),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.mic_rounded, size: 18, color: Color(0xFF1E3A8A)),
                const SizedBox(width: 6),
                const Text('Call Recording Engine', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const Spacer(),
                if (_callEngine == 'cloud')
                  TextButton.icon(
                    onPressed: _editSalesPhoneDialog,
                    icon: const Icon(Icons.phone_android, size: 15),
                    label: Text(_salesPhone.isEmpty ? 'Set My No.' : _salesPhone, style: const TextStyle(fontSize: 11)),
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'sim', label: Text('Free SIM (Cube ACR)', style: TextStyle(fontSize: 12))),
                ButtonSegment(value: 'cloud', label: Text('Cloud HD (Twilio)', style: TextStyle(fontSize: 12))),
              ],
              selected: {_callEngine},
              onSelectionChanged: (set) => _setCallEngine(set.first),
              style: ButtonStyle(visualDensity: VisualDensity.compact),
            ),
            if (_callEngine == 'sim') ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _audioModeLabels.containsKey(_audioMode) ? _audioMode : 'raw_boost',
                isDense: true,
                decoration: const InputDecoration(
                  labelText: 'Mic Mode (1-Tap Switch)',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                items: _audioModeLabels.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, style: const TextStyle(fontSize: 12))))
                    .toList(),
                onChanged: (v) {
                  if (v != null) _setAudioMode(v);
                },
              ),
            ] else ...[
              const SizedBox(height: 6),
              Text(
                _cloudConfigured
                    ? 'Twilio HD 2-Way Ready — works on 100% of phones (Pixel, Redmi, Samsung, iPhone).'
                    : 'Twilio keys not set on AWS yet — will auto-fallback to Free SIM (Cube ACR).',
                style: TextStyle(
                  fontSize: 11,
                  color: _cloudConfigured ? Colors.green.shade800 : Colors.orange.shade900,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMyLeadsTab() {
    return Column(
      children: [
        _buildEngineSelectorCard(),
        if (_callEngine == 'sim' && (!_accessibilityOn || !_overlayOn || !_storageOn))
          Card(
            color: const Color(0xFFFFFBEB),
            margin: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('One-Time Android Setup (2-Way Call Recording & Auto-Return)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (!_accessibilityOn)
                        ActionChip(
                          avatar: const Icon(Icons.accessibility_new, size: 15),
                          label: const Text('Enable Accessibility', style: TextStyle(fontSize: 11)),
                          onPressed: () async {
                            await CallBridge.instance.openAccessibilitySettings();
                            await Future.delayed(const Duration(seconds: 1));
                            _checkNativeSetup();
                          },
                        ),
                      if (!_overlayOn)
                        ActionChip(
                          avatar: const Icon(Icons.layers, size: 15),
                          label: const Text('Allow Overlay', style: TextStyle(fontSize: 11)),
                          onPressed: () async {
                            await CallBridge.instance.requestOverlayPermission();
                            await Future.delayed(const Duration(seconds: 1));
                            _checkNativeSetup();
                          },
                        ),
                      if (!_storageOn)
                        ActionChip(
                          avatar: const Icon(Icons.folder_open, size: 15),
                          label: const Text('2-Way Folder Sync', style: TextStyle(fontSize: 11)),
                          onPressed: () async {
                            await CallBridge.instance.requestStoragePermission();
                            await Future.delayed(const Duration(seconds: 1));
                            _checkNativeSetup();
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: _leads.isEmpty
              ? const Center(child: Text('No leads assigned to you yet.'))
              : RefreshIndicator(
                  onRefresh: _loadAll,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(10),
                    itemCount: _leads.length,
                    itemBuilder: (_, i) {
                      final l = _leads[i] as Map<String, dynamic>;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(l['name'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 2),
                                    Text('${l['phone']}  •  ${l['company'] ?? ''}'),
                                    if (((l['details'] as String?) ?? '').isNotEmpty)
                                      Text(l['details'], style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                                    const SizedBox(height: 6),
                                    Chip(
                                      label: Text('${l['status']} (${l['call_count']} calls)', style: const TextStyle(fontSize: 11)),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton.icon(
                                onPressed: () => _callLead(l),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _callEngine == 'cloud' && _cloudConfigured
                                      ? const Color(0xFF1E3A8A)
                                      : Colors.green.shade700,
                                ),
                                icon: Icon(_callEngine == 'cloud' && _cloudConfigured ? Icons.cloud_outlined : Icons.call, size: 18),
                                label: Text(_callEngine == 'cloud' && _cloudConfigured ? 'Cloud Call' : 'Call Now'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCallHistoryTab() {
    if (_calls.isEmpty) return const Center(child: Text('No calls recorded yet.'));
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(10),
        itemCount: _calls.length,
        itemBuilder: (_, i) {
          final c = _calls[i] as Map<String, dynamic>;
          return CallAudioCard(
            call: c,
            showSalesRep: false,
            onEdit: () => _editCallDialog(c),
          );
        },
      ),
    );
  }
}
