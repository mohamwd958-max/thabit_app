import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'pay.dart';
import 'schedule.dart';
import 'ui.dart';

const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
String _perName(String p) {
  final a = p.split('-');
  return a.length == 2 ? '${_months[(int.tryParse(a[1]) ?? 1) - 1]} ${a[0]}' : p;
}

String _perNow() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}';
}

String _n(dynamic v) {
  final d = num.tryParse(ss(v)) ?? 0;
  return d == d.roundToDouble() ? '${d.round()}' : d.toStringAsFixed(1);
}

Map<String, dynamic> _o(String l, String a, [Map<String, dynamic>? d]) => {'l': l, 'a': a, 'd': d ?? {}};

/// Persistent assistant channel (table asst_msgs). Never deletes anything; every answer is stored.
class Asst {
  static Future<Map<String, dynamic>> say(String body, {List<Map<String, dynamic>>? options, String? kind, Map<String, dynamic>? ctx, String role = 'asst'}) async {
    final r = await Adm.postRet('asst_msgs', {'role': role, 'body': body, 'options': options, 'kind': kind, 'ctx': ctx});
    return Map<String, dynamic>.from((r as List).first as Map);
  }

  static bool _isActive(Map s) => RegExp(r'^active', caseSensitive: false).hasMatch(ss(s['status_as_of_today']).trim()) && ss(s['trainee']).toLowerCase().trim() != 'thabit mock';

  static Future<Map<String, dynamic>> snap(String p) async {
    final st = (await Adm.get('basic_info?select=id,trainee,status_as_of_today,billing_note,subscription&limit=1000') as List).where((s) => _isActive(s as Map)).map((e) => Map<String, dynamic>.from(e as Map)).toList()
      ..sort((a, b) => ss(a['trainee']).toLowerCase().compareTo(ss(b['trainee']).toLowerCase()));
    final bills = {for (final b in (await Adm.get('bills?period=eq.$p&select=id,trainee_id,status,amount,paid_amount&limit=1000') as List)) ss((b as Map)['trainee_id']): Map<String, dynamic>.from(b)};
    final paid = <Map<String, dynamic>>[], unpaid = <Map<String, dynamic>>[], waived = <Map<String, dynamic>>[], deferred = <Map<String, dynamic>>[];
    for (final s in st) {
      final b = bills[ss(s['id'])], k = ss(b?['status']);
      s['bill'] = b;
      (k == 'paid' ? paid : k == 'waived' ? waived : k == 'deferred' ? deferred : unpaid).add(s);
    }
    return {'paid': paid, 'unpaid': unpaid, 'waived': waived, 'deferred': deferred, 'all': st};
  }

  static String _names(List l) => l.isEmpty ? '—' : l.map((s) => ss(s['trainee'])).join('، ');

  static Future<void> payOpening(String p, {String kind = 'pay_check'}) async {
    final s = await snap(p);
    final un = s['unpaid'] as List, pd = s['paid'] as List, wv = s['waived'] as List, df = s['deferred'] as List;
    var b = '${kind == 'pay_check' ? 'أول أسبوع في الشهر خلّص 🗓 — ' : ''}مراجعة مدفوعات ${_perName(p)}\n\n✅ دفعوا (${pd.length}): ${_names(pd)}';
    b += '\n⏳ لسه ما دفعوش (${un.length}): ${_names(un)}';
    if (df.isNotEmpty) b += '\n🕓 مؤجلين (${df.length}): ${_names(df)}';
    if (wv.isNotEmpty) b += '\n🚫 معفيين (${wv.length}): ${_names(wv)}';
    if (un.isEmpty) {
      await say('$b\n\nكله متسجّل ✓. مفيش حد ناقص.', kind: kind, ctx: {'period': p}, options: [_o('تفاصيل طالب', 'details'), _o('خلاص', 'menu')]);
    } else {
      await say('$b\n\nفي حد من اللي ما دفعوش المفروض يدفع؟', kind: kind, ctx: {'period': p}, options: [
        _o('لا، ولا واحد منهم', 'none', {'p': p}),
        _o('أيوة، فيه ناس', 'review', {'p': p}),
        _o('راجعهم واحد واحد', 'review', {'p': p}),
        _o('تفاصيل طالب', 'details'),
      ]);
    }
  }

  static String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Week being reviewed (Monday-based): Thu..Sun → this week, Mon..Wed → last week.
  static DateTime reviewWeek() {
    final n = DateTime.now(), mon = DateTime(n.year, n.month, n.day - (n.weekday - 1));
    return n.weekday >= 4 ? mon : DateTime(mon.year, mon.month, mon.day - 7);
  }

  static Future<void> ensureWeekly() async {
    if (DateTime.now().weekday < 4) return;
    final w = ymd(reviewWeek());
    final ex = await Adm.get('asst_msgs?kind=eq.week_check&ctx->>week=eq.$w&select=id&limit=1') as List;
    if (ex.isNotEmpty) return;
    await say('آخر الأسبوع 🗓 — نراجع الخطط.\nأولًا: هل كل طالب وصل للي كنتوا عايزينه الأسبوع ده؟ وبعدها نحط خطة الأسبوع الجاي.', kind: 'week_check', ctx: {'week': w}, options: [_o('نراجع الأسبوع ده', 'wk_out_list'), _o('خطط الأسبوع الجاي', 'wk_plan_list')]);
  }

  /// Active students who had a session scheduled today, whose time passed over an hour ago, with less than 15 minutes recorded.
  static Future<List<Map<String, dynamic>>> dayMissing() async {
    final now = DateTime.now(), today = ymd(now), nowMin = now.hour * 60 + now.minute;
    final st = (await Adm.get('basic_info?select=id,trainee,status_as_of_today,days_a_week,session_time,session_tz&limit=1000') as List).where((x) => _isActive(x as Map)).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final r = await Future.wait([
      Adm.get('asst_skips?to_day=gte.$today&from_day=lte.$today&select=trainee_id'),
      Adm.get('daily_supply?supply_date=eq.$today&select=trainee_id,total_minutes,start_time,end_time'),
      Adm.get('session_live?day=eq.$today&status=in.(running,pending,done)&select=trainee_id,status'),
    ]);
    final skip = {for (final x in r[0] as List) ss((x as Map)['trainee_id'])};
    final running = {for (final x in r[2] as List) if (ss((x as Map)['status']) == 'running') ss(x['trainee_id'])};
    final done = <String, num>{};
    for (final x in r[1] as List) {
      var m = nn((x as Map)['total_minutes']);
      if (m == 0) {
        int? p(dynamic t) { final a = ss(t).split(':'); return a.length < 2 ? null : (int.tryParse(a[0]) ?? 0) * 60 + (int.tryParse(a[1]) ?? 0); }
        final a = p(x['start_time']), b = p(x['end_time']);
        if (a != null && b != null && b > a) m = b - a;
      }
      done[ss(x['trainee_id'])] = (done[ss(x['trainee_id'])] ?? 0) + m;
    }
    final out = <Map<String, dynamic>>[];
    for (final s in st) {
      final id = ss(s['id']), t = Sched.minutes(s['session_time'], s['session_tz']);
      if (!Sched.isToday(s) || t == null || nowMin < t + 60 || skip.contains(id) || running.contains(id) || (done[id] ?? 0) >= 15) continue;
      out.add(s);
    }
    out.sort((a, b) => ss(a['trainee']).toLowerCase().compareTo(ss(b['trainee']).toLowerCase()));
    return out;
  }

