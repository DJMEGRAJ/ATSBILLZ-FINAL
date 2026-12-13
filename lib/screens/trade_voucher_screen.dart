import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme_and_3d.dart';
import '../models/bill_models.dart';
import '../services/app_database_service.dart';
import '../services/bill_calculator.dart';
import '../services/cloud_sync_service.dart';
import '../services/invoice_pdf_generator.dart';
import 'voucher_pickers_and_import.dart';

class TradeVoucherScreen extends StatefulWidget {
  final String voucherType;
  final RowMap company;
  final String fyYear;
  final RowMap? editVoucher;
  final VoidCallback? onSaved;

  const TradeVoucherScreen({
    super.key,
    required this.voucherType,
    required this.company,
    required this.fyYear,
    this.editVoucher,
    this.onSaved,
  });

  @override
  State<TradeVoucherScreen> createState() => _TradeVoucherScreenState();
}

class _TradeVoucherScreenState extends State<TradeVoucherScreen> {
  final _voucherNoCtrl = TextEditingController();
  final _voucherDateCtrl = TextEditingController();
  final _partyNameCtrl = TextEditingController();
  final _partyGstinCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();
  final _directAmountCtrl = TextEditingController();

  String _paymentMode = 'Cash';
  int _partyStateCode = 27;
  bool _saving = false;
  bool _manualAmountEdited = false;

  List<RowMap> _masterParties = [];
  List<RowMap> _masterItems = [];
  final List> _addedRows = [];
  final List<TextEditingController> _qtyControllers = [];
  final List<TextEditingController> _rateControllers = [];

  bool get _isItemVoucher =>
      widget.voucherType.toLowerCase().contains('sale') ||
      widget.voucherType.toLowerCase().contains('purch') ||
      widget.voucherType.toLowerCase().contains('credit') ||
      widget.voucherType.toLowerCase().contains('debit');

  @override
  void initState() {
    super.initState();
    final nowStr = formatDdMmYyyy(DateTime.now());
    _voucherDateCtrl.text = widget.editVoucher?['voucher_date']?.toString() ?? nowStr;
    _partyNameCtrl.text = widget.editVoucher?['party_name']?.toString() ?? '';
    _partyGstinCtrl.text = widget.editVoucher?['party_gstin']?.toString() ?? '';
    _remarksCtrl.text = widget.editVoucher?['remarks']?.toString() ?? '';
    _paymentMode = widget.editVoucher?['payment_mode']?.toString() ?? 'Cash';

    final existingAmt = ((widget.editVoucher?['total_amount'] ?? 0.0) as num).toDouble();
    if (existingAmt > 0) {
      _directAmountCtrl.text = existingAmt.toStringAsFixed(2);
    }

    _initVoucherNumberAndMasters();
  }

