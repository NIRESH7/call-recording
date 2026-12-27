import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/api_service.dart';
import '../services/call_bridge.dart';
import '../widgets/call_audio_card.dart';
import '../widgets/floating_curved_nav.dart';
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

  String _leadQuery = '';
  String _leadFilter = 'All';
  String _callQuery = '';
  String _callFilter = 'All';

  List<dynamic> _leads = [];
  List<dynamic> _calls = [];

  StreamSubscription<CompletedCallEvent>? _callSub;

  static const _bg = Color(0xFFF6F8FB);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _primary = Color(0xFF2B5BB5);
  static const _tint = Color(0xFFEFF6FF);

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

    InputDecoration boxDeco(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13.5, color: _muted),
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _primary, width: 1.5),
          ),
        );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _tint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.hd_outlined, size: 20, color: _primary),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'HD 2-Way Call Setup',
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink),
                            ),
                            Text(
                              'One-time Wireless Debugging pairing',
                              style: TextStyle(fontSize: 12, color: _muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, size: 20, color: _muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Compact 3-Step Guide Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _border),
                    ),
                    child: const Text(
                      '1. Tap "Open Developer Options" & turn ON Wireless Debugging.\n'
                      '2. Open "Pair device with pairing code" in Split-Screen.\n'
                      '3. Enter the 5-digit Port and 6-digit Code below.',
                      style: TextStyle(fontSize: 12.5, color: _muted, height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 12),

                  SizedBox(
                    height: 42,
                    child: OutlinedButton.icon(
                      onPressed: () => CallBridge.instance.openDeveloperOptions(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _primary,
                        backgroundColor: _tint,
                        side: const BorderSide(color: Color(0xFFDBEAFE)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.developer_mode_rounded, size: 18),
                      label: const Text('Open Developer Options', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Side-by-side Port + Code (super clean & fits Split-Screen!)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Port (5 digits)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _ink)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: portCtrl,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              decoration: boxDeco('e.g. 37415'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Pairing Code (6 digits)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _ink)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: codeCtrl,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              decoration: boxDeco('e.g. 482910'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: pairing ? null : () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _primary,
                          minimumSize: const Size(134, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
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
                        child: pairing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text('Pair & Activate', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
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
    bool saving = false;
    const statuses = ['Converted', 'Follow-Up', 'In Progress', 'Not Interested'];

    InputDecoration boxDeco(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 13.5, color: _muted),
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: _primary, width: 1.5),
          ),
        );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Update Call — ${call['lead_name'] ?? 'Lead'}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${call['phone_number'] ?? ''}',
                              style: const TextStyle(fontSize: 12.5, color: _muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, size: 20, color: _muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Lead Status', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _ink)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: statuses.map((s) {
                      final active = status == s;
                      final col = _statusColor(s);
                      return ChoiceChip(
                        label: Text(s),
                        selected: active,
                        showCheckmark: false,
                        onSelected: (_) => setS(() => status = s),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active ? col : _muted,
                        ),
                        selectedColor: col.withValues(alpha: 0.12),
                        backgroundColor: const Color(0xFFF8FAFC),
                        side: BorderSide(color: active ? col.withValues(alpha: 0.4) : _border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        visualDensity: VisualDensity.compact,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text('Notes', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _ink)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: boxDeco('What did the customer discuss?'),
                  ),
                  const SizedBox(height: 14),
                  const Text('Remarks', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _ink)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: remarksCtrl,
                    maxLines: 2,
                    decoration: boxDeco('Next follow-up or remarks'),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: saving
                            ? null
                            : () async {
                                setS(() => saving = true);
                                try {
                                  await ApiService.instance.updateCallLog(
                                    callId: call['id'] as int,
                                    notes: notesCtrl.text,
                                    remarks: remarksCtrl.text,
                                    leadStatusAfter: status,
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  _loadAll();
                                } catch (e) {
                                  setS(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Update failed: $e')),
                                    );
                                  }
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: _primary,
                          minimumSize: const Size(104, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text('Save', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'Converted':
        return const Color(0xFF16A34A);
      case 'Not Interested':
        return const Color(0xFFDC2626);
      case 'Follow-Up':
      case 'In Progress':
        return _primary;
      default:
        return const Color(0xFFD97706);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userName = ApiService.instance.currentUser?['name'] ?? 'Sales';
    return Scaffold(
      backgroundColor: _bg,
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
      bottomNavigationBar: FloatingCurvedNav(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          FloatingNavItem(
            label: 'My Leads',
            icon: Icons.assignment_ind_outlined,
            activeIcon: Icons.assignment_ind_rounded,
          ),
          FloatingNavItem(
            label: 'Call History',
            icon: Icons.history_outlined,
            activeIcon: Icons.history_rounded,
          ),
        ],
      ),
    );
  }

  int get _pendingSetupCount {
    int c = 0;
    if (_adbSupported && !_adbPaired) c++;
    if (!_accessibilityOn) c++;
    if (!_overlayOn) c++;
    if (!_storageOn) c++;
    return c;
  }

  Future<void> _showSetupBottomSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Call Recording Setup',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _ink),
            ),
            const SizedBox(height: 4),
            const Text(
              'Enable these once for automatic 2-way recording & auto-return',
              style: TextStyle(fontSize: 12.5, color: _muted),
            ),
            const SizedBox(height: 16),
            if (_adbSupported)
              _SetupRow(
                icon: Icons.hd_outlined,
                title: 'HD 2-Way (Wireless ADB)',
                subtitle: 'True 2-way VOICE_CALL on Android 11+',
                done: _adbPaired,
                onTap: () async {
                  Navigator.pop(ctx);
                  await _showWirelessAdbPairDialog();
                },
              ),
            _SetupRow(
              icon: Icons.accessibility_new_rounded,
              title: 'Call Recorder Accessibility',
              subtitle: 'Auto-start recording & return to app',
              done: _accessibilityOn,
              onTap: () async {
                Navigator.pop(ctx);
                await CallBridge.instance.openAccessibilitySettings();
                await Future.delayed(const Duration(seconds: 1));
                _checkNativeSetup();
              },
            ),
            _SetupRow(
              icon: Icons.layers_outlined,
              title: 'Auto-Return Overlay',
              subtitle: 'Opens Post-Call screen after hangup',
              done: _overlayOn,
              onTap: () async {
                Navigator.pop(ctx);
                await CallBridge.instance.requestOverlayPermission();
                await Future.delayed(const Duration(seconds: 1));
                _checkNativeSetup();
              },
            ),
            _SetupRow(
              icon: Icons.folder_open_outlined,
              title: '2-Way Folder Sync',
              subtitle: 'Reads built-in dialer recordings',
              done: _storageOn,
              onTap: () async {
                Navigator.pop(ctx);
                await CallBridge.instance.requestStoragePermission();
                await Future.delayed(const Duration(seconds: 1));
                _checkNativeSetup();
              },
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildSetupBanner() {
    final pending = _pendingSetupCount;
    if (pending == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: _border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _showSetupBottomSheet,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, size: 18, color: Color(0xFFD97706)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Call Setup ($pending pending)',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: _ink),
                  ),
                ),
                const Text(
                  'Configure',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _primary),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, size: 18, color: _primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMyLeadsTab() {
    final filtered = _leads.where((item) {
      final l = item as Map<String, dynamic>;
      final name = (l['name'] ?? '').toString().toLowerCase();
      final phone = (l['phone'] ?? '').toString().toLowerCase();
      final status = (l['status'] ?? 'New').toString();

      final matchesQuery = _leadQuery.isEmpty ||
          name.contains(_leadQuery) ||
          phone.contains(_leadQuery);
      if (!matchesQuery) return false;

      if (_leadFilter == 'All') return true;
      return status == _leadFilter;
    }).toList();

    return Column(
      children: [
        if (_adbPaired)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                Icon(
                  _adbConnected ? Icons.hd : Icons.wifi_tethering,
                  size: 16,
                  color: _adbConnected ? const Color(0xFF16A34A) : Colors.orange.shade800,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _adbConnected
                        ? 'HD 2-Way VOICE_CALL Active'
                        : 'Wireless ADB Paired — turn ON Wireless Debugging',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _adbConnected ? const Color(0xFF15803D) : Colors.orange.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),

        _buildSetupBanner(),

        // Search Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: TextField(
            onChanged: (v) => setState(() => _leadQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search my leads or phone...',
              hintStyle: const TextStyle(fontSize: 13.5, color: _muted),
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: _muted),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _primary, width: 1.4),
              ),
            ),
          ),
        ),

        // Status Filter Chips
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: ['All', 'Follow-Up', 'Converted', 'New'].map((f) {
              final active = _leadFilter == f;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f),
                  selected: active,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _leadFilter = f),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? _primary : _muted,
                  ),
                  selectedColor: _tint,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: active ? const Color(0xFFBFDBFE) : _border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  visualDensity: VisualDensity.compact,
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 10),

        // Clean Left-Accent Lead Cards
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('No leads found.', style: TextStyle(color: _muted)))
              : RefreshIndicator(
                  color: _primary,
                  onRefresh: _loadAll,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final l = filtered[i] as Map<String, dynamic>;
                      final name = (l['name'] ?? '').toString();
                      final phone = (l['phone'] ?? '').toString();
                      final company = (l['company'] ?? '').toString().trim();
                      final details = (l['details'] ?? '').toString().trim();
                      final status = (l['status'] ?? 'New').toString();
                      final callCount = l['call_count'] ?? 0;
                      final accent = _statusColor(status);

                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              Container(width: 4, color: accent),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: _ink,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              company.isNotEmpty ? '$phone  •  $company' : phone,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 12.5, color: _muted),
                                            ),
                                            if (details.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                details,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                                              ),
                                            ],
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Text(
                                                  status,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: accent,
                                                  ),
                                                ),
                                                Text(
                                                  '  •  $callCount calls',
                                                  style: const TextStyle(fontSize: 12, color: _muted),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      TextButton.icon(
                                        onPressed: () => _callLead(l),
                                        style: TextButton.styleFrom(
                                          backgroundColor: const Color(0xFFDCFCE7),
                                          foregroundColor: const Color(0xFF15803D),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        icon: const Icon(Icons.call_rounded, size: 15),
                                        label: const Text('Call', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                      ),
                                    ],
                                  ),
                                ),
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
    final filtered = _calls.where((item) {
      final c = item as Map<String, dynamic>;
      final lead = (c['lead_name'] ?? '').toString().toLowerCase();
      final phone = (c['phone_number'] ?? '').toString().toLowerCase();
      final status = (c['lead_status_after'] ?? 'Follow-Up').toString();

      final matchesQuery = _callQuery.isEmpty ||
          lead.contains(_callQuery) ||
          phone.contains(_callQuery);
      if (!matchesQuery) return false;

      if (_callFilter == 'All') return true;
      return status == _callFilter;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: TextField(
            onChanged: (v) => setState(() => _callQuery = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search call history by lead or phone...',
              hintStyle: const TextStyle(fontSize: 13.5, color: _muted),
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: _muted),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: _primary, width: 1.4),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: ['All', 'Converted', 'Follow-Up', 'Not Interested'].map((f) {
              final active = _callFilter == f;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f),
                  selected: active,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _callFilter = f),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? _primary : _muted,
                  ),
                  selectedColor: _tint,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: active ? const Color(0xFFBFDBFE) : _border),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  visualDensity: VisualDensity.compact,
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('No calls found.', style: TextStyle(color: _muted)))
              : RefreshIndicator(
                  color: _primary,
                  onRefresh: _loadAll,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final c = filtered[i] as Map<String, dynamic>;
                      return CallAudioCard(
                        call: c,
                        showSalesRep: false,
                        onEdit: () => _editCallDialog(c),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _SetupRow extends StatelessWidget {
  const _SetupRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.done,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: done ? const Color(0xFF16A34A) : const Color(0xFF2B5BB5)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            done
                ? const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 22)
                : TextButton(
                    onPressed: onTap,
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFEFF6FF),
                      foregroundColor: const Color(0xFF2B5BB5),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Enable', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
          ],
        ),
      ),
    );
  }
}
