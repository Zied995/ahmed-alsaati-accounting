import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/db_service.dart';
import '../services/google_drive_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  final bool isDark;
  final String letterhead;
  final ValueChanged<bool> onToggleDark;
  final ValueChanged<String> onChangeLetterhead;
  final VoidCallback onDataRestored;

  const SettingsScreen({
    super.key,
    required this.isDark,
    required this.letterhead,
    required this.onToggleDark,
    required this.onChangeLetterhead,
    required this.onDataRestored,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _drive = GoogleDriveService.instance;
  late TextEditingController _lhCtrl;
  bool _busy = false;
  List<DriveBackupFile> _backups = [];
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _lhCtrl = TextEditingController(text: widget.letterhead);
  }

  @override
  void dispose() {
    _lhCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppTheme.outColor : AppTheme.emeraldPrimary,
      ),
    );
  }

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      final acct = await _drive.signIn();
      if (acct != null) {
        _snack('تم الاتصال بـ Google Drive: ${acct.email}');
        await _loadBackups();
      }
    } catch (e) {
      _snack('فشل تسجيل الدخول: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uploadBackup() async {
    setState(() => _busy = true);
    try {
      final json = await DbService.instance.exportJson(letterhead: widget.letterhead);
      final name = await _drive.uploadBackup(json);
      setState(() => _statusMsg = 'آخر رفع: $name');
      _snack('تم رفع النسخة إلى كوكل درايف بنجاح');
      await _loadBackups();
    } catch (e) {
      _snack('تعذر رفع النسخة: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadBackups() async {
    setState(() => _busy = true);
    try {
      final files = await _drive.listBackups();
      setState(() => _backups = files);
    } catch (e) {
      _snack('تعذر جلب النسخ: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup(DriveBackupFile file) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة النسخة الاحتياطية'),
        content: Text('هل تريد استعادة النسخة:\n${file.name}\nسيتم استبدال الحركات الحالية؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('استعادة')),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _busy = true);
    try {
      final raw = await _drive.downloadBackup(file.id);
      final count = await DbService.instance.importJson(raw);
      widget.onDataRestored();
      _snack('تمت استعادة $count حركة من كوكل درايف بنجاح');
    } catch (e) {
      _snack('فشل استعادة النسخة: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _drive.currentUser;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cloud_done_outlined, color: AppTheme.emeraldPrimary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'النسخ الاحتياطي عبر كوكل درايف',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Chip(
                      label: Text(user == null ? 'غير متصل' : 'متصل'),
                      backgroundColor: user == null
                          ? AppTheme.gold.withOpacity(0.16)
                          : AppTheme.inColor.withOpacity(0.16),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  user == null
                      ? 'اربط حسابك في Google لرفع واستعادة نسخك الاحتياطية في أي وقت.'
                      : 'الحساب المتصل: ${user.email}',
                  style: const TextStyle(fontSize: 12.5),
                ),
                if (_statusMsg != null) ...[
                  const SizedBox(height: 4),
                  Text(_statusMsg!, style: const TextStyle(fontSize: 11.5)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : _signIn,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.emeraldPrimary,
                        ),
                        child: Text(user == null ? 'ربط كوكل درايف' : 'تغيير الحساب'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: (_busy || user == null) ? null : _uploadBackup,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.gold,
                          foregroundColor: Colors.black,
                        ),
                        child: const Text('رفع نسخة الآن'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: (_busy || user == null) ? null : _loadBackups,
                  child: const Text('عرض واستعادة النسخ المحفوظة'),
                ),
                if (_backups.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ..._backups.map(
                    (b) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(b.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        b.createdTime != null
                            ? DateFormat('yyyy-MM-dd hh:mm a').format(b.createdTime!.toLocal())
                            : '',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: _busy ? null : () => _restoreBackup(b),
                        child: const Text('استعادة'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('الوضع الليلي الداكن', style: TextStyle(fontWeight: FontWeight.w700)),
                  value: widget.isDark,
                  onChanged: widget.onToggleDark,
                ),
                const Divider(),
                TextField(
                  controller: _lhCtrl,
                  decoration: InputDecoration(
                    labelText: 'نص المناشيت الرئيسي',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onChanged: widget.onChangeLetterhead,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Required Copyright Card in Settings
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF06281D), Color(0xFF0B4432)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            border: Border.all(color: AppTheme.goldBright.withOpacity(0.55), width: 1.5),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset('assets/icons/icon-192.png', width: 58, height: 58),
              ),
              const SizedBox(height: 10),
              const Text(
                'أحمد الساعاتي',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
              ),
              Text(
                widget.letterhead,
                style: const TextStyle(color: AppTheme.goldBright, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.goldBright.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppTheme.goldBright.withOpacity(0.55)),
                ),
                child: const Text(
                  'جميع الحقوق محفوظة ل زيد اياد',
                  style: TextStyle(
                    color: Color(0xFFFAE1A3),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'الإصدار 1.0.0',
                style: TextStyle(color: Colors.white60, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
