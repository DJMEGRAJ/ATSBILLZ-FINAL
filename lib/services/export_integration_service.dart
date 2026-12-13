import '../core/app_theme_and_3d.dart';
import 'app_database_service.dart';

class ExportIntegrationService {
  ExportIntegrationService._();
  static final ExportIntegrationService instance = ExportIntegrationService._();

  String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  String buildTallyVouchersXml(List<RowMap> vouchers, {String companyName = ''}) {
    final buf = StringBuffer();
    buf.writeln('<ENVELOPE>');
    buf.writeln('  <HEADER><TALLYREQUEST>Import Data</TALLYREQUEST></HEADER>');
    buf.writeln('  <BODY>');
    buf.writeln('    <IMPORTDATA>');
    buf.writeln('      <REQUESTDESC><REPORTNAME>Vouchers</REPORTNAME></REQUESTDESC>');
    buf.writeln('      <REQUESTDATA>');

    for (final v in vouchers) {
      if ((v['is_cancelled'] ?? 0) == 1) continue;
      final vType = _escapeXml((v['voucher_type'] ?? 'Sales').toString());
      final vDate = _escapeXml((v['voucher_date'] ?? '').toString());
      final vNo = _escapeXml((v['voucher_no'] ?? '').toString());
      final party = _escapeXml((v['party_name'] ?? 'Cash').toString());
      final total = ((v['total_amount'] ?? 0.0) as num).toDouble();

      buf.writeln('        <TALLYMESSAGE xmlns:UDF="TallyUDF">');
      buf.writeln('          <VOUCHER VCHTYPE="$vType" ACTION="Create">');
      buf.writeln('            <DATE>$vDate</DATE>');
      buf.writeln('            <VOUCHERNUMBER>$vNo</VOUCHERNUMBER>');
      buf.writeln('            <PARTYLEDGERNAME>$party</PARTYLEDGERNAME>');
      if (companyName.trim().isNotEmpty) {
        buf.writeln('            <NARRATION>${_escapeXml(companyName)} - $vNo</NARRATION>');
      }
      buf.writeln('            <ALLLEDGERENTRIES.LIST>');
      buf.writeln('              <LEDGERNAME>$party</LEDGERNAME>');
      buf.writeln('              <AMOUNT>${total.toStringAsFixed(2)}</AMOUNT>');
      buf.writeln('            </ALLLEDGERENTRIES.LIST>');
      buf.writeln('          </VOUCHER>');
      buf.writeln('        </TALLYMESSAGE>');
    }

    buf.writeln('      </REQUESTDATA>');
    buf.writeln('    </IMPORTDATA>');
    buf.writeln('  </BODY>');
    buf.writeln('</ENVELOPE>');
    return buf.toString();
  }

  String buildCsvFromRows(List<RowMap> rows, List<String> columns) {
    final buf = StringBuffer();
    buf.writeln(columns.join(','));
    for (final r in rows) {
      final cells = columns.map((col) {
        final val = (r[col] ?? '').toString().replaceAll('"', '""');
        return '"$val"';
      }).toList();
      buf.writeln(cells.join(','));
    }
    return buf.toString();
  }

  Future<String> exportCompanyVouchersTallyXml({int? companyId, String? fyYear, String companyName = ''}) async {
    final rows = await AppDatabase.instance.getVouchers(companyId: companyId, fyYear: fyYear);
    return buildTallyVouchersXml(rows, companyName: companyName);
  }
}
