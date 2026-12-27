import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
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
  bool _adbSupported = false;
  bool _adbPaired = false;
  bool _adbConnected = false;
  List<dynamic> _leads = [];
  List<dynamic> _calls = [];

  StreamSubscription<CompletedCallEvent>? _callSub;

  @override
  void initState() {
    super.initState();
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

  Future<void> _checkNativeSetup() async {
    final acc = await CallBridge.instance.isAccessibilityEnabled();
    final ov = await CallBridge.instance.hasOverlayPermission();
    final st = await CallBridge.instance.hasStoragePermission();
    final adb = await CallBridge.instance.getWirelessAdbStatus();
    if (mounted) {
      setState(() {
        _accessibilityOn = acc;
        _overlayOn = ov;
        _storageOn = st;
        _adbSupported = adb['supported'] == true;
        _adbPaired = adb['paired'] == true;
        _adbConnected = adb['connected'] == true;
      });
    }
  }

  Future<void> _showWirelessAdbPairDialog() async {
    final portCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    bool pairing = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Enable HD 2-Way (Wireless ADB)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'One-time 30s setup (100% Free, 1 APK, works on Realme/Pixel/Samsung/all Android 11+):\n'
                  '1. Tap "Open Developer Options" below.\n'
                  '2. Turn ON Wireless Debugging.\n'
                  '3. Tap "Pair device with pairing code" (use Split-Screen to view the 5-digit Port & 6-digit Code).',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => CallBridge.instance.openDeveloperOptions(),
                  icon: const Icon(Icons.developer_mode, size: 18),
                  label: const Text('Open Developer Options'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: portCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Pairing Port (5 digits)',
                    hintText: 'e.g. 37415',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '6-Digit Pairing Code',
                    hintText: 'e.g. 482910',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: pairing
                  ? null
                  : () async {
                      final port = int.tryParse(portCtrl.text.trim()) ?? 0;
                      final code = codeCtrl.text.trim();
                      if (port <= 0 || code.length < 6) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter valid 5-digit Port and 6-digit Code')),
                        );
                        return;
                      }
                      setS(() => pairing = true);
                      final res = await CallBridge.instance.pairWirelessAdb(port: port, code: code);
                      setS(() => pairing = false);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res['message']?.toString() ?? 'Done'),
                          backgroundColor: res['success'] == true ? Colors.green.shade700 : Colors.red.shade700,
                        ),
                      );
                      if (res['success'] == true && ctx.mounted) {
                        Navigator.pop(ctx);
                        _checkNativeSetup();
                      }
                    },
              child: Text(pairing ? 'Pairing...' : 'Pair & Activate'),
            ),
          ],
        ),
      ),
    );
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

  Future<void> _callLead(Map<String, dynamic> lead) async {
    final perms = await [
      Permission.phone,
      Permission.microphone,
      Permission.notification,
      Permission.storage,
      Permission.audio,
    ].request();

    if (!perms[Permission.phone]!.isGranted || !perms[Permission.microphone]!.isGranted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone & Microphone permissions are required to call & record.')),
      );
      return;
    }

    // Automatically uses:
    // 1) Native System Dialer Auto-Tap Record + 2-Way OEM Folder Sync (Vivo/iQOO/Samsung/Redmi/ODialer)
    // 2) Automatic VOICE_RECOGNITION + 3.5x Boost backup on phones without built-in Call Record
    await CallBridge.instance.startDirectCallAndRecord(
      leadId: lead['id'] as int,
      leadName: (lead['name'] as String?) ?? '',
      phone: (lead['phone'] as String?) ?? '',
      audioMode: 'raw_boost',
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

  Widget _buildMyLeadsTab() {
    return Column(
      children: [
        if (_adbPaired)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
            child: Row(
              children: [
                Icon(
                  _adbConnected ? Icons.hd : Icons.wifi_tethering,
                  size: 16,
                  color: _adbConnected ? Colors.green.shade700 : Colors.orange.shade800,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _adbConnected
                        ? 'HD 2-Way VOICE_CALL Active (Standalone Wireless ADB)'
                        : 'Wireless ADB Paired — turn ON Wireless Debugging for HD 2-Way',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _adbConnected ? Colors.green.shade800 : Colors.orange.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (!_accessibilityOn || !_overlayOn || !_storageOn || (_adbSupported && !_adbPaired))
          Card(
            color: const Color(0xFFFFFBEB),
            margin: const EdgeInsets.all(10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('One-Time Android Setup (Auto 2-Way Call Recording & Auto-Return)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (_adbSupported && !_adbPaired)
                        ActionChip(
                          avatar: const Icon(Icons.hd, size: 16, color: Color(0xFF1E3A8A)),
                          label: const Text('Enable HD 2-Way (Wireless ADB)'),
                          onPressed: _showWirelessAdbPairDialog,
                        ),
                      if (!_accessibilityOn)
                        ActionChip(
                          avatar: const Icon(Icons.accessibility_new, size: 16),
                          label: const Text('Enable Call Recorder Accessibility'),
                          onPressed: () async {
                            await CallBridge.instance.openAccessibilitySettings();
                            await Future.delayed(const Duration(seconds: 1));
                            _checkNativeSetup();
                          },
                        ),
                      if (!_overlayOn)
                        ActionChip(
                          avatar: const Icon(Icons.layers, size: 16),
                          label: const Text('Allow Auto-Return Overlay'),
                          onPressed: () async {
                            await CallBridge.instance.requestOverlayPermission();
                            await Future.delayed(const Duration(seconds: 1));
                            _checkNativeSetup();
                          },
                        ),
                      if (!_storageOn)
                        ActionChip(
                          avatar: const Icon(Icons.folder_open, size: 16),
                          label: const Text('Allow 2-Way Call Folder Sync'),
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
                                style: FilledButton.styleFrom(backgroundColor: Colors.green.shade700),
                                icon: const Icon(Icons.call, size: 18),
                                label: const Text('Call Now'),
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
