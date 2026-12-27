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

  static const _skyBlue = Color(0xFF2256CF);
  static const _skyTint = Color(0xFFEDF2FA);
  static const _skyDark = Color(0xFF163986);
  static const _ink = Color(0xFF102344);
  static const _muted = Color(0xFF64748B);
  static const _line = Color(0xFFCBD5E1);

  void _switchRole(String role) {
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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Server URL',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        content: TextField(
          controller: _urlCtrl,
          decoration: InputDecoration(
            hintText: 'http://3.109.200.133:8000',
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _skyBlue),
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
            backgroundColor: _skyDark,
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
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _selectedRole == 'admin';
    final reduced = MediaQuery.disableAnimationsOf(context);
    final motion = reduced ? Duration.zero : const Duration(milliseconds: 300);
    final top = MediaQuery.paddingOf(context).top;
    final height = (MediaQuery.sizeOf(context).height * .26).clamp(
      150.0,
      290.0,
    );
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(
              height: height + top,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 1100),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, child) =>
                        CustomPaint(painter: _CallWaveBanner(value)),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 560),
                      padding: EdgeInsets.fromLTRB(24, top + 12, 16, 0),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.phone_in_talk_outlined,
                              color: _skyBlue,
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Sales CRM',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 20,
                                letterSpacing: -.6,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _showServerDialog,
                            tooltip: 'Server Settings',
                            icon: const Icon(
                              Icons.settings_outlined,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      height: 26,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(26),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduced ? 1.0 : 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutCubic,
                  builder: (_, value, child) => Transform.translate(
                    offset: Offset(0, 18 * (1 - value)),
                    child: Opacity(opacity: value, child: child),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Welcome back',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 32,
                          height: 1.2,
                          letterSpacing: -1.2,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Sign in to your workspace',
                        style: TextStyle(color: _muted, fontSize: 15),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _skyTint,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: AnimatedAlign(
                                alignment: isAdmin
                                    ? Alignment.centerLeft
                                    : Alignment.centerRight,
                                duration: motion,
                                curve: Curves.easeOutCubic,
                                child: FractionallySizedBox(
                                  widthFactor: .5,
                                  heightFactor: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x190C265D),
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                _role(
                                  'admin',
                                  'Admin',
                                  Icons.admin_panel_settings_outlined,
                                ),
                                _role(
                                  'sales',
                                  'Sales',
                                  Icons.trending_up_rounded,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        style: const TextStyle(fontSize: 15, color: _ink),
                        decoration: _field('Email', Icons.mail_outline_rounded),
                      ),
                      const SizedBox(height: 22),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _loading ? null : _doLogin(),
                        style: const TextStyle(fontSize: 15, color: _ink),
                        decoration:
                            _field(
                              'Password',
                              Icons.lock_outline_rounded,
                            ).copyWith(
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 21,
                                  color: _muted,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                      ),
                      AnimatedSize(
                        duration: motion,
                        curve: Curves.easeOutCubic,
                        child: isAdmin
                            ? const SizedBox.shrink()
                            : Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text(
                                    'Demo:',
                                    style: TextStyle(color: _muted),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      _emailCtrl.text = 'sales1@salescrm.com';
                                      _passCtrl.text = 'sales123';
                                    },
                                    child: const Text('Sales 1'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      _emailCtrl.text = 'sales2@salescrm.com';
                                      _passCtrl.text = 'sales123';
                                    },
                                    child: const Text('Sales 2'),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _loading ? null : _doLogin,
                        style: FilledButton.styleFrom(
                          backgroundColor: _skyBlue,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: _skyDark,
                          minimumSize: const Size(0, 56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: AnimatedSwitcher(
                          duration: motion,
                          child: _loading
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Row(
                                  key: ValueKey(isAdmin),
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        isAdmin
                                            ? 'Sign in as Admin'
                                            : 'Sign in as Sales',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 20,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 15,
                            color: _muted,
                          ),
                          Text(
                            'Secure Call Sync',
                            style: TextStyle(fontSize: 13, color: _muted),
                          ),
                        ],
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

  Widget _role(String role, String label, IconData icon) {
    final selected = _selectedRole == role;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: TextButton.icon(
          onPressed: () => _switchRole(role),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            foregroundColor: selected ? _skyBlue : _muted,
            textStyle: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          icon: Icon(icon, size: 20),
          label: Text(label),
        ),
      ),
    );
  }

  InputDecoration _field(String label, IconData icon) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _line),
    );
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 21),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: _skyBlue, width: 2),
      ),
    );
  }
}

class _CallWaveBanner extends CustomPainter {
  final double progress;
  const _CallWaveBanner(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bounds = Offset.zero & size;
    canvas.clipRect(bounds);

    // Rich Sales CRM Blue Gradient
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF103185), Color(0xFF2256CF), Color(0xFF4B89F5)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(bounds),
    );

    // Subtle concentric call-signal rings on the right
    final ringCenter = Offset(w * 0.80, h * 0.56);
    for (final r in [0.46, 0.34, 0.22]) {
      canvas.drawCircle(
        ringCenter,
        h * r * (0.85 + 0.15 * progress),
        Paint()
          ..color = const Color(0x16FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
    canvas.drawCircle(
      ringCenter,
      h * 0.14,
      Paint()..color = const Color(0x18FFFFFF),
    );

    // Crisp animated 2-way Call Audio Waveform bars
    final barHeights = [0.16, 0.30, 0.44, 0.24, 0.52, 0.36, 0.20, 0.40, 0.28, 0.18, 0.32, 0.14];
    final barWidth = 5.0;
    final gap = 8.0;
    final totalW = barHeights.length * barWidth + (barHeights.length - 1) * gap;
    final startX = w * 0.52 - totalW * 0.35;
    final centerY = h * 0.62;
    final barPaint = Paint()..color = const Color(0x4DFFFFFF);

    for (var i = 0; i < barHeights.length; i++) {
      final bh = h * barHeights[i] * progress;
      final x = startX + i * (barWidth + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, centerY), width: barWidth, height: bh.clamp(6.0, h * 0.6)),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, barPaint);
    }

    // Subtle ascending Sales Conversion trend curve + data nodes
    final trendPts = [
      Offset(w * 0.06, h * 0.80),
      Offset(w * 0.24, h * 0.72),
      Offset(w * 0.42, h * 0.75),
      Offset(w * 0.62, h * 0.62),
      Offset(w * 0.80, h * 0.56),
      Offset(w * 0.94, h * 0.44),
    ];
    final path = Path()..moveTo(trendPts.first.dx, trendPts.first.dy);
    for (var i = 1; i < trendPts.length; i++) {
      final prev = trendPts[i - 1];
      final curr = trendPts[i];
      final midX = (prev.dx + curr.dx) / 2;
      path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x40FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final dotPaint = Paint()..color = const Color(0x88FFFFFF);
    for (final pt in [trendPts[1], trendPts[3], trendPts[4]]) {
      canvas.drawCircle(pt, 3.5 * progress, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_CallWaveBanner oldDelegate) => progress != oldDelegate.progress;
}
