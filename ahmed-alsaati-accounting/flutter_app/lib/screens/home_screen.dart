import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction_model.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatelessWidget {
  final String letterhead;
  final double vaultBaseUsd;
  final double vaultBaseIqd;
  final List<AccountingTx> transactions;
  final List<SalaryRecord> salaries;
  final void Function(TxType type, TxCurrency currency) onQuickAdd;
  final VoidCallback onEditVault;
  final VoidCallback onOpenSalaries;
  final void Function(AccountingTx tx) onTapTx;
  final VoidCallback onViewAll;

  const HomeScreen({
    super.key,
    required this.letterhead,
    required this.vaultBaseUsd,
    required this.vaultBaseIqd,
    required this.transactions,
    required this.salaries,
    required this.onQuickAdd,
    required this.onEditVault,
    required this.onOpenSalaries,
    required this.onTapTx,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final totals = BalanceTotals.fromList(
      transactions,
      salaries: salaries,
      vaultBaseUsd: vaultBaseUsd,
      vaultBaseIqd: vaultBaseIqd,
    );
    final usdFmt = NumberFormat('#,##0.00', 'en_US');
    final iqdFmt = NumberFormat('#,##0', 'en_US');
    final recent = transactions.take(6).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Official Letterhead Banner (مناشيت)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Theme.of(context).cardTheme.color,
            border: const Border(
              right: BorderSide(color: AppTheme.gold, width: 4),
              top: BorderSide(color: Color(0xFFDCE5E0)),
              bottom: BorderSide(color: Color(0xFFDCE5E0)),
              left: BorderSide(color: Color(0xFFDCE5E0)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'مناشيت رسمية • كشف مالي يومي',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.gold,
                      ),
                    ),
                    Text(
                      letterhead,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                DateFormat('yyyy-MM-dd').format(DateTime.now()),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _BalanceCard(
          title: 'رصيدي بالخزنة • دولار أمريكي',
          badge: 'USD \$',
          balanceText: '\$${usdFmt.format(totals.usdNet)}',
          inText: '\$${usdFmt.format(totals.usdIn)}',
          outText: '\$${usdFmt.format(totals.usdTotalOut)}',
          vaultBaseText: 'رصيد الخزنة الأساسي: \$${usdFmt.format(vaultBaseUsd)}',
          gradient: const [Color(0xFF073828), Color(0xFF137A57)],
          onEditVault: onEditVault,
        ),
        const SizedBox(height: 12),
        _BalanceCard(
          title: 'رصيدي بالخزنة • دينار عراقي',
          badge: 'IQD د.ع',
          balanceText: '${iqdFmt.format(totals.iqdNet)} د.ع',
          inText: '${iqdFmt.format(totals.iqdIn)} د.ع',
          outText: '${iqdFmt.format(totals.iqdTotalOut)} د.ع',
          vaultBaseText: 'رصيد الخزنة الأساسي: ${iqdFmt.format(vaultBaseIqd)} د.ع',
          gradient: const [Color(0xFF2B2109), Color(0xFF856219)],
          onEditVault: onEditVault,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => onQuickAdd(TxType.income, TxCurrency.usd),
                icon: const Icon(Icons.arrow_upward, size: 18),
                label: const Text('داخل (\$)'),
                style: FilledButton.styleFrom(backgroundColor: AppTheme.inColor),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => onQuickAdd(TxType.expense, TxCurrency.usd),
                icon: const Icon(Icons.arrow_downward, size: 18),
                label: const Text('خارج (\$)'),
                style: FilledButton.styleFrom(backgroundColor: AppTheme.outColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => onQuickAdd(TxType.income, TxCurrency.iqd),
                icon: const Icon(Icons.arrow_upward, size: 18),
                label: const Text('داخل (د.ع)'),
                style: FilledButton.styleFrom(backgroundColor: AppTheme.inColor),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => onQuickAdd(TxType.expense, TxCurrency.iqd),
                icon: const Icon(Icons.arrow_downward, size: 18),
                label: const Text('خارج (د.ع)'),
                style: FilledButton.styleFrom(backgroundColor: AppTheme.outColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onEditVault,
                icon: const Icon(Icons.account_balance_wallet, size: 18),
                label: const Text('تحديد رصيدي بالخزنة'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: onOpenSalaries,
                icon: const Icon(Icons.groups, size: 18),
                label: const Text('تسليم الرواتب'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.gold,
                  foregroundColor: Colors.black,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'أحدث الحركات المالية',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            TextButton(onPressed: onViewAll, child: const Text('عرض الكل')),
          ],
        ),
        if (recent.isEmpty)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: Text('لا توجد حركات مالية بعد')),
          )
        else
          ...recent.map(
            (tx) => Card(
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                onTap: () => onTapTx(tx),
                leading: CircleAvatar(
                  backgroundColor: tx.isIn
                      ? AppTheme.inColor.withOpacity(0.14)
                      : AppTheme.outColor.withOpacity(0.14),
                  child: Icon(
                    tx.isIn ? Icons.arrow_upward : Icons.arrow_downward,
                    color: tx.isIn ? AppTheme.inColor : AppTheme.outColor,
                  ),
                ),
                title: Text(
                  tx.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${tx.category} • ${DateFormat('yyyy-MM-dd hh:mm a').format(tx.dateTime)}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${tx.isIn ? "+" : "-"}${tx.isUsd ? "\$${usdFmt.format(tx.amount)}" : iqdFmt.format(tx.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: tx.isIn ? AppTheme.inColor : AppTheme.outColor,
                      ),
                    ),
                    Text(
                      tx.isUsd ? 'USD' : 'د.ع',
                      style: const TextStyle(fontSize: 11),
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

class _BalanceCard extends StatelessWidget {
  final String title;
  final String badge;
  final String balanceText;
  final String inText;
  final String outText;
  final String vaultBaseText;
  final List<Color> gradient;
  final VoidCallback onEditVault;

  const _BalanceCard({
    required this.title,
    required this.badge,
    required this.balanceText,
    required this.inText,
    required this.outText,
    required this.vaultBaseText,
    required this.gradient,
    required this.onEditVault,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        boxShadow: [
          BoxShadow(
            color: gradient.first.withOpacity(0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(badge,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            balanceText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatBox(label: 'إجمالي الداخل', value: inText, color: const Color(0xFF34D399)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(label: 'الخارج + رواتب', value: outText, color: const Color(0xFFFB7185)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(vaultBaseText, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
              InkWell(
                onTap: onEditVault,
                child: const Text('تعديل رصيدي',
                    style: TextStyle(color: AppTheme.goldBright, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatBox({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
            ],
          ),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
        ],
      ),
    );
  }
}
