import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme_and_3d.dart';
import '../services/app_database_service.dart';
import 'login_screen.dart';
import 'reports_screen.dart';
import 'secondary_screens.dart';
import 'trade_voucher_screen.dart';
import 'voucher_pickers_and_import.dart';

class ATSBillzApp extends StatefulWidget {
  final bool startLoggedIn;

  const ATSBillzApp({
    super.key,
    required this.startLoggedIn,
  });

  @override
  State<ATSBillzApp> createState() => _ATSBillzAppState();
}

class _ATSBillzAppState extends State<ATSBillzApp> {
  late bool _isLoggedIn;

  @override
  void initState() {
    super.initState();
    _isLoggedIn = widget.startLoggedIn;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: appFontScaleNotifier,
      builder: (_, scale, __) {
        return MaterialApp(
          title: 'ATS Billz',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: kNavyPrimary),
            useMaterial3: true,
          ),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(textScaler: TextScaler.linear(scale)),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _isLoggedIn
              ? MainShell(
                  onLogout: () async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('is_logged_in', false);
                    if (mounted) setState(() => _isLoggedIn = false);
                  },
                )
              : LoginScreen(
                  onLoginSuccess: () {
                    if (mounted) setState(() => _isLoggedIn = true);
                  },
                ),
        );
      },
    );
  }
}

class MainShell extends StatefulWidget {
  final Future<void> Function()? onLogout;

  const MainShell({
    super.key,
    this.onLogout,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  String _fyYear = getCurrentDefaultFy();
  RowMap _activeCompany = <String, dynamic>{
    'id': 1,
    'name': 'My Business',
    'gstin': '',
    'state_name': 'Maharashtra',
    'state_code': 27,
  };
  List<RowMap> _vouchers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedFy = prefs.getString('active_fy_year');
      if (savedFy != null && savedFy.isNotEmpty) {
        _fyYear = savedFy;
      }

      final companies = await AppDatabase.instance.getCompanies();
      RowMap comp = _activeCompany;
      if (companies.isNotEmpty) {
        final savedId = prefs.getInt('active_company_id');
        comp = companies.firstWhere(
          (c) => c['id'] == savedId,
          orElse: () => companies.first,
        );
      } else {
        final newId = await AppDatabase.instance.insertOrUpdateCompany(comp);
        comp = Map<String, dynamic>.from(comp)..['id'] = newId;
        await prefs.setInt('active_company_id', newId);
      }

      final rows = await AppDatabase.instance.getVouchers(
        companyId: comp['id'] as int?,
        fyYear: _fyYear,
      );

      if (!mounted) return;
      setState(() {
        _activeCompany = comp;
        _vouchers = rows;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  double _sumByType(String typeLower) {
    return _vouchers.fold(0.0, (sum, r) {
      if ((r['is_cancelled'] ?? 0) == 1) return sum;
      final vt = (r['voucher_type'] ?? '').toString().toLowerCase();
      if (!vt.contains(typeLower)) return sum;
      return sum + (((r['total_amount'] ?? 0.0) as num).toDouble());
    });
  }

  Future<void> _openVoucher(String voucherType) async {
    final res = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TradeVoucherScreen(
          voucherType: voucherType,
          company: _activeCompany,
          fyYear: _fyYear,
          onSaved: _loadDashboardData,
        ),
      ),
    );
    if (res == true) {
      await _loadDashboardData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final salesTotal = _sumByType('sale');
    final purchaseTotal = _sumByType('purch');
    final receiptTotal = _sumByType('receipt');
    final paymentTotal = _sumByType('payment');
    final fyOptions = getDynamicFyOptions();
    if (!fyOptions.contains(_fyYear)) fyOptions.add(_fyYear);

    return Scaffold(
      backgroundColor: kSkyBg,
      appBar: AppBar(
        backgroundColor: kNavyHeader,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (_activeCompany['name'] ?? 'ATS Billz').toString(),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            Text(
              'FY $_fyYear  •  ${_vouchers.length} Vouchers',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          DropdownButton<String>(
            value: _fyYear,
            dropdownColor: kNavyHeader,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            underline: const SizedBox.shrink(),
            items: fyOptions.map((fy) => DropdownMenuItem(value: fy, child: Text(fy))).toList(),
            onChanged: (val) async {
              if (val == null) return;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('active_fy_year', val);
              setState(() => _fyYear = val);
              await _loadDashboardData();
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              if (widget.onLogout != null) {
                await widget.onLogout!();
              }
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Ats3DCard(
                      accent: kNavyPrimary,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Summary ($_fyYear)',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: kNavyHeader)),
                          const SizedBox(height: 8),
                          Text('Sales: ₹${salesTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12.5)),
                          Text('Purchase: ₹${purchaseTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12.5)),
                          Text('Receipt: ₹${receiptTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12.5)),
                          Text('Payment: ₹${paymentTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12.5)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Ats3DButton(
                            label: '+ Sales',
                            icon: Icons.point_of_sale,
                            color: kNavyPrimary,
                            expanded: true,
                            onPressed: () => _openVoucher('Sales'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Ats3DButton(
                            label: '+ Purchase',
                            icon: Icons.shopping_cart,
                            color: kTealAccent,
                            expanded: true,
                            onPressed: () => _openVoucher('Purchase'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Ats3DButton(
                            label: '+ Receipt',
                            icon: Icons.call_received,
                            color: kTealAccent,
                            expanded: true,
                            onPressed: () => _openVoucher('Receipt'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Ats3DButton(
                            label: '+ Payment',
                            icon: Icons.call_made,
                            color: kNavyPrimary,
                            expanded: true,
                            onPressed: () => _openVoucher('Payment'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Ats3DButton(
                      label: 'Reports, GST & Tally XML',
                      icon: Icons.assessment,
                      color: kNavyPrimary,
                      expanded: true,
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReportsScreen(company: _activeCompany, fyYear: _fyYear),
                          ),
                        );
                        await _loadDashboardData();
                      },
                    ),
                    const SizedBox(height: 8),
                    Ats3DButton(
                      label: 'PDF / Bank Statement Import',
                      icon: Icons.picture_as_pdf,
                      color: kTealAccent,
                      expanded: true,
                      onPressed: () async {
                        final imported = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SmartPdfAndBankImportScreen(
                              companyId: (_activeCompany['id'] as int?) ?? 1,
                              fyYear: _fyYear,
                            ),
                          ),
                        );
                        if (imported == true) await _loadDashboardData();
                      },
                    ),
                    const SizedBox(height: 8),
                    Ats3DButton(
                      label: 'Masters, Company & UI Settings',
                      icon: Icons.settings,
                      color: kNavyPrimary,
                      expanded: true,
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SecondaryMastersAndSettingsScreen(
                              company: _activeCompany,
                              onCompanyUpdated: _loadDashboardData,
                            ),
                          ),
                        );
                        await _loadDashboardData();
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
