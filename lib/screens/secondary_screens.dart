import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme_and_3d.dart';
import '../services/app_database_service.dart';
import '../services/cloud_sync_service.dart';

class SecondaryMastersAndSettingsScreen extends StatefulWidget {
  final RowMap company;
  final VoidCallback? onCompanyUpdated;

  const SecondaryMastersAndSettingsScreen({
    super.key,
    required this.company,
    this.onCompanyUpdated,
  });

  @override
  State<SecondaryMastersAndSettingsScreen> createState() => _SecondaryMastersAndSettingsScreenState();
}

class _SecondaryMastersAndSettingsScreenState extends State<SecondaryMastersAndSettingsScreen> {
  List<RowMap> _parties = [];
  List<RowMap> _items = [];
  bool _loading = true;
  double _fontScale = 1.0;
  bool _darkCards = false;

  @override
  void initState() {
    super.initState();
    _fontScale = appFontScaleNotifier.value;
    _darkCards = darkColourfulCardsNotifier.value;
    _loadMasters();
  }

  Future<void> _loadMasters() async {
    setState(() => _loading = true);
    try {
      final compId = widget.company['id'] as int?;
      final pList = await AppDatabase.instance.getParties(companyId: compId);
      final iList = await AppDatabase.instance.getItems(companyId: compId);
      if (!mounted) return;
      setState(() {
        _parties = pList;
        _items = iList;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showAddPartyDialog() async {
    final nameCtrl = TextEditingController();
    final gstinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Party / Ledger', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Party Name', isDense: true)),
            const SizedBox(height: 8),
            TextField(
              controller: gstinCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'GSTIN (Optional)', isDense: true),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile (Optional)', isDense: true),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      await AppDatabase.instance.insertOrUpdateParty({
        'company_id': widget.company['id'],
        'name': nameCtrl.text.trim(),
        'gstin': gstinCtrl.text.trim().toUpperCase(),
        'phone': phoneCtrl.text.trim(),
        'state_name': 'Maharashtra',
        'state_code': 27,
      });
      await _loadMasters();
      if (mounted) showAppSnack(context, 'पार्टी सेव्ह झाली!');
    }
  }

  Future<void> _showAddItemDialog() async {
    final nameCtrl = TextEditingController();
    final hsnCtrl = TextEditingController();
    final rateCtrl = TextEditingController(text: '0');
    final gstCtrl = TextEditingController(text: '18');
    final qtyCtrl = TextEditingController(text: '0');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Stock Item', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Item Name', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: hsnCtrl, decoration: const InputDecoration(labelText: 'HSN Code', isDense: true)),
              const SizedBox(height: 8),
              TextField(
                controller: rateCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Sale Rate (₹)', isDense: true),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: gstCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'GST %', isDense: true),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Opening Qty', isDense: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      await AppDatabase.instance.insertOrUpdateItem({
        'company_id': widget.company['id'],
        'name': nameCtrl.text.trim(),
        'hsn_code': hsnCtrl.text.trim(),
        'sale_rate': double.tryParse(rateCtrl.text.trim()) ?? 0.0,
        'gst_rate': double.tryParse(gstCtrl.text.trim()) ?? 18.0,
        'opening_qty': double.tryParse(qtyCtrl.text.trim()) ?? 0.0,
      });
      await _loadMasters();
      if (mounted) showAppSnack(context, 'आयटम सेव्ह झाला!');
    }
  }

  Future<void> _saveUiPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('ui_font_scale', _fontScale);
    await prefs.setBool('dark_colourful_cards', _darkCards);
    appFontScaleNotifier.value = _fontScale;
    darkColourfulCardsNotifier.value = _darkCards;
    if (mounted) showAppSnack(context, 'सेटिंग्ज सेव्ह झाली!');
  }

  Future<void> _syncNow() async {
    await CloudServerService.instance.pushActivatedCompanyToCloud(widget.company);
    await CloudServerService.instance.reconcileLicenseAndSync();
    widget.onCompanyUpdated?.call();
    if (mounted) showAppSnack(context, 'कंपनी डेटा सिंक पूर्ण झाले!');
  }

  @override
  Widget build(BuildContext context) {
    final compName = (widget.company['name'] ?? 'Company').toString();
    final compGstin = (widget.company['gstin'] ?? '').toString();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: kSkyBg,
        appBar: AppBar(
          backgroundColor: kNavyHeader,
          foregroundColor: Colors.white,
          title: const Text('Masters, Company & Settings', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amberAccent,
            tabs: [
              Tab(text: 'Parties'),
              Tab(text: 'Items'),
              Tab(text: 'Company & UI'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Ats3DButton(
                          label: '+ Add Party / Ledger',
                          icon: Icons.person_add,
                          color: kNavyPrimary,
                          expanded: true,
                          onPressed: _showAddPartyDialog,
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            itemCount: _parties.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final p = _parties[i];
                              return Ats3DCard(
                                accent: kNavyPrimary,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Text(
                                  '${p['name'] ?? ''}  ${(p['gstin'] ?? '').toString().isNotEmpty ? "• ${p['gstin']}" : ""}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      children: [
                        Ats3DButton(
                          label: '+ Add Stock Item',
                          icon: Icons.add_box,
                          color: kTealAccent,
                          expanded: true,
                          onPressed: _showAddItemDialog,
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            itemCount: _items.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final it = _items[i];
                              final rt = ((it['sale_rate'] ?? 0.0) as num).toDouble();
                              final gst = ((it['gst_rate'] ?? 18.0) as num).toDouble();
                              return Ats3DCard(
                                accent: kTealAccent,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Text(
                                  '${it['name'] ?? ''}  •  ₹${rt.toStringAsFixed(2)}  •  GST ${gst.toStringAsFixed(0)}%',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Ats3DCard(
                          accent: kNavyPrimary,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Active Company: $compName',
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: kNavyHeader)),
                              if (compGstin.isNotEmpty) Text('GSTIN: $compGstin', style: const TextStyle(fontSize: 12)),
                              const SizedBox(height: 10),
                              Ats3DButton(
                                label: 'Sync Company Now',
                                icon: Icons.sync,
                                color: kTealAccent,
                                expanded: true,
                                onPressed: _syncNow,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Ats3DCard(
                          accent: kTealAccent,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Appearance Settings',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: kNavyHeader)),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Dark Colourful 3D Cards', style: TextStyle(fontSize: 12.5)),
                                value: _darkCards,
                                onChanged: (v) => setState(() => _darkCards = v),
                              ),
                              Text('Font Scale: ${_fontScale.toStringAsFixed(2)}x', style: const TextStyle(fontSize: 12)),
                              Slider(
                                value: _fontScale,
                                min: 0.85,
                                max: 1.30,
                                onChanged: (v) => setState(() => _fontScale = v),
                              ),
                              Ats3DButton(
                                label: 'Save Appearance',
                                icon: Icons.check_circle_outline,
                                color: kNavyPrimary,
                                expanded: true,
                                onPressed: _saveUiPrefs,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
