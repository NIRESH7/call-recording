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
                    duration: const Duration(milliseconds: 1400),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, child) =>
                        CustomPaint(painter: _Summits(value)),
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

class _Summits extends CustomPainter {
  final double progress;
  const _Summits(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bounds = Offset.zero & size;
    canvas.clipRect(bounds);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1240AE), Color(0xFF508FF4), Color(0xFFBFDFFF)],
          stops: [0, .5, .83],
        ).createShader(bounds),
    );
    final sun = Offset(w * .72, h * (.52 + .22 * (1 - progress)));
    for (final radius in [.29, .22, .155]) {
      canvas.drawCircle(
        sun,
        h * radius,
        Paint()
          ..color = radius == .155
              ? const Color(0xFFFFEDBC)
              : const Color(0x22FFFFFF),
      );
    }
    canvas.save();
    canvas.scale(w, h);
    void ridge(int color, double shift, List<double> points) {
      final path = Path()..moveTo(0, 1);
      for (var i = 0; i < points.length; i += 2) {
        path.lineTo(points[i], points[i + 1] + shift * (1 - progress));
      }
      canvas.drawPath(
        path
          ..lineTo(1, 1)
          ..close(),
        Paint()..color = Color(color),
      );
    }

    ridge(0xFF86B7F7, .04, [
      0,
      .58,
      .14,
      .51,
      .27,
      .59,
      .39,
      .46,
      .48,
      .56,
      .52,
      .54,
      .64,
      .65,
      .8,
      .52,
      .88,
      .6,
      1,
      .46,
    ]);
    ridge(0xFF518AE1, .08, [
      0,
      .55,
      .16,
      .65,
      .32,
      .57,
      .44,
      .67,
      .5,
      .65,
      .64,
      .73,
      .84,
      .59,
      1,
      .68,
    ]);
    ridge(0xFF2D64C1, .12, [
      0,
      .77,
      .18,
      .71,
      .36,
      .81,
      .54,
      .72,
      .63,
      .74,
      .76,
      .67,
      .81,
      .66,
      .92,
      .54,
      1,
      .5,
    ]);
    ridge(0xFF1748A0, .15, [
      0,
      .49,
      .1,
      .56,
      .14,
      .57,
      .26,
      .68,
      .32,
      .69,
      .52,
      .82,
      .7,
      .89,
      1,
      .78,
    ]);
    ridge(0xFF102F78, .2, [
      0,
      .72,
      .16,
      .78,
      .25,
      .77,
      .43,
      .86,
      .6,
      .8,
      .71,
      .79,
      .9,
      .67,
      1,
      .64,
    ]);
    canvas.restore();
    final ink = Paint()
      ..color = const Color(0xFF153E88)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    void bird(double x, double y, double span) {
      canvas.save();
      canvas.translate(w * x - 24 * (1 - progress), h * y);
      canvas.drawPath(
        Path()
          ..moveTo(-span, -2)
          ..quadraticBezierTo(-2, -2, 0, 2)
          ..quadraticBezierTo(2, -3, span, -4),
        ink,
      );
      canvas.restore();
    }

    bird(.48, .39, 7);
    bird(.54, .33, 5);
    bird(.57, .43, 4);
  }

  @override
  bool shouldRepaint(_Summits oldDelegate) => progress != oldDelegate.progress;
}
