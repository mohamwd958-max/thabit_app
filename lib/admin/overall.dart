import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

class _S {
  final String sid, month;
  final num mins;
  _S(this.sid, this.month, this.mins);
}

class _B {
  final String sid, period, status;
  final num amount;
  _B(this.sid, this.period, this.status, this.amount);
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
  String _sel = 'all', _err = '';
  final _now = DateTime.now();

  String get _cur => '${_now.year}-${_now.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _load();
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

  Future<void> _load() async {
    setState(() => _err = '');
    try {
      final r = await Future.wait([
        Adm.get('daily_supply?select=trainee_id,supply_date,start_time,end_time,total_minutes&order=supply_date.asc&limit=20000'),
        Adm.get('bills?select=trainee_id,period,amount,status,paid_amount&limit=20000'),
        Adm.get('basic_info?select=id,trainee&limit=2000'),
      ]);
      final s = <_S>[];
      for (final x in (r[0] as List)) {
        final m = _m(x['start_time'], x['end_time'], x['total_minutes']);
        if (m == null || m < 5 || m > 600) continue;
        s.add(_S('${x['trainee_id']}', '${x['supply_date']}'.substring(0, 7), m));
      }
      final b = [for (final x in (r[1] as List)) _B('${x['trainee_id']}', ss(x['period']), ss(x['status']), nn(x['paid_amount']) > 0 ? nn(x['paid_amount']) : nn(x['amount']))];
      final nm = {for (final x in (r[2] as List)) '${x['id']}': ss(x['trainee']).isEmpty ? '?' : ss(x['trainee'])};
      if (!mounted) return;
      setState(() {
        _s = s;
        _b = b;
        _names = nm;
        final ms = _months();
        final last = ms.where((m) => m.compareTo(_cur) < 0).toList();
        _sel = (_now.day <= 5 && last.isNotEmpty) ? 'm:${last.first}' : 'all';
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  List<String> _months() {
    final set = <String>{..._s!.map((e) => e.month), ..._b.map((e) => e.period).where((e) => RegExp(r'^\d{4}-\d{2}$').hasMatch(e))};
    return set.toList()..sort((a, b) => b.compareTo(a));
  }

  int _daysIn(String m) => DateTime(int.parse(m.substring(0, 4)), int.parse(m.substring(5)) + 1, 0).day;

  String _mname(String m) {
    const n = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
    return '${n[int.parse(m.substring(5)) - 1]} ${m.substring(0, 4)}';
  }

  String _hm(num mins) => '${mins ~/ 60}:${(mins.round() % 60).toString().padLeft(2, '0')}';
  String _h(num mins) => '${f1(mins / 60)} ساعة';

  Widget _chip(String label, String id, {bool locked = false}) {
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
            for (final x in L) KV(x.name, '${_hm(x.mins)} ساعة${money && x.money > 0 ? ' · ${egp(x.money)}' : ''}${x.why.isEmpty ? '' : ' · ${x.why}'}'),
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
      P = all.where((m) => m.startsWith(y) && m.compareTo(_cur) < 0).toList();
      title = 'سنة $y (الشهور اللي خلصت بس)';
    } else {
      P = [_sel.substring(2)];
      title = _mname(P.first);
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
        o.why = x.status == 'open' ? 'لسه ما دفعش' : (x.status == 'waived' ? 'معفي' : x.status);
      }
    }
    for (final e in out.entries) {
      if (e.value.why.isEmpty) e.value.why = 'من غير فاتورة';
    }
    // students that had a paid bill but also unpaid ones in other months stay in "out" only for those months
    inc.removeWhere((k, v) => v.mins == 0 && v.money == 0);
    final I = inc.values.toList()..sort((a, b) => b.mins.compareTo(a.mins));
    final O = out.values.toList()..sort((a, b) => b.mins.compareTo(a.mins));
    final totalMins = I.fold<num>(0, (a, x) => a + x.mins);

    int days;
    if (_sel == 'all') {
      final firstM = all.last;
      days = DateTime.now().difference(DateTime(int.parse(firstM.substring(0, 4)), int.parse(firstM.substring(5)), 1)).inDays + 1;
    } else {
      days = P.fold<int>(0, (a, m) => a + _daysIn(m));
    }
    final weeks = days / 7;
    final weekly = totalMins / weeks;
    final rateH = totalMins > 0 && money > 0 ? money / (totalMins / 60) : 0;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ACard(title: title, children: [
        Row(children: [
          _stat('إجمالي الساعات', _h(totalMins), sub: 'من ${I.length} طالب ▾', onTap: () => _list('ساعات كل طالب · $title', I, money: hasBills)),
          _stat('ساعات الأسبوع', _h(weekly), sub: 'متوسط ${f1(weeks)} أسبوع'),
        ]),
        if (hasBills) ...[
          Row(children: [
            _stat('اللي اتقبض', egp(money)),
            _stat('الساعة', rateH > 0 ? egp(rateH) : '—', sub: rateH > 0 ? 'الدقيقة ${f1(rateH / 60)} ج' : null),
          ]),
        ] else
          const Hint('بيانات الدفع للفترة دي مش موجودة، فالفلوس وسعر الساعة مش معروضين.'),
        if (!hasBills) const Hint('الساعات فوق لكل اللي حضروا في الفترة دي.'),
      ]),
      if (O.isNotEmpty && hasBills)
        ACard(title: 'برّه الحسبة', children: [
          const Hint('الطلبة دول مش محسوبين في الساعات ولا الفلوس لأن فاتورتهم مش مدفوعة أو مش موجودة.'),
          for (final x in O) KV(x.name, '${x.why}${x.mins > 0 ? ' · ${_hm(x.mins)} ساعة' : ''}'),
        ]),
      if (I.isNotEmpty)
        ACard(title: 'ساعات كل طالب', children: [
          for (final x in I) KV(x.name, '${_hm(x.mins)} ساعة${hasBills && x.money > 0 ? ' · ${egp(x.money)}' : ''}'),
        ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (_err.isNotEmpty) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('❌ $_err', style: const TextStyle(color: Th.cream))));
    if (_s == null) return const Center(child: CircularProgressIndicator(color: kAc));
    final ms = _months();
    final years = ms.map((m) => m.substring(0, 4)).toSet().toList()..sort((a, b) => b.compareTo(a));
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 30), children: [
        SizedBox(
          height: 46,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              _chip('Overall', 'all'),
              for (final y in years) Padding(padding: const EdgeInsets.only(left: 8), child: _chip('سنة $y', 'y:$y')),
              for (final m in ms) Padding(padding: const EdgeInsets.only(left: 8), child: _chip(_mname(m), 'm:$m', locked: m.compareTo(_cur) >= 0)),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        _report(),
      ]),
    );
  }
}
