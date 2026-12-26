import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/call_audio_card.dart';
import 'login_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _tab = 0;
  bool _loading = true;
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
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Lead Manually'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Lead Name *')),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Contact Phone *'),
                ),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                TextField(controller: companyCtrl, decoration: const InputDecoration(labelText: 'Company')),
                TextField(controller: detailsCtrl, decoration: const InputDecoration(labelText: 'Details / Info')),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  value: selectedSalesId,
                  decoration: const InputDecoration(labelText: 'Assign to Sales Member (optional)'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Unassigned (Auto-assign later)')),
                    ..._salesTeam.map(
                      (s) => DropdownMenuItem<int?>(
                        value: s['id'] as int,
                        child: Text('${s['name']} (${s['assigned_leads']} leads)'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setS(() => selectedSalesId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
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
              child: const Text('Save Lead'),
            ),
          ],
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

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Sales Team Member'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *')),
              TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email *')),
              TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
              TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password *')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty) return;
              await ApiService.instance.addSalesMember(
                name: nameCtrl.text,
                email: emailCtrl.text,
                phone: phoneCtrl.text,
                password: passCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx);
              _loadAll();
            },
            child: const Text('Add Member'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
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

  Widget _buildOverviewTab() {
    Widget kpi(String label, dynamic val, Color color) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                  const SizedBox(height: 6),
                  Text('${val ?? 0}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: color)),
                ],
              ),
            ),
          ),
        );

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              kpi('Total Leads', _stats['total_leads'], const Color(0xFF1E3A8A)),
              kpi('Unassigned', _stats['unassigned_leads'], Colors.orange.shade800),
            ],
          ),
          Row(
            children: [
              kpi('Converted', _stats['converted_leads'], Colors.green.shade700),
              kpi('Calls Recorded', _stats['total_calls'], Colors.purple.shade700),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _autoAssign,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A8A),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(Icons.auto_fix_high),
            label: const Text('Auto-Assign Unassigned Leads (Average Balance)'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploadExcel,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Upload Excel/CSV'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showAddLeadDialog,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add Lead Manually'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLeadsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _showAddLeadDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Lead'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _uploadExcel,
                  icon: const Icon(Icons.table_chart),
                  label: const Text('Bulk Excel'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _leads.length,
            itemBuilder: (_, i) {
              final l = _leads[i] as Map<String, dynamic>;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                child: ListTile(
                  title: Text('${l['name']} (${l['status']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    '${l['phone']}  •  Assigned: ${l['assigned_to_name'] ?? 'Unassigned'}\n${l['details'] ?? ''}',
                  ),
                  isThreeLine: true,
                  trailing: TextButton(
                    onPressed: () => _showAssignLeadDialog(l),
                    child: const Text('Assign'),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSalesTeamTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _showAddSalesDialog,
              icon: const Icon(Icons.person_add),
              label: const Text('Add Sales Team Member'),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _salesTeam.length,
            itemBuilder: (_, i) {
              final s = _salesTeam[i] as Map<String, dynamic>;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(s['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${s['email']}  •  ${s['phone']}'),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${s['assigned_leads']} leads', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('${s['converted_leads']} converted', style: const TextStyle(fontSize: 12, color: Colors.green)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCallsTab() {
    if (_calls.isEmpty) {
      return const Center(child: Text('No call recordings saved yet.'));
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.builder(
        padding: const EdgeInsets.all(10),
        itemCount: _calls.length,
        itemBuilder: (_, i) {
          final c = _calls[i] as Map<String, dynamic>;
          return CallAudioCard(call: c, showSalesRep: true);
        },
      ),
    );
  }
}
