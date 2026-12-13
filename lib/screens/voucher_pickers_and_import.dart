import 'package:flutter/material.dart';
import '../core/app_theme_and_3d.dart';
import '../services/app_database_service.dart';
import '../services/pdf_bank_import_service.dart';

class FullScreenItemPickerPage extends StatefulWidget {
  final List<RowMap> items;
  final Set<String> initiallySelectedNames;
  final double Function(RowMap item)? stockResolver;
  final void Function(RowMap item) onItemTapped;

  const FullScreenItemPickerPage({
    super.key,
    required this.items,
    this.initiallySelectedNames = const <String>{},
    this.stockResolver,
    required this.onItemTapped,
  });

  @override
  State<FullScreenItemPickerPage> createState() => _FullScreenItemPickerPageState();
}

class _FullScreenItemPickerPageState extends State<FullScreenItemPickerPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  late final Set<String> _selectedNames;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selectedNames = Set<String>.from(widget.initiallySelectedNames);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items.where((it) {
      if (_query.isEmpty) return true;
      final name = (it['name'] ?? '').toString().toLowerCase();
      final hsn = (it['hsn_code'] ?? it['hsn'] ?? '').toString().toLowerCase();
      return name.contains(_query) || hsn.contains(_query);
    }).toList();

    return Scaffold(
      backgroundColor: kSkyBg,
      appBar: AppBar(
        backgroundColor: kNavyHeader,
        foregroundColor: Colors.white,
        title: const Text('Select Items', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.check, color: Colors.white),
            label: const Text('Done', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              controller: _searchCtrl,
              autofocus: true,
              onChanged: (val) => setState(() => _query = val.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search item name or HSN...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('कोणतेही आयटम सापडले नाहीत.', style: TextStyle(color: Colors.black54)))
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, idx) {
                      final item = filtered[idx];
                      final name = (item['name'] ?? '').toString();
                      final hsn = (item['hsn_code'] ?? item['hsn'] ?? '').toString();
                      final rate = ((item['sale_rate'] ?? item['rate'] ?? 0.0) as num).toDouble();
                      final gst = ((item['gst_rate'] ?? 18.0) as num).toDouble();
                      final stock = widget.stockResolver != null
                          ? widget.stockResolver!(item)
                          : ((item['opening_qty'] ?? 0.0) as num).toDouble();
                      final isSelected = _selectedNames.contains(name);

                      return Ats3DCard(
                        accent: isSelected ? kLightGreenBorder : kNavyPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        onTap: () {
                          setState(() => _selectedNames.add(name));
                          widget.onItemTapped(item);
                          showAppSnack(context, '$name जोडले गेले', short: true);
                        },
                        child: Row(
                          children: [
                            Icon(
                              isSelected ? Icons.check_circle : Icons.add_circle_outline,
                              color: isSelected ? kLightGreenBorder : kNavyPrimary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: kNavyHeader),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'HSN: ${hsn.isEmpty ? '-' : hsn}  |  GST: ${gst.toStringAsFixed(0)}%  |  Stock: ${stock.toStringAsFixed(2)}',
                                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '₹${rate.toStringAsFixed(2)}',
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: kTealAccent),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class SmartPdfAndBankImportScreen extends StatefulWidget {
  final int companyId;
  final String fyYear;

  const SmartPdfAndBankImportScreen({
    super.key,
    required this.companyId,
    required this.fyYear,
  });

  @override
  State<SmartPdfAndBankImportScreen> createState() => _SmartPdfAndBankImportScreenState();
}

class _SmartPdfAndBankImportScreenState extends State<SmartPdfAndBankImportScreen> {
  final TextEditingController _rawTextCtrl = TextEditingController();
  List<ParsedBankEntry> _parsed = [];
  bool _saving = false;

  @override
  void dispose() {
    _rawTextCtrl.dispose();
    super.dispose();
  }

  void _parseText() {
    final lines = _rawTextCtrl.text.split('\n');
    setState(() {
      _parsed = PdfBankImportService.parseRawLines(lines);
    });
    if (_parsed.isEmpty) {
      showAppSnack(context, 'तारीख आणि रक्कम असलेल्या ओळी सापडल्या नाहीत.');
    }
  }

  Future<void> _importVouchers() async {
    if (_parsed.isEmpty) return;
    setState(() => _saving = true);
    try {
      final drafts = PdfBankImportService.toVoucherDrafts(
        _parsed,
        companyId: widget.companyId,
        fyYear: widget.fyYear,
      );
      int count = 0;
      for (final d in drafts) {
        count++;
        d['voucher_no'] = 'BNK-${DateTime.now().millisecondsSinceEpoch % 10000}-$count';
        await AppDatabase.instance.insertOrUpdateVoucher(d);
      }
      if (!mounted) return;
      showAppSnack(context, '$count बँक व्हाउचर्स यशस्वी इम्पोर्ट झाले!');
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kSkyBg,
      appBar: AppBar(
        backgroundColor: kNavyHeader,
        foregroundColor: Colors.white,
        title: const Text('Smart PDF / Bank Statement Import', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Ats3DCard(
              accent: kTealAccent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'बँक स्टेटमेंट किंवा PDF मधील ओळी येथे पेस्ट करा (उदा. 12/04/2026 NEFT ABC Traders 15000.00 CR):',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: kNavyHeader),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _rawTextCtrl,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      hintText: 'DD/MM/YYYY Narration Amount CR/DR',
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Ats3DButton(
                    label: 'Parse Entries',
                    icon: Icons.analytics_outlined,
                    color: kTealAccent,
                    expanded: true,
                    onPressed: _parseText,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _parsed.isEmpty
                  ? const Center(child: Text('प्रिव्ह्यू येथे दिसेल.', style: TextStyle(color: Colors.black54)))
                  : ListView.builder(
                      itemCount: _parsed.length,
                      itemBuilder: (_, idx) {
                        final e = _parsed[idx];
                        final isCr = e.credit > 0;
                        return Card(
                          child: ListTile(
                            dense: true,
                            title: Text(e.narration.isEmpty ? 'Bank Entry' : e.narration, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('Date: ${e.date}  |  Type: ${isCr ? 'Receipt (CR)' : 'Payment (DR)'}'),
                            trailing: Text(
                              '₹${(isCr ? e.credit : e.debit).toStringAsFixed(2)}',
                              style: TextStyle(fontWeight: FontWeight.w900, color: isCr ? Colors.green.shade700 : Colors.red.shade700),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (_parsed.isNotEmpty)
              Ats3DButton(
                label: _saving ? 'Importing...' : 'Import ${_parsed.length} Vouchers',
                icon: Icons.cloud_download,
                color: kNavyPrimary,
                expanded: true,
                onPressed: _saving ? null : _importVouchers,
              ),
          ],
        ),
      ),
    );
  }
}
