import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'pay.dart';
import 'ui.dart';

class _S {
  final String sid, month, day;
  final num mins;
  _S(this.sid, this.month, this.mins, this.day);
}

class _B {
  final String sid, period, status;
  final num amount, billed;
  _B(this.sid, this.period, this.status, this.amount, this.billed);
}

class _E {
  final String sid, period, name, status;
  final num amount;
  final bool hasBill;
  _E(this.sid, this.period, this.name, this.amount, this.status, this.hasBill);
}

class _St {
  String name;
  num mins = 0, money = 0;
  String why = '';
  _St(this.name);
}

/// Dashboard > Overall: a month-end report (hours, weekly hours, money, rate per hour / minute).
/// Months only open once they are over; the year and "so far" views are also available.
class OverallTab extends StatefulWidget {
  const OverallTab({super.key});
  @override
  State<OverallTab> createState() => _OverallTabState();
}

class _OverallTabState extends State<OverallTab> {
  List<_S>? _s;
  List<_B> _b = [];
  Map<String, String> _names = {};
  Map<String, num> _sub = {};
  Map<String, String> _stt = {};
  List<Map<String, dynamic>> _exp = [];
  Set<String> _act = {};
  Timer? _tm;
  String _sel = '', _err = '';
  final _now = DateTime.now();

