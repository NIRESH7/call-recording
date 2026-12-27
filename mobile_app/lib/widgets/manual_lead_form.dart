import 'package:flutter/material.dart';
import 'admin_overview.dart';

class ManualLeadForm extends StatelessWidget {
  const ManualLeadForm({
    super.key,
    required this.name,
    required this.phone,
    required this.email,
    required this.company,
    required this.details,
    required this.salesTeam,
    required this.selectedSalesId,
    required this.onChanged,
    required this.onSave,
  });

  final TextEditingController name, phone, email, company, details;
  final List<dynamic> salesTeam;
  final int? selectedSalesId;
  final ValueChanged<int?> onChanged;
  final VoidCallback onSave;

  InputDecoration _field(String label, IconData icon) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: Color(0xFFD6DEEA)),
    );
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AdminOverview.muted, fontSize: 15),
      prefixIcon: Icon(icon, size: 21),
      filled: true,
      fillColor: Colors.white,
      enabledBorder: border,
      border: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: AdminOverview.blue, width: 1.7),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const space = SizedBox(height: 16);
    const heading = TextStyle(
      color: AdminOverview.ink,
      fontWeight: FontWeight.w700,
      fontSize: 18,
      letterSpacing: -.4,
    );
    return Dialog.fullscreen(
      child: Scaffold(
        backgroundColor: AdminOverview.background,
        appBar: AppBar(
          backgroundColor: AdminOverview.background,
          foregroundColor: AdminOverview.ink,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: 'Cancel',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
          title: const Text(
            'Add lead',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFDBEAFE)),
                              ),
                              child: const Icon(
                                Icons.contact_phone_outlined,
                                color: Color(0xFF2B5BB5),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Contact details', style: heading),
                                  Text(
                                    'Fields marked * are required',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AdminOverview.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: name,
                          textInputAction: TextInputAction.next,
                          decoration: _field(
                            'Full name *',
                            Icons.person_outline_rounded,
                          ),
                        ),
                        space,
                        TextField(
                          controller: phone,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: _field(
                            'Phone number *',
                            Icons.phone_outlined,
                          ),
                        ),
                        space,
                        TextField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: _field(
                            'Email address',
                            Icons.alternate_email_rounded,
                          ),
                        ),
                        space,
                        TextField(
                          controller: company,
                          textInputAction: TextInputAction.next,
                          decoration: _field(
                            'Company',
                            Icons.business_outlined,
                          ),
                        ),
                        space,
                        TextField(
                          controller: details,
                          minLines: 2,
                          maxLines: 4,
                          decoration: _field(
                            'Notes',
                            Icons.notes_rounded,
                          ).copyWith(alignLabelWithHint: true),
                        ),
                        const SizedBox(height: 24),
                        const Text('Lead owner', style: heading),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int?>(
                          isExpanded: true,
                          initialValue: selectedSalesId,
                          icon: const Icon(Icons.expand_more_rounded),
                          decoration: _field(
                            'Sales team member',
                            Icons.groups_outlined,
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Unassigned'),
                            ),
                            ...salesTeam.map(
                              (s) => DropdownMenuItem<int?>(
                                value: s['id'] as int,
                                child: Text(
                                  '${s['name']} (${s['assigned_leads']} leads)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: onChanged,
                        ),
                        if (selectedSalesId == null)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'You can auto-assign this lead later.',
                              style: TextStyle(
                                color: AdminOverview.muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: onSave,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2B5BB5),
                            minimumSize: const Size(124, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Save lead',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
