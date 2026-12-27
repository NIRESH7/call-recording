import 'package:flutter/material.dart';

class AdminOverview extends StatelessWidget {
  const AdminOverview({
    super.key,
    required this.stats,
    this.salesTeam = const [],
    this.recentCalls = const [],
    required this.onRefresh,
    required this.onAssign,
    required this.onUpload,
    required this.onAdd,
  });

  final Map<String, dynamic> stats;
  final List<dynamic> salesTeam;
  final List<dynamic> recentCalls;
  final RefreshCallback onRefresh;
  final VoidCallback onAssign;
  final VoidCallback onUpload;
  final VoidCallback onAdd;

  static const background = Color(0xFFF6F8FB);
  static const ink = Color(0xFF0F172A);
  static const blue = Color(0xFF1E3A8A);
  static const muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);
  static const _tint = Color(0xFFEFF6FF);

  @override
  Widget build(BuildContext context) {
    final total = stats['total_leads'] ?? 0;
    final converted = stats['converted_leads'] ?? 0;
    final calls = stats['total_calls'] ?? 0;
    final unassigned = stats['unassigned_leads'] ?? 0;
    final salesCount = stats['total_sales_members'] ?? salesTeam.length;
    final count = num.tryParse('$total') ?? 0;
    final ratio = count > 0
        ? ((num.tryParse('$converted') ?? 0) / count).clamp(0.0, 1.0)
        : 0.0;
    final pct = count > 0 ? '${(ratio * 100).round()}%' : '0%';

    return Container(
      color: background,
      child: RefreshIndicator(
        color: blue,
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            // 1. Clean Conversion Summary Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: _cardDeco,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Conversion Rate',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: muted),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _tint,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$calls Calls',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: blue),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        pct,
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: ink,
                          letterSpacing: -1,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$converted of $total leads converted',
                        style: const TextStyle(fontSize: 13, color: muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      color: blue,
                      backgroundColor: const Color(0xFFE2E8F0),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 2. Crisp 2x2 Dashboard KPI Grid
            Row(
              children: [
                Expanded(
                  child: _DashboardTile(
                    label: 'Total Leads',
                    value: '$total',
                    icon: Icons.contacts_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DashboardTile(
                    label: 'Converted',
                    value: '$converted',
                    icon: Icons.check_circle_outline_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _DashboardTile(
                    label: 'Sales Team',
                    value: '$salesCount',
                    icon: Icons.groups_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DashboardTile(
                    label: 'Unassigned',
                    value: '$unassigned',
                    icon: Icons.person_outline_rounded,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // 3. Quick Actions
            const Text(
              'Quick Actions',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink),
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: onAdd,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2B5BB5),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.add, size: 19),
                      label: const Text('Add Lead', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: onUpload,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: ink,
                        side: const BorderSide(color: _border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.table_chart_outlined, size: 18, color: blue),
                      label: const Text('Bulk Excel', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Auto-Assign Row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: _cardDeco,
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _tint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.alt_route_rounded, size: 20, color: blue),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Auto-Assign ($unassigned pending)',
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ink),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Balance leads evenly across team',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onAssign,
                    style: TextButton.styleFrom(
                      backgroundColor: _tint,
                      foregroundColor: blue,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Assign', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static final _cardDeco = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: _border),
  );
}

class _DashboardTile extends StatelessWidget {
  const _DashboardTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: AdminOverview._cardDeco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 12.5, color: AdminOverview.muted)),
              Icon(icon, size: 18, color: AdminOverview.blue),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AdminOverview.ink,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}