  /// Past scheduled days (last 14) with under 15 minutes recorded and no "absent" mark.
  static Future<List<Map<String, dynamic>>> pastMissing() async {
    final now = DateTime.now(), from = now.subtract(const Duration(days: 14)), today = ymd(now);
    final st = (await Adm.get('basic_info?select=id,trainee,status_as_of_today,days_a_week&limit=1000') as List).where((x) => _isActive(x as Map)).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final r = await Future.wait([
      Adm.get('asst_skips?to_day=gte.${ymd(from)}&select=trainee_id,from_day,to_day'),
      Adm.get('daily_supply?supply_date=gte.${ymd(from)}&supply_date=lt.$today&select=trainee_id,supply_date,total_minutes'),
    ]);
    final got = <String, num>{};
    for (final x in r[1] as List) {
      final k = '${ss((x as Map)['trainee_id'])}|${ss(x['supply_date'])}';
      got[k] = (got[k] ?? 0) + nn(x['total_minutes']);
    }
    final out = <Map<String, dynamic>>[];
    for (var i = 1; i <= 14; i++) {
      final d = now.subtract(Duration(days: i)), k = ymd(d);
      for (final s in st) {
        final id = ss(s['id']);
        if (!Sched.isDay(s, d) || (got['$id|$k'] ?? 0) >= 15) continue;
        if ((r[0] as List).any((z) => ss((z as Map)['trainee_id']) == id && ss(z['from_day']).compareTo(k) <= 0 && ss(z['to_day']).compareTo(k) >= 0)) continue;
        out.add({'s': s, 'day': k});
      }
    }
    return out;
  }

  static Future<void> postPastList() async {
    final m = await pastMissing();
    if (m.isEmpty) {
      await say('مفيش أيام فاتت ناقصة (آخر 14 يوم) ✓', options: [_o('القايمة', 'menu')]);
      return;
    }
    await say('الأيام الفاتتة اللي ما اتسجّلتش (أقل من 15 دقيقة) — ${m.length} باقيين. اختار واحد:', options: [for (final e in m.take(40)) _o('${ss((e['s'] as Map)['trainee'])} · ${ss(e['day'])}', 'dc', {'sid': ss((e['s'] as Map)['id']), 'day': ss(e['day'])}), _o('كفاية كده', 'menu')]);
  }

  static Future<void> postDayList({bool force = false}) async {
    final m = await dayMissing();
    if (m.isEmpty) {
      if (force) await say('كل جلسات النهارده متسجّلة (15 دقيقة أو أكتر) ✓', options: [_o('ما اتسجّلوش (أيام فاتت)', 'um_list'), _o('القايمة', 'menu')]);
      return;
    }
    final key = '${ymd(DateTime.now())}:${(m.map((e) => ss(e['id'])).toList()..sort()).join(',')}';
    if (!force) {
      final ex = await Adm.get('asst_msgs?kind=eq.day_check&ctx->>key=eq.${Uri.encodeComponent(key)}&select=id&limit=1') as List;
      if (ex.isNotEmpty) return;
    }
    await say('جلسات النهارده اللي ما اتسجّلتش (أقل من 15 دقيقة أو ما اتعملش Punch in) — مين نسجّله؟', kind: 'day_check', ctx: {'key': key}, options: [for (final s in m) _o(ss(s['trainee']), 'dc', {'sid': ss(s['id'])}), _o('ما اتسجّلوش (أيام فاتت)', 'um_list'), _o('كفاية كده', 'menu')]);
  }

  static Future<void> ensureSched() async {
    final p = '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';
    final ex = await Adm.get('asst_msgs?kind=eq.sched_check&ctx->>period=eq.$p&select=id&limit=1') as List;
    if (ex.isEmpty) {
      await say('بداية شهر جديد 🗓 — في حد من الطلبة مواعيده هتتغيّر الشهر ده؟', kind: 'sched_check', ctx: {'period': p}, options: [_o('لا، زي ما هي', 'sch_no'), _o('أيوة، فيه ناس', 'sch_list'), _o('مش عارف لسه', 'sch_no')]);
    }
  }

  static String _weekKey() {
    final n = DateTime.now();
    return ymd(n.subtract(Duration(days: (n.weekday + 1) % 7)));
  }

