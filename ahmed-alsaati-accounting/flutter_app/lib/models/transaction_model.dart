enum TxType { income, expense }

enum TxCurrency { usd, iqd }

enum SalaryStatus { delivered, pending }

class AccountingTx {
  final String id;
  final String ref;
  final TxType type;
  final TxCurrency currency;
  final double amount;
  final String title;
  final String category;
  final String whatsapp;
  final DateTime dateTime;
  final String note;

  const AccountingTx({
    required this.id,
    required this.ref,
    required this.type,
    required this.currency,
    required this.amount,
    required this.title,
    required this.category,
    this.whatsapp = '',
    required this.dateTime,
    this.note = '',
  });

  bool get isIn => type == TxType.income;
  bool get isUsd => currency == TxCurrency.usd;

  Map<String, dynamic> toMap() => {
        'id': id,
        'ref': ref,
        'type': isIn ? 'in' : 'out',
        'currency': isUsd ? 'USD' : 'IQD',
        'amount': amount,
        'title': title,
        'category': category,
        'whatsapp': whatsapp,
        'dateTime': dateTime.toIso8601String(),
        'note': note,
      };

  factory AccountingTx.fromMap(Map<String, dynamic> map) {
    DateTime parsed;
    if (map['dateTime'] != null) {
      parsed = DateTime.tryParse(map['dateTime'].toString()) ?? DateTime.now();
    } else {
      final d = map['date']?.toString() ?? '';
      final t = map['time']?.toString() ?? '00:00';
      parsed = DateTime.tryParse('${d}T$t:00') ?? DateTime.now();
    }
    return AccountingTx(
      id: map['id'].toString(),
      ref: (map['ref'] ?? '').toString(),
      type: map['type'] == 'out' ? TxType.expense : TxType.income,
      currency: map['currency'] == 'IQD' ? TxCurrency.iqd : TxCurrency.usd,
      amount: (map['amount'] as num).toDouble(),
      title: (map['title'] ?? '').toString(),
      category: (map['category'] ?? 'أخرى').toString(),
      whatsapp: (map['whatsapp'] ?? '').toString(),
      dateTime: parsed,
      note: (map['note'] ?? '').toString(),
    );
  }
}

class SalaryRecord {
  final String id;
  final String ref;
  final String employee;
  final TxCurrency currency;
  final double amount;
  final String salaryMonth;
  final SalaryStatus status;
  final String whatsapp;
  final DateTime dateTime;
  final String note;

  const SalaryRecord({
    required this.id,
    required this.ref,
    required this.employee,
    required this.currency,
    required this.amount,
    required this.salaryMonth,
    this.status = SalaryStatus.delivered,
    this.whatsapp = '',
    required this.dateTime,
    this.note = '',
  });

  bool get isDelivered => status == SalaryStatus.delivered;
  bool get isUsd => currency == TxCurrency.usd;

  Map<String, dynamic> toMap() => {
        'id': id,
        'ref': ref,
        'employee': employee,
        'currency': isUsd ? 'USD' : 'IQD',
        'amount': amount,
        'salaryMonth': salaryMonth,
        'status': isDelivered ? 'delivered' : 'pending',
        'whatsapp': whatsapp,
        'dateTime': dateTime.toIso8601String(),
        'note': note,
      };

  factory SalaryRecord.fromMap(Map<String, dynamic> map) {
    DateTime parsed;
    if (map['dateTime'] != null) {
      parsed = DateTime.tryParse(map['dateTime'].toString()) ?? DateTime.now();
    } else {
      final d = map['date']?.toString() ?? '';
      final t = map['time']?.toString() ?? '00:00';
      parsed = DateTime.tryParse('${d}T$t:00') ?? DateTime.now();
    }
    return SalaryRecord(
      id: map['id'].toString(),
      ref: (map['ref'] ?? '').toString(),
      employee: (map['employee'] ?? map['title'] ?? '').toString(),
      currency: map['currency'] == 'IQD' ? TxCurrency.iqd : TxCurrency.usd,
      amount: (map['amount'] as num).toDouble(),
      salaryMonth: (map['salaryMonth'] ?? '').toString(),
      status: map['status'] == 'pending'
          ? SalaryStatus.pending
          : SalaryStatus.delivered,
      whatsapp: (map['whatsapp'] ?? '').toString(),
      dateTime: parsed,
      note: (map['note'] ?? '').toString(),
    );
  }
}

class BalanceTotals {
  final double vaultBaseUsd;
  final double vaultBaseIqd;
  final double usdIn;
  final double usdOut;
  final double iqdIn;
  final double iqdOut;
  final double salUsdDelivered;
  final double salIqdDelivered;
  final double salUsdPending;
  final double salIqdPending;

  const BalanceTotals({
    this.vaultBaseUsd = 0,
    this.vaultBaseIqd = 0,
    this.usdIn = 0,
    this.usdOut = 0,
    this.iqdIn = 0,
    this.iqdOut = 0,
    this.salUsdDelivered = 0,
    this.salIqdDelivered = 0,
    this.salUsdPending = 0,
    this.salIqdPending = 0,
  });

  double get usdTotalOut => usdOut + salUsdDelivered;
  double get iqdTotalOut => iqdOut + salIqdDelivered;

  /// رصيدي الحالي في الخزنة = الرصيد الأساسي + الداخل - الخارج - الرواتب المسلّمة
  double get usdNet => vaultBaseUsd + usdIn - usdTotalOut;
  double get iqdNet => vaultBaseIqd + iqdIn - iqdTotalOut;

  factory BalanceTotals.fromList(
    List<AccountingTx> items, {
    List<SalaryRecord> salaries = const [],
    double vaultBaseUsd = 0,
    double vaultBaseIqd = 0,
  }) {
    double ui = 0, uo = 0, ii = 0, io = 0;
    for (final tx in items) {
      if (tx.isUsd) {
        if (tx.isIn) {
          ui += tx.amount;
        } else {
          uo += tx.amount;
        }
      } else {
        if (tx.isIn) {
          ii += tx.amount;
        } else {
          io += tx.amount;
        }
      }
    }
    double sud = 0, sid = 0, sup = 0, sip = 0;
    for (final s in salaries) {
      if (s.isDelivered) {
        if (s.isUsd) {
          sud += s.amount;
        } else {
          sid += s.amount;
        }
      } else {
        if (s.isUsd) {
          sup += s.amount;
        } else {
          sip += s.amount;
        }
      }
    }
    return BalanceTotals(
      vaultBaseUsd: vaultBaseUsd,
      vaultBaseIqd: vaultBaseIqd,
      usdIn: ui,
      usdOut: uo,
      iqdIn: ii,
      iqdOut: io,
      salUsdDelivered: sud,
      salIqdDelivered: sid,
      salUsdPending: sup,
      salIqdPending: sip,
    );
  }
}
