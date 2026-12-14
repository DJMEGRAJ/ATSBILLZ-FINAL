import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/auth_screen.dart';
import 'screens/dashboard_screen.dart';
import 'services/license_service.dart';
import 'theme/app_3d_theme.dart';

const String kSupabaseUrl = 'https://jdfewqfmgqwhxynkvbch.supabase.co';
const String kSupabaseAnonKey =
    'sb_publishable_R6W03v0aiG4KvS7Rq3Yonw_fNRZIgs4';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: kSupabaseUrl,
    anonKey: kSupabaseAnonKey,
  );

  runApp(const AtsBillzProApp());
}

class AtsBillzProApp extends StatelessWidget {
  const AtsBillzProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ATS Billz Pro',
      debugShowCheckedModeBanner: false,
      theme: App3DTheme.buildTheme(),
      home: const AppRootGate(),
    );
  }
}

class AppRootGate extends StatefulWidget {
  const AppRootGate({super.key});

  @override
  State<AppRootGate> createState() => _AppRootGateState();
}

class _AppRootGateState extends State<AppRootGate> {
  AuthSessionResult? _activeSession;
  bool _checkingSavedLogin = true;

  @override
  void initState() {
    super.initState();
    _restoreSavedSession();
  }

  Future<void> _restoreSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mode = prefs.getString('ats_login_mode') ?? '';
      final idOrEmail = prefs.getString('ats_login_id') ?? '';
      final pin = prefs.getString('ats_login_pin') ?? '';

      if (mode.isNotEmpty && idOrEmail.isNotEmpty && pin.isNotEmpty) {
        AuthSessionResult? res;
        if (mode == 'owner') {
          res = await LicenseService.loginWithEmailAndPin(
            email: idOrEmail,
            pin: pin,
          );
        } else if (mode == 'manual') {
          res = await LicenseService.loginWithManualUserId(
            manualUserId: idOrEmail,
            pin: pin,
          );
        } else if (mode == 'subuser') {
          res = await LicenseService.loginAsSecondUser(
            subUserLogin: idOrEmail,
            pin: pin,
          );
        }

        if (res != null && res.success && mounted) {
          setState(() {
            _activeSession = res;
            _checkingSavedLogin = false;
          });
          return;
        }
      }
    } catch (_) {
      // सेव्ह केलेले लॉगिन नसेल तर लॉगिन स्क्रीन दाखवणे
    }

    if (mounted) {
      setState(() => _checkingSavedLogin = false);
    }
  }

  Future<void> _onAuthenticated(AuthSessionResult session) async {
    final prefs = await SharedPreferences.getInstance();
    if (session.isSubUser && session.subUser != null) {
      await prefs.setString('ats_login_mode', 'subuser');
      await prefs.setString('ats_login_id', session.subUser!.subUserLogin);
      await prefs.setString('ats_login_pin', session.subUser!.plainPin);
    } else if (session.license != null) {
      if (session.license!.manualUserId.isNotEmpty &&
          session.license!.userEmail.isEmpty) {
        await prefs.setString('ats_login_mode', 'manual');
        await prefs.setString('ats_login_id', session.license!.manualUserId);
      } else {
        await prefs.setString('ats_login_mode', 'owner');
        await prefs.setString('ats_login_id', session.license!.userEmail);
      }
      await prefs.setString('ats_login_pin', session.license!.plainPin);
    }

    if (mounted) {
      setState(() => _activeSession = session);
    }
  }

  Future<void> _onLogout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ats_login_mode');
    await prefs.remove('ats_login_id');
    await prefs.remove('ats_login_pin');
    if (mounted) {
      setState(() => _activeSession = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingSavedLogin) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: App3DTheme.pageBackgroundGradient,
          ),
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text(
                  'ATS Billz Pro सुरू होत आहे...',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_activeSession != null && _activeSession!.success) {
      return DashboardScreen(
        session: _activeSession!,
        onLogout: _onLogout,
      );
    }

    return AuthScreen(onAuthenticated: _onAuthenticated);
  }
}
