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
  String _selectedRole = 'admin'; // 'admin' or 'sales'
  final _emailCtrl = TextEditingController(text: 'admin@salescrm.com');
  final _passCtrl = TextEditingController(text: 'admin123');
  final _urlCtrl = TextEditingController(text: ApiService.instance.baseUrl);
  bool _loading = false;
  bool _obscurePassword = true;
  bool _showServerConfig = false;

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
              'This account is a ${actualRole.toUpperCase()} account. Switch to ${actualRole == 'admin' ? 'Admin' : 'Sales'} tab to sign in.',
            ),
            backgroundColor: Colors.orange.shade800,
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
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Minimalist Brand Header
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFDBEAFE)),
                    ),
                    child: const Icon(
                      Icons.phone_in_talk_rounded,
                      size: 30,
                      color: Color(0xFF1E3A8A),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sales CRM & Call Recorder',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sign in to continue',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Main Minimalist Login Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top Role Switcher Header (Admin | Sales)
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _RoleHeaderTab(
                                  label: 'Admin',
                                  icon: Icons.admin_panel_settings_outlined,
                                  selected: isAdmin,
                                  onTap: () => _selectRole('admin'),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: _RoleHeaderTab(
                                  label: 'Sales',
                                  icon: Icons.support_agent_rounded,
                                  selected: !isAdmin,
                                  onTap: () => _selectRole('sales'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),

                        // Email Input
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Email Address',
                            prefixIcon: const Icon(Icons.mail_outline_rounded, size: 20),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Password Input
                        TextField(
                          controller: _passCtrl,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _loading ? null : _doLogin(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                size: 20,
                                color: Colors.grey.shade600,
                              ),
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFF1E3A8A), width: 1.5),
                            ),
                          ),
                        ),

                        // Subtle Sales Demo Switch (Sales 1 / Sales 2)
                        if (!isAdmin) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text('Quick fill: ', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () {
                                  _emailCtrl.text = 'sales1@salescrm.com';
                                  _passCtrl.text = 'sales123';
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  child: Text(
                                    'Sales 1',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                ),
                              ),
                              Text('·', style: TextStyle(color: Colors.grey.shade400)),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () {
                                  _emailCtrl.text = 'sales2@salescrm.com';
                                  _passCtrl.text = 'sales123';
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  child: Text(
                                    'Sales 2',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],

                        const SizedBox(height: 22),

                        // Primary Sign In Button
                        FilledButton(
                          onPressed: _loading ? null : _doLogin,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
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
                              : Text(
                                  isAdmin ? 'Sign in as Admin' : 'Sign in as Sales',
                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                                ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Discreet Server URL Config
                  TextButton.icon(
                    onPressed: () => setState(() => _showServerConfig = !_showServerConfig),
                    style: TextButton.styleFrom(foregroundColor: Colors.grey.shade600),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(
                      _showServerConfig ? 'Hide Server Settings' : 'Server Settings',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  if (_showServerConfig) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _urlCtrl,
                      decoration: InputDecoration(
                        labelText: 'Backend URL',
                        hintText: 'http://3.109.200.133:8000',
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleHeaderTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleHeaderTab({
    required this.label,
    required this.icon,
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
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? const Color(0xFF1E3A8A) : Colors.grey.shade600,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? const Color(0xFF0F172A) : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