  /// Weekly: pending "حجز جدية" requests from the placement page (with receipt photo if any).
  static Future<void> ensureDeposit({bool force = false}) async {
    final k = _weekKey();
    if (!force) {
      final ex = await Adm.get('asst_msgs?kind=eq.dep_check&ctx->>week=eq.$k&select=id&limit=1') as List;
      if (ex.isNotEmpty) return;
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final r = (await Adm.get('placement_requests?status=eq.pending&select=id,name,method,created_at,proof_path,snooze_until&order=created_at.desc') as List).map((e) => Map<String, dynamic>.from(e as Map)).where((x) => ss(x['snooze_until']).isEmpty || ss(x['snooze_until']).compareTo(now) < 0).toList();
    if (r.isEmpty) {
      if (force) await say('مفيش طلبات حجز جدية معلّقة ✓', options: [_o('القايمة', 'menu')]);
      return;
    }
    await say('💳 حجز الجدية (500 ج) — فيه ${r.length} طلب مستني قرارك. اختار واحد:', kind: 'dep_check', ctx: {'week': k}, options: [for (final x in r) _o('${ss(x['name'])}${ss(x['proof_path']).isNotEmpty ? ' 🧾' : ''}', 'dep', {'id': ss(x['id'])}), _o('بعدين', 'menu')]);
  }

  /// Near month end: ask about recurring monthly expenses (copied from last month, editable).
  static Future<void> ensureExpenses({bool force = false}) async {
    final n = DateTime.now();
    if (!force && n.day < 27) return;
    final p = _perNow();
    if (!force) {
      final ex = await Adm.get('asst_msgs?kind=eq.exp_check&ctx->>period=eq.$p&select=id&limit=1') as List;
      if (ex.isNotEmpty) return;
    }
    final cur = await Adm.get('expenses?month=eq.$p&select=id') as List;
    final prevD = DateTime(n.year, n.month - 1, 1);
    final prev = '${prevD.year}-${prevD.month.toString().padLeft(2, '0')}';
    final rec = (await Adm.get('expenses?recurring=eq.true&month=lt.$p&select=name,amount,month&order=month.desc') as List);
    final seen = <String>{};
    final list = <Map>[];
    for (final x in rec) {
      if (seen.add(ss((x as Map)['name']))) list.add(x);
    }
    if (cur.isNotEmpty && !force) return;
    if (list.isEmpty) {
      await say('قرّب آخر الشهر 🧾 — فيه مصاريف شهرية ثابتة (اشتراكات، سيرفر…) نسجّلها؟', kind: 'exp_check', ctx: {'period': p}, options: [_o('أضيف مصروف', 'exp_add'), _o('مفيش', 'menu')]);
      return;
    }
    await say('قرّب آخر الشهر 🧾 — المصاريف الثابتة اللي اتسجّلت قبل كده:\n${list.map((x) => '• ${ss(x['name'])}: ${_n(x['amount'])} ج').join('\n')}\n\nنكرّرها على ${_perName(p)}؟', kind: 'exp_check', ctx: {'period': p, 'prev': prev}, options: [_o('كرّرها زي ما هي', 'exp_copy'), _o('عدّل مبلغ', 'exp_edit'), _o('أضيف مصروف', 'exp_add'), _o('مش دلوقتي', 'menu')]);
  }

  static Future<void> ensureMonthly() async {
    try { await ensureWeekly(); } catch (_) {}
    try { await ensureDeposit(); } catch (_) {}
    try { await ensureExpenses(); } catch (_) {}
    try { await ensureSched(); } catch (_) {}
    try { await postDayList(); } catch (_) {}
    final n = DateTime.now();
    if (n.day < 7) return;
    final p = _perNow();
    final ex = await Adm.get('asst_msgs?kind=eq.pay_check&ctx->>period=eq.$p&select=id&limit=1') as List;
    if (ex.isEmpty) await payOpening(p);
  }
}

class AsstPage extends StatefulWidget {
  const AsstPage({super.key});
  @override
  State<AsstPage> createState() => _AsstPageState();
}

class _AsstPageState extends State<AsstPage> {
  List<Map<String, dynamic>> _m = [];
  bool _busy = false, _loading = true;
  final Set<String> _open = {};
  final _t = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await Asst.ensureMonthly();
    } catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.get('asst_msgs?order=id.desc&limit=300') as List;
      if (mounted) setState(() { _m = r.map((e) => Map<String, dynamic>.from(e as Map)).toList(); _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? get _last => _m.isEmpty ? null : _m.first;

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      _toast('$e');
      try { await Asst.say('حصلت مشكلة: $e'); } catch (_) {}
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  // ---------- actions ----------
  Future<void> _tap(Map o) => _run(() async {
        await Asst.say(ss(o['l']), role: 'me');
        await _act(ss(o['a']), Map<String, dynamic>.from((o['d'] ?? {}) as Map));
      });

  Future<void> _send() async {
    final t = _t.text.trim();
    if (t.isEmpty) return;
    _t.clear();
    await _run(() async {
      await Asst.say(t, role: 'me');
      final ctx = _last?['ctx'] is Map ? Map<String, dynamic>.from(_last!['ctx'] as Map) : <String, dynamic>{};
      if (ctx['await'] == 'note') {
        await Adm.patch('basic_info?id=eq.${ctx['sid']}', {'billing_note': t});
        await Asst.say('اتحفظت الملاحظة ✓');
        return _ask(ss(ctx['sid']), ss(ctx['p']), (ctx['q'] as List?)?.map((e) => '$e').toList() ?? []);
      }
      if (ctx['await'] == 'streason') {
        final qq = (ctx['q'] as List?)?.map((e) => '$e').toList() ?? <String>[];
        return _actSt(ss(ctx['sid']), ss(ctx['v']), t, ctx['hasq'] == true ? {'q': qq} : {}, ss(ctx['p']), qq);
      }
      if (ctx['await'] == 'plan') return _savePlan(ss(ctx['sid']), t);
      if (ctx['await'] == 'wnote') {
        await Adm.patch('weekly_plans?id=eq.${ctx['pid']}', {'outcome_note': t});
        await Asst.say('اتحفظت الملاحظة ✓');
        return _act('wk_out_list', {});
      }
      if (ctx['await'] == 'dmin') {
        final v = int.tryParse(t.replaceAll(RegExp(r'[^0-9]'), ''));
        if (v == null || v < 1 || v > 600) {
          await Asst.say('اكتب عدد الدقايق (1 لـ 600).', ctx: ctx, options: [_o('رجوع', 'dc_list')]);
          return;
        }
        return _dcSet(ss(ctx['sid']), v, ss(ctx['day']));
      }
      if (ctx['await'] == 'sdays' || ctx['await'] == 'stime') {
        final f = ctx['await'] == 'sdays' ? 'days_a_week' : 'session_time';
        await Adm.patch('basic_info?id=eq.${ctx['sid']}', {f: t});
        await Asst.say('اتحدّث ✓');
        return _act('sch_edit', {'sid': ss(ctx['sid'])});
      }
      if (ctx['await'] == 'depamt') {
        final v = num.tryParse(t.replaceAll(RegExp(r'[^0-9.]'), ''));
        if (v == null || v <= 0) {
          await Asst.say('اكتب المبلغ أرقام بس.', ctx: ctx, options: [_o('رجوع', 'dep', {'id': ctx['id']})]);
          return;
        }
        return _depDecide(ss(ctx['id']), v);
      }
      if (ctx['await'] == 'expnew') {
        final m = RegExp(r'^(.*?)[\s:،-]+([0-9][0-9.,]*)\s*$').firstMatch(t);
        if (m == null) {
          await Asst.say('اكتب الاسم وبعده المبلغ، مثلًا: سيرفر 400', ctx: ctx, options: [_o('رجوع', 'menu')]);
          return;
        }
        await Adm.post('expenses', {'name': m.group(1)!.trim(), 'amount': num.parse(m.group(2)!.replaceAll(',', '')), 'month': _perNow(), 'recurring': true});
        await Asst.say('اتسجّل ✓ (${m.group(1)!.trim()} — ${m.group(2)} ج)', options: [_o('أضيف كمان', 'exp_add'), _o('خلاص', 'menu')]);
        return;
      }
      if (ctx['await'] == 'expamt') {
        final v = num.tryParse(t.replaceAll(RegExp(r'[^0-9.]'), ''));
        if (v == null) {
          await Asst.say('اكتب المبلغ أرقام بس.', ctx: ctx);
          return;
        }
        await Adm.patch('expenses?id=eq.${ctx['eid']}', {'amount': v});
        await Asst.say('اتعدّل ✓', options: [_o('عدّل تاني', 'exp_edit'), _o('خلاص', 'menu')]);
        return;
      }
      if (ctx['await'] == 'amt') {
        final v = num.tryParse(t.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), ''));
        final qq = (ctx['q'] as List?)?.map((e) => '$e').toList() ?? <String>[];
        if (v == null || v <= 0) {
          await Asst.say('اكتب المبلغ أرقام بس (مثلًا 1500).', ctx: ctx, options: [_o('رجوع', 'ask', {'sid': ctx['sid'], 'p': ctx['p'], 'q': qq})]);
          return;
        }
        return _recordPay(ss(ctx['sid']), ss(ctx['p']), v, qq);
      }
      return _search(t);
    });
  }

