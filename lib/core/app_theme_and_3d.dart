import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef RowMap = Map<String, dynamic>;

const Color kNavyPrimary = Color(0xFF1E3A8A);
const Color kNavyHeader = Color(0xFF0F294A);
const Color kSkyBg = Color(0xFFF0F7FF);
const Color kCardBorder = Color(0xFFBFDBFE);
const Color kSkyChip = Color(0xFFDBEAFE);
const Color kTealAccent = Color(0xFF0284C7);
const Color kLightGreenInput = Color(0xFFDCFCE7);
const Color kLightGreenBorder = Color(0xFF16A34A);

const int kTrialDurationDays = 30;

final ValueNotifier<double> appFontScaleNotifier = ValueNotifier<double>(1.0);
final ValueNotifier<bool> darkColourfulCardsNotifier = ValueNotifier<bool>(false);

String getCurrentDefaultFy() {
  final now = DateTime.now();
  final startYear = now.month >= 4 ? now.year : now.year - 1;
  final endShort = ((startYear + 1) % 100).toString().padLeft(2, '0');
  return '$startYear-$endShort';
}

List<String> getDynamicFyOptions() {
  final current = getCurrentDefaultFy();
  final startCurrent = int.tryParse(current.split('-').first) ?? 2026;
  final list = <String>[];
  for (int y = startCurrent - 2; y <= startCurrent + 1; y++) {
    final endShort = ((y + 1) % 100).toString().padLeft(2, '0');
    list.add('$y-$endShort');
  }
  return list;
}

String formatDdMmYyyy(DateTime dt) {
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final y = dt.year.toString().padLeft(4, '0');
  return '$d/$m/$y';
}

DateTime? parseDdMmYyyy(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final iso = DateTime.tryParse(s);
  if (iso != null) return DateTime(iso.year, iso.month, iso.day);

  final normalized = s.replaceAll('-', '/').replaceAll('.', '/');
  final parts = normalized.split('/');
  if (parts.length != 3) return null;

  int p0 = int.tryParse(parts[0].trim()) ?? -1;
  int p1 = int.tryParse(parts[1].trim()) ?? -1;
  int p2 = int.tryParse(parts[2].trim()) ?? -1;
  if (p0 < 0 || p1 < 0 || p2 < 0) return null;

  if (parts[0].trim().length == 4) {
    final dt = DateTime.tryParse('${p0.toString().padLeft(4, '0')}-${p1.toString().padLeft(2, '0')}-${p2.toString().padLeft(2, '0')}');
    return dt == null ? null : DateTime(dt.year, dt.month, dt.day);
  }

  if (p2 < 100) p2 += 2000;
  if (p1 < 1 || p1 > 12 || p0 < 1 || p0 > 31) return null;
  final candidate = DateTime(p2, p1, p0);
  if (candidate.year != p2 || candidate.month != p1 || candidate.day != p0) return null;
  return candidate;
}

String normalizeToDdMmYyyy(String raw) {
  final dt = parseDdMmYyyy(raw);
  if (dt != null) return formatDdMmYyyy(dt);
  return raw.trim();
}

bool isDateWithinFy(String dateStr, String fyYear) {
  final dt = parseDdMmYyyy(dateStr);
  if (dt == null) return false;
  final parts = fyYear.split('-');
  final startYear = int.tryParse(parts.first) ?? DateTime.now().year;
  final startDt = DateTime(startYear, 4, 1);
  final endDt = DateTime(startYear + 1, 3, 31, 23, 59, 59);
  return !dt.isBefore(startDt) && !dt.isAfter(endDt);
}

String evaluateEffectiveLicenseStatus({
  required String rawStatus,
  required String validTillStr,
  bool isBlocked = false,
}) {
  if (isBlocked) return 'EXPIRED';
  final upper = rawStatus.trim().toUpperCase();
  if (upper == 'ACTIVE') {
    final dt = parseDdMmYyyy(validTillStr);
    if (dt != null) {
      final today = DateTime.now();
      final todayOnly = DateTime(today.year, today.month, today.day);
      if (dt.isBefore(todayOnly)) return 'EXPIRED';
    }
    return 'ACTIVE';
  }
  if (upper == 'PENDING') return 'PENDING';
  if (upper == 'EXPIRED') return 'EXPIRED';
  final dt = parseDdMmYyyy(validTillStr);
  if (dt != null) {
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    if (dt.isBefore(todayOnly)) return 'EXPIRED';
  }
  return 'TRIAL';
}

