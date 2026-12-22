import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/transaction_model.dart';

/// توليد وطباعة مناشيت كشف الحساب الرسمي (أحمد الساعاتي لتوزيع الرواتب)
class LetterheadPdfService {
  static Future<void> printStatement({
    required String letterhead,
    required List<AccountingTx> transactions,
    String recipientNote = '',
  }) async {
    final font = await PdfGoogleFonts.cairoRegular();
    final fontBold = await PdfGoogleFonts.cairoBold();
    final doc = pw.Document();
    final totals = BalanceTotals.fromList(transactions);
    final usdFmt = NumberFormat('#,##0.00', 'en_US');
    final iqdFmt = NumberFormat('#,##0', 'en_US');
    final now = DateTime.now();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: fontBold),
        margin: const pw.EdgeInsets.all(24),
        build: (context) => [
          // Official Letterhead Header (مناشيت)
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColor.fromInt(0xFF0B4A36), width: 2.5),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'أحمد الساعاتي',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 20,
                        color: const PdfColor.fromInt(0xFF0B4A36),
                      ),
                    ),
                    pw.Text(
                      letterhead,
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 12,
                        color: const PdfColor.fromInt(0xFFA67717),
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('التاريخ: ${DateFormat('yyyy-MM-dd').format(now)}',
                        style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('الوقت: ${DateFormat('hh:mm a').format(now)}',
                        style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('عدد الحركات: ${transactions.length}',
                        style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              ],
            ),
          ),
          if (recipientNote.trim().isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFF6F9F7),
                border: pw.Border.all(color: const PdfColor.fromInt(0xFFD6E0DB)),
              ),
              child: pw.Text(recipientNote,
                  style: pw.TextStyle(font: fontBold, fontSize: 10)),
            ),
          ],
          pw.SizedBox(height: 12),
          // Summary Boxes
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFF3F8F5),
                    border: pw.Border.all(color: const PdfColor.fromInt(0xFF0B4A36)),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('ملخص الدولار الأمريكي (USD)',
                          style: pw.TextStyle(font: fontBold, fontSize: 10)),
                      pw.Text('الداخل: \$${usdFmt.format(totals.usdIn)}',
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('الخارج: \$${usdFmt.format(totals.usdOut)}',
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('الصافي: \$${usdFmt.format(totals.usdNet)}',
                          style: pw.TextStyle(font: fontBold, fontSize: 10)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFFBF8F0),
                    border: pw.Border.all(color: const PdfColor.fromInt(0xFFC9962E)),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('ملخص الدينار العراقي (IQD)',
                          style: pw.TextStyle(font: fontBold, fontSize: 10)),
                      pw.Text('الداخل: ${iqdFmt.format(totals.iqdIn)} د.ع',
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('الخارج: ${iqdFmt.format(totals.iqdOut)} د.ع',
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('الصافي: ${iqdFmt.format(totals.iqdNet)} د.ع',
                          style: pw.TextStyle(font: fontBold, fontSize: 10)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: ['التاريخ والوقت', 'العملة', 'المبلغ', 'البيان', 'النوع', 'السند'],
            headerDecoration:
                const pw.BoxDecoration(color: PdfColor.fromInt(0xFF0B4A36)),
            headerStyle: pw.TextStyle(
              font: fontBold,
              color: PdfColors.white,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            data: transactions
                .map(
                  (tx) => [
                    DateFormat('yyyy-MM-dd HH:mm').format(tx.dateTime),
                    tx.isUsd ? 'USD \$' : 'IQD د.ع',
                    tx.isUsd ? usdFmt.format(tx.amount) : iqdFmt.format(tx.amount),
                    tx.title,
                    tx.isIn ? 'داخل' : 'خارج',
                    tx.ref,
                  ],
                )
                .toList(),
          ),
          pw.SizedBox(height: 24),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('توقيع المستلم: ........................',
                  style: const pw.TextStyle(fontSize: 9)),
              pw.Text('الختم والتوقيع: ........................',
                  style: const pw.TextStyle(fontSize: 9)),
            ],
          ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => doc.save());
  }
}
