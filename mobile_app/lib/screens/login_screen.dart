import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'admin_home_screen.dart';
import 'sales_home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String _selectedRole = 'admin';
  final _emailCtrl = TextEditingController(text: 'admin@salescrm.com');
  final _passCtrl = TextEditingController(text: 'admin123');
  final _urlCtrl = TextEditingController(text: ApiService.instance.baseUrl);
  bool _loading = false;
  bool _obscurePassword = true;

  void _selectRole(String role) {
    setState(() {
      _selectedRole = role;
      if (role == 'admin') {
        _emailCtrl.text = 'admin@salescrm.com';
        _passCtrl.text = 'admin123';
      } else {
        _emailCtrl.text = 'sales1@salescrm.com';
        _passCtrl.text = 'sales123';
      }
    });
  }

  Future<void> _showServerDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Server URL', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: _urlCtrl,
          decoration: InputDecoration(
            hintText: 'http://3.109.200.133:8000',
            filled: true,
            fillColor: const Color(0xFFF4F6F8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
            onPressed: () async {
              await ApiService.instance.setBaseUrl(_urlCtrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _doLogin() async {
    setState(() => _loading = true);
    try {
      await ApiService.instance.setBaseUrl(_urlCtrl.text);
      final user = await ApiService.instance.login(_emailCtrl.text.trim(), _passCtrl.text.trim());
      if (!mounted) return;

      final actualRole = (user['role'] as String?) ?? 'sales';
      if (actualRole != _selectedRole) {
        await ApiService.instance.logout();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'This is a ${actualRole.toUpperCase()} account. Switch to ${actualRole == 'admin' ? 'Admin' : 'Sales'} at the top.',
            ),
            backgroundColor: const Color(0xFF0F172A),
          ),
        );
        return;
      }

      final dest = actualRole == 'admin' ? const AdminHomeScreen() : const SalesHomeScreen();
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => dest));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Login failed: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _selectedRole == 'admin';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Ultra-clean Top Header: Brand + Discreet Settings Icon
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 14, 6),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.graphic_eq_rounded, size: 19, color: Colors.white),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'CallPulse',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _showServerDialog,
                    tooltip: 'Server Settings',
                    icon: Icon(Icons.settings_outlined, size: 20, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),

            // Clean Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Bold Minimalist Title
                      Text(
                        isAdmin ? 'Admin sign in' : 'Sales sign in',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isAdmin
                            ? 'Manage leads, team assignments & call insights'
                            : 'Call your assigned leads & log follow-ups',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Sleek Segmented Role Switcher
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _MinimalRoleTab(
                                label: 'Admin',
                                selected: isAdmin,
                                onTap: () => _selectRole('admin'),
                              ),
                            ),
                            Expanded(
                              child: _MinimalRoleTab(
                                label: 'Sales',
                                selected: !isAdmin,
                                onTap: () => _selectRole('sales'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Email Label + Borderless Soft Input
                      const Text(
                        'Email',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        style: const TextStyle(fontSize: 15, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          hintText: 'name@company.com',
                          hintStyle: TextStyle(color: Colors.grey.shade400),
                          filled: true,
                          fillColor: const Color(0xFFF4F6F8),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: Color(0xFF0F172A), width: 1.5),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Password Label + Borderless Soft Input
                      const Text(
                        'Password',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _loading ? null : _doLogin(),
                        style: const TextStyle(fontSize: 15, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          hintText: 'Enter password',
                          hintStyle: TextStyle(color: Colors.grey.shade400),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              size: 20,
                              color: Colors.grey.shade500,
                            ),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF4F6F8),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: Color(0xFF0F172A), width: 1.5),
                          ),
                        ),
                      ),

                      if (!isAdmin) ...[
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('Demo: ', style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
                            GestureDetector(
                              onTap: () {
                                _emailCtrl.text = 'sales1@salescrm.com';
                                _passCtrl.text = 'sales123';
                              },
                              child: const Text(
                                'Sales 1',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text('·', style: TextStyle(color: Colors.grey.shade400)),
                            ),
                            GestureDetector(
                              onTap: () {
                                _emailCtrl.text = 'sales2@salescrm.com';
                                _passCtrl.text = 'sales123';
                              },
                              child: const Text(
                                'Sales 2',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                              ),
                            ),
                          ],
                        ),
                      ],

                      const SizedBox(height: 32),

                      // Sleek Full-Width Primary Button
                      SizedBox(
                        height: 54,
                        child: FilledButton(
                          onPressed: _loading ? null : _doLogin,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0F172A),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                          child: _loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Text(
                                  'Continue',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.2),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MinimalRoleTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MinimalRoleTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF0F172A) : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}
