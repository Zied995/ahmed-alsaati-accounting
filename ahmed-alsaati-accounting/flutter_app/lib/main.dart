import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/transaction_model.dart';
import 'screens/home_screen.dart';
import 'screens/ledger_screen.dart';
import 'screens/letterhead_screen.dart';
import 'screens/salaries_screen.dart';
import 'screens/settings_screen.dart';
import 'services/daily_summary_service.dart';
import 'services/db_service.dart';
import 'theme/app_theme.dart';
import 'widgets/add_transaction_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AhmedAlSaatiApp());
}

class AhmedAlSaatiApp extends StatefulWidget {
  const AhmedAlSaatiApp({super.key});

  @override
  State<AhmedAlSaatiApp> createState() => _AhmedAlSaatiAppState();
}

class _AhmedAlSaatiAppState extends State<AhmedAlSaatiApp> {
  bool _isDark = false;
  String _letterhead = 'أحمد الساعاتي لتوزيع الرواتب';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDark = prefs.getBool('dark_mode') ?? false;
      _letterhead = prefs.getString('letterhead') ?? 'أحمد الساعاتي لتوزيع الرواتب';
    });
  }

  Future<void> _toggleDark(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);
    setState(() => _isDark = value);
  }

  Future<void> _changeLetterhead(String value) async {
    final clean = value.trim().isEmpty ? 'أحمد الساعاتي لتوزيع الرواتب' : value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('letterhead', clean);
    setState(() => _letterhead = clean);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'أحمد الساعاتي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'IQ'),
      supportedLocales: const [Locale('ar', 'IQ'), Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      home: MainShell(
        isDark: _isDark,
        letterhead: _letterhead,
        onToggleDark: _toggleDark,
        onChangeLetterhead: _changeLetterhead,
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final bool isDark;
  final String letterhead;
  final ValueChanged<bool> onToggleDark;
  final ValueChanged<String> onChangeLetterhead;

  const MainShell({
    super.key,
    required this.isDark,
    required this.letterhead,
    required this.onToggleDark,
    required this.onChangeLetterhead,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  double _vaultBaseUsd = 0;
  double _vaultBaseIqd = 0;
  List<AccountingTx> _transactions = [];
  List<SalaryRecord> _salaries = [];

  @override
  void initState() {
    super.initState();
    _loadVaultPrefs();
    _reload();
  }

  Future<void> _loadVaultPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _vaultBaseUsd = prefs.getDouble('vault_usd') ?? 0;
        _vaultBaseIqd = prefs.getDouble('vault_iqd') ?? 0;
      });
    }
  }

  Future<void> _reload() async {
    final txs = await DbService.instance.fetchAll();
    final sals = await DbService.instance.fetchAllSalaries();
    if (mounted) {
      setState(() {
        _transactions = txs;
        _salaries = sals;
      });
    }
    try {
      await DailySummaryService.instance.scheduleDaily8Pm(
        letterhead: widget.letterhead,
        transactions: txs,
        salaries: sals,
        enabled: true,
        hour: 20,
        minute: 0,
      );
    } catch (_) {}
  }

  String _nextRef() {
    final year = DateTime.now().year;
    final seq = _transactions.length + 1;
    return 'AS-$year-${seq.toString().padLeft(4, '0')}';
  }

  Future<void> _openVaultDialog() async {
    final usdCtrl = TextEditingController(text: _vaultBaseUsd.toString());
    final iqdCtrl = TextEditingController(text: _vaultBaseIqd.toString());
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تحديد رصيدي الموجود بالخزنة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: usdCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'رصيد الخزنة الأساسي (\$)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: iqdCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'رصيد الخزنة الأساسي (د.ع)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (saved == true) {
      final prefs = await SharedPreferences.getInstance();
      final u = double.tryParse(usdCtrl.text.trim()) ?? 0;
      final i = double.tryParse(iqdCtrl.text.trim()) ?? 0;
      await prefs.setDouble('vault_usd', u);
      await prefs.setDouble('vault_iqd', i);
      setState(() {
        _vaultBaseUsd = u;
        _vaultBaseIqd = i;
      });
    }
  }

  Future<void> _openTxSheet({
    TxType type = TxType.income,
    TxCurrency currency = TxCurrency.usd,
    AccountingTx? existing,
  }) async {
    final result = await showModalBottomSheet<AccountingTx>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AddTransactionSheet(
        initialType: type,
        initialCurrency: currency,
        existing: existing,
        nextRef: _nextRef(),
      ),
    );
    if (result != null) {
      await DbService.instance.upsert(result);
      await _reload();
    }
  }

  Future<void> _openSalaryDialog([SalaryRecord? existing]) async {
    final amtCtrl = TextEditingController(text: existing?.amount.toString() ?? '');
    final monthCtrl = TextEditingController(
      text: existing?.salaryMonth ?? DateFormat('yyyy-MM').format(DateTime.now()),
    );
    var cur = existing?.currency ?? TxCurrency.iqd;
    var status = existing?.status ?? SalaryStatus.delivered;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existing == null ? 'تسليم راتب (مبلغ فقط)' : 'تعديل سجل راتب'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'مبلغ الراتب المسلّم'),
                ),
                TextField(controller: monthCtrl, decoration: const InputDecoration(labelText: 'شهر الراتب (YYYY-MM)')),
                const SizedBox(height: 8),
                DropdownButtonFormField<TxCurrency>(
                  value: cur,
                  decoration: const InputDecoration(labelText: 'العملة'),
                  items: const [
                    DropdownMenuItem(value: TxCurrency.iqd, child: Text('دينار عراقي (د.ع)')),
                    DropdownMenuItem(value: TxCurrency.usd, child: Text('دولار أمريكي (\$)')),
                  ],
                  onChanged: (v) { if (v != null) setLocal(() => cur = v); },
                ),
                DropdownButtonFormField<SalaryStatus>(
                  value: status,
                  decoration: const InputDecoration(labelText: 'الحالة'),
                  items: const [
                    DropdownMenuItem(value: SalaryStatus.delivered, child: Text('تم التسليم (يُخصم من الخزنة)')),
                    DropdownMenuItem(value: SalaryStatus.pending, child: Text('قيد الانتظار')),
                  ],
                  onChanged: (v) { if (v != null) setLocal(() => status = v); },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );

    if (saved == true) {
      final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
      if (amt > 0) {
        final record = SalaryRecord(
          id: existing?.id ?? 'sal_${DateTime.now().millisecondsSinceEpoch}',
          ref: existing?.ref ?? 'SAL-${DateTime.now().year}-${(_salaries.length + 1).toString().padLeft(4, '0')}',
          employee: '',
          currency: cur,
          amount: amt,
          salaryMonth: monthCtrl.text.trim(),
          status: status,
          whatsapp: '',
          dateTime: existing?.dateTime ?? DateTime.now(),
        );
        await DbService.instance.upsertSalary(record);
        await _reload();
      }
    }
  }

  Future<void> _showDetail(AccountingTx tx) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tx.title),
        content: Text(
          'النوع: ${tx.isIn ? "داخل" : "خارج"}\n'
          'العملة: ${tx.isUsd ? "دولار أمريكي (\$)" : "دينار عراقي (د.ع)"}\n'
          'المبلغ: ${tx.amount}\n'
          'واتساب: ${tx.whatsapp.isEmpty ? "غير مسجل" : tx.whatsapp}\n'
          'السند: ${tx.ref}\n'
          'التاريخ والوقت: ${DateFormat('yyyy-MM-dd hh:mm a').format(tx.dateTime)}',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await DbService.instance.deleteById(tx.id);
              await _reload();
            },
            child: const Text('حذف', style: TextStyle(color: AppTheme.outColor)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openTxSheet(existing: tx);
            },
            child: const Text('تعديل'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        letterhead: widget.letterhead,
        vaultBaseUsd: _vaultBaseUsd,
        vaultBaseIqd: _vaultBaseIqd,
        transactions: _transactions,
        salaries: _salaries,
        onQuickAdd: (t, c) => _openTxSheet(type: t, currency: c),
        onEditVault: _openVaultDialog,
        onOpenSalaries: () => setState(() => _tab = 1),
        onTapTx: _showDetail,
        onViewAll: () => setState(() => _tab = 2),
      ),
      SalariesScreen(
        salaries: _salaries,
        onAddSalary: () => _openSalaryDialog(),
        onMarkDelivered: (s) async {
          await DbService.instance.upsertSalary(
            SalaryRecord(
              id: s.id,
              ref: s.ref,
              employee: s.employee,
              currency: s.currency,
              amount: s.amount,
              salaryMonth: s.salaryMonth,
              status: SalaryStatus.delivered,
              whatsapp: s.whatsapp,
              dateTime: DateTime.now(),
              note: s.note,
            ),
          );
          await _reload();
        },
        onEditSalary: (s) => _openSalaryDialog(s),
        onDeleteSalary: (s) async {
          await DbService.instance.deleteSalaryById(s.id);
          await _reload();
        },
      ),
      LedgerScreen(
        transactions: _transactions,
        onTapTx: _showDetail,
      ),
      LetterheadScreen(
        letterhead: widget.letterhead,
        transactions: _transactions,
      ),
      SettingsScreen(
        isDark: widget.isDark,
        letterhead: widget.letterhead,
        onToggleDark: widget.onToggleDark,
        onChangeLetterhead: widget.onChangeLetterhead,
        onDataRestored: _reload,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset('assets/icons/icon-192.png', width: 36, height: 36),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'أحمد الساعاتي',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    widget.letterhead,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppTheme.goldBright),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => widget.onToggleDark(!widget.isDark),
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      body: pages[_tab],
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.emeraldPrimary,
        foregroundColor: AppTheme.goldBright,
        onPressed: () => _tab == 1 ? _openSalaryDialog() : _openTxSheet(),
        child: const Icon(Icons.add, size: 28),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'الرواتب'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'السجل'),
          NavigationDestination(icon: Icon(Icons.description_outlined), selectedIcon: Icon(Icons.description), label: 'المناشيت'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'الإعدادات'),
        ],
      ),
    );
  }
}
