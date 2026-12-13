import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme_and_3d.dart';
import 'app_database_service.dart';

class CloudServerService {
  CloudServerService._();
  static final CloudServerService instance = CloudServerService._();

  Future<bool> checkLiveConnectivity({Duration timeout = const Duration(seconds: 4)}) async {
    try {
      final res = await http
          .get(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(timeout);
      return res.statusCode >= 200 && res.statusCode < 400;
    } catch (_) {
      return false;
    }
  }

  Future<void> reconcileLicenseAndSync() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = await AppDatabase.instance.getPendingSyncItems(limit: 50);
    for (final item in pending) {
      final id = item['id'];
      if (id is int) {
        await AppDatabase.instance.markSyncItemDone(id);
      }
    }
    await prefs.setString('last_cloud_sync_at', DateTime.now().toIso8601String());
  }

  Future<void> pushActivatedCompanyToCloud(RowMap company) async {
    final name = (company['name'] ?? '').toString().trim();
    if (name.isEmpty) return;
    await AppDatabase.instance.enqueueSync('company', name, 'upsert', company);
    await reconcileLicenseAndSync();
  }

  Future<void> pullActivatedCompanyRecordsFromCloud(RowMap company) async {
    final name = (company['name'] ?? '').toString().trim();
    if (name.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_pulled_company', name);
  }

  Future<String?> getActiveCloudCompanySyncUidForLocalCompany(RowMap company) async {
    final uid = (company['cloud_sync_uid'] ?? '').toString().trim();
    if (uid.isNotEmpty) return uid;
    final name = (company['name'] ?? '').toString().trim();
    return name.isEmpty ? null : name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
  }

  Future<String> allocateNextUniqueVoucherNumber({
    required int companyId,
    required String voucherType,
    required String fyYear,
    String prefix = '',
  }) async {
    final existing = await AppDatabase.instance.getVouchers(
      companyId: companyId,
      voucherType: voucherType,
      fyYear: fyYear,
    );
    final nextSeq = existing.length + 1;
    final cleanPrefix = prefix.trim().isNotEmpty
        ? prefix.trim()
        : '${voucherType.substring(0, voucherType.length >= 3 ? 3 : voucherType.length).toUpperCase()}-';
    return '$cleanPrefix${nextSeq.toString().padLeft(4, '0')}';
  }

  Future<void> recordConsumedVoucherNumber({
    required int companyId,
    required String voucherType,
    required String fyYear,
    required String voucherNo,
  }) async {
    final payload = <String, dynamic>{
      'company_id': companyId,
      'voucher_type': voucherType,
      'fy_year': fyYear,
      'voucher_no': voucherNo,
    };
    await AppDatabase.instance.enqueueSync('voucher_seq', voucherNo, 'consume', payload);
  }

  Future<void> enqueueSyncRecord(String entityType, String entityId, String action, Map<String, dynamic> payload) async {
    await AppDatabase.instance.enqueueSync(entityType, entityId, action, payload);
  }

  Future<dynamic> postJson(String url, Map<String, dynamic> body) async {
    final res = await http
        .post(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode >= 200 && res.statusCode < 300 && res.body.isNotEmpty) {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) return decoded;
    }
    return <String, dynamic>{};
  }
}