  String get _cur => '${_now.year}-${_now.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
    _tm = Timer.periodic(const Duration(seconds: 15), (_) => _load(silent: true)); // live: edits made anywhere show up here
  }

  @override
  void dispose() {
    _tm?.cancel();
    super.dispose();
  }

  num? _m(dynamic st, dynamic en, dynamic tot) {
    int? p(dynamic t) {
      final x = '${t ?? ''}'.split(':');
      if (x.length < 2) return null;
      final h = int.tryParse(x[0]), m = int.tryParse(x[1]);
      return h == null || m == null ? null : h * 60 + m;
    }

    final a = p(st), b = p(en);
    num? m = (a != null && b != null && b > a) ? b - a : null;
    if (m == null || m == 0) {
      final t = nn(tot);
      m = t > 0 ? t : null;
    }
    return m;
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _err = '');
    try {
      final r = await Future.wait([
        Adm.get('daily_supply?select=trainee_id,supply_date,start_time,end_time,total_minutes&order=supply_date.asc&limit=20000'),
        Adm.get('bills?select=trainee_id,period,amount,status,paid_amount&limit=20000'),
        Adm.get('basic_info?select=id,trainee,subscription,status_as_of_today&limit=2000'),
        Adm.get('expenses?select=name,amount,month&limit=5000').catchError((_) => []),
      ]);
      final s = <_S>[];
      for (final x in (r[0] as List)) {
        final m = _m(x['start_time'], x['end_time'], x['total_minutes']);
        if (m == null || m < 5 || m > 600) continue;
        s.add(_S('${x['trainee_id']}', '${x['supply_date']}'.substring(0, 7), m, '${x['supply_date']}'.substring(0, 10)));
      }
      final b = [for (final x in (r[1] as List)) _B('${x['trainee_id']}', ss(x['period']), ss(x['status']), nn(x['paid_amount']) > 0 ? nn(x['paid_amount']) : nn(x['amount']), nn(x['amount']))];
      final nm = {for (final x in (r[2] as List)) '${x['id']}': ss(x['trainee']).isEmpty ? '?' : ss(x['trainee'])};
      if (!mounted) return;
      setState(() {
        _s = s;
        _b = b;
        _names = nm;
        _sub = {for (final x in (r[2] as List)) '${x['id']}': nn(x['subscription'])};
        _exp = [for (final x in (r[3] as List)) Map<String, dynamic>.from(x as Map)];
        _stt = {for (final x in (r[2] as List)) '${x['id']}': ss(x['status_as_of_today']).toLowerCase().trim()};
        _act = {for (final x in (r[2] as List)) if (RegExp(r'^active', caseSensitive: false).hasMatch(ss(x['status_as_of_today']).trim()) && ss(x['trainee']).toLowerCase().trim() != 'thabit mock') '${x['id']}'};
        if (_sel.isEmpty) {
          final ms = _months();
          final last = ms.where((m) => m.compareTo(_cur) < 0).toList();
          _sel = (_now.day <= 5 && last.isNotEmpty) ? 'm:${last.last}' : 'm:$_cur';
        }
      });
    } catch (e) {
      if (mounted && !silent) setState(() => _err = '$e');
    }
  }

  List<String> _months() {
    final set = <String>{_cur, ..._s!.map((e) => e.month), ..._b.map((e) => e.period).where((e) => RegExp(r'^\d{4}-\d{2}$').hasMatch(e))};
    return (set.where((m) => m.compareTo(_cur) <= 0).toList())..sort((a, b) => a.compareTo(b));
  }

  final _chipsCtl = ScrollController();
  bool _chipsJumped = false;

  /// '9:26' -> '9 س 26 د' (clear hours and minutes)
  String _dur(num mins) {
    final h = mins ~/ 60, m = mins.round() % 60;
    return h > 0 ? '$h س ${m.toString().padLeft(2, '0')} د' : '$m د';
  }

  int _daysIn(String m) => DateTime(int.parse(m.substring(0, 4)), int.parse(m.substring(5)) + 1, 0).day;

  String _mname(String m) {
    const n = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    return '${n[int.parse(m.substring(5)) - 1]} ${m.substring(0, 4)}';
  }

  String _hm(num mins) => '${mins ~/ 60}:${(mins.round() % 60).toString().padLeft(2, '0')}';
  String _h(num mins) => '${f1(mins / 60)} ساعة';

  Widget _chip(String label, String id) {
    const locked = false;
    final on = _sel == id;
    return GestureDetector(
      onTap: () {
        if (locked) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الشهر ده لسه ما خلصش. التفاصيل بتتفتح بعد ما يخلص.')));
          return;
        }
        setState(() => _sel = id);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: on ? kAc.withOpacity(.18) : Colors.transparent, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? kAc : kGbd)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (locked) const Padding(padding: EdgeInsets.only(right: 5), child: Icon(Icons.lock_outline, size: 13, color: kInk2)),
          Text(label, style: TextStyle(color: locked ? kInk2 : (on ? kAc : Th.cream), fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      ),
    );
  }

  void _list(String title, List<_St> L, {bool money = true}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (_) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .75),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(18), children: [
            Text(title, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            for (final x in L) KV(x.name, '${_dur(x.mins)}${money && x.money > 0 ? ' · دفع ${egp(x.money)}' : ''}${x.why.isEmpty ? '' : ' · ${x.why}'}'),
          ]),
        ),
      ),
    );
  }

  Widget _stat(String l, String v, {String? sub, VoidCallback? onTap}) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l, style: const TextStyle(color: kInk2, fontSize: 12)),
              const SizedBox(height: 4),
              Text(v, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w900, fontSize: 17)),
              if (sub != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(sub, style: TextStyle(color: kInk2, fontSize: 11, decoration: onTap != null ? TextDecoration.underline : null))),
            ]),
          ),
        ),
      );

  Widget _report() {
    final all = _months();
    List<String> P;
    String title;
    if (_sel == 'all') {
      P = all;
      title = 'لحد دلوقتي (Overall)';
    } else if (_sel.startsWith('y:')) {
      final y = _sel.substring(2);
      P = all.where((m) => m.startsWith(y)).toList();
      title = 'سنة $y (لحد دلوقتي)';
    } else {
      P = [_sel.substring(2)];
      title = P.first == _cur ? '${_mname(P.first)} — لحد دلوقتي' : _mname(P.first);
    }
    if (P.isEmpty) return const ACard(children: [Hint('مفيش شهور خلصت لسه.')]);
    final inP = P.toSet();
    final sess = _s!.where((x) => inP.contains(x.month)).toList();
    final bills = _b.where((x) => inP.contains(x.period)).toList();
    final hasBills = bills.any((x) => x.status == 'paid');

    // per student & month: counted only when that month's bill is paid (or there are no bills at all)
    final paidCell = {for (final x in bills.where((x) => x.status == 'paid')) '${x.sid}|${x.period}'};
    final inc = <String, _St>{}, out = <String, _St>{};
    _St get(Map<String, _St> m, String id) => m.putIfAbsent(id, () => _St(_names[id] ?? '?'));
    for (final x in sess) {
      final ok = !hasBills || paidCell.contains('${x.sid}|${x.month}');
      if (ok) {
        get(inc, x.sid).mins += x.mins;
      } else {
        get(out, x.sid).mins += x.mins;
      }
    }
    num money = 0;
    for (final x in bills) {
      if (x.status == 'paid') {
        money += x.amount;
        get(inc, x.sid).money += x.amount;
      } else {
        final o = get(out, x.sid);
        o.why = _why(x.sid, x.status);
      }
    }
    for (final e in out.entries) {
      if (e.value.why.isEmpty) e.value.why = _why(e.key, 'nobill');
    }
    // students that had a paid bill but also unpaid ones in other months stay in "out" only for those months
    inc.removeWhere((k, v) => v.mins == 0 && v.money == 0);
    final I = inc.values.toList()..sort((a, b) => b.mins.compareTo(a.mins));
    final O = out.values.toList()..sort((a, b) => b.mins.compareTo(a.mins));
    final totalMins = I.fold<num>(0, (a, x) => a + x.mins);

    int dm(String m) => m == _cur ? _now.day : _daysIn(m);
    int days;
    if (_sel == 'all') {
      final firstM = all.last;
      days = DateTime.now().difference(DateTime(int.parse(firstM.substring(0, 4)), int.parse(firstM.substring(5)), 1)).inDays + 1;
    } else {
      days = P.fold<int>(0, (a, m) => a + dm(m));
    }
    final weeks = days / 7, nMonths = P.length;
    final weekly = totalMins / weeks, daily = totalMins / days;
    final rateH = totalMins > 0 && money > 0 ? money / (totalMins / 60) : 0;
    final single = P.length == 1 && P.first == _cur;
    final projected = single ? totalMins / _now.day * _daysIn(_cur) : null;
    final todayKey = '${_now.year}-${_now.month.toString().padLeft(2, '0')}-${_now.day.toString().padLeft(2, '0')}';
    final todayMins = _s!.where((x) => x.day == todayKey).fold<num>(0, (a, x) => a + x.mins);
    final exp = _expected(P);
    final expTotal = exp.where((x) => x.status != 'waived').fold<num>(0, (a, x) => a + x.amount);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ACard(title: title, children: [
        Row(children: [
          _stat('اللي اتقبض', egp(money), sub: 'لحظي · بيتحدّث لوحده'),
          _stat('المصاريف', egp(_exp.where((x) => P.contains(ss(x['month']))).fold<num>(0, (a, x) => a + nn(x['amount']))), sub: 'من المساعد ▾', onTap: () {
            final it = _exp.where((x) => P.contains(ss(x['month']))).toList();
            _how('المصاريف · $title', it.isEmpty ? 'مفيش مصاريف متسجّلة للفترة دي.' : it.map((x) => '• ${ss(x['name'])} (${ss(x['month'])}): ${egp(nn(x['amount']))}').join('\n'));
          }),
          _stat('المفروض أقبض', egp(expTotal), sub: '${exp.where((x) => x.status != 'waived').length} طالب ▾', onTap: () => _expectedSheet(title, P)),
        ]),
        Row(children: [
          _stat('إجمالي الساعات', _h(totalMins), sub: 'من ${I.length} طالب ▾', onTap: () => _list('ساعات كل طالب · $title', I, money: hasBills)),
          _stat('ساعات النهارده', _h(todayMins), sub: 'عدّل كل طالب ▾ · متوسط اليوم ${_h(daily)}', onTap: _todaySheet),
        ]),
        Row(children: [
          _stat('ساعات الأسبوع', _h(weekly), sub: 'متوسط ${f1(weeks)} أسبوع'),
          _stat(single ? 'ساعات الشهر' : 'متوسط الشهر', _h(single ? totalMins : totalMins / nMonths), sub: single ? 'المتوقع لآخره ${_h(projected!)}' : '$nMonths شهر'),
        ]),
        if (hasBills)
          Row(children: [
            _stat('سعر الساعة', rateH > 0 ? egp(rateH) : '—', sub: 'إزاي اتحسب ▾', onTap: () => _how('سعر الساعة', '${egp(money)} (اللي اتقبض)\n÷ ${_h(totalMins)} (ساعات الطلبة اللي دفعوا)\n= ${rateH > 0 ? egp(rateH) : '—'} للساعة')),
            _stat('سعر الدقيقة', rateH > 0 ? egp(rateH / 60) : '—', sub: 'إزاي اتحسب ▾', onTap: () => _how('سعر الدقيقة', 'سعر الساعة ${rateH > 0 ? egp(rateH) : '—'} ÷ 60\n= ${rateH > 0 ? egp(rateH / 60) : '—'} للدقيقة')),
            _stat('الشهر', egp(money / nMonths), sub: 'متوسط ▾', onTap: () => _how('متوسط الشهر', '${egp(money)} (اللي اتقبض)\n÷ $nMonths شهر\n= ${egp(money / nMonths)}')),
          ])
        else
          const Hint('مفيش مدفوعات متسجلة للفترة دي، فالفلوس وسعر الساعة والدقيقة مش معروضين.'),
      ]),
      if (O.isNotEmpty && hasBills)
        ACard(title: 'برّه الحسبة', children: [
          const Hint('الطلبة دول مش محسوبين في الساعات ولا الفلوس لأن فاتورتهم مش مدفوعة أو مش موجودة.'),
          for (final x in O) KV(x.name, '${x.why}${x.mins > 0 ? ' · ${_dur(x.mins)}' : ''}'),
        ]),
      if (I.isNotEmpty)
        ACard(title: 'ساعات كل طالب', children: [
          const Hint('الوقت بالساعات والدقايق (٩ س ٢٦ د)، والمبلغ هو اللي الطالب دفعه في الفترة دي.'),
          for (final x in I) KV(x.name, '${_dur(x.mins)}${hasBills && x.money > 0 ? ' · دفع ${egp(x.money)}' : ''}'),
        ]),
    ]);
  }

  /// What we expect to collect: every bill that is not waived, plus (for the current month) active students with no bill yet.
  List<_E> _expected(List<String> P) {
    final out = <_E>[];
    final have = <String>{};
    for (final b in _b.where((x) => P.contains(x.period))) {
      have.add('${b.sid}|${b.period}');
      out.add(_E(b.sid, b.period, _names[b.sid] ?? '?', b.status == 'paid' ? b.amount : b.billed, b.status, true));
    }
    if (P.contains(_cur)) {
      for (final id in _act) {
        if (!have.contains('$id|$_cur') && (_sub[id] ?? 0) > 0) out.add(_E(id, _cur, _names[id] ?? '?', _sub[id]!, 'nobill', false));
      }
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  /// Account status wins over the bill status: paused / terminated accounts are never "waived".
  String _why(String sid, String bill) {
    final a = _stt[sid] ?? '';
    if (a.startsWith('pause')) return 'موقوف مؤقتًا';
    if (a.contains('terminat') || a.startsWith('past') || a.startsWith('ended')) return 'موقوف نهائيًا';
    return const {'paid': 'دفع ✓', 'open': 'لسه ما دفعش', 'receipt_sent': 'بعت إيصال', 'deferred': 'مؤجل', 'waived': 'معفي (مش بيدفع)', 'nobill': 'من غير فاتورة'}[bill] ?? bill;
  }


  void _expectedSheet(String title, List<String> P) {
    final L = _expected(P);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(18), children: [
            Text('المفروض أقبض · $title', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
            const Hint('دوس على أي طالب: لو مش المفروض يدفع اختار "مش بيدفع"، ولو دفع اختار "دفع" وهيتبعتله شكر. التعديل بيظهر في Overall فورًا.'),
            for (final x in L)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () { Navigator.pop(c); _fix(x, title, P); },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(children: [
                    Expanded(child: Text('${x.name}${P.length > 1 ? ' · ${x.period}' : ''}', style: TextStyle(color: x.status == 'waived' ? kInk2 : Th.cream, fontWeight: FontWeight.w700, decoration: x.status == 'waived' ? TextDecoration.lineThrough : null))),
                    Text(x.status == 'waived' ? '' : egp(x.amount), style: const TextStyle(color: Th.cream)),
                    const SizedBox(width: 10),
                    Text(_why(x.sid, x.status), style: TextStyle(color: x.status == 'paid' ? kAc : kInk2, fontSize: 12)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _fix(_E x, String title, List<String> P) async {
    final c = TextEditingController(text: x.amount > 0 ? '${x.amount.round()}' : '');
    final a = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF1B1B1F),
        title: Text('${x.name} · ${x.period}', style: const TextStyle(color: Th.cream, fontSize: 15)),
        content: TextField(controller: c, keyboardType: TextInputType.number, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'المبلغ (جنيه)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, 'waive'), child: const Text('مش بيدفع', style: TextStyle(color: Color(0xFFF87171)))),
          TextButton(onPressed: () => Navigator.pop(d, 'amt'), child: const Text('تعديل المبلغ')),
          TextButton(onPressed: () => Navigator.pop(d, 'pay'), child: const Text('دفع ✓')),
        ],
      ),
    );
    if (a == null) return _expectedSheet(title, P);
    final v = num.tryParse(c.text.trim());
    try {
      if (a == 'waive') {
        await PayOps.waive(x.sid, x.period);
      } else if (v == null || v <= 0) {
        _toast('اكتب مبلغ صحيح.');
      } else if (a == 'amt') {
        await PayOps.setAmount(x.sid, x.period, v);
      } else {
        final n = await PayOps.markPaid(x.sid, x.period, v);
        _toast('اتسجّل الدفع ✓ $n');
      }
      await _load(silent: true);
    } catch (e) {
      _toast('$e');
    }
    if (mounted) _expectedSheet(title, P);
  }

  void _how(String t, String body) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (_) => SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)), const SizedBox(height: 10), Text(body, style: const TextStyle(color: Th.cream, height: 1.8, fontSize: 14.5))]))),
    );
  }

  /// Today's sessions per student: nudge the minutes by hand (the same daily_supply row everything else reads).
  Future<void> _todaySheet() async {
    final today = '${_now.year}-${_now.month.toString().padLeft(2, '0')}-${_now.day.toString().padLeft(2, '0')}';
    List<Map<String, dynamic>> rows = [];
    Future<void> load() async => rows = (await Adm.get('daily_supply?supply_date=eq.$today&select=id,trainee_id,start_time,end_time,total_minutes') as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    await load();
    if (!mounted) return;
    int mins(Map x) {
      int? p(dynamic t) { final a = ss(t).split(':'); return a.length < 2 ? null : (int.tryParse(a[0]) ?? 0) * 60 + (int.tryParse(a[1]) ?? 0); }
      final a = p(x['start_time']), b = p(x['end_time']);
      final t = nn(x['total_minutes']).toInt();
      return t > 0 ? t : (a != null && b != null && b > a ? b - a : 0);
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => StatefulBuilder(
        builder: (c, setS) {
          Future<void> bump(Map x, int d) async {
            final v = (mins(x) + d).clamp(0, 600);
            try {
              await Adm.patch('daily_supply?id=eq.${x['id']}', {'total_minutes': v});
              x['total_minutes'] = v;
              x['start_time'] = null;
              x['end_time'] = null;
              await _load(silent: true);
              setS(() {});
            } catch (e) {
              _toast('$e');
            }
          }
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .75),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(18), children: [
                const Text('جلسات النهارده', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
                const Hint('الأرقام بالدقايق. زوّد أو قلّل 5 دقايق، والتعديل بيتحسب في كل حتة فورًا.'),
                if (rows.isEmpty) const Hint('مفيش جلسات متسجّلة النهارده.'),
                for (final x in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(child: Text(_names['${x['trainee_id']}'] ?? '?', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))),
                      IconButton(onPressed: () => bump(x, -5), icon: const Icon(Icons.remove_circle_outline, color: kInk2)),
                      SizedBox(width: 54, child: Text('${mins(x)} د', textAlign: TextAlign.center, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800))),
                      IconButton(onPressed: () => bump(x, 5), icon: const Icon(Icons.add_circle_outline, color: kAc)),
                    ]),
                  ),
              ]),
            ),
          );
        },
      ),
    );
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    if (_err.isNotEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('❌ $_err', style: const TextStyle(color: Th.cream))));
    if (_s == null || _sel.isEmpty) return const Center(child: CircularProgressIndicator(color: kAc));
    final ms = _months();
    if (!_chipsJumped) {
      _chipsJumped = true;
      WidgetsBinding.instance.addPostFrameCallback((_) { if (_chipsCtl.hasClients) _chipsCtl.jumpTo(_chipsCtl.position.maxScrollExtent); });
    }
    final chips = <Widget>[_chip('Overall', 'all')];
    for (var i = 0; i < ms.length; i++) {
      final m = ms[i];
      chips.add(Padding(padding: const EdgeInsets.only(left: 8), child: _chip(m == _cur ? '${_mname(m)} • الآن' : _mname(m), 'm:$m')));
      final y = m.substring(0, 4);
      if (i == ms.length - 1 || ms[i + 1].substring(0, 4) != y) chips.add(Padding(padding: const EdgeInsets.only(left: 8), child: _chip('سنة $y', 'y:$y')));
    }
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 30), children: [
        SizedBox(
          height: 46,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView(controller: _chipsCtl, scrollDirection: Axis.horizontal, children: chips),
          ),
        ),
        const SizedBox(height: 10),
        _report(),
      ]),
    );
  }
}
