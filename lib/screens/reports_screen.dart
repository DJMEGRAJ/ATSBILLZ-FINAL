import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_theme_and_3d.dart';
import '../services/app_database_service.dart';
import '../services/export_integration_service.dart';

class ReportsScreen extends StatefulWidget {
  final RowMap company;
  final String fyYear;

  const ReportsScreen({
    super.key,
    required this.company,
    required this.fyYear,
  });

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _loading = true;
  String _selectedType = 'All';
  List<RowMap> _vouchers = [];

  @override
  void initState() {
    super.initState();
    _loadVouchers();
  }

  Future<void> _loadVouchers() async {
    setState(() => _loading = true);
    try {
      final compId = widget.company['id'] as int?;
      final rows = await AppDatabase.instance.getVouchers(
        companyId: compId,
        voucherType: _selectedType,
        fyYear: widget.fyYear,
      );
      if (!mounted) return;
      setState(() {
        _vouchers = rows;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _totalTaxable => _vouchers.fold(
        0.0,
        (sum, r) => (r['is_cancelled'] ?? 0) == 1 ? sum : sum + (((r['taxable_amount'] ?? 0.0) as num).toDouble()),
      );

  double get _totalGst => _vouchers.fold(
        0.0,
        (sum, r) {
          if ((r['is_cancelled'] ?? 0) == 1) return sum;
          final c = ((r['cgst_amount'] ?? 0.0) as num).toDouble();
          final s = ((r['sgst_amount'] ?? 0.0) as num).toDouble();
          final i = ((r['igst_amount'] ?? 0.0) as num).toDouble();
          return sum + c + s + i;
        },
      );

  double get _totalAmount => _vouchers.fold(
        0.0,
        (sum, r) => (r['is_cancelled'] ?? 0) == 1 ? sum : sum + (((r['total_amount'] ?? 0.0) as num).toDouble()),
      );

  Future<void> _copyTallyXml() async {
    final compName = (widget.company['name'] ?? '').toString();
    final xml = ExportIntegrationService.instance.buildTallyVouchersXml(_vouchers, companyName: compName);
    await Clipboard.setData(ClipboardData(text: xml));
    if (!mounted) return;
    showAppSnack(context, 'Tally XML क्लिपबोर्डवर कॉपी झाले!');
  }

  @override
  Widget build(BuildContext context) {
    final types = ['All', 'Sales', 'Purchase', 'Receipt', 'Payment'];

    return Scaffold(
      backgroundColor: kSkyBg,
      appBar: AppBar(
        backgroundColor: kNavyHeader,
        foregroundColor: Colors.white,
        title: Text('Reports & GST (${widget.fyYear})', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadVouchers,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: types.map((t) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Ats3DChip(
                      label: t,
                      selected: _selectedType == t,
                      onTap: () {
                        setState(() => _selectedType = t);
                        _loadVouchers();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            Ats3DCard(
              accent: kNavyPrimary,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Vouchers: ${_vouchers.length}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                      Text('Taxable: ₹${_totalTaxable.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5)),
                      Text('GST: ₹${_totalGst.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11.5)),
                      Text('Total: ₹${_totalAmount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, color: kNavyHeader)),
                    ],
                  ),
                  Ats3DButton(
                    label: 'Tally XML',
                    icon: Icons.code,
                    color: kTealAccent,
                    onPressed: _copyTallyXml,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _vouchers.isEmpty
                      ? const Center(child: Text('निवडलेल्या फिल्टरसाठी व्हाउचर्स नाहीत.', style: TextStyle(color: Colors.black54)))
                      : ListView.separated(
                          itemCount: _vouchers.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final r = _vouchers[idx];
                            final vType = (r['voucher_type'] ?? '').toString();
                            final vNo = (r['voucher_no'] ?? '').toString();
                            final vDate = (r['voucher_date'] ?? '').toString();
                            final party = (r['party_name'] ?? '').toString();
                            final amt = ((r['total_amount'] ?? 0.0) as num).toDouble();
                            return Ats3DCard(
                              accent: kTealAccent,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('$vType  •  $vNo', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                                        Text('$party  |  $vDate', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '₹${amt.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: kNavyHeader),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