  Future<void> _search(String t) async {
    final all = (await Adm.get('basic_info?select=id,trainee&limit=1000') as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final q = t.toLowerCase();
    final m = all.where((s) => ss(s['trainee']).toLowerCase().contains(q)).take(6).toList();
    if (m.isEmpty) {
      await Asst.say('ملقيتش طالب بالاسم ده. جرّب جزء تاني من الاسم.', options: [_o('القايمة', 'menu')]);
      return;
    }
    if (m.length == 1) return _act('stu', {'sid': ss(m.first['id'])});
    await Asst.say('تقصد مين؟', options: [for (final s in m) _o(ss(s['trainee']), 'stu', {'sid': ss(s['id'])})]);
  }

  Future<Map<String, dynamic>?> _student(String id) async {
    final r = await Adm.get('basic_info?id=eq.$id&select=*&limit=1') as List;
    return r.isEmpty ? null : Map<String, dynamic>.from(r.first as Map);
  }

  Future<Map<String, dynamic>?> _bill(String sid, String p) async {
    final r = await Adm.get('bills?trainee_id=eq.$sid&period=eq.$p&select=*&limit=1') as List;
    return r.isEmpty ? null : Map<String, dynamic>.from(r.first as Map);
  }

  Future<void> _depDecide(String id, num amt) async {
    final full = amt >= 500;
    final reply = full
        ? 'استلمنا حجز الجدية (${_n(amt)} جنيه) كاملًا ✅ شكرًا لثقتك فينا، وهنتواصل معاك قريبًا.'
        : 'استلمنا ${_n(amt)} جنيه من حجز الجدية (500 جنيه) ✅ شكرًا لك. المتبقي ${_n(500 - amt)} جنيه، تقدر تبعته لما تحب وهنأكد لك الحجز بعدها.';
    await Adm.rpc('admin_placement_decide', {'p_id': int.parse(id), 'p_accept': true, 'p_reply': reply});
    await Adm.patch('placement_requests?id=eq.$id', {'paid_amount': amt});
    await Asst.say(full ? 'اتقبل ✓ دفع كامل ${_n(amt)} ج واتبعت له الشكر.' : 'اتقبل ✓ دفع جزئي ${_n(amt)} ج (باقي ${_n(500 - amt)}) واتبعت له الرد.', options: [_o('طلب تاني', 'dep_list'), _o('خلاص', 'menu')]);
  }

  Future<void> _actSt(String sid, String v, String why, Map<String, dynamic> d, String p, List<String> q) async {
    final w = why.trim();
    await Adm.patch('basic_info?id=eq.$sid', {'status_as_of_today': v, 'status_reason': (v == 'Active' || w.isEmpty) ? null : w});
    await Asst.say('الستاتس بقى $v ✓');
    return d.containsKey('q') ? _next(p, q) : _act('stu', {'sid': sid});
  }

  Future<void> _ask(String sid, String p, List<String> q) async {
    final s = await _student(sid), b = await _bill(sid, p);
    if (s == null) return;
    var body = '${ss(s['trainee'])}\n';
    body += b == null ? 'مفيش فاتورة ${_perName(p)} ليه' : 'فاتورة ${_perName(p)}: ${_n(b['amount'])} جنيه — ${ss(b['status'])}';
    if (ss(s['billing_note']).isNotEmpty) body += '\n📝 ${ss(s['billing_note'])}';
    body += '\n\nإيه الوضع؟';
    final d = {'sid': sid, 'p': p, 'q': q};
    await Asst.say(body, kind: 'review', ctx: {'period': p}, options: [
      _o('دفع ✓', 'pay', d),
      _o('دفع مبلغ تاني', 'payx', d),
      _o('مش المفروض يدفع', 'nopay', d),
      if (b != null) _o('مؤجل', 'defer', d),
      _o('لسه عليه يدفع', 'still', d),
      _o('أكتب حالته 📝', 'note', d),
      _o('غيّر الستاتس', 'st', d),
      _o('تخطي', 'next', d),
    ]);
  }

  Future<void> _next(String p, List<String> q) async {
    if (q.isEmpty) {
      await Asst.say('خلّصنا المراجعة ✓', options: [_o('تفاصيل طالب', 'details'), _o('ملخص تاني للمدفوعات', 'pay_now'), _o('خلاص', 'menu')]);
      return;
    }
    await _ask(q.first, p, q.sublist(1));
  }

  Future<void> _act(String a, Map<String, dynamic> d) async {
    final p = ss(d['p']).isEmpty ? _perNow() : ss(d['p']);
    final sid = ss(d['sid']);
    final q = (d['q'] as List?)?.map((e) => '$e').toList() ?? <String>[];
    switch (a) {
      case 'wk_out_list':
        final cur = Asst.ymd(Asst.reviewWeek());
        final r = await Adm.get('weekly_plans?week_start=eq.$cur&outcome=is.null&select=id,trainee_id,items&limit=200') as List;
        final act = {for (final x in (await Asst.snap(_perNow()))['all'] as List) ss(x['id']): ss(x['trainee'])};
        final rows = r.where((x) => act.containsKey(ss((x as Map)['trainee_id'])) && (x['items'] as List).isNotEmpty).toList();
        if (rows.isEmpty) {
          await Asst.say('مراجعة الأسبوع خلصت ✓', options: [_o('خطط الأسبوع الجاي', 'wk_plan_list'), _o('خلاص', 'menu')]);
          return;
        }
        await Asst.say('مين نراجع هل وصل للي كان عايزه الأسبوع ده؟ (${rows.length} متبقي)', options: [for (final x in rows) _o(act[ss((x as Map)['trainee_id'])]!, 'wk_out', {'pid': x['id'], 'sid': ss(x['trainee_id'])}), _o('كمّل لخطط الأسبوع الجاي', 'wk_plan_list')]);
        return;
      case 'wk_out':
        final pr = (await Adm.get('weekly_plans?id=eq.${d['pid']}&select=*&limit=1') as List).first as Map;
        final its = (pr['items'] as List).map((e) => '• ${ss((e as Map)['t'])}').join('\n');
        final st = await _student(sid);
        await Asst.say('${ss(st?['trainee'])} — خطة الأسبوع:\n$its\n\nوصل للي كنتوا عايزينه؟', options: [_o('وصل ✓', 'wk_set', {...d, 'v': 'reached'}), _o('وصل جزئي', 'wk_set', {...d, 'v': 'partial'}), _o('ما وصلش', 'wk_set', {...d, 'v': 'no'}), _o('أكتب ملاحظة', 'wk_note', d), _o('رجوع للقايمة', 'wk_out_list')]);
        return;
      case 'wk_set':
        await Adm.patch('weekly_plans?id=eq.${d['pid']}', {'outcome': ss(d['v'])});
        await Asst.say('اتسجّل ✓');
        return _act('wk_out_list', {});
      case 'wk_note':
        await Asst.say('اكتب ملاحظتك عن الأسبوع ده وهحفظها مع الخطة.', ctx: {'await': 'wnote', 'pid': d['pid']}, options: [_o('رجوع', 'wk_out', d)]);
        return;
      case 'wk_plan_list':
        final nxt = Asst.reviewWeek().add(const Duration(days: 7));
        final have = {for (final x in (await Adm.get('weekly_plans?week_start=eq.${Asst.ymd(nxt)}&select=trainee_id&limit=500') as List)) ss((x as Map)['trainee_id'])};
        final need = [for (final x in (await Asst.snap(_perNow()))['all'] as List) if (!have.contains(ss(x['id']))) x];
        if (need.isEmpty) {
          await Asst.say('كل الطلبة ليهم خطة الأسبوع الجاي ✓', options: [_o('تفاصيل طالب', 'details'), _o('خلاص', 'menu')]);
          return;
        }
        await Asst.say('إيه خطتك للأسبوع الجاي (${Asst.ymd(nxt)})؟ مين اللي نحط له خطة؟ (${need.length} متبقي)', options: [for (final x in need) _o(ss(x['trainee']), 'wk_plan', {'sid': ss(x['id'])}), _o('خلاص كفاية', 'menu')]);
        return;
      case 'wk_plan':
        final st = await _student(sid);
        final last = await Adm.get('weekly_plans?trainee_id=eq.$sid&order=week_start.desc&limit=1&select=items') as List;
        await Asst.say('اكتب خطة ${ss(st?['trainee'])} للأسبوع الجاي — كل بند في سطر (بند لكل يوم لو عايز يتوزّع على الأيام).', ctx: {'await': 'plan', 'sid': sid}, options: [
          if (last.isNotEmpty && (last.first['items'] as List).isNotEmpty) _o('نفس خطة الأسبوع اللي فات', 'wk_copy', d),
          _o('مفيش خطة (إجازة/وقف)', 'wk_none', d),
          _o('رجوع للقايمة', 'wk_plan_list'),
        ]);
        return;
      case 'wk_copy':
        final last = await Adm.get('weekly_plans?trainee_id=eq.$sid&order=week_start.desc&limit=1&select=items') as List;
        return _savePlan(sid, (last.first['items'] as List).map((e) => ss((e as Map)['t'])).join('\n'));
      case 'wk_none':
        await Adm.postRet('weekly_plans', {'trainee_id': sid, 'week_start': Asst.ymd(Asst.reviewWeek().add(const Duration(days: 7))), 'items': []});
        await Asst.say('اتسجّل إن مفيش خطة الأسبوع ده ✓');
        return _act('wk_plan_list', {});
      case 'dc_list':
        return Asst.postDayList(force: true);
      case 'dc':
        final st = await _student(sid);
        final dy = ss(d['day']), isP = dy.isNotEmpty, back = isP ? 'um_list' : 'dc_list';
        final last = await Adm.get('daily_supply?trainee_id=eq.$sid&order=supply_date.desc&limit=1&select=supply_date,start_time,end_time,total_minutes') as List;
        final l = last.isEmpty ? 'مفيش جلسات قبل كده.' : 'آخر جلسة: ${ss(last.first['supply_date'])}${ss(last.first['start_time']).isEmpty ? '' : ' الساعة ${ss(last.first['start_time']).substring(0, 5)}'} — ${_n(last.first['total_minutes'])} دقيقة.';
        await Asst.say('${ss(st?['trainee'])} — ما اتسجلتلوش جلسة ${isP ? dy : 'النهارده'}.\n$l\nاقعدتوا قد إيه؟ (أو سجّله غايب)', options: [for (final m in [60, 45, 30, 15]) _o('$m دقيقة', 'dc_set', {'sid': sid, 'v': m, 'day': dy}), _o('وقت تاني', 'dc_other', d), _o(isP ? 'غايب اليوم ده' : 'غايب النهارده', 'dc_abs', {'sid': sid, 'days': 1, 'day': dy}), if (!isP) _o('غايب أسبوع', 'dc_abs', {'sid': sid, 'days': 7}), _o('مش مفروض ياخد النهارده أصلًا', 'dc_notday', {'sid': sid, 'day': dy}), _o('رجوع', back)]);
        return;
      case 'dc_notday':
        // مش غياب — المفروض أصلًا معادوش جلسة النهارده دي، يعني المواعيد المسجّلة غلط.
        final st4 = await _student(sid);
        final dy4 = ss(d['day']).isEmpty ? Asst.ymd(DateTime.now()) : ss(d['day']);
        await Adm.post('asst_skips', {'trainee_id': sid, 'from_day': dy4, 'to_day': dy4, 'reason': 'not_scheduled'});
        await Asst.say('تمام، مش هسألك عنه. المواعيد المسجّلة لـ ${ss(st4?['trainee'])}:\nالأيام: ${ss(st4?['days_a_week']).isEmpty ? '—' : ss(st4?['days_a_week'])}\nالميعاد: ${ss(st4?['session_time']).isEmpty ? '—' : ss(st4?['session_time'])}\nعايز تظبطها عشان ما تتكررش؟', options: [_o('ظبط الميعاد/الأيام', 'sch_edit', {'sid': sid}), _o('لأ، سيبها كده', ss(d['day']).isEmpty ? 'dc_list' : 'um_list')]);
        return;
      case 'dc_set':
        return _dcSet(sid, (num.tryParse(ss(d['v'])) ?? 0).toInt(), ss(d['day']));
      case 'dc_other':
        await Asst.say('اكتب عدد الدقايق اللي قعدتوها.', ctx: {'await': 'dmin', 'sid': sid, 'day': ss(d['day'])}, options: [_o('رجوع', ss(d['day']).isEmpty ? 'dc_list' : 'um_list')]);
        return;
      case 'um_list':
        return Asst.postPastList();
      case 'dc_abs':
        final n = (num.tryParse(ss(d['days'])) ?? 1).toInt(), dy2 = ss(d['day']);
        if (dy2.isNotEmpty) {
          await Adm.post('asst_skips', {'trainee_id': sid, 'from_day': dy2, 'to_day': dy2, 'reason': 'absent'});
          await Asst.say('تمام، غايب يوم $dy2 ✓');
          return Asst.postPastList();
        }
        final to = DateTime.now().add(Duration(days: n - 1));
        await Adm.post('asst_skips', {'trainee_id': sid, 'from_day': Asst.ymd(DateTime.now()), 'to_day': Asst.ymd(to), 'reason': 'absent'});
        await Asst.say(n == 1 ? 'تمام، غايب النهارده — مش هسألك عنه.' : 'تمام، غايب أسبوع — مش هسألك عنه في الجلسات.');
        return Asst.postDayList(force: true);
      case 'sch_no':
        await Asst.say('تمام، المواعيد زي ما هي ✓', options: [_o('تعديل المواعيد', 'sch_list'), _o('القايمة', 'menu')]);
        return;
      case 'sch_list':
        final all = ((await Adm.get('basic_info?select=id,trainee,status_as_of_today&limit=1000')) as List).where((x) => Asst._isActive(x as Map)).map((e) => Map<String, dynamic>.from(e as Map)).toList()
          ..sort((x, y) => ss(x['trainee']).toLowerCase().compareTo(ss(y['trainee']).toLowerCase()));
        await Asst.say('مين اللي ميعاده هيتغيّر؟', options: [for (final x in all) _o(ss(x['trainee']), 'sch_edit', {'sid': ss(x['id'])}), _o('خلاص', 'menu')]);
        return;
      case 'sch_edit':
        final st = await _student(sid);
        await Asst.say('${ss(st?['trainee'])}\nالأيام: ${ss(st?['days_a_week']).isEmpty ? '—' : ss(st?['days_a_week'])}\nالميعاد: ${ss(st?['session_time']).isEmpty ? '—' : ss(st?['session_time'])}', options: [_o('غيّر الأيام', 'sch_days', d), _o('غيّر الميعاد', 'sch_time', d), _o('رجوع', 'sch_list')]);
        return;
      case 'sch_days':
        await Asst.say('اختار أو اكتب الأيام (مثلًا sat-mon-wed).', ctx: {'await': 'sdays', 'sid': sid}, options: [for (final v in ['sat-mon-wed', 'sat-sun-tue', 'sat-sun-mon-tue-wed']) _o(v, 'sch_setd', {'sid': sid, 'v': v}), _o('رجوع', 'sch_edit', d)]);
        return;
      case 'sch_setd':
        await Adm.patch('basic_info?id=eq.$sid', {'days_a_week': ss(d['v'])});
        await Asst.say('اتحدّثت الأيام ✓');
        return _act('sch_edit', {'sid': sid});
      case 'sch_time':
        await Asst.say('اكتب الميعاد (مثلًا 7:00 PM) بتوقيت القاهرة.', ctx: {'await': 'stime', 'sid': sid}, options: [_o('رجوع', 'sch_edit', d)]);
        return;
      case 'dep_list':
        return Asst.ensureDeposit(force: true);
      case 'dep':
        final id = ss(d['id']);
        final r = await Adm.get('placement_requests?id=eq.$id&select=*&limit=1') as List;
        if (r.isEmpty) return;
        final x = Map<String, dynamic>.from(r.first as Map);
        final dd = {'id': id};
        await Asst.say('${ss(x['name'])}\nالدفع: ${ss(x['method'])}${ss(x['confirmation_no']).isNotEmpty ? '\nرقم التأكيد: ${ss(x['confirmation_no'])}' : ''}\nالتليفون: ${ss(x['phone'])}\nالتاريخ: ${ss(x['created_at']).split('T').first.split(' ').first}${ss(x['expectations']).isNotEmpty ? '\nتوقّعاته: ${ss(x['expectations'])}' : ''}', options: [
          if (ss(x['proof_path']).isNotEmpty) _o('اعرض الإيصال 🧾', 'dep_img', dd),
          _o('دفع كامل (500)', 'dep_full', dd),
          _o('دفع جزء', 'dep_part', dd),
          _o('رفض', 'dep_no', dd),
          _o('فكّرني بعد أسبوع', 'dep_snz', dd),
          _o('طلب تاني', 'dep_list'),
        ]);
        return;
      case 'dep_img':
        final r = await Adm.get('placement_requests?id=eq.${d['id']}&select=proof_path&limit=1') as List;
        await Asst.say('الإيصال:', ctx: {'img': ss((r.first as Map)['proof_path']), 'bucket': 'placement-proofs'}, options: [_o('دفع كامل (500)', 'dep_full', d), _o('دفع جزء', 'dep_part', d), _o('رفض', 'dep_no', d), _o('رجوع', 'dep', d)]);
        return;
      case 'dep_full':
        return _depDecide(ss(d['id']), 500);
      case 'dep_part':
        await Asst.say('استلمت كام جنيه من الـ500؟ اكتب المبلغ.', ctx: {'await': 'depamt', 'id': ss(d['id'])}, options: [_o('رجوع', 'dep', d)]);
        return;
      case 'dep_no':
        await Adm.rpc('admin_placement_decide', {'p_id': int.parse(ss(d['id'])), 'p_accept': false, 'p_reply': 'لم نستلم الدفع أو لم نتمكن من التحقق منه. تقدر تتواصل معانا وتبعت إيصال واضح.'});
        await Asst.say('اترفض ✓', options: [_o('طلب تاني', 'dep_list'), _o('خلاص', 'menu')]);
        return;
      case 'dep_snz':
        await Adm.patch('placement_requests?id=eq.${d['id']}', {'snooze_until': DateTime.now().add(const Duration(days: 7)).toUtc().toIso8601String()});
        await Asst.say('تمام، هفكّرك بيه بعد أسبوع.', options: [_o('طلب تاني', 'dep_list'), _o('خلاص', 'menu')]);
        return;
      case 'exp_copy':
        final p0 = _perNow();
        final rec = await Adm.get('expenses?recurring=eq.true&month=lt.$p0&select=name,amount,month&order=month.desc') as List;
        final seen = <String>{};
        var c = 0;
        for (final x in rec) {
          if (seen.add(ss((x as Map)['name']))) {
            await Adm.post('expenses', {'name': x['name'], 'amount': x['amount'], 'month': p0, 'recurring': true});
            c++;
          }
        }
        await Asst.say('اتسجّل $c مصروف على ${_perName(p0)} ✓', options: [_o('عدّل مبلغ', 'exp_edit'), _o('أضيف مصروف', 'exp_add'), _o('خلاص', 'menu')]);
        return;
      case 'exp_add':
        await Asst.say('اكتب اسم المصروف وبعده المبلغ، مثلًا: سيرفر 400', ctx: {'await': 'expnew'}, options: [_o('رجوع', 'menu')]);
        return;
      case 'exp_edit':
        final e = await Adm.get('expenses?month=eq.${_perNow()}&select=id,name,amount&order=id') as List;
        if (e.isEmpty) {
          await Asst.say('مفيش مصاريف متسجّلة الشهر ده.', options: [_o('أضيف مصروف', 'exp_add'), _o('خلاص', 'menu')]);
          return;
        }
        await Asst.say('عدّل أنهي مصروف؟', options: [for (final x in e) _o('${ss((x as Map)['name'])} (${_n(x['amount'])})', 'exp_one', {'eid': ss(x['id'])}), _o('خلاص', 'menu')]);
        return;
      case 'exp_one':
        await Asst.say('اكتب المبلغ الجديد.', ctx: {'await': 'expamt', 'eid': ss(d['eid'])}, options: [_o('رجوع', 'exp_edit')]);
        return;
      case 'menu':
        await Asst.say('تحب نعمل إيه؟', options: [_o('مراجعة المدفوعات', 'pay_now'), _o('تفاصيل طالب', 'details'), _o('جلسات النهارده', 'dc_list'), _o('ما اتسجّلوش', 'um_list'), _o('ترقيم الطلبة', 'num'), _o('تعديل المواعيد', 'sch_list'), _o('خطط الأسبوع', 'wk_plan_list'), _o('حجز الجدية', 'dep_list'), _o('المصاريف', 'exp_edit')]);
        return;
      case 'num':
      case 'num_set':
        {
        if (ss(d['sid']).isNotEmpty && a == 'num_set') {
          final r = await Adm.rpc('admin_assign_number', {'p_id': ss(d['sid'])});
          await Asst.say('${ss(d['name'])} ← رقم ${ss(r is Map ? r['global_no'] : '')}${r is Map && r['wave_no'] != null ? ' (في الـ Batch: ${r['wave_no']})' : ''} ✓');
        }
        final all = (await Adm.get('basic_info?select=id,trainee,global_no,wave_no,wave_id,joining_date&order=global_no.asc.nullsfirst&limit=1000') as List).map((e) => Map<String, dynamic>.from(e as Map)).where((x) => ss(x['trainee']).toLowerCase().trim() != 'thabit mock').toList();
        final un = all.where((x) => x['global_no'] == null).toList()..sort((x, y) => ss(x['joining_date']).compareTo(ss(y['joining_date'])));
        final done = all.where((x) => x['global_no'] != null).toList();
        final have = done.isEmpty ? '' : '\nالمترقّمين: ${done.map((x) => '#${x['global_no']} ${ss(x['trainee'])}').join(' · ')}';
        if (un.isEmpty) {
          await Asst.say('كل الطلبة مترقّمين ✓$have', options: [_o('القايمة', 'menu')]);
          return;
        }
        await Asst.say('مين اللي دخل ${done.isEmpty ? 'أول واحد' : 'بعد #${done.length}'}؟ دوس على اسمه — الأرقام ثابتة ومش بتتكرر حتى لو حد مشي.$have', options: [for (final x in un.take(40)) _o(ss(x['trainee']), 'num_set', {'sid': ss(x['id']), 'name': ss(x['trainee'])})]);
        return;
        }
      case 'pay_now':
        return Asst.payOpening(_perNow(), kind: 'pay_manual');
      case 'none':
        final s = await Asst.snap(p);
        final un = s['unpaid'] as List;
        await Asst.say('هعفي ${un.length} طالب (${Asst._names(un)}) من ${_perName(p)} ومش هيتحسب عليهم. أأكّد؟', options: [_o('أكّد', 'none_ok', {'p': p}), _o('لا، راجعهم واحد واحد', 'review', {'p': p})]);
        return;
      case 'none_ok':
        final s = await Asst.snap(p);
        var c = 0;
        for (final x in s['unpaid'] as List) {
          final b = x['bill'];
          await Adm.rpc('admin_bill_waive', {'p_bill': b == null ? null : b['id'], 'p_trainee': b == null ? x['id'] : null});
          c++;
        }
        await Asst.say('تمام، اتعفى $c طالب ✓', options: [_o('تفاصيل طالب', 'details'), _o('خلاص', 'menu')]);
        return;
      case 'review':
        final ids = q.isNotEmpty ? q : [for (final x in (await Asst.snap(p))['unpaid'] as List) ss(x['id'])];
        return _next(p, ids);
      case 'next':
        return _next(p, q);
      case 'still':
        await Asst.say('تمام، لسه عليه ✓');
        return _next(p, q);
      case 'pay':
        final b = await _bill(sid, p);
        final amt = num.tryParse(ss(b?['amount'])) ?? 0;
        if (b != null && amt > 0) return _recordPay(sid, p, amt, q);
        return _askAmount(sid, p, q);
      case 'payx':
        return _askAmount(sid, p, q);
      case 'nopay':
        final b = await _bill(sid, p);
        await Adm.rpc('admin_bill_waive', {'p_bill': b?['id'], 'p_trainee': b == null ? sid : null});
        await Asst.say('اتعفى من ${_perName(p)} ✓');
        return _next(p, q);
      case 'defer':
        final b = await _bill(sid, p);
        if (b != null) await Adm.rpc('admin_bill_defer', {'p_bill': b['id']});
        await Asst.say('اتأجّل ✓');
        return _next(p, q);
      case 'note':
        await Asst.say('اكتب حالته وهحفظها في ملاحظة الفواتير بتاعته.', ctx: {'await': 'note', 'sid': sid, 'p': p, 'q': q}, options: [_o('رجوع', 'ask', d)]);
        return;
      case 'ask':
        return _ask(sid, p, q);
      case 'st':
        await Asst.say('الستاتس الجديد؟', options: [for (final v in ['Active', 'Paused', 'Past', 'Pending']) _o(v, 'setst', {...d, 'v': v})]);
        return;
      case 'setst':
        if (ss(d['v']) != 'Active') {
          await Asst.say('ليه بتغيّره لـ ${ss(d['v'])}؟ اكتب السبب (هيظهر للطالب)، أو اختار.', ctx: {'await': 'streason', 'sid': sid, 'v': ss(d['v']), 'q': q, 'p': p, 'hasq': d.containsKey('q')}, options: [_o('عدم دفع', 'setst_go', {...d, 'why': 'payment'}), _o('من غير سبب', 'setst_go', {...d, 'why': ''}), _o('رجوع', 'st', d)]);
          return;
        }
        return _actSt(sid, 'Active', '', d, p, q);
      case 'setst_go':
        return _actSt(sid, ss(d['v']), ss(d['why']), d, p, q);
      case 'details':
        final all = ((await Adm.get('basic_info?select=id,trainee,status_as_of_today&limit=1000')) as List).where((s) => Asst._isActive(s as Map)).map((e) => Map<String, dynamic>.from(e as Map)).take(12).toList()
          ..sort((x, y) => ss(x['trainee']).toLowerCase().compareTo(ss(y['trainee']).toLowerCase()));
        await Asst.say('مين الطالب؟ اختار أو اكتب الاسم تحت.', options: [for (final s in all) _o(ss(s['trainee']), 'stu', {'sid': ss(s['id'])})]);
        return;
      case 'stu':
        final s = await _student(sid);
        await Asst.say('${ss(s?['trainee'])} — أنهي تفاصيل؟', options: [_o('الماليات', 'd_fin', d), _o('الحضور والساعات', 'd_att', d), _o('الحالة والبيانات', 'd_info', d), _o('كله', 'd_all', d)]);
        return;
      case 'd_fin':
      case 'd_att':
      case 'd_info':
      case 'd_all':
        final s = await _student(sid);
        if (s == null) return;
        final parts = <String>[];
        if (a == 'd_fin' || a == 'd_all') parts.add(await _fin(s));
        if (a == 'd_att' || a == 'd_all') parts.add(await _att(sid));
        if (a == 'd_info' || a == 'd_all') parts.add(_info(s));
        await Asst.say('${ss(s['trainee'])}\n\n${parts.join('\n\n')}', options: [_o('تفاصيل تانية للطالب ده', 'stu', d), _o('غيّر الستاتس', 'st', d), _o('طالب تاني', 'details'), _o('القايمة', 'menu')]);
        return;
    }
  }

  /// Time-only record for a session nobody punched: the fast path when we are in a hurry.
  Future<void> _dcSet(String sid, int mins, [String day = '']) async {
    final today = day.isEmpty ? Asst.ymd(DateTime.now()) : day;
    final ex = await Adm.get('daily_supply?trainee_id=eq.$sid&supply_date=eq.$today&select=id&limit=1') as List;
    if (ex.isNotEmpty) {
      await Adm.patch('daily_supply?id=eq.${ex.first['id']}', {'total_minutes': mins});
    } else {
      final l = await Adm.get('daily_supply?select=session_number&trainee_id=eq.$sid&order=session_number.desc.nullslast&limit=1') as List;
      final no = (l.isEmpty ? 0 : (num.tryParse(ss(l.first['session_number'])) ?? 0).toInt()) + 1;
      await Adm.post('daily_supply', {'trainee_id': sid, 'supply_date': today, 'session_number': no, 'total_minutes': mins, 'parts_count': 1, 'session_type': 'mono'});
    }
    // never trust the write: read it back from the database before saying it is recorded
    final chk = await Adm.get('daily_supply?trainee_id=eq.$sid&supply_date=eq.$today&select=total_minutes,session_number&limit=1') as List;
    if (chk.isEmpty || (num.tryParse(ss(chk.first['total_minutes'])) ?? 0).toInt() != mins) {
      await Asst.say('❌ حاولت أسجّل $mins دقيقة بس لما راجعت قاعدة البيانات ملقيتش الجلسة متسجّلة. جرّب تاني.');
    } else {
      await Asst.say('اتسجّلت الجلسة وراجعتها في قاعدة البيانات: $mins دقيقة · جلسة رقم ${ss(chk.first['session_number'])} ✓');
    }
    return day.isEmpty ? Asst.postDayList(force: true) : Asst.postPastList();
  }

  Future<void> _askAmount(String sid, String p, List<String> q) async {
    final st = await _student(sid);
    await Asst.say('دفع ${ss(st?['trainee'])} كام جنيه عن ${_perName(p)}؟ اكتب المبلغ وهعمله فاتورة مدفوعة وأبعتله شكر.', ctx: {'await': 'amt', 'sid': sid, 'p': p, 'q': q}, options: [_o('رجوع', 'ask', {'sid': sid, 'p': p, 'q': q})]);
  }

  /// Same effect as "confirm payment" in Monthly obligations, plus a thank-you notification to the student.
  Future<void> _recordPay(String sid, String p, num amt, List<String> q) async {
    final note = await PayOps.markPaid(sid, p, amt);
    await Asst.say('سجّلت الدفع ✓ (${_n(amt)} جنيه) $note');
    return _next(p, q);
  }

  Future<void> _savePlan(String sid, String text) async {
    final lines = text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final nxt = Asst.ymd(Asst.reviewWeek().add(const Duration(days: 7)));
    final items = [for (var i = 0; i < lines.length; i++) {'t': lines[i], 'n': i + 1}];
    await Adm.postRet('weekly_plans', {'trainee_id': sid, 'week_start': nxt, 'items': items});
    // keep a copy next to the compass data so the compass can read it once its display is ready
    final st = await _student(sid);
    final path = st?['path'] is Map ? Map<String, dynamic>.from(st!['path'] as Map) : <String, dynamic>{};
    path['week'] = {'start': nxt, 'items': items};
    await Adm.patch('basic_info?id=eq.$sid', {'path': path});
    await Asst.say('اتضافت خطة ${ss(st?['trainee'])} (${lines.length} بند) ✓\n${lines.map((e) => '• $e').join('\n')}');
    return _act('wk_plan_list', {});
  }

  Future<String> _fin(Map s) async {
    final b = await Adm.get('bills?trainee_id=eq.${s['id']}&order=period.desc&limit=6&select=period,status,amount,paid_amount,paid_at') as List;
    final l = b.isEmpty ? 'مفيش فواتير' : b.map((x) => '• ${_perName(ss(x['period']))}: ${_n(x['amount'])} — ${ss(x['status'])}${ss(x['paid_at']).isEmpty ? '' : ' (${ss(x['paid_at']).split('T').first})'}').join('\n');
    return '💰 الماليات\nالاشتراك: ${_n(s['subscription'])} جنيه · نظام الفاتورة: ${ss(s['bill_mode'])}\n$l${ss(s['billing_note']).isEmpty ? '' : '\n📝 ${ss(s['billing_note'])}'}';
  }

  Future<String> _att(String sid) async {
    final n = DateTime.now();
    String f(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-01';
    final cur = DateTime(n.year, n.month), prev = DateTime(n.year, n.month - 1);
    final r = await Adm.get('daily_supply?trainee_id=eq.$sid&supply_date=gte.${f(prev)}&select=supply_date,total_minutes&limit=1000') as List;
    var a = 0.0, b = 0.0, da = 0, db = 0;
    for (final x in r) {
      final d = DateTime.tryParse(ss(x['supply_date']));
      final m = num.tryParse(ss(x['total_minutes']))?.toDouble() ?? 0;
      if (d == null) continue;
      if (d.year == cur.year && d.month == cur.month) { a += m; da++; } else { b += m; db++; }
    }
    return '⏱ الحضور\nالشهر ده: ${(a / 60).toStringAsFixed(1)} ساعة ($da يوم)\nالشهر اللي فات: ${(b / 60).toStringAsFixed(1)} ساعة ($db يوم)';
  }

  String _info(Map s) {
    String l(String k, String v) => ss(v).isEmpty ? '' : '\n$k: $v';
    return '👤 الحالة والبيانات${l('الستاتس', ss(s['status_as_of_today']))}${l('المستوى', ss(s['level']))}${l('الرتبة', ss(s['rank']))}${l('تاريخ الانضمام', ss(s['joining_date']))}${l('التليفون', ss(s['preferred_phone']))}${l('أيام في الأسبوع', ss(s['days_a_week']))}${l('وقت الجلسة', ss(s['session_time']))}${l('نوع الحضور', ss(s['attendance_type']))}';
  }

  // ---------- UI ----------
  String _dayKey(dynamic v) {
    final d = DateTime.tryParse(ss(v))?.toLocal() ?? DateTime.now();
    return Asst.ymd(d);
  }

  /// One session per day: today is open, older days fold into a header you can tap.
  List<Widget> _sessions() {
    final today = Asst.ymd(DateTime.now()), out = <Widget>[];
    final days = <String>[];
    final by = <String, List<Map<String, dynamic>>>{};
    for (final m in _m) {
      final k = _dayKey(m['created_at']);
      if (!by.containsKey(k)) days.add(k);
      by.putIfAbsent(k, () => []).add(m);
    }
    final lastId = _m.first['id'];
    for (final k in days) {
      final open = k == today || _open.contains(k), ms = by[k]!;
      if (open) {
        for (final m in ms) {
          out.add(_bubble(m, m['id'] == lastId));
        }
      }
      out.add(GestureDetector(
        onTap: k == today ? null : () => setState(() => open ? _open.remove(k) : _open.add(k)),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(k == today ? 'النهارده — جلسة اليوم' : 'جلسة $k (${ms.length})', style: const TextStyle(color: kInk2, fontSize: 12.5, fontWeight: FontWeight.w700)),
            if (k != today) Icon(open ? Icons.expand_less : Icons.expand_more, color: kInk2, size: 18),
          ]),
        ),
      ));
    }
    return out;
  }

