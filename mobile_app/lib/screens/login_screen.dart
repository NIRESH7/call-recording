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
  int _selectedSalesAccount = 1;
  final _emailCtrl = TextEditingController(text: 'admin@salescrm.com');
  final _passCtrl = TextEditingController(text: 'admin123');
  bool _loading = false;
  bool _obscurePassword = true;

  static const _primary = Color(0xFF2B5BB5);
  static const _navy = Color(0xFF1E3A8A);
  static const _bg = Color(0xFFF4F7FB);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _border = Color(0xFFE2E8F0);

  void _switchRole(String role) {
    setState(() {
      _selectedRole = role;
      if (role == 'admin') {
        _emailCtrl.text = 'admin@salescrm.com';
        _passCtrl.text = 'admin123';
      } else {
        _emailCtrl.text = _selectedSalesAccount == 1
            ? 'sales1@salescrm.com'
            : 'sales2@salescrm.com';
        _passCtrl.text = 'sales123';
      }
    });
  }

  void _selectSalesAccount(int num) {
    setState(() {
      _selectedSalesAccount = num;
      _emailCtrl.text = num == 1 ? 'sales1@salescrm.com' : 'sales2@salescrm.com';
      _passCtrl.text = 'sales123';
    });
  }

  Future<void> _doLogin() async {
    setState(() => _loading = true);
    try {
      final user = await ApiService.instance.login(
        _emailCtrl.text.trim(),
        _passCtrl.text.trim(),
      );
      if (!mounted) return;

      final actualRole = (user['role'] as String?) ?? 'sales';
      if (actualRole != _selectedRole) {
        await ApiService.instance.logout();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Please select ${actualRole == 'admin' ? 'Admin' : 'Sales'} to sign in.',
            ),
            backgroundColor: _navy,
          ),
        );
        return;
      }

      final dest = actualRole == 'admin'
          ? const AdminHomeScreen()
          : const SalesHomeScreen();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => dest),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Login failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  InputDecoration _inputDeco(String hint, IconData icon, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14.5),
      prefixIcon: Icon(icon, size: 19, color: _muted),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
    );
  }

  Widget _roleTab(String role, String label, IconData icon) {
    final selected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _switchRole(role),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? _primary : _muted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? _primary : _muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _salesChip(int num, String label) {
    final selected = _selectedSalesAccount == num;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _selectSalesAccount(num),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? _primary : _border,
              width: selected ? 1.3 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: selected ? _primary : _muted,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? _primary : _muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _selectedRole == 'admin';

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // Clean subtle navy header backdrop
          Container(
            height: 250,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_navy, _primary],
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Brand header above the card
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.headset_mic_rounded,
                              color: _primary,
                              size: 23,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sales CRM',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              Text(
                                'Lead & Call Management',
                                style: TextStyle(
                                  color: Color(0xFFDBEAFE),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // Standing rectangular login card
                      Container(
                        padding: const EdgeInsets.fromLTRB(22, 26, 22, 26),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _border),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Sign in',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Admin / Sales switcher inside the rectangle
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Stack(
                                children: [
                                  Positioned.fill(
                                    child: AnimatedAlign(
                                      alignment: isAdmin
                                          ? Alignment.centerLeft
                                          : Alignment.centerRight,
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeInOutCubic,
                                      child: FractionallySizedBox(
                                        widthFactor: 0.5,
                                        heightFactor: 1,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(10),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.07),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      _roleTab(
                                        'admin',
                                        'Admin',
                                        Icons.admin_panel_settings_outlined,
                                      ),
                                      _roleTab(
                                        'sales',
                                        'Sales',
                                        Icons.trending_up_rounded,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            if (!isAdmin) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _salesChip(1, 'Sales 1'),
                                  const SizedBox(width: 10),
                                  _salesChip(2, 'Sales 2'),
                                ],
                              ),
                            ],
                            const SizedBox(height: 20),

                            // Email
                            const Text(
                              'Email',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 7),
                            TextField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              style: const TextStyle(fontSize: 14.5, color: _ink),
                              decoration: _inputDeco(
                                'Enter email address',
                                Icons.mail_outline_rounded,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Password
                            const Text(
                              'Password',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 7),
                            TextField(
                              controller: _passCtrl,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _loading ? null : _doLogin(),
                              style: const TextStyle(fontSize: 14.5, color: _ink),
                              decoration: _inputDeco(
                                'Enter password',
                                Icons.lock_outline_rounded,
                                suffix: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Show password'
                                      : 'Hide password',
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 19,
                                    color: _muted,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Sign in button
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: _loading ? null : _doLogin,
                                style: FilledButton.styleFrom(
                                  backgroundColor: _primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: _loading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        isAdmin
                                            ? 'Sign in as Admin'
                                            : 'Sign in as Sales',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Clean minimal footer
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 14,
                            color: _muted,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Secure 2-Way Call Sync',
                            style: TextStyle(fontSize: 12.5, color: _muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
