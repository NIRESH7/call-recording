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
  final _emailCtrl = TextEditingController(text: 'admin@salescrm.com');
  final _passCtrl = TextEditingController(text: 'admin123');
  final _urlCtrl = TextEditingController(text: ApiService.instance.baseUrl);
  bool _loading = false;
  bool _showServerConfig = false;

  Future<void> _doLogin() async {
    setState(() => _loading = true);
    try {
      await ApiService.instance.setBaseUrl(_urlCtrl.text);
      final user = await ApiService.instance.login(_emailCtrl.text.trim(), _passCtrl.text.trim());
      if (!mounted) return;
      final dest = user['role'] == 'admin' ? const AdminHomeScreen() : const SalesHomeScreen();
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.phone_in_talk_rounded, size: 52, color: Color(0xFF1E3A8A)),
                    const SizedBox(height: 12),
                    const Text(
                      'Sales CRM & Call Recorder',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Admin & Sales Team Portal',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 22),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Demo Admin'),
                          onPressed: () {
                            _emailCtrl.text = 'admin@salescrm.com';
                            _passCtrl.text = 'admin123';
                          },
                        ),
                        ActionChip(
                          label: const Text('Demo Sales 1'),
                          onPressed: () {
                            _emailCtrl.text = 'sales1@salescrm.com';
                            _passCtrl.text = 'sales123';
                          },
                        ),
                        ActionChip(
                          label: const Text('Demo Sales 2'),
                          onPressed: () {
                            _emailCtrl.text = 'sales2@salescrm.com';
                            _passCtrl.text = 'sales123';
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => setState(() => _showServerConfig = !_showServerConfig),
                      icon: const Icon(Icons.cloud_outlined, size: 18),
                      label: Text(_showServerConfig ? 'Hide Server URL' : 'Configure AWS / Local Server URL'),
                    ),
                    if (_showServerConfig) ...[
                      TextField(
                        controller: _urlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Backend URL (e.g. http://<AWS-EC2-IP>:8000)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _loading ? null : _doLogin,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Text('Sign In', style: TextStyle(fontSize: 16)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