  @override
  void dispose() {
    _voucherNoCtrl.dispose();
    _voucherDateCtrl.dispose();
    _partyNameCtrl.dispose();
    _partyGstinCtrl.dispose();
    _remarksCtrl.dispose();
    _directAmountCtrl.dispose();
    for (final c in _qtyControllers) {
      c.dispose();
    }
    for (final c in _rateControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _initVoucherNumberAndMasters() async {
    final compId = widget.company['id'] as int?;
    final parties = await AppDatabase.instance.getParties(companyId: compId);
    final items = await AppDatabase.instance.getItems(companyId: compId);

    String vNo = widget.editVoucher?['voucher_no']?.toString() ?? '';
    if (vNo.trim().isEmpty && compId != null) {
      vNo = await CloudServerService.instance.allocateNextUniqueVoucherNumber(
        companyId: compId,
        voucherType: widget.voucherType,
        fyYear: widget.fyYear,
      );
    }

    if (!mounted) return;
    setState(() {
      _masterParties = parties;
      _masterItems = items;
      if (_voucherNoCtrl.text.trim().isEmpty) {
        _voucherNoCtrl.text = vNo;
      }
    });
  }

  double get _computedTaxable {
    if (!_isItemVoucher) {
      return double.tryParse(_directAmountCtrl.text.trim()) ?? 0.0;
    }
    double sum = 0.0;
    for (int i = 0; i < _addedRows.length; i++) {
      final qty = double.tryParse(_qtyControllers[i].text.trim()) ??
          ((_addedRows[i]['qty'] ?? 1.0) as num).toDouble();
      final rate = double.tryParse(_rateControllers[i].text.trim()) ??
          ((_addedRows[i]['rate'] ?? 0.0) as num).toDouble();
      sum += qty * rate;
    }
    return sum;
  }

  double get _computedGst {
    if (!_isItemVoucher) return 0.0;
    double gstSum = 0.0;
    for (int i = 0; i < _addedRows.length; i++) {
      final qty = double.tryParse(_qtyControllers[i].text.trim()) ??
          ((_addedRows[i]['qty'] ?? 1.0) as num).toDouble();
      final rate = double.tryParse(_rateControllers[i].text.trim()) ??
          ((_addedRows[i]['rate'] ?? 0.0) as num).toDouble();
      final gstPct = ((_addedRows[i]['gst_rate'] ?? 18.0) as num).toDouble();
      gstSum += (qty * rate) * (gstPct / 100.0);
    }
    return gstSum;
  }

  double get _computedGrandTotal {
    if (!_isItemVoucher) {
      return double.tryParse(_directAmountCtrl.text.trim()) ?? 0.0;
    }
    return _computedTaxable + _computedGst;
  }

  List<BillLineItem> _buildLineItems() {
    return List.generate(_addedRows.length, (i) {
      final r = _addedRows[i];
      final qty = double.tryParse(_qtyControllers[i].text.trim()) ??
          ((r['qty'] ?? 1.0) as num).toDouble();
      final rate = double.tryParse(_rateControllers[i].text.trim()) ??
          ((r['rate'] ?? 0.0) as num).toDouble();
      final gstPct = ((r['gst_rate'] ?? 18.0) as num).toDouble();
      return BillLineItem(
        name: (r['item_name'] ?? '').toString(),
        hsnCode: (r['hsn'] ?? '').toString(),
        qty: qty,
        unit: (r['uqc'] ?? 'Nos').toString(),
        baseRate: rate,
        gstPercent: gstPct,
      );
    });
  }

  InvoiceData _buildInvoiceData() {
    final compStateCode = ((widget.company['state_code'] ?? 27) as num).toInt();
    return InvoiceData(
      invoiceNumber: _voucherNoCtrl.text.trim(),
      invoiceDate: normalizeToDdMmYyyy(_voucherDateCtrl.text.trim()),
      voucherType: widget.voucherType,
      companyName: (widget.company['name'] ?? 'Company').toString(),
      companyAddress: (widget.company['address'] ?? '').toString(),
      companyState: (widget.company['state_name'] ?? 'Maharashtra').toString(),
      companyStateCode: compStateCode,
      companyGstin: (widget.company['gstin'] ?? '').toString(),
      buyerName: _partyNameCtrl.text.trim().isEmpty ? 'Cash Party' : _partyNameCtrl.text.trim(),
      buyerAddress: '',
      buyerState: 'Maharashtra',
      buyerStateCode: _partyStateCode,
      buyerGstin: _partyGstinCtrl.text.trim(),
      items: _buildLineItems(),
      remarks: _remarksCtrl.text.trim(),
      paymentMode: _paymentMode,
    );
  }

  Future<void> _openPartyPicker() async {
    if (_masterParties.isEmpty) {
      showAppSnack(context, 'कोणत्याही पार्टी नोंदवलेल्या नाहीत.');
      return;
    }
    final picked = await showDialog<RowMap>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select Party', style: TextStyle(fontWeight: FontWeight.bold)),
        children: _masterParties
            .map(
              (p) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, p),
                child: Text('${p['name'] ?? ''}  (${p['gstin'] ?? 'Unregistered'})'),
              ),
            )
            .toList(),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _partyNameCtrl.text = (picked['name'] ?? '').toString();
        _partyGstinCtrl.text = (picked['gstin'] ?? '').toString();
        _partyStateCode = ((picked['state_code'] ?? 27) as num).toInt();
      });
    }
  }

  Future<void> _openItemPicker() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => FullScreenItemPickerPage(
          items: _masterItems,
          initiallySelectedNames: _addedRows.map((r) => (r['item_name'] ?? '').toString()).toSet(),
          stockResolver: (it) => ((it['opening_qty'] ?? 0.0) as num).toDouble(),
          onItemTapped: (item) {
            final name = (item['name'] ?? '').toString();
            final idx = _addedRows.indexWhere((r) => (r['item_name'] ?? '').toString() == name);
            setState(() {
              if (idx >= 0) {
                final nextQ = (((_addedRows[idx]['qty'] ?? 1.0) as num).toDouble()) + 1.0;
                _addedRows[idx]['qty'] = nextQ;
                _qtyControllers[idx].text = nextQ.toStringAsFixed(0);
              } else {
                final rt = ((item['sale_rate'] ?? item['rate'] ?? 0.0) as num).toDouble();
                _addedRows.add({
                  'item_name': name,
                  'hsn': (item['hsn_code'] ?? item['hsn'] ?? '').toString(),
                  'uqc': (item['uqc'] ?? 'Nos').toString(),
                  'gst_rate': ((item['gst_rate'] ?? 18.0) as num).toDouble(),
                  'qty': 1.0,
                  'rate': rt,
                });
                _qtyControllers.add(TextEditingController(text: '1'));
                _rateControllers.add(TextEditingController(text: rt.toStringAsFixed(2)));
              }
            });
          },
        ),
      ),
    );
  }

  Future<void> _saveVoucher({bool printPdf = false}) async {
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final allowed = await isLicenseWriteAllowed(prefs);
      if (!allowed) {
        if (mounted) showAppSnack(context, 'लायसन्स वैधता संपली आहे. कृपया पुन्हा तपासा.');
        return;
      }

      final compId = widget.company['id'] as int?;
      final vNo = _voucherNoCtrl.text.trim();
      final vDate = normalizeToDdMmYyyy(_voucherDateCtrl.text.trim());
      final partyName = _partyNameCtrl.text.trim().isEmpty ? 'Cash' : _partyNameCtrl.text.trim();
      final compStateCode = ((widget.company['state_code'] ?? 27) as num).toInt();

      final summary = _isItemVoucher
          ? BillCalculator.calculate(
              items: _buildLineItems(),
              companyStateCode: compStateCode,
              buyerStateCode: _partyStateCode,
            )
          : null;

      final taxable = summary?.taxableTotal ?? _computedTaxable;
      final cgst = summary?.cgstTotal ?? 0.0;
      final sgst = summary?.sgstTotal ?? 0.0;
      final igst = summary?.igstTotal ?? 0.0;
      final total = summary?.grandTotal ?? _computedGrandTotal;

      final row = <String, dynamic>{
        if (widget.editVoucher?['id'] != null) 'id': widget.editVoucher!['id'],
        'company_id': compId,
        'voucher_type': widget.voucherType,
        'voucher_no': vNo,
        'voucher_date': vDate,
        'fy_year': widget.fyYear,
        'party_name': partyName,
        'party_gstin': _partyGstinCtrl.text.trim(),
        'taxable_amount': taxable,
        'cgst_amount': cgst,
        'sgst_amount': sgst,
        'igst_amount': igst,
        'total_amount': total,
        'payment_mode': _paymentMode,
        'remarks': _remarksCtrl.text.trim(),
        'is_cancelled': 0,
        'payload_json': {
          'items': _addedRows,
        },
      };

      await AppDatabase.instance.insertOrUpdateVoucher(row);
      if (compId != null && vNo.isNotEmpty) {
        await CloudServerService.instance.recordConsumedVoucherNumber(
          companyId: compId,
          voucherType: widget.voucherType,
          fyYear: widget.fyYear,
          voucherNo: vNo,
        );
      }

      if (printPdf && mounted) {
        await InvoicePdfGenerator.printOrShareInvoice(_buildInvoiceData());
      }

      if (!mounted) return;
      showAppSnack(context, '${widget.voucherType} व्हाउचर ($vNo) सेव्ह झाले!');
      widget.onSaved?.call();
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showAppSnack(context, 'व्हाउचर सेव्ह करताना एरर: $e');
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
        title: Text('${widget.voucherType} Voucher (${widget.fyYear})',
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Ats3DCard(
              accent: kNavyPrimary,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _voucherNoCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Voucher No',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _voucherDateCtrl,
                          decoration: InputDecoration(
                            labelText: 'Date (DD/MM/YYYY)',
                            border: const OutlineInputBorder(),
                            isDense: true,
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.calendar_today, size: 18),
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: parseDdMmYyyy(_voucherDateCtrl.text) ?? DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null && mounted) {
                                  setState(() => _voucherDateCtrl.text = DateFormat('dd/MM/yyyy').format(picked));
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _partyNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Party / Ledger Name',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Ats3DButton(
                        label: 'Select',
                        icon: Icons.person_search,
                        color: kTealAccent,
                        onPressed: _openPartyPicker,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _partyGstinCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Party GSTIN',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _paymentMode,
                          decoration: const InputDecoration(
                            labelText: 'Mode',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                            DropdownMenuItem(value: 'Bank', child: Text('Bank')),
                            DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                            DropdownMenuItem(value: 'Credit', child: Text('Credit')),
                          ],
                          onChanged: (v) => setState(() => _paymentMode = v ?? 'Cash'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_isItemVoucher) ...[
              Ats3DButton(
                label: '+ Add / Pick Items (${_addedRows.length})',
                icon: Icons.inventory_2,
                color: kTealAccent,
                expanded: true,
                onPressed: _openItemPicker,
              ),
              const SizedBox(height: 8),
              for (int i = 0; i < _addedRows.length; i++)
                Ats3DCard(
                  accent: kTealAccent,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              (_addedRows[i]['item_name'] ?? '').toString(),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () {
                              setState(() {
                                _addedRows.removeAt(i);
                                _qtyControllers.removeAt(i).dispose();
                                _rateControllers.removeAt(i).dispose();
                              });
                            },
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _qtyControllers[i],
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Qty', isDense: true, border: OutlineInputBorder()),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _rateControllers[i],
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Rate', isDense: true, border: OutlineInputBorder()),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ] else ...[
              Ats3DCard(
                accent: kLightGreenBorder,
                child: TextField(
                  controller: _directAmountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() => _manualAmountEdited = true),
                  decoration: InputDecoration(
                    labelText: 'Amount (₹)',
                    filled: true,
                    fillColor: _manualAmountEdited ? kLightGreenInput : Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: _manualAmountEdited ? kLightGreenBorder : Colors.grey,
                        width: _manualAmountEdited ? 1.6 : 1.0,
                      ),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Ats3DCard(
              accent: kNavyPrimary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Taxable: ₹${_computedTaxable.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12.5)),
                  Text('GST: ₹${_computedGst.toStringAsFixed(2)}', style: const TextStyle(fontSize: 12.5)),
                  const Divider(),
                  Text(
                    'Grand Total: ₹${_computedGrandTotal.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: kNavyHeader),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _remarksCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Narration / Remarks',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Ats3DButton(
                    label: _saving ? 'Saving...' : 'Save Voucher',
                    icon: Icons.save,
                    color: kNavyPrimary,
                    expanded: true,
                    onPressed: _saving ? null : () => _saveVoucher(printPdf: false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Ats3DButton(
                    label: 'Save & PDF',
                    icon: Icons.picture_as_pdf,
                    color: kTealAccent,
                    expanded: true,
                    onPressed: _saving ? null : () => _saveVoucher(printPdf: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
