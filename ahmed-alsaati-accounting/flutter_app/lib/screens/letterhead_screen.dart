import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction_model.dart';
import '../services/letterhead_pdf_service.dart';
import '../theme/app_theme.dart';

class LetterheadScreen extends StatefulWidget {
  final String letterhead;
  final List<AccountingTx> transactions;

  const LetterheadScreen({
    super.key,
    required this.letterhead,
    required this.transactions,
  });

  @override
  State<LetterheadScreen> createState() => _LetterheadScreenState();
}

class _LetterheadScreenState extends State<LetterheadScreen> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totals = BalanceTotals.fromList(widget.transactions);
    final usdFmt = NumberFormat('#,##0.00', 'en_US');
    final iqdFmt = NumberFormat('#,##0', 'en_US');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'مناشيت كشف الحساب والطباعة الرسمية',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noteCtrl,
                  decoration: InputDecoration(
                    labelText: 'ملاحظة أو اسم الجهة (مثال: كشف رواتب الشهر)',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => LetterheadPdfService.printStatement(
                    letterhead: widget.letterhead,
                    transactions: widget.transactions,
                    recipientNote: _noteCtrl.text,
                  ),
                  icon: const Icon(Icons.print),
                  label: const Text('طباعة / حفظ كشف PDF رسمي'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.emeraldPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD5DDD9)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.only(bottom: 12),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: AppTheme.emeraldPrimary, width: 2.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'أحمد الساعاتي',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.emeraldPrimary,
                      ),
                    ),
                    Text(
                      widget.letterhead,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.gold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'صافي الدولار: \$${usdFmt.format(totals.usdNet)}  (داخل \$${usdFmt.format(totals.usdIn)} • خارج \$${usdFmt.format(totals.usdOut)})',
                style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              const SizedBox(height: 6),
              Text(
                'صافي العراقي: ${iqdFmt.format(totals.iqdNet)} د.ع  (داخل ${iqdFmt.format(totals.iqdIn)} • خارج ${iqdFmt.format(totals.iqdOut)})',
                style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              Text(
                'إجمالي الحركات المشمولة في الكشف: ${widget.transactions.length} حركة',
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