Future<bool> isLicenseWriteAllowed(SharedPreferences prefs) async {
  final rawStatus = prefs.getString('license_status') ?? 'TRIAL';
  final validTill = prefs.getString('valid_till') ??
      DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: kTrialDurationDays)));
  final isBlocked = prefs.getBool('license_blocked') ?? false;
  final eff = evaluateEffectiveLicenseStatus(
    rawStatus: rawStatus,
    validTillStr: validTill,
    isBlocked: isBlocked,
  );
  return eff == 'ACTIVE' || eff == 'TRIAL';
}

void showAppSnack(BuildContext context, String msg, {bool short = false}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
        duration: Duration(seconds: short ? 2 : 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
}

Future<bool> askConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = 'Confirm',
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      content: Text(message, style: const TextStyle(fontSize: 13)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: kNavyPrimary, foregroundColor: Colors.white),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return res ?? false;
}

class Ats3DCard extends StatelessWidget {
  final Widget child;
  final Color accent;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;

  const Ats3DCard({
    super.key,
    required this.child,
    this.accent = kNavyPrimary,
    this.padding = const EdgeInsets.all(10),
    this.margin,
    this.radius = 13,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkColourfulCardsNotifier,
      builder: (_, isDark, __) {
        final Color bgColor = isDark
            ? Color.alphaBlend(accent.withOpacity(0.16), const Color(0xFF141827))
            : Color.alphaBlend(accent.withOpacity(0.05), Colors.white);
        final Color borderCol = isDark ? accent.withOpacity(0.55) : accent.withOpacity(0.25);
        final Color lipCol = isDark
            ? Color.alphaBlend(Colors.black.withOpacity(0.45), accent)
            : accent.withOpacity(0.22);

        final box = Container(
          margin: margin,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: borderCol, width: 1.1),
            boxShadow: [
              BoxShadow(color: lipCol, offset: const Offset(0, 3), blurRadius: 0),
              BoxShadow(color: accent.withOpacity(isDark ? 0.25 : 0.10), offset: const Offset(0, 6), blurRadius: 10),
            ],
          ),
          child: Padding(padding: padding, child: child),
        );

        if (onTap == null) return box;
        return InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: box);
      },
    );
  }
}

class Ats3DButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onPressed;
  final bool expanded;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const Ats3DButton({
    super.key,
    required this.label,
    this.icon,
    this.color = kNavyPrimary,
    this.onPressed,
    this.expanded = false,
    this.fontSize = 11.5,
    this.padding = const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    final baseCol = disabled ? Colors.grey.shade400 : color;
    final topCol = Color.alphaBlend(Colors.white.withOpacity(0.20), baseCol);
    final lipCol = Color.alphaBlend(Colors.black.withOpacity(0.32), baseCol);

    final content = Container(
      width: expanded ? double.infinity : null,
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [topCol, baseCol]),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.32), width: 0.9),
        boxShadow: disabled
            ? null
            : [
                BoxShadow(color: lipCol, offset: const Offset(0, 3), blurRadius: 0),
                BoxShadow(color: baseCol.withOpacity(0.25), offset: const Offset(0, 5), blurRadius: 8),
              ],
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: fontSize + 4),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: fontSize),
            ),
          ),
        ],
      ),
    );

    if (disabled) return content;
    return InkWell(borderRadius: BorderRadius.circular(10), onTap: onPressed, child: content);
  }
}

class Ats3DChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const Ats3DChip({
    super.key,
    required this.label,
    required this.selected,
    this.accent = kNavyPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkColourfulCardsNotifier,
      builder: (_, isDark, __) {
        final baseCol = selected ? accent : (isDark ? const Color(0xFF1E2438) : Colors.white);
        final topCol = selected ? Color.alphaBlend(Colors.white.withOpacity(0.18), baseCol) : baseCol;
        final lipCol = selected ? Color.alphaBlend(Colors.black.withOpacity(0.30), baseCol) : accent.withOpacity(0.20);
        final txtCol = selected ? Colors.white : (isDark ? Colors.white : const Color(0xFF1E293B));

        return InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [topCol, baseCol]),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: selected ? Colors.white.withOpacity(0.35) : accent.withOpacity(0.35), width: 1),
              boxShadow: [
                BoxShadow(color: lipCol, offset: const Offset(0, 2.5), blurRadius: 0),
              ],
            ),
            child: Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: txtCol),
            ),
          ),
        );
      },
    );
  }
}