  Widget _bubble(Map<String, dynamic> m, bool latest) {
    final me = ss(m['role']) == 'me';
    final opts = (m['options'] as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .86),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: me ? const Color(0xFF1F5E48) : const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Directionality(textDirection: TextDirection.rtl, child: SizedBox(width: double.infinity, child: Text(ss(m['body']), style: const TextStyle(color: Th.cream, fontSize: 14.5, height: 1.55)))),
          if (m['ctx'] is Map && (m['ctx'] as Map)['img'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FutureBuilder<String?>(
                future: Adm.signedUrl(ss((m['ctx'] as Map)['bucket']), ss((m['ctx'] as Map)['img'])),
                builder: (c, sn) => sn.data == null
                    ? Text(sn.connectionState == ConnectionState.done ? 'مقدرتش أفتح الصورة' : '…', style: const TextStyle(color: kInk2))
                    : GestureDetector(
                        onTap: () => showDialog(context: context, builder: (_) => Dialog(backgroundColor: Colors.black, child: InteractiveViewer(child: Image.network(sn.data!)))),
                        child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(sn.data!, height: 220, fit: BoxFit.cover)),
                      ),
              ),
            ),
          if (opts.isNotEmpty && latest) ...[
            const SizedBox(height: 10),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final o in opts)
                  GestureDetector(onTap: _busy ? null : () => _tap(o), child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8), decoration: BoxDecoration(color: const Color(0x2234D399), borderRadius: BorderRadius.circular(20), border: Border.all(color: kAc)), child: Text(ss(o['l']), style: const TextStyle(color: kAc, fontWeight: FontWeight.w800, fontSize: 13)))),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Assistant', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)), actions: [IconButton(onPressed: _busy ? null : () => _run(() => _act('menu', {})), icon: const _Dots5())]),
      body: Column(children: [
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _m.isEmpty
                  ? Center(child: TextButton(onPressed: () => _run(() => _act('menu', {})), child: const Text('ابدأ')))
                  : ListView(reverse: true, padding: const EdgeInsets.all(12), children: _sessions()),
        ),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            child: Row(children: [
              Expanded(child: TextField(controller: _t, onSubmitted: (_) => _send(), style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: 'اكتب اسم طالب أو ملاحظة…', filled: true, fillColor: const Color(0x14FFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none), contentPadding: const EdgeInsets.symmetric(horizontal: 16)))),
              const SizedBox(width: 8),
              GestureDetector(onTap: _send, child: Container(width: 44, height: 44, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle), child: const Icon(Icons.send_rounded, color: Colors.black))),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Five dots (not nine): tap = "what do you want to do?"
class _Dots5 extends StatelessWidget {
  const _Dots5();
  @override
  Widget build(BuildContext context) {
    Widget d() => Container(width: 4.2, height: 4.2, decoration: const BoxDecoration(color: Th.cream, shape: BoxShape.circle));
    return SizedBox(
      width: 18,
      height: 18,
      child: Stack(children: [
        Positioned(left: 0, top: 0, child: d()),
        Positioned(right: 0, top: 0, child: d()),
        Positioned(left: 6.9, top: 6.9, child: d()),
        Positioned(left: 0, bottom: 0, child: d()),
        Positioned(right: 0, bottom: 0, child: d()),
      ]),
    );
  }
}
