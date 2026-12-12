import 'adm.dart';

/// One place that changes payments (table `bills`). Monthly obligations, the assistant and Overall all use it,
/// and Overall reads the same table, so every change shows up there on its next refresh.
class PayOps {
  static String today() => DateTime.now().toIso8601String().substring(0, 10);

  static Future<Map<String, dynamic>?> bill(String sid, String period) async {
    final r = await Adm.get('bills?trainee_id=eq.$sid&period=eq.$period&select=*&limit=1') as List;
    return r.isEmpty ? null : Map<String, dynamic>.from(r.first as Map);
  }

  /// Mark paid (creating the bill if there is none) and thank the student. Returns a short note for the UI.
  static Future<String> markPaid(String sid, String period, num amt, {bool thank = true}) async {
    final b = await bill(sid, period);
    final now = DateTime.now().toUtc().toIso8601String();
    if (b == null) {
      await Adm.post('bills', {'trainee_id': sid, 'period': period, 'base': amt, 'discount': 0, 'amount': amt, 'issued_on': today(), 'due_on': today(), 'status': 'paid', 'paid_amount': amt, 'paid_at': now});
    } else {
      await Adm.patch('bills?id=eq.${b['id']}', {'status': 'paid', 'paid_at': now, 'paid_amount': amt, if ((num.tryParse(ss(b['amount'])) ?? 0) <= 0) 'amount': amt});
    }
    try { await Adm.patch('basic_info?id=eq.$sid', {'paid_month': period, 'paid_amount': amt, 'paid_at': now}); } catch (_) {}
    if (!thank) return '';
    try {
      await Adm.rpc('admin_notify_paid', {'p_trainee': sid, 'p_amount': amt, 'p_period': period});
      return 'وبعتّله إشعار شكر';
    } catch (_) {
      return '(ومقدرتش أبعت إشعار الشكر)';
    }
  }

  /// "He doesn't pay this month": the bill becomes waived (nothing is expected, nothing is counted).
  static Future<void> waive(String sid, String period) async {
    final b = await bill(sid, period);
    if (b == null) {
      await Adm.post('bills', {'trainee_id': sid, 'period': period, 'base': 0, 'discount': 0, 'amount': 0, 'issued_on': today(), 'due_on': today(), 'status': 'waived'});
    } else {
      await Adm.patch('bills?id=eq.${b['id']}', {'status': 'waived', 'paid_at': null, 'paid_amount': null});
    }
  }

  static Future<void> setAmount(String sid, String period, num amt) async {
    final b = await bill(sid, period);
    if (b == null) {
      await Adm.post('bills', {'trainee_id': sid, 'period': period, 'base': amt, 'discount': 0, 'amount': amt, 'issued_on': today(), 'due_on': today(), 'status': 'open'});
      return;
    }
    await Adm.patch('bills?id=eq.${b['id']}', {'amount': amt, if (ss(b['status']) == 'paid') 'paid_amount': amt});
  }
}
