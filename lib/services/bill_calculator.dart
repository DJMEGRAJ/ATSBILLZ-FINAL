import '../core/app_theme_and_3d.dart';
import '../models/bill_models.dart';

class BillSummary {
  final double taxableTotal;
  final double cgstTotal;
  final double sgstTotal;
  final double igstTotal;
  final double gstTotal;
  final double grandTotal;
  final bool isInterState;

  const BillSummary({
    required this.taxableTotal,
    required this.cgstTotal,
    required this.sgstTotal,
    required this.igstTotal,
    required this.gstTotal,
    required this.grandTotal,
    required this.isInterState,
  });
}

class BillCalculator {
  static BillSummary calculate({
    required List<BillLineItem> items,
    required int companyStateCode,
    required int buyerStateCode,
    bool roundGrandTotal = false,
  }) {
    final interState = companyStateCode != buyerStateCode;
    double taxable = 0.0;
    double gst = 0.0;

    for (final line in items) {
      taxable += line.taxableAmount;
      gst += line.gstAmount;
    }

    final cgst = interState ? 0.0 : gst / 2.0;
    final sgst = interState ? 0.0 : gst / 2.0;
    final igst = interState ? gst : 0.0;
    final rawTotal = taxable + gst;
    final finalTotal = roundGrandTotal ? rawTotal.roundToDouble() : rawTotal;

    return BillSummary(
      taxableTotal: taxable,
      cgstTotal: cgst,
      sgstTotal: sgst,
      igstTotal: igst,
      gstTotal: gst,
      grandTotal: finalTotal,
      isInterState: interState,
    );
  }

  static RowMap buildRowMapFromInvoice(InvoiceData inv) {
    final summary = calculate(
      items: inv.items,
      companyStateCode: inv.companyStateCode,
      buyerStateCode: inv.buyerStateCode,
    );
    return <String, dynamic>{
      'voucher_no': inv.invoiceNumber,
      'voucher_date': inv.invoiceDate,
      'voucher_type': inv.voucherType,
      'party_name': inv.buyerName,
      'party_gstin': inv.buyerGstin,
      'taxable_amount': summary.taxableTotal,
      'cgst_amount': summary.cgstTotal,
      'sgst_amount': summary.sgstTotal,
      'igst_amount': summary.igstTotal,
      'total_amount': summary.grandTotal,
      'is_cancelled': inv.isCancelled ? 1 : 0,
    };
  }
}
