import '../core/app_theme_and_3d.dart';

class ParsedBankEntry {
  final String date;
  final String narration;
  final double debit;
  final double credit;

  const ParsedBankEntry({
    required this.date,
    required this.narration,
    this.debit = 0.0,
    this.credit = 0.0,
  });
}

class PdfBankImportService {
  static List<ParsedBankEntry> parseRawLines(List<String> lines) {
    final result = <ParsedBankEntry>[];
    final dateRegex = RegExp(r'(\d{2}[/-]\d{2}[/-]\d{2,4})');
    final numRegex = RegExp(r'(-?\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?)');

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final dateMatch = dateRegex.firstMatch(line);
      if (dateMatch == null) continue;

      final normDate = normalizeToDdMmYyyy(dateMatch.group(1)!);
      final afterDate = line.substring(dateMatch.end).trim();
      final matches = numRegex.allMatches(afterDate).toList();
      if (matches.isEmpty) continue;

      final lastVal = double.tryParse(matches.last.group(1)!.replaceAll(',', '')) ?? 0.0;
      final isCredit = line.toUpperCase().contains('CR') || line.toUpperCase().contains('DEP');

      result.add(
        ParsedBankEntry(
          date: normDate,
          narration: afterDate.replaceAll(matches.last.group(1)!, '').trim(),
          debit: isCredit ? 0.0 : lastVal.abs(),
          credit: isCredit ? lastVal.abs() : 0.0,
        ),
      );
    }
    return result;
  }

  static List<RowMap> toVoucherDrafts(List<ParsedBankEntry> entries, {required int companyId, required String fyYear}) {
    return entries
        .map(
          (e) => <String, dynamic>{
            'company_id': companyId,
            'voucher_type': e.credit > 0 ? 'Receipt' : 'Payment',
            'voucher_no': '',
            'voucher_date': e.date,
            'fy_year': fyYear,
            'party_name': e.narration.isEmpty ? 'Bank Entry' : e.narration,
            'party_gstin': '',
            'taxable_amount': e.credit > 0 ? e.credit : e.debit,
            'cgst_amount': 0.0,
            'sgst_amount': 0.0,
            'igst_amount': 0.0,
            'total_amount': e.credit > 0 ? e.credit : e.debit,
            'payment_mode': 'Bank',
            'remarks': e.narration,
            'is_cancelled': 0,
          },
        )
        .toList();
  }
}
