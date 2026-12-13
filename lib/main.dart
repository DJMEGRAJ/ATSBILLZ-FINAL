import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/app_theme_and_3d.dart';
import 'screens/main_shell_screen.dart';
import 'services/app_database_service.dart';
import 'services/cloud_sync_service.dart';
import 'services/export_integration_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final savedScale = prefs.getDouble('ui_font_scale') ?? 1.0;
  appFontScaleNotifier.value = savedScale.clamp(0.85, 1.30);

  final savedDarkCards = prefs.getBool('dark_colourful_cards') ?? false;
  darkColourfulCardsNotifier.value = savedDarkCards;

  final loggedIn = prefs.getBool('is_logged_in') ?? false;
  runApp(ATSBillzApp(startLoggedIn: loggedIn));

  unawaited(_runBackgroundStartupSync());
}

Future<void> _runBackgroundStartupSync() async {
  try {
    await AppDatabase.instance.database;
    final online = await CloudServerService.instance.checkLiveConnectivity();
    if (online) {
      await CloudServerService.instance.reconcileLicenseAndSync();
    }
  } catch (_) {}
}
