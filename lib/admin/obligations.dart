import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

const _mos = {'open': 'مستنية الدفع', 'receipt_sent': 'وصل إيصال — محتاج تأكيد', 'paid': 'مدفوعة', 'deferred': 'اتأجلت للشهر القادم', 'waived': 'اتشالت (مش هيدفع)'};

/// Updates > Monthly obligations: bills per month, confirm payment, edit amount, defer, discount, waive, receipt.
class ObligationsTab extends StatefulWidget {
  const ObligationsTab({super.key});
  @override
  State<ObligationsTab> createState() => _ObligationsTabState();
}

class _ObligationsTabState extends State<ObligationsTab> {
  List<Map<String, dynamic>>? _rows;
  List<Map<String, dynamic>> _paused = [];
  String _msg = '', _err = '';
  bool _busy = false;
  String? _selPeriod;
  final Map<String, TextEditingController> _amt = {};

  String _curPeriod() => DateTime.now().toIso8601String().substring(0, 7);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _err = '');
    try {
      final d = await Adm.get('bills?select=*,basic_info(trainee)&order=period.desc,issued_on.desc');
      List q = [];
      try {
        final x = await Adm.rpc('admin_paused_bills', {});
        if (x is List) q = x;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _rows = (d as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _paused = q.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        for (final r in _rows!) {
          (_amt['${r['id']}'] ??= TextEditingController()).text = '${nn(r['amount'])}';
        }
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  String _nm(Map r) => ss((r['basic_info'] as Map?)?['trainee']).isEmpty ? '?' : ss((r['basic_info'] as Map)['trainee']);
  String _today() => DateTime.now().toIso8601String().substring(0, 10);

  Future<bool> _ask(String t) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(backgroundColor: const Color(0xFF17171A), title: Text(t, style: const TextStyle(color: Th.cream, fontSize: 15, height: 1.5)), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('أيوه'))]),
      ) ??
      false;

  Future<String?> _prompt(String t, String init) async {
    final c = TextEditingController(text: init);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF17171A),
        title: Text(t, style: const TextStyle(color: Th.cream, fontSize: 15, height: 1.5)),
        content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true, style: const TextStyle(color: Th.cream)),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('تمام'))],
      ),
    );
  }

  Future<void> _run(Future<String> Function() f, {bool reload = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      _msg = await f();
      if (reload) await _load();
    } catch (e) {
      _msg = '❌ $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _confirmPay(Map<String, dynamic> r) async {
    final amt = num.tryParse(_amt['${r['id']}']!.text.trim());
    if (amt == null || amt < 0) return;
    if (!await _ask('تأكد إنك استلمت $amt جنيه من ${_nm(r)}؟')) return;
    await _run(() async {
      final now = DateTime.now().toUtc().toIso8601String();
      await Adm.patch('bills?id=eq.${r['id']}', {'status': 'paid', 'paid_at': now, 'paid_amount': amt});
      r['status'] = 'paid';
      r['paid_at'] = now;
      r['paid_amount'] = amt;
      try {
        await Adm.patch('basic_info?id=eq.${r['trainee_id']}', {'paid_month': r['period'], 'paid_amount': amt, 'paid_at': now});
      } catch (_) {}
      try {
        await Adm.rpc('admin_notify_paid', {'p_trainee': r['trainee_id'], 'p_amount': amt, 'p_period': r['period']});
      } catch (_) {}
      return 'اتسجّل الدفع ✓ وبعتنا إشعار شكر للطالب';
    });
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final amt = num.tryParse(_amt['${r['id']}']!.text.trim());
    if (amt == null || amt < 0 || !await _ask('تغيّر مبلغ فاتورة ${_nm(r)} لـ $amt جنيه؟')) return;
    await _run(() async {
      await Adm.patch('bills?id=eq.${r['id']}', {'amount': amt});
      r['amount'] = amt;
      return 'اتعدّل المبلغ ✓';
    });
  }

  Future<void> _defer(Map<String, dynamic> r) async {
    if (!await _ask('تأجيل فاتورة ${_nm(r)} (${nn(r['amount'])} ج) للشهر القادم؟ هتتضاف على فاتورة الشهر الجديد.')) return;
    await _run(() async {
      final j = await Adm.rpc('admin_bill_defer', {'p_bill': r['id']});
      return j is Map && j['ok'] == true ? 'اتأجلت لشهر ${j['to']} ✓' : '❌ ${j is Map ? j['reason'] ?? 'فشل' : 'فشل'}';
    }, reload: true);
  }

  Future<void> _waive(Map<String, dynamic> r) async {
    if (!await _ask('تشيل فاتورة ${_nm(r)} (${nn(r['amount'])} ج)؟ مش هيتطلب منه يدفعها.')) return;
    await _run(() async {
      final j = await Adm.rpc('admin_bill_waive', {'p_bill': r['id'], 'p_trainee': null});
      return j is Map && j['ok'] == true ? 'اتشالت الفلوس من عليه ✓' : '❌ فشل';
    }, reload: true);
  }

  Future<void> _disc(Map<String, dynamic> r) async {
    final a = num.tryParse(await _prompt('قيمة الخصم بالجنيه لـ ${_nm(r)}:', '') ?? '');
    if (a == null || a <= 0) return;
    final m = int.tryParse(await _prompt('الخصم ده لكام شهر (بدايةً من شهر ${r['period']})؟ 1 = الشهر ده بس', '1') ?? '');
    if (m == null || m < 1) return;
    await _run(() async {
      final j = await Adm.rpc('admin_bill_discount', {'p_trainee': r['trainee_id'], 'p_amount': a, 'p_months': m, 'p_from': r['period']});
      return j is Map && j['ok'] == true ? 'اتحفظ الخصم: $a ج = ${j['percent']}% لمدة $m شهر ✓ والفواتير المفتوحة اتحدّثت' : '❌ ${j is Map ? j['reason'] ?? 'فشل' : 'فشل'}';
    }, reload: true);
  }

  Future<void> _pausedAct(Map<String, dynamic> q, bool yes) async {
    await _run(() async {
      final j = yes ? await Adm.rpc('admin_bill_make', {'p_trainee': q['trainee_id']}) : await Adm.rpc('admin_bill_waive', {'p_bill': null, 'p_trainee': q['trainee_id']});
      if (j is Map && j['ok'] == true) return yes ? 'اتبعتت الفاتورة (${j['amount']} ج) وهتفضل على حسابه ✓' : 'اتسجّل: مفيش فلوس على الشهر ده ✓';
      return '❌ ${j is Map ? j['reason'] ?? 'فشل' : 'فشل'}';
    }, reload: true);
  }

  void _receiptText(Map<String, dynamic> r) {
    final tx = 'فاتورة شهر ${r['period']}\nالاسم: ${_nm(r)}\nالمبلغ: ${nn(r['amount'])} جنيه${nn(r['discount']) > 0 ? ' (بعد خصم ${nn(r['discount'])})' : ''}\nآخر ميعاد: ${r['due_on']}\nالحالة: ${_mos[r['status']] ?? r['status']}${r['status'] == 'paid' ? '\nاتدفع ${nn(r['paid_amount'])} يوم ${ss(r['paid_at']).substring(0, 10)}' : ''}';
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF17171A),
        title: const Text('إيصال', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
        content: SelectableText(tx, style: const TextStyle(color: Th.cream, height: 1.6)),
        actions: [
          TextButton(onPressed: () async { await Clipboard.setData(ClipboardData(text: tx)); if (c.mounted) Navigator.pop(c); }, child: const Text('نسخ')),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  Future<void> _receiptImage(String path) async {
    try {
      final s = await StaffStore.load();
      final r = await http.post(Uri.parse('$sbUrl/storage/v1/object/sign/receipts/$path'), headers: {'apikey': sbKey, 'Authorization': 'Bearer ${s?.access}', 'Content-Type': 'application/json'}, body: jsonEncode({'expiresIn': 300}));
      if (r.statusCode >= 300) throw Exception(r.statusCode);
      final u = '$sbUrl/storage/v1${jsonDecode(r.body)['signedURL']}';
      if (!mounted) return;
      showDialog<void>(context: context, builder: (c) => Dialog(backgroundColor: Colors.black, child: InteractiveViewer(child: Image.network(u, errorBuilder: (_, __, ___) => const Padding(padding: EdgeInsets.all(24), child: Text('الملف مش صورة. اتفتح من الموقع.', style: TextStyle(color: Th.cream)))))));
    } catch (e) {
      setState(() => _msg = '❌ تعذّر فتح الإيصال');
    }
  }

  String _stats(List<Map<String, dynamic>> rs) {
    final p = rs.where((r) => r['status'] == 'paid').toList();
    final ot = p.where((r) => ss(r['paid_at']).substring(0, 10).compareTo(ss(r['due_on'])) <= 0).length;
    final sh = p.where((r) => nn(r['paid_amount']) < nn(r['amount'])).length;
    return 'مدفوعة ${p.length} من ${rs.length} · في الميعاد $ot · متأخرة ${p.length - ot} · أقل من المطلوب $sh';
  }

  Widget _b(String t, VoidCallback f, {bool pri = false}) => GestureDetector(
        onTap: _busy ? null : f,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: pri ? kAc : Colors.transparent, borderRadius: BorderRadius.circular(11), border: Border.all(color: pri ? kAc : kGbd)), child: Text(t, style: TextStyle(color: pri ? Colors.black : Th.cream, fontWeight: FontWeight.w700, fontSize: 12.5))),
      );

  Widget _bill(Map<String, dynamic> r) {
    final st = ss(r['status']), late = st != 'paid' && _today().compareTo(ss(r['due_on'])) > 0;
    final info = [
      '${_mos[st] ?? st}${late ? ' (متأخرة)' : ''}',
      'آخر ميعاد ${r['due_on']}',
      if (r['claim'] == 'paid') 'قال: دفعت',
      if (r['claim'] == 'pay') 'قال: عايز أدفع',
      if (st == 'paid') 'اتدفع ${nn(r['paid_amount'])} يوم ${ss(r['paid_at']).substring(0, 10)}',
    ].join(' · ');
    final act = st == 'open' || st == 'receipt_sent';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd), color: const Color(0x0DFFFFFF)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${_nm(r)} · ${nn(r['amount'])} ج', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 14.5)),
        Padding(padding: const EdgeInsets.only(top: 3), child: Text(info, style: const TextStyle(color: kInk2, fontSize: 12))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (ss(r['receipt_path']).isNotEmpty) _b('عرض الإيصال', () => _receiptImage(ss(r['receipt_path']))),
          if (act) ...[
            SizedBox(width: 100, child: TextField(controller: _amt['${r['id']}'], keyboardType: TextInputType.number, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
            _b('تأكيد الدفع', () => _confirmPay(r), pri: true),
            _b('تعديل المبلغ', () => _edit(r)),
            _b('تأجيل للشهر القادم', () => _defer(r)),
            _b('إضافة خصم', () => _disc(r)),
            _b('مش هيدفع (شيل الفلوس)', () => _waive(r)),
          ],
          _b('إيصال', () => _receiptText(r)),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_err.isNotEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('❌ $_err', style: const TextStyle(color: Th.cream))));
    if (_rows == null) return const Center(child: CircularProgressIndicator(color: kAc));
    final per = <String>[];
    for (final r in _rows!) {
      if (!per.contains(r['period'])) per.add('${r['period']}');
    }
    per.sort((a, b) => b.compareTo(a)); // أحدث شهر الأول
    final cur = _curPeriod();
    _selPeriod ??= per.contains(cur) ? cur : (per.isNotEmpty ? per.first : null);
    if (_selPeriod != null && !per.contains(_selPeriod)) _selPeriod = per.isNotEmpty ? per.first : null;
    final shown = _selPeriod == null ? <Map<String, dynamic>>[] : _rows!.where((r) => r['period'] == _selPeriod).toList();
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 6, 18, 30), children: [
        if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_msg, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 13))),
        if (_paused.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('موقوفين من عندك — تبعت لهم فاتورة؟', style: TextStyle(color: kInk2, fontSize: 12.5, fontWeight: FontWeight.w700))),
          for (final q in _paused)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${ss(q['name'])} · ${nn(q['subscription'])} ج', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
                Text('${ss(q['status'])} · فاتورة شهر ${q['period']}', style: const TextStyle(color: kInk2, fontSize: 12)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [_b('آه ابعتها (تفضل على حسابه)', () => _pausedAct(q, true), pri: true), _b('لأ، مش هيدفع', () => _pausedAct(q, false))]),
              ]),
            ),
          const SizedBox(height: 4),
        ],
        if (per.isEmpty) const Hint('مفيش فواتير لسه.'),
        if (per.isNotEmpty) ...[
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final p in per)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _selPeriod = p),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: p == _selPeriod ? kAc : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p == _selPeriod ? kAc : kGbd),
                        ),
                        child: Text(p == cur ? '$p (الحالي)' : p, style: TextStyle(color: p == _selPeriod ? Colors.black : Th.cream, fontWeight: FontWeight.w800, fontSize: 12.5)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.only(top: 10, bottom: 8), child: Text(_stats(shown), style: const TextStyle(color: kInk2, fontWeight: FontWeight.w700, fontSize: 12.5))),
          for (final r in shown) _bill(r),
        ],
      ]),
    );
  }
}
