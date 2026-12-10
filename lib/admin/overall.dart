import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

const _cats = [('msg', 'الرسائل'), ('vn', 'الملاحظات الصوتية'), ('notes', 'الملاحظات المحفوظة'), ('up', 'ملفات المهام')];
const _limDb = 500 * 1048576, _limSt = 1024 * 1048576;

class _Row {
  String id = '', name = '';
  num msg = 0, vn = 0, notes = 0, up = 0, total = 0, time = 0, time30 = 0;
  num msgN = 0, vnN = 0, notesN = 0, upN = 0, sessions = 0, days = 0, months = 1;
  String last = '';
  num cat(String k) => switch (k) { 'msg' => msg, 'vn' => vn, 'notes' => notes, _ => up };
  num catN(String k) => switch (k) { 'msg' => msgN, 'vn' => vnN, 'notes' => notesN, _ => upN };
  num by(String k) => k == 'total' ? total : time;
}

/// Dashboard > Overall: work & income statistics, then storage / app-time usage (same numbers as the website).
class OverallTab extends StatefulWidget {
  const OverallTab({super.key});
  @override
  State<OverallTab> createState() => _OverallTabState();
}

class _OverallTabState extends State<OverallTab> {
  Map<String, dynamic>? _ac;
  List<_Row>? _rows;
  Map<String, dynamic> _g = {};
  List<Map<String, dynamic>> _snaps = [];
  DateTime? _at;
  String _err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _err = '');
    Adm.rpc('admin_timeline_stats').then((d) {
      if (mounted) setState(() => _ac = (d is Map && d['act'] != null) ? Map<String, dynamic>.from(d) : null);
    }).catchError((_) {});
    try {
      final r = await Future.wait([
        Adm.rpc('admin_stats'),
        Adm.rpc('admin_stats_detail'),
        Adm.get('usage_snapshots?select=*&order=day.asc').catchError((_) => []),
      ]);
      final a = r[0] as Map, b = r[1] as Map;
      final dm = {for (final x in (b['students'] as List? ?? [])) '${(x as Map)['id']}': x};
      final rows = <_Row>[];
      for (final s in (a['students'] as List? ?? [])) {
        s as Map;
        final d = (dm['${s['id']}'] ?? {}) as Map;
        final o = _Row()
          ..id = ss(s['id'])
          ..name = ss(s['name']).isEmpty ? '?' : ss(s['name'])
          ..msg = nn(d['msg_text_bytes']) + nn(d['msg_media_bytes'])
          ..vn = nn(d['vn_bytes'])
          ..notes = nn(d['notes_bytes'])
          ..up = nn(d['up_bytes'])
          ..msgN = nn(d['msg_n'])
          ..vnN = nn(d['vn_n'])
          ..notesN = nn(d['notes_n'])
          ..upN = nn(d['up_n'])
          ..time = nn(s['usage_s'])
          ..time30 = nn(s['usage_30d'])
          ..sessions = nn(s['sessions'])
          ..days = nn(s['active_days'])
          ..last = ss(s['last_seen']);
        o.total = o.msg + o.vn + o.notes + o.up;
        final f = [s['first_seen'], d['first_at']].where((e) => e != null).map((e) => DateTime.tryParse('$e')?.millisecondsSinceEpoch ?? 0).where((e) => e > 0).toList();
        final first = f.isEmpty ? DateTime.now().millisecondsSinceEpoch : f.reduce((x, y) => x < y ? x : y);
        o.months = ((DateTime.now().millisecondsSinceEpoch - first) / 2592e6).clamp(1, 1e9);
        rows.add(o);
      }
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _g = {'db': nn(a['db_bytes']), 'st': nn(a['storage_bytes']), 'files': nn(a['storage_files'])};
        _snaps = (r[2] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _at = DateTime.now();
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  // ---------- work & income card ----------
  Widget _big(String l, String v, [Widget? sub]) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: const TextStyle(color: kInk2, fontSize: 12)),
          const SizedBox(height: 2),
          Text(v, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Th.cream)),
          if (sub != null) sub,
        ]),
      );

  void _who(List<Map> list, String title) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (_) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(18), children: [
          Text(title, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          if (list.isEmpty) const Hint('مفيش سيشنز'),
          for (final x in list) KV(ss(x['name']), '${x['n']}'),
        ]),
      ),
    );
  }

  Widget _workCard() {
    final S = _ac;
    if (S == null) return const ACard(title: 'إحصائيات الشغل والدخل', children: [Hint('جاري التحميل…')]);
    final A = S['act'] as Map, I = (S['ideal'] ?? {}) as Map;
    final per = ((S['per'] as List?) ?? []).map((e) => e as Map).toList();
    final act = per.where((x) => x['act'] == true && nn(x['fee']) > 0).toList();
    final exp = act.fold<num>(0, (a, x) => a + nn(x['fee']));
    final mh = nn(A['weekly_h']) * 52 / 12;
    final rate = mh > 0 ? exp / mh : 0;
    final counted = per.where((x) => nn(x['n']) > 0).toList()..sort((a, b) => nn(b['n']).compareTo(nn(a['n'])));
    final today = DateTime.tryParse(ss(S['today']))?.day ?? DateTime.now().day;
    final due = act.fold<num>(0, (a, x) => a + nn(x['fee']) + nn(x['pd']));
    final paid = per.fold<num>(0, (a, x) => a + nn(x['paid_m']));
    final left = (due - paid) < 0 ? 0 : due - paid;
    final late = today > 7 && left > 0;
    final adv = act.where((x) => x['bm'] != 'arrears').length, arr = act.where((x) => x['bm'] == 'arrears').length;
    Widget cnt(String k) => GestureDetector(
          onTap: () => _who(counted.map((e) => Map<String, dynamic>.from(e)).toList(), k == 'avg' ? 'متوسط طول السيشن' : 'سعر الساعة'),
          child: Padding(padding: const EdgeInsets.only(top: 2), child: Text('من ${counted.length} طالب ▾', style: const TextStyle(color: kInk2, fontSize: 11, decoration: TextDecoration.underline))),
        );
    Widget side(String t, List<Widget> c) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Th.cream)), ...c])));
    final tableRows = per.where((x) => x['act'] == true || nn(x['n']) > 0).map((x) {
      final hm = nn(x['mins']) / 60 * 30.4 / 56;
      final r = hm > 0 ? nn(x['fee']) / hm : 0;
      return [ss(x['name']), nn(x['fee']) != 0 ? egp(nn(x['fee'])) : '—', x['bm'] == 'arrears' ? 'آخر الشهر' : 'مقدّم', nn(x['pd']) != 0 ? egp(nn(x['pd'])) : '', '${f1(hm)}h', (r != 0 && nn(x['fee']) != 0) ? '${egp(r)}/h' : '—'];
    }).toList();
    return ACard(title: 'إحصائيات الشغل والدخل · آخر 8 أسابيع', children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        side('Ideal · المخطط', [_big('ساعات الأسبوع', '${f1(nn(I['weekly_h']))} h'), _big('ساعات اليوم', '${f1(nn(I['daily_h']))} h')]),
        Container(width: 1, height: 130, color: kGbd),
        side('Actual · الفعلي', [_big('ساعات الأسبوع', '${f1(nn(A['weekly_h']))} h'), _big('ساعات اليوم', '${f1(nn(A['daily_h']))} h')]),
      ]),
      const Divider(color: kGbd, height: 18),
      Wrap(runSpacing: 4, children: [
        SizedBox(width: 150, child: _big('متوسط طول السيشن', '${f1(nn(A['avg_min']))} دقيقة', cnt('avg'))),
        SizedBox(width: 150, child: _big('سعر الساعة · الدقيقة', rate != 0 ? '${egp(rate)} · ${f1(rate / 60)} ج' : '—', cnt('rate'))),
        SizedBox(width: 150, child: _big('المتوقع شهريًا', egp(exp), Hint('${act.length} طالب مدفوع نشط'))),
        SizedBox(width: 150, child: _big('دخل الشهر ده', egp(due), Hint('اتدفع ${egp(paid)} · متبقي ${egp(left)}${late ? ' · متأخر عن يوم 7' : ''}'))),
      ]),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('تفاصيل · كل طالب', style: TextStyle(color: kInk2, fontSize: 12.5)),
          children: [
            Hint('المقدّم ($adv): دفع شهر النهارده في أول 7 أيام منه. آخر الشهر ($arr): دفع حساب الشهر اللي فات في أول 7 أيام من الشهر ده. المتأخرات مضافة على كل طالب.'),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                headingRowHeight: 34,
                dataRowMinHeight: 34,
                dataRowMaxHeight: 40,
                headingTextStyle: const TextStyle(color: kInk2, fontSize: 12),
                dataTextStyle: const TextStyle(color: Th.cream, fontSize: 12.5),
                columns: const [DataColumn(label: Text('الطالب')), DataColumn(label: Text('الاشتراك')), DataColumn(label: Text('الدفع')), DataColumn(label: Text('متأخر')), DataColumn(label: Text('ساعات/شهر')), DataColumn(label: Text('سعر الساعة'))],
                rows: [for (final r in tableRows) DataRow(cells: [for (final c in r) DataCell(Text(c))])],
              ),
            ),
          ],
        ),
      ),
    ]);
  }

  // ---------- usage cards ----------
  Widget _block(String title, String k) {
    final R = _rows!;
    final a = R.where((r) => r.by(k) > 0).toList();
    if (a.isEmpty) return ACard(title: title, children: const [Hint('لسه مفيش بيانات.')]);
    final fmt = k == 'total' ? fB : fT;
    final tot = a.fold<num>(0, (s, r) => s + r.by(k));
    final hi = a.reduce((m, r) => r.by(k) > m.by(k) ? r : m), lo = a.reduce((m, r) => r.by(k) < m.by(k) ? r : m);
    a.sort((x, y) => y.by(k).compareTo(x.by(k)));
    return ACard(title: title, children: [
      KV('الأكبر', '${hi.name} · ${fmt(hi.by(k))} · ${pc(hi.by(k), tot)}%'),
      KV('الأقل (بين اللي استخدموا)', '${lo.name} · ${fmt(lo.by(k))} · ${pc(lo.by(k), tot)}%'),
      KV('المتوسط', fmt(tot / a.length)),
      KV('إجمالي', '${fmt(tot)} · ${a.length} طالب'),
      const SizedBox(height: 8),
      const Text('الترتيب بالنسبة', style: TextStyle(fontWeight: FontWeight.w800, color: Th.cream, fontSize: 13)),
      for (final r in a) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: [Row(children: [Expanded(child: Text(r.name, style: const TextStyle(color: Th.cream))), Text('${fmt(r.by(k))} · ${pc(r.by(k), tot)}%', style: const TextStyle(fontWeight: FontWeight.w800, color: Th.cream))]), PBar(pc(r.by(k), tot).toDouble())])),
    ]);
  }

  Widget _catsCard() {
    final ct = _cats.map((c) => (c.$2, _rows!.fold<num>(0, (s, r) => s + r.cat(c.$1)))).toList();
    final tot = ct.fold<num>(0, (s, c) => s + c.$2);
    ct.sort((a, b) => b.$2.compareTo(a.$2));
    return ACard(title: 'الأكتر استخداماً (كل الطلاب)', children: [
      if (tot <= 0) const Hint('لسه مفيش بيانات.'),
      if (tot > 0) for (final c in ct) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: [Row(children: [Expanded(child: Text(c.$1, style: const TextStyle(color: Th.cream))), Text('${fB(c.$2)} · ${pc(c.$2, tot)}%', style: const TextStyle(fontWeight: FontWeight.w800, color: Th.cream))]), PBar(pc(c.$2, tot).toDouble())])),
    ]);
  }

  String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Widget _general() {
    final db = nn(_g['db']), st = nn(_g['st']);
    final R = _rows!;
    final a = R.where((r) => r.total > 0).toList();
    final today = DateTime.now();
    String sg(num n) => '${n < 0 ? '−' : '+'}${fB(n.abs())}';
    Widget grow(String label, DateTime start) {
      if (_snaps.isEmpty) return KV(label, 'لسه مفيش جرد');
      final sd = _day(start);
      final base = _snaps.reversed.firstWhere((x) => ss(x['day']).compareTo(sd) <= 0, orElse: () => _snaps.first);
      final part = ss(base['day']).compareTo(sd) > 0;
      return KV(label, 'داتابيز ${sg(db - nn(base['db_bytes']))} · تخزين ${sg(st - nn(base['storage_bytes']))}${part ? ' (من ${base['day']})' : ''}');
    }

    Widget use(String t, num u, num l) => Column(children: [KV(t, '${fB(u)} من ${fB(l)} · ${pc(u, l)}%'), PBar(pc(u, l).toDouble()), KV('الباقي', fB((l - u) < 0 ? 0 : l - u))]);
    final avg = a.isEmpty ? 0 : a.fold<num>(0, (s, r) => s + r.total) / a.length;
    final hi = a.isEmpty ? null : a.reduce((m, r) => r.total > m.total ? r : m);
    return Column(children: [
      ACard(title: 'قاعدة البيانات', children: [use('الداتابيز', db, _limDb)]),
      ACard(title: 'الملفات (Storage)', children: [use('التخزين', st, _limSt), KV('عدد الملفات', '${nn(_g['files']).round()}')]),
      ACard(title: 'استخدام الطلاب', children: [if (hi == null) const Hint('لسه مفيش بيانات.') else ...[KV('متوسط كل طالب', fB(avg)), KV('أقصى استخدام', '${hi.name} · ${fB(hi.total)}')]]),
      ACard(title: 'الزيادة بالزمن', children: [
        grow('النهارده', DateTime(today.year, today.month, today.day)),
        grow('آخر 7 أيام', today.subtract(const Duration(days: 7))),
        grow('آخر 30 يوم', today.subtract(const Duration(days: 30))),
        grow('آخر شهرين', today.subtract(const Duration(days: 60))),
        grow('الشهر الحالي', DateTime(today.year, today.month, 1)),
        KV('من يوم ما بدأنا', 'داتابيز ${fB(db)} · تخزين ${fB(st)}'),
        Hint(_snaps.isNotEmpty ? 'الجرد اليومي شغال من ${_snaps.first['day']} (كل يوم 12 بالليل بتوقيت القاهرة). أي فترة أطول من كده بتتحسب من أول جرد. الحدود (${fB(_limDb)} للداتابيز و ${fB(_limSt)} للتخزين) على باقة Free.' : 'الجرد اليومي لسه ماسجلش حاجة. الحدود (${fB(_limDb)} للداتابيز و ${fB(_limSt)} للتخزين) على باقة Free.'),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final at = _at;
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: [
        _workCard(),
        if (_err.isNotEmpty) ACard(children: [Text('❌ $_err', style: const TextStyle(color: Color(0xFFFF8A8A))), TextButton(onPressed: _load, child: const Text('حاول تاني'))]),
        if (_rows == null && _err.isEmpty) const ACard(children: [Hint('جاري التحميل…')]),
        if (_rows != null) ...[
          ACard(children: [
            Row(children: [
              Expanded(child: Text('آخر تحديث للبيانات: ${at == null ? '—' : '${at.day}/${at.month} ${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}'}${_snaps.isNotEmpty ? ' · آخر لقطة: ${_snaps.last['day']}' : ''}', style: const TextStyle(color: Th.cream, fontSize: 13))),
              TextButton(onPressed: _load, child: const Text('تحديث')),
            ]),
          ]),
          _block('استخدام التخزين في Supabase', 'total'),
          _catsCard(),
          _block('وقت استخدام التطبيق', 'time'),
          const Hint('افتح Employees واختار طالب عشان تشوف تفاصيله.'),
          _general(),
        ],
      ]),
    );
  }
}
