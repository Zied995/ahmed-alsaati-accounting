import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction_model.dart';
import '../theme/app_theme.dart';

class AddTransactionSheet extends StatefulWidget {
  final TxType initialType;
  final TxCurrency initialCurrency;
  final AccountingTx? existing;
  final String nextRef;

  const AddTransactionSheet({
    super.key,
    this.initialType = TxType.income,
    this.initialCurrency = TxCurrency.usd,
    this.existing,
    required this.nextRef,
  });

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  late TxType _type;
  late TxCurrency _currency;
  late DateTime _dateTime;
  late TextEditingController _amountCtrl;
  late TextEditingController _titleCtrl;
  late TextEditingController _whatsappCtrl;
  late TextEditingController _refCtrl;
  late TextEditingController _noteCtrl;
  late String _category;

  static const _categories = [
    'إيداع خزينة',
    'سلفة',
    'عمولة',
    'مصروفات تشغيلية',
    'تحويل مالي',
    'أخرى',
  ];

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _type = ex?.type ?? widget.initialType;
    _currency = ex?.currency ?? widget.initialCurrency;
    _dateTime = ex?.dateTime ?? DateTime.now();
    _amountCtrl = TextEditingController(
      text: ex != null ? ex.amount.toString() : '',
    );
    _titleCtrl = TextEditingController(text: ex?.title ?? '');
    _whatsappCtrl = TextEditingController(text: ex?.whatsapp ?? '');
    _refCtrl = TextEditingController(text: ex?.ref ?? widget.nextRef);
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
    _category = ex?.category ?? (_type == TxType.income ? 'إيداع خزينة' : 'مصروفات تشغيلية');
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    _whatsappCtrl.dispose();
    _refCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _dateTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _dateTime.hour,
          _dateTime.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dateTime),
    );
    if (picked != null) {
      setState(() {
        _dateTime = DateTime(
          _dateTime.year,
          _dateTime.month,
          _dateTime.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '').trim());
    if (amount == null || amount <= 0) return;

    final tx = AccountingTx(
      id: widget.existing?.id ??
          'tx_${DateTime.now().millisecondsSinceEpoch}',
      ref: _refCtrl.text.trim(),
      type: _type,
      currency: _currency,
      amount: amount,
      title: _titleCtrl.text.trim(),
      category: _category,
      whatsapp: _whatsappCtrl.text.trim(),
      dateTime: _dateTime,
      note: _noteCtrl.text.trim(),
    );
    Navigator.of(context).pop(tx);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 12, 18, bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.existing == null ? 'إضافة حركة جديدة' : 'تعديل الحركة',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              SegmentedButton<TxType>(
                segments: const [
                  ButtonSegment(
                    value: TxType.income,
                    label: Text('داخل (إيراد)'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: TxType.expense,
                    label: Text('خارج (صرف)'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return _type == TxType.income
                          ? AppTheme.inColor
                          : AppTheme.outColor;
                    }
                    return null;
                  }),
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      return Colors.white;
                    }
                    return null;
                  }),
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<TxCurrency>(
                segments: const [
                  ButtonSegment(value: TxCurrency.usd, label: Text('دولار أمريكي (\$)')),
                  ButtonSegment(value: TxCurrency.iqd, label: Text('دينار عراقي (د.ع)')),
                ],
                selected: {_currency},
                onSelectionChanged: (s) => setState(() => _currency = s.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  labelText: 'المبلغ (${_currency == TxCurrency.usd ? "\$" : "د.ع"})',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                validator: (v) {
                  final n = double.tryParse((v ?? '').replaceAll(',', '').trim());
                  if (n == null || n <= 0) return 'أدخل مبلغاً صحيحاً';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: 'البيان / اسم المستلم',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'يرجى إدخال البيان' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _whatsappCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'رقم الواتساب (اختياري لإرسال الوصل)',
                  prefixIcon: const Icon(Icons.phone_android),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _category,
                      decoration: InputDecoration(
                        labelText: 'التصنيف',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      items: _categories
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _refCtrl,
                      decoration: InputDecoration(
                        labelText: 'رقم السند',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(DateFormat('yyyy-MM-dd').format(_dateTime)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time, size: 18),
                      label: Text(DateFormat('hh:mm a').format(_dateTime)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'ملاحظات (اختياري)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.emeraldPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  widget.existing == null ? 'حفظ الحركة' : 'حفظ التعديلات',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
