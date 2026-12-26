import 'package:flutter/material.dart';
import 'screens/admin_home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/sales_home_screen.dart';
import 'services/api_service.dart';
import 'services/call_bridge.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.instance.init();
  CallBridge.instance.init();
  runApp(const SalesCrmApp());
}

class SalesCrmApp extends StatelessWidget {
  const SalesCrmApp({super.key});

  @override
  Widget build(BuildContext context) {
    final user = ApiService.instance.currentUser;
    Widget home = const LoginScreen();
    if (user != null) {
      home = user['role'] == 'admin' ? const AdminHomeScreen() : const SalesHomeScreen();
    }

    return MaterialApp(
      title: 'Sales CRM & Call Recorder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E3A8A)),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E3A8A),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: home,
    );
  }
}
