import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction_model.dart';
import '../theme/app_theme.dart';

class LedgerScreen extends StatefulWidget {
  final List<AccountingTx> transactions;
  final void Function(AccountingTx tx) onTapTx;

  const LedgerScreen({
    super.key,
    required this.transactions,
    required this.onTapTx,
  });

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  String _search = '';
  String _typeFilter = 'all';
  String _curFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final usdFmt = NumberFormat('#,##0.00', 'en_US');
    final iqdFmt = NumberFormat('#,##0', 'en_US');
    final filtered = widget.transactions.where((tx) {
      if (_typeFilter == 'in' && !tx.isIn) return false;
      if (_typeFilter == 'out' && tx.isIn) return false;
      if (_curFilter == 'USD' && !tx.isUsd) return false;
      if (_curFilter == 'IQD' && tx.isUsd) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.toLowerCase();
        final hay = '${tx.title} ${tx.ref} ${tx.category} ${tx.note}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    final totals = BalanceTotals.fromList(filtered);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'بحث باسم المستلم، رقم السند أو البيان...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              _chip('الكل', _typeFilter == 'all', () => setState(() => _typeFilter = 'all')),
              _chip('داخل', _typeFilter == 'in', () => setState(() => _typeFilter = 'in')),
              _chip('خارج', _typeFilter == 'out', () => setState(() => _typeFilter = 'out')),
              const SizedBox(width: 10),
              _chip('العملتين', _curFilter == 'all', () => setState(() => _curFilter = 'all')),
              _chip('دولار \$', _curFilter == 'USD', () => setState(() => _curFilter = 'USD')),
              _chip('عراقي د.ع', _curFilter == 'IQD', () => setState(() => _curFilter = 'IQD')),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text('صافي الدولار: \$${usdFmt.format(totals.usdNet)}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text('صافي العراقي: ${iqdFmt.format(totals.iqdNet)} د.ع',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('لا توجد حركات مطابقة'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  itemCount: filtered.length,
                  itemBuilder: (context, idx) {
                    final tx = filtered[idx];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => widget.onTapTx(tx),
                        leading: CircleAvatar(
                          backgroundColor: tx.isIn
                              ? AppTheme.inColor.withOpacity(0.14)
                              : AppTheme.outColor.withOpacity(0.14),
                          child: Icon(
                            tx.isIn ? Icons.arrow_upward : Icons.arrow_downward,
                            color: tx.isIn ? AppTheme.inColor : AppTheme.outColor,
                          ),
                        ),
                        title: Text(tx.title,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${tx.ref} • ${DateFormat('yyyy-MM-dd hh:mm a').format(tx.dateTime)}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: Text(
                          '${tx.isIn ? "+" : "-"}${tx.isUsd ? "\$${usdFmt.format(tx.amount)}" : "${iqdFmt.format(tx.amount)} د.ع"}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: tx.isIn ? AppTheme.inColor : AppTheme.outColor,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
