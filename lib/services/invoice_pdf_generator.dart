import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/app_theme_and_3d.dart';
import '../models/bill_models.dart';
import 'bill_calculator.dart';

class InvoicePdfGenerator {
  static Future<Uint8List> buildInvoicePdfBytes(InvoiceData invoice) async {
    final pdf = pw.Document();
    final summary = BillCalculator.calculate(
      items: invoice.items,
      companyStateCode: invoice.companyStateCode,
      buyerStateCode: invoice.buyerStateCode,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    invoice.companyName,
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                  ),
                  if (invoice.companyAddress.isNotEmpty)
                    pw.Text(invoice.companyAddress, style: const pw.TextStyle(fontSize: 9.5)),
                  if (invoice.companyGstin.isNotEmpty)
                    pw.Text('GSTIN: ${invoice.companyGstin}', style: const pw.TextStyle(fontSize: 9.5)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    invoice.voucherType.toUpperCase(),
                    style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text('No: ${invoice.invoiceNumber}', style: const pw.TextStyle(fontSize: 9.5)),
                  pw.Text('Date: ${invoice.invoiceDate}', style: const pw.TextStyle(fontSize: 9.5)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Divider(),
          pw.Text('Billed To: ${invoice.buyerName}', style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
          if (invoice.buyerAddress.isNotEmpty)
            pw.Text(invoice.buyerAddress, style: const pw.TextStyle(fontSize: 9)),
          if (invoice.buyerGstin.isNotEmpty)
            pw.Text('GSTIN: ${invoice.buyerGstin}', style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: const ['Item', 'HSN', 'Qty', 'Unit', 'Rate', 'GST %', 'Amount'],
            data: invoice.items
                .map(
                  (it) => [
                    it.name,
                    it.hsnCode,
                    it.qty.toStringAsFixed(2),
                    it.unit,
                    it.baseRate.toStringAsFixed(2),
                    '${it.gstPercent.toStringAsFixed(1)}%',
                    it.taxableAmount.toStringAsFixed(2),
                  ],
                )
                .toList(),
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Taxable Value: ${summary.taxableTotal.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10)),
                if (summary.isInterState)
                  pw.Text('IGST: ${summary.igstTotal.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10))
                else ...[
                  pw.Text('CGST: ${summary.cgstTotal.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('SGST: ${summary.sgstTotal.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10)),
                ],
                pw.SizedBox(height: 4),
                pw.Text(
                  'Grand Total: ${summary.grandTotal.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          if (invoice.remarks.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text('Remarks: ${invoice.remarks}', style: const pw.TextStyle(fontSize: 9)),
          ],
          pw.SizedBox(height: 16),
          pw.Text(invoice.customDeclaration, style: const pw.TextStyle(fontSize: 8.5)),
        ],
      ),
    );

    return pdf.save();
  }

  static Future<void> printOrShareInvoice(InvoiceData invoice) async {
    final bytes = await buildInvoicePdfBytes(invoice);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  static Future<void> exportCsvRow(RowMap row) async {
    // Placeholder hook for callers passing RowMap summary data
    if (row.isEmpty) return;
  }
}
