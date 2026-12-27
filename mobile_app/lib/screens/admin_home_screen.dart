import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/call_audio_card.dart';
import '../widgets/admin_overview.dart';
import '../widgets/manual_lead_form.dart';
import 'login_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _tab = 0;
  bool _loading = true;
  String _leadQuery = '';
  String _leadFilter = 'All';
  String _teamQuery = '';
  String _callQuery = '';
  String _callFilter = 'All';
  Map<String, dynamic> _stats = {};
  List<dynamic> _leads = [];
  List<dynamic> _salesTeam = [];
  List<dynamic> _calls = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.instance.getAdminDashboard(),
        ApiService.instance.getAdminLeads(),
        ApiService.instance.getSalesTeam(),
        ApiService.instance.getCallHistory(),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0] as Map<String, dynamic>;
        _leads = results[1] as List<dynamic>;
        _salesTeam = results[2] as List<dynamic>;
        _calls = results[3] as List<dynamic>;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _autoAssign() async {
    try {
      final res = await ApiService.instance.assignLeadsAuto();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Auto-assigned ${res['assigned_count']} leads evenly across sales team!'),
          backgroundColor: Colors.green,
        ),
      );
      _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _uploadExcel() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'csv'],
    );
    if (picked == null || picked.files.single.path == null) return;

    final autoAssign = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excel Upload Options'),
        content: const Text('Automatically distribute uploaded leads evenly to your sales team?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Upload Only')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Upload & Auto-Assign')),
        ],
      ),
    );
    if (autoAssign == null) return;

    try {
      final res = await ApiService.instance.uploadLeadsExcel(
        File(picked.files.single.path!),
        autoAssign: autoAssign,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added ${res['added']} leads (skipped ${res['skipped']} duplicates/empty)'),
          backgroundColor: Colors.green,
        ),
      );
      _loadAll();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
    }
  }

  Future<void> _showAddLeadDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final companyCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    int? selectedSalesId;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => ManualLeadForm(
          name: nameCtrl,
          phone: phoneCtrl,
          email: emailCtrl,
          company: companyCtrl,
          details: detailsCtrl,
          salesTeam: _salesTeam,
          selectedSalesId: selectedSalesId,
          onChanged: (v) => setS(() => selectedSalesId = v),
          onSave: () async {
            if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) return;
            await ApiService.instance.addLeadManual(
              name: nameCtrl.text,
              phone: phoneCtrl.text,
              email: emailCtrl.text,
              company: companyCtrl.text,
              details: detailsCtrl.text,
              assignedTo: selectedSalesId,
            );
            if (ctx.mounted) Navigator.pop(ctx);
            _loadAll();
          },
        ),
      ),
    );
  }

  Future<void> _showAssignLeadDialog(Map<String, dynamic> lead) async {
    int? chosen = lead['assigned_to'] as int?;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Assign "${lead['name']}"'),
          content: DropdownButtonFormField<int?>(
            value: chosen,
            items: _salesTeam
                .map(
                  (s) => DropdownMenuItem<int?>(
                    value: s['id'] as int,
                    child: Text('${s['name']} (${s['assigned_leads']} leads)'),
                  ),
                )
                .toList(),
            onChanged: (v) => setS(() => chosen = v),
            decoration: const InputDecoration(labelText: 'Select Sales Member'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (chosen == null) return;
                await ApiService.instance.assignLeadsManual([lead['id'] as int], chosen!);
                if (ctx.mounted) Navigator.pop(ctx);
                _loadAll();
              },
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddSalesDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController(text: 'sales123');
    bool obscure = true;
    bool saving = false;

    const border = Color(0xFFE2E8F0);
    const primary = Color(0xFF2B5BB5);

    InputDecoration field(String hint, IconData icon, {Widget? suffix}) {
      return InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 14, color: AdminOverview.muted),
        prefixIcon: Icon(icon, size: 19, color: AdminOverview.muted),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      );
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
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
                // Drag Handle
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

                // Header Row
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'New Sales Member',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AdminOverview.ink,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Create login credentials for a sales rep',
                            style: TextStyle(fontSize: 12.5, color: AdminOverview.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, size: 20, color: AdminOverview.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                const Text('Full Name *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AdminOverview.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: nameCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: field('e.g. Karthik (Sales)', Icons.person_outline_rounded),
                ),
                const SizedBox(height: 14),

                const Text('Email Address *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AdminOverview.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: field('e.g. karthik@salescrm.com', Icons.mail_outline_rounded),
                ),
                const SizedBox(height: 14),

                const Text('Phone Number', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AdminOverview.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: field('10-digit mobile number', Icons.phone_outlined),
                ),
                const SizedBox(height: 14),

                const Text('Password *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AdminOverview.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: passCtrl,
                  obscureText: obscure,
                  textInputAction: TextInputAction.done,
                  decoration: field(
                    'Initial password',
                    Icons.lock_outline_rounded,
                    suffix: IconButton(
                      icon: Icon(
                        obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 19,
                        color: AdminOverview.muted,
                      ),
                      onPressed: () => setS(() => obscure = !obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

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
                              if (nameCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Name and Email are required')),
                                );
                                return;
                              }
                              setS(() => saving = true);
                              try {
                                await ApiService.instance.addSalesMember(
                                  name: nameCtrl.text,
                                  email: emailCtrl.text,
                                  phone: phoneCtrl.text,
                                  password: passCtrl.text,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                _loadAll();
                              } catch (e) {
                                setS(() => saving = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Failed: $e')),
                                  );
                                }
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: primary,
                        minimumSize: const Size(124, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Text('Add Member', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _loadAll),
          IconButton(
            tooltip: 'Sign out',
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
                _buildOverviewTab(),
                _buildLeadsTab(),
                _buildSalesTeamTab(),
                _buildCallsTab(),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Overview'),
          NavigationDestination(icon: Icon(Icons.contacts_outlined), label: 'Leads'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Sales Team'),
          NavigationDestination(icon: Icon(Icons.headset_mic_outlined), label: 'Recordings'),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() => AdminOverview(
        stats: _stats,
        salesTeam: _salesTeam,
        recentCalls: _calls,
        onRefresh: _loadAll,
        onAssign: _autoAssign,
        onUpload: _uploadExcel,
        onAdd: _showAddLeadDialog,
      );

  Widget _buildLeadsTab() {
    const border = Color(0xFFE2E8F0);
    const primary = Color(0xFF2B5BB5);
    const tint = Color(0xFFEFF6FF);

    Color statusColor(String s) {
      switch (s) {
        case 'Converted':
          return const Color(0xFF16A34A);
        case 'Not Interested':
          return const Color(0xFFDC2626);
        case 'Follow-Up':
        case 'In Progress':
          return primary;
        default:
          return const Color(0xFFD97706);
      }
    }

    final filtered = _leads.where((item) {
      final l = item as Map<String, dynamic>;
      final name = (l['name'] ?? '').toString().toLowerCase();
      final phone = (l['phone'] ?? '').toString().toLowerCase();
      final status = (l['status'] ?? 'New').toString();
      final unassigned = l['assigned_to'] == null;

      final matchesQuery = _leadQuery.isEmpty ||
          name.contains(_leadQuery) ||
          phone.contains(_leadQuery);
      if (!matchesQuery) return false;

      if (_leadFilter == 'All') return true;
      if (_leadFilter == 'Unassigned') return unassigned;
      return status == _leadFilter;
    }).toList();

    return Container(
      color: AdminOverview.background,
      child: Column(
        children: [
          // Top Search + Quick Action Icons
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _leadQuery = v.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search leads or phone...',
                      hintStyle: const TextStyle(fontSize: 13.5, color: AdminOverview.muted),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AdminOverview.muted),
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: primary, width: 1.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Import Excel / CSV',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _uploadExcel,
                    child: Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: border),
                      ),
                      child: const Icon(Icons.upload_file_outlined, size: 20, color: primary),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Add Lead',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _showAddLeadDialog,
                    child: Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.add, size: 22, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filter Chips Row
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: ['All', 'Converted', 'Follow-Up', 'Unassigned'].map((f) {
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
                      color: active ? primary : AdminOverview.muted,
                    ),
                    selectedColor: tint,
                    backgroundColor: Colors.white,
                    side: BorderSide(color: active ? const Color(0xFFBFDBFE) : border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    visualDensity: VisualDensity.compact,
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 10),

          // Clean Compact Lead List
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('No matching leads.', style: TextStyle(color: AdminOverview.muted)),
                  )
                : RefreshIndicator(
                    color: primary,
                    onRefresh: _loadAll,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final l = filtered[i] as Map<String, dynamic>;
                        final name = (l['name'] ?? '').toString();
                        final phone = (l['phone'] ?? '').toString();
                        final status = (l['status'] ?? 'New').toString();
                        final assignee = l['assigned_to_name']?.toString() ?? 'Unassigned';
                        final details = (l['details'] ?? '').toString().trim();
                        final accent = statusColor(status);

                        return Material(
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _showAssignLeadDialog(l),
                            child: IntrinsicHeight(
                              child: Row(
                                children: [
                                  Container(width: 4, color: accent),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: AdminOverview.ink,
                                                  ),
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
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '$phone  •  $assignee',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AdminOverview.muted,
                                            ),
                                          ),
                                          if (details.isNotEmpty) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              details,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade500,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: Icon(
                                      Icons.swap_horiz_rounded,
                                      size: 20,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSalesTeamTab() {
    const border = Color(0xFFE2E8F0);
    const primary = Color(0xFF2B5BB5);

    final filtered = _salesTeam.where((item) {
      final s = item as Map<String, dynamic>;
      final name = (s['name'] ?? '').toString().toLowerCase();
      final email = (s['email'] ?? '').toString().toLowerCase();
      final phone = (s['phone'] ?? '').toString().toLowerCase();
      return _teamQuery.isEmpty ||
          name.contains(_teamQuery) ||
          email.contains(_teamQuery) ||
          phone.contains(_teamQuery);
    }).toList();

    return Container(
      color: AdminOverview.background,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _teamQuery = v.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search sales team...',
                      hintStyle: const TextStyle(fontSize: 13.5, color: AdminOverview.muted),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AdminOverview.muted),
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: primary, width: 1.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Add Sales Member',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _showAddSalesDialog,
                    child: Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.person_add_outlined, size: 20, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('No sales team members found.', style: TextStyle(color: AdminOverview.muted)),
                  )
                : RefreshIndicator(
                    color: primary,
                    onRefresh: _loadAll,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final s = filtered[i] as Map<String, dynamic>;
                        final name = (s['name'] ?? '').toString();
                        final email = (s['email'] ?? '').toString();
                        final phone = (s['phone'] ?? '').toString();
                        final assigned = s['assigned_leads'] ?? 0;
                        final converted = s['converted_leads'] ?? 0;

                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: IntrinsicHeight(
                            child: Row(
                              children: [
                                Container(width: 4, color: primary),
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
                                                  color: AdminOverview.ink,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                phone.isNotEmpty ? '$email  •  $phone' : email,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: AdminOverview.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '$assigned leads',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: AdminOverview.ink,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '$converted converted',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF16A34A),
                                              ),
                                            ),
                                          ],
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
      ),
    );
  }

  Widget _buildCallsTab() {
    const border = Color(0xFFE2E8F0);
    const primary = Color(0xFF2B5BB5);
    const tint = Color(0xFFEFF6FF);

    final filtered = _calls.where((item) {
      final c = item as Map<String, dynamic>;
      final lead = (c['lead_name'] ?? '').toString().toLowerCase();
      final rep = (c['sales_user_name'] ?? '').toString().toLowerCase();
      final phone = (c['phone_number'] ?? '').toString().toLowerCase();
      final status = (c['lead_status_after'] ?? 'Follow-Up').toString();

      final matchesQuery = _callQuery.isEmpty ||
          lead.contains(_callQuery) ||
          rep.contains(_callQuery) ||
          phone.contains(_callQuery);
      if (!matchesQuery) return false;

      if (_callFilter == 'All') return true;
      return status == _callFilter;
    }).toList();

    return Container(
      color: AdminOverview.background,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => _callQuery = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search recordings by lead, rep or phone...',
                hintStyle: const TextStyle(fontSize: 13.5, color: AdminOverview.muted),
                prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AdminOverview.muted),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: primary, width: 1.4),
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
                      color: active ? primary : AdminOverview.muted,
                    ),
                    selectedColor: tint,
                    backgroundColor: Colors.white,
                    side: BorderSide(color: active ? const Color(0xFFBFDBFE) : border),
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
                ? const Center(
                    child: Text('No call recordings found.', style: TextStyle(color: AdminOverview.muted)),
                  )
                : RefreshIndicator(
                    color: primary,
                    onRefresh: _loadAll,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final c = filtered[i] as Map<String, dynamic>;
                        return CallAudioCard(call: c, showSalesRep: true);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
