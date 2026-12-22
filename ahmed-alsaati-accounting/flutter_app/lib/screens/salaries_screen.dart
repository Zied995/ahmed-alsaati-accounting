import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction_model.dart';
import '../theme/app_theme.dart';

/// قسم تسليم الرواتب المستقل (أحمد الساعاتي لتوزيع الرواتب)
class SalariesScreen extends StatelessWidget {
  final List<SalaryRecord> salaries;
  final VoidCallback onAddSalary;
  final ValueChanged<SalaryRecord> onMarkDelivered;
  final ValueChanged<SalaryRecord> onEditSalary;
  final ValueChanged<SalaryRecord> onDeleteSalary;

  const SalariesScreen({
    super.key,
    required this.salaries,
    required this.onAddSalary,
    required this.onMarkDelivered,
    required this.onEditSalary,
    required this.onDeleteSalary,
  });

  @override
  Widget build(BuildContext context) {
    final totals = BalanceTotals.fromList(const [], salaries: salaries);
    final usdFmt = NumberFormat('#,##0.00', 'en_US');
    final iqdFmt = NumberFormat('#,##0', 'en_US');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF16304B), Color(0xFF0B4A36)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'قسم تسليم الرواتب المستقل',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'يُخصم المسلّم تلقائياً من رصيدك في الخزنة',
                          style: TextStyle(color: AppTheme.goldBright, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: onAddSalary,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('تسليم راتب'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.goldBright,
                      foregroundColor: Colors.black,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _MiniBox('المسلّم (\$)', '\$${usdFmt.format(totals.salUsdDelivered)}')),
                  const SizedBox(width: 8),
                  Expanded(child: _MiniBox('المسلّم (د.ع)', '${iqdFmt.format(totals.salIqdDelivered)} د.ع')),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _MiniBox('انتظار (\$)', '\$${usdFmt.format(totals.salUsdPending)}')),
                  const SizedBox(width: 8),
                  Expanded(child: _MiniBox('انتظار (د.ع)', '${iqdFmt.format(totals.salIqdPending)} د.ع')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (salaries.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: Text('لا توجد سجلات تسليم رواتب بعد')),
          )
        else
          ...salaries.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'تسليم راتب ${s.ref}',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          s.isUsd ? '\$${usdFmt.format(s.amount)}' : '${iqdFmt.format(s.amount)} د.ع',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: s.isDelivered ? AppTheme.outColor : AppTheme.gold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.isDelivered ? "تم التسليم" : "قيد الانتظار"} • شهر ${s.salaryMonth} • ${DateFormat('yyyy-MM-dd hh:mm a').format(s.dateTime)}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        if (!s.isDelivered)
                          FilledButton.tonal(
                            onPressed: () => onMarkDelivered(s),
                            child: const Text('تأكيد التسليم'),
                          ),
                        TextButton(onPressed: () => onEditSalary(s), child: const Text('تعديل')),
                        TextButton(
                          onPressed: () => onDeleteSalary(s),
                          child: const Text('حذف', style: TextStyle(color: AppTheme.outColor)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MiniBox extends StatelessWidget {
  final String label;
  final String value;
  const _MiniBox(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
        ],
      ),
    );
  }
}
