
import 'package:flutter/material.dart';

import 'services/auth_service.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/registration_screen.dart';
import 'screens/report_form_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/identify_screen.dart';
import 'screens/admin_screen.dart';

class FryCountApp extends StatefulWidget {
  const FryCountApp({super.key});

  @override
  State<FryCountApp> createState() => _FryCountAppState();
}

class _FryCountAppState extends State<FryCountApp> {
  late final Future<bool> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture = FryCountAuthService.restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              backgroundColor: const Color(0xFF06383D),
              body: const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF00C99A),
                ),
              ),
            ),
          );
        }

        final account = FryCountAuthService.currentAccount;

        final Widget startScreen =
            snapshot.data == true && account != null
                ? (account.isAdmin
                    ? const AdminScreen()
                    : const DashboardScreen())
                : const HomeScreen();

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'FryCount',
          theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'Arial',
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF00C99A),
            ),
            scaffoldBackgroundColor: const Color(0xFF06383D),
          ),
          home: startScreen,
          routes: {
            '/login': (context) => const LoginScreen(),
            '/register': (context) => const RegisterScreen(),
            '/report': (context) => const ReportFormScreen(),
            '/dashboard': (context) => const DashboardScreen(),
            '/identify': (context) => const IdentifyScreen(),
            '/admin': (context) => const AdminScreen(),
          },
        );
      },
    );
  }
}
