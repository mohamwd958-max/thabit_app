import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme.dart';
import 'adm.dart';
import 'curriculum.dart';
import 'ui.dart';

const _doms = [['general','حياة عامة · General life'],['home_family','البيت والعيلة'],['cafes','كافيهات ومطاعم'],['retail','محلات وتسوق'],['accounting','محاسبة'],['business','شركات · Business'],['marketing','Marketing'],['customer_service','Call center وخدمة عملاء'],['engineering','هندسة · Engineering'],['tech','IT / Tech'],['medical','طب · Medical'],['travel','سفر وفنادق'],['education','تعليم وتدريس'],['hr_recruiting','موارد بشرية وتوظيف'],['training','تدريب وتنمية'],['physics','فيزياء'],['chemistry','كيمياء'],['aviation','طيران ومضيفين']];
const _lens = [['short','قصيرة · 2–4 كلمات'],['medium','متوسطة · 5–8'],['long','طويلة · 9+']];
const _levels = [['easy','سهل · يومي بسيط'],['medium','وسط · محادثة عادية'],['pro','احترافي']];
const _styles = [['mix','الاتنين'],['everyday','كلام يومي عادي'],['jargon','Jargon المجال']];
const _accSt = [['active','Active · شغّال'],['pending','Pending · منتظر'],['paused','Paused · موقوف'],['past','Past · سابق'],['terminated','Terminated · منتهي']];
const _ranks = [['trainee','Trainee'],['trainer','Trainer'],['admin','Admin']];
const _skls = [['creative','الملَكة الإبداعية · Creative Faculty'],['rasf','القدرة على الرصف · Ability to Arrange'],['tone','التلاعب بالنبرة · Tone Manipulation']];

// key, label, type
const _pfg = <String, List<List<String>>>{
  'pay': [['subscription','الاشتراك الشهري (جنيه)','num'],['past_due','متأخر (جنيه)','num'],['pre_pay_due','مدفوع مقدّمًا (جنيه)','num'],['paid_month','آخر شهر اتدفع','text'],['paid_amount','آخر مبلغ اتدفع','num'],['due_date','ميعاد الاستحقاق','text'],['early_bill','فاتورة مبكرة (يوم 24)','bool'],['bill_mode','طريقة الدفع: advance مقدّمًا / arrears بعد الشهر','text'],['billing_note','ملاحظة الدفع','area']],
  'sch': [['days_a_week','الأيام','text'],['session_time','الساعة','text'],['session_tz','التوقيت (Timezone)','text'],['place','المكان (Online/Offline)','text'],['joining_date','تاريخ الانضمام','date'],['first_session','أول جلسة','date']],
  'con': [['trainee','الاسم','text'],['preferred_phone','الموبايل','text'],['preferred_email','الإيميل','text'],['preferred_language','اللغة','text'],['birth_date','تاريخ الميلاد','date'],['location','البلد/المدينة','text'],['residence_mostly','الإقامة','text'],['education_on_joining','التعليم عند الانضمام','text'],['schooling','الدراسة','text']],
  'ass': [['status_as_of_today','الحالة النهاردة','area'],['current_plan','الخطة الحالية','area'],['specification','التخصص','area'],['personal_skills_strength_points','نقاط القوة (شخصية)','area'],['personal_skills_weakness_points','نقاط الضعف (شخصية)','area'],['linguistic_strengths','نقاط القوة (لغوية)','area'],['linguistic_lacking','النقص اللغوي','area'],['consistency_issues','مشاكل الانتظام','area'],['protocols','Protocols','area'],['level_note','ملاحظة المستوى','area'],['first_thabit_scoring','أول تقييم ثابت','text'],['first_approved_english_test','أول اختبار إنجليزي','text'],['first_psychological_approved_test','أول اختبار نفسي','text']],
};
const _tabs = [['gen','عام'],['cur','المنهج'],['stat','إحصائيات'],['pay','الدفع'],['sch','المواعيد'],['con','التواصل'],['ass','التقييم'],['spec','Specs']];

class ProfilePage extends StatefulWidget {
  final Map<String, dynamic> row;
  final String initialTab;
  const ProfilePage({super.key, required this.row, this.initialTab = 'gen'});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Map<String, dynamic> r;
  late String _tab = widget.initialTab;
  String _msg = '', _dnMsg = '';
  bool _busy = false, _loading = true;
  final Map<String, TextEditingController> _c = {};
  final Map<String, bool> _b = {};
  final _lsRt = TextEditingController(), _lsNote = TextEditingController(), _dnN = TextEditingController();
  final Map<String, TextEditingController> _skN = {};
  Set<String> _skOn = {};
  Set<String> _dm = {}, _lv = {}, _ln = {};
  String _st = 'mix';
  List<Map<String, dynamic>> _flow = [];
  String? _flowStart;
  List<dynamic> _dn = [];

  @override
  void initState() {
    super.initState();
    r = Map<String, dynamic>.from(widget.row);
    _init();
    _load();
  }

  void _init() {
    for (final g in _pfg.values) {
      for (final f in g) {
        final v = r[f[0]];
        if (f[2] == 'bool') {
          _b[f[0]] = v == true;
        } else {
          (_c[f[0]] ??= TextEditingController()).text = v == null ? '' : '$v';
        }
      }
    }
    final sp = r['spec'] is Map ? Map<String, dynamic>.from(r['spec']) : <String, dynamic>{};
    _dm = {...(sp['domains'] as List? ?? []).map((e) => '$e')};
    _lv = {...(sp['levels'] as List? ?? []).map((e) => '$e')};
    _ln = {...(sp['len'] as List? ?? []).map((e) => '$e')};
    _st = '${sp['style'] ?? 'mix'}';
    _flow = (sp['flow'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    _flowStart = sp['flow_start'] as String?;
    _lsRt.text = ss(r['rank_title']);
    _lsNote.text = ss(r['level_note']);
    final sk = r['skills'] is Map ? Map<String, dynamic>.from(r['skills']) : <String, dynamic>{};
    _skOn = sk.keys.toSet();
    for (final s in _skls) {
      (_skN[s[0]] ??= TextEditingController()).text = ss(sk[s[0]]);
    }
  }

  Future<void> _load() async {
    try {
      final d = await Adm.get('basic_info?id=eq.${Uri.encodeComponent('${r['id']}')}&select=*');
      if (d is List && d.isNotEmpty) {
        r = Map<String, dynamic>.from(d[0]);
        _init();
      }
      final it = await Adm.get('dandana_items?trainee_id=eq.${r['id']}&select=*&order=sent_on.desc,id.desc&limit=60');
      _dn = it is List ? it : [];
    } catch (e) {
      _dnMsg = '❌ $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _setStatus(String k) async {
    if (k == 'active') return _patch({'status_as_of_today': k, 'status_reason': null});
    final c = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        backgroundColor: Th.card,
        title: const Text('ليه بتغيّر الحالة؟', style: TextStyle(color: Th.cream)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('السبب هيظهر للطالب في صفحة الحالة. سيبه فاضي لو مش عايز تكتب سبب.', style: TextStyle(color: Th.cream, fontSize: 13)),
          const SizedBox(height: 10),
          TextField(controller: c, maxLines: 3, minLines: 2, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'السبب (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => c.text = 'payment', child: const Text('عدم دفع')),
          TextButton(onPressed: () => Navigator.pop(dc, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (go != true) return;
    final w = c.text.trim();
    await _patch({'status_as_of_today': k, 'status_reason': w.isEmpty ? null : w});
  }

  Future<void> _patch(Map<String, dynamic> body, [String ok = 'اتحفظ ✓']) async {
    if (_busy) return;
    setState(() { _busy = true; _msg = 'بيتحفظ…'; });
    try {
      await Adm.patch('basic_info?id=eq.${Uri.encodeComponent('${r['id']}')}', body);
      r.addAll(body);
      _msg = ok;
    } catch (e) {
      _msg = '❌ $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    final body = <String, dynamic>{};
    for (final g in _pfg.values) {
      for (final f in g) {
        final k = f[0], old = r[k];
        dynamic v;
        if (f[2] == 'bool') {
          v = _b[k] == true;
          if ((old == null || old == false) && !v) continue;
        } else {
          final t = _c[k]!.text.trim();
          if (t.isEmpty) {
            v = null;
          } else if (f[2] == 'num') {
            v = num.tryParse(t) ?? old;
          } else {
            v = t;
          }
        }
        if ((old == null ? null : old) != v) body[k] = v;
      }
    }
    final sp = Map<String, dynamic>.from(r['spec'] is Map ? r['spec'] : {});
    sp['domains'] = _dm.toList();
    sp['levels'] = _lv.toList();
    sp['style'] = _st;
    sp['len'] = _ln.toList();
    sp['flow'] = _flow;
    if (_flow.isNotEmpty) {
      sp['flow_start'] = _flowStart ?? DateTime.now().toIso8601String().substring(0, 10);
    } else {
      sp.remove('flow_start');
    }
    if (jsonEncode(sp) != jsonEncode(r['spec'] ?? {})) body['spec'] = sp;
    if (body.isEmpty) {
      setState(() => _msg = 'مفيش تغيير.');
      return;
    }
    await _patch(body);
    if (body.containsKey('spec') && _flowStart == null && _flow.isNotEmpty) _flowStart = sp['flow_start'];
  }

  int _flCur() {
    if (_flow.isEmpty) return -1;
    final st = _flowStart != null ? DateTime.tryParse(_flowStart!) ?? DateTime.now() : DateTime.now();
    final el = DateTime.now().difference(st).inDays.clamp(0, 99999);
    var a = 0;
    for (var i = 0; i < _flow.length; i++) {
      a += (nn(_flow[i]['days']).toInt()).clamp(1, 365);
      if (el < a) return i;
    }
    return _flow.length - 1;
  }

  // ---------- small UI helpers
  Widget _lab(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 4), child: Text(t, style: const TextStyle(color: kInk2, fontSize: 12.5)));
  Widget _chip(String l, bool on, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: on ? kAc.withOpacity(.18) : Colors.transparent, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? kAc : kGbd)),
          child: Text(l, style: TextStyle(color: on ? kAc : Th.cream, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ),
      );
  InputDecoration _dec([String? h]) => InputDecoration(hintText: h, hintStyle: const TextStyle(color: kInk2), isDense: true, filled: true, fillColor: const Color(0x0DFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11));

  /// Opens a WhatsApp chat straight on the number in "الموبايل" — handles "+20…", "0020…" and
  /// plain local "01…" numbers (assumed Egypt) so one tap goes directly to the chat, no typing.
  Future<void> _waOpen(String raw) async {
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return;
    if (d.startsWith('00')) d = d.substring(2);
    if (d.startsWith('0')) d = '20${d.substring(1)}';
    final uri = Uri.parse('https://wa.me/$d');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر فتح واتساب: $e')));
    }
  }
  Widget _btn(String t, VoidCallback? f, {bool pri = false}) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: pri ? kAc : Colors.transparent, borderRadius: BorderRadius.circular(12), border: Border.all(color: pri ? kAc : kGbd)),
          child: Text(t, style: TextStyle(color: pri ? Colors.black : Th.cream, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
      );
  Widget _seg(List<List<String>> items, bool Function(String) on, void Function(String) f) => Wrap(spacing: 6, runSpacing: 6, children: [for (final x in items) _chip(x[1], on(x[0]), () => f(x[0]))]);

  Widget _fields(String k, String title) => ACard(title: title, children: [
        for (final f in _pfg[k]!) ...[
          if (f[2] == 'bool')
            CheckboxListTile(contentPadding: EdgeInsets.zero, activeColor: kAc, controlAffinity: ListTileControlAffinity.leading, value: _b[f[0]], onChanged: (v) => setState(() => _b[f[0]] = v == true), title: Text(f[1], style: const TextStyle(color: Th.cream, fontSize: 13.5)))
          else ...[
            _lab(f[1]),
            TextField(
              controller: _c[f[0]],
              style: const TextStyle(color: Th.cream),
              maxLines: f[2] == 'area' ? 4 : 1,
              minLines: f[2] == 'area' ? 2 : 1,
              textDirection: (f[0] == 'preferred_phone' || f[0] == 'preferred_email') ? TextDirection.ltr : null,
              textAlign: (f[0] == 'preferred_phone' || f[0] == 'preferred_email') ? TextAlign.left : TextAlign.start,
              keyboardType: f[2] == 'num' ? const TextInputType.numberWithOptions(decimal: true) : (f[2] == 'date' ? TextInputType.datetime : TextInputType.text),
              decoration: _dec(f[2] == 'date' ? 'YYYY-MM-DD' : null),
            ),
            if (f[0] == 'preferred_phone')
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: GestureDetector(
                  onTap: () => _waOpen(_c[f[0]]!.text),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 20, height: 20, decoration: const BoxDecoration(color: Color(0xFF25D366), shape: BoxShape.circle), child: const Icon(Icons.chat, size: 12, color: Colors.white)),
                    const SizedBox(width: 6),
                    const Text('افتح واتساب', style: TextStyle(color: Color(0xFF25D366), fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ]),
                ),
              ),
          ],
        ],
        if (k == 'pay') Hint('الخصومات: ${(r['discounts'] is List && (r['discounts'] as List).isNotEmpty) ? (r['discounts'] as List).map((d) => '${d['month']}: −${d['amount']} (${d['type']})').join(' · ') : '—'}'),
      ]);

  Widget _general() {
    final raw = ss(r['status_as_of_today']).trim().toLowerCase();
    final cur = _accSt.map((e) => e[0]).firstWhere((k) => raw.startsWith(k), orElse: () => raw.isEmpty ? 'active' : 'x');
    final att = ss(r['attendance_type']).toLowerCase().startsWith('part') ? 'part' : 'full';
    return Column(children: [
      ACard(title: 'حالة الحساب · Status', children: [
        _seg(_accSt, (k) => cur == k, (k) => _setStatus(k)),
        _lab('النوع · Type'),
        _seg(const [['full', 'Full-timer'], ['part', 'Part-timer']], (k) => att == k, (k) => _patch({'attendance_type': k})),
        _lab('الرتبة · Rank'),
        _seg(_ranks, (k) => ss(r['rank'] ?? 'trainee') == k, (k) => _patch({'rank': k})),
      ]),
      ACard(title: 'اللقب · Title', children: [
        TextField(controller: _lsRt, maxLength: 120, style: const TextStyle(color: Th.cream), decoration: _dec('لقب تاني تحت الرتبة (اختياري)')),
        _lab('ملاحظة المستوى'),
        TextField(controller: _lsNote, maxLength: 1500, maxLines: 4, minLines: 2, style: const TextStyle(color: Th.cream), decoration: _dec('ملاحظة تظهر للطالب تحت مستواه')),
        _lab('Skills'),
        for (final s in _skls) ...[
          Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: AlignmentDirectional.centerStart, child: _chip(s[1], _skOn.contains(s[0]), () => setState(() => _skOn.contains(s[0]) ? _skOn.remove(s[0]) : _skOn.add(s[0]))))),
          if (_skOn.contains(s[0])) Padding(padding: const EdgeInsets.only(top: 6), child: TextField(controller: _skN[s[0]], maxLength: 500, style: const TextStyle(color: Th.cream), decoration: _dec('ملاحظة على المهارة دي (اختياري)'))),
        ],
        const SizedBox(height: 8),
        Align(alignment: AlignmentDirectional.centerStart, child: _btn('احفظ', () {
          final sk = {for (final k in _skOn) k: _skN[k]!.text.trim()};
          _patch({'rank_title': _lsRt.text.trim().isEmpty ? null : _lsRt.text.trim(), 'level_note': _lsNote.text.trim().isEmpty ? null : _lsNote.text.trim(), 'skills': sk});
          _c['level_note']?.text = _lsNote.text.trim();
        }, pri: true)),
      ]),
    ]);
  }

  Widget _spec() => ACard(title: 'Specifications', children: [
        const Hint('بتظهر ليك إنت بس. على أساسها بيتعمل Generate في TEFL ودندنة وQOL والمماراة.'),
        _lab('المجالات (اختار واحد أو أكتر)'),
        _seg(_doms, _dm.contains, (k) => setState(() => _dm.contains(k) ? _dm.remove(k) : _dm.add(k))),
        _lab('المستوى'),
        _seg(_levels, _lv.contains, (k) => setState(() => _lv.contains(k) ? _lv.remove(k) : _lv.add(k))),
        _lab('نوع الكلام'),
        _seg(_styles, (k) => _st == k, (k) => setState(() => _st = k)),
        _lab('طول الجملة (من غير اختيار = كله)'),
        _seg(_lens, _ln.contains, (k) => setState(() => _ln.contains(k) ? _ln.remove(k) : _ln.add(k))),
        const Hint('من غير Flow ولا مجالات: بيتاخد من «حياة عامة» بس.'),
      ]);

  Widget _dd(List<List<String>> items, String v, String? all, void Function(String) f) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: kGbd)),
        child: DropdownButton<String>(
          value: items.any((e) => e[0] == v) || (all != null && v == '') ? v : items.first[0],
          dropdownColor: const Color(0xFF1A1A1E),
          underline: const SizedBox(),
          isDense: true,
          style: const TextStyle(color: Th.cream, fontSize: 12.5),
          items: [if (all != null) DropdownMenuItem(value: '', child: Text(all)), for (final e in items) DropdownMenuItem(value: e[0], child: Text(e[1]))],
          onChanged: (x) => setState(() => f(x ?? '')),
        ),
      );

  Widget _flowCard() {
    final cu = _flCur();
    return ACard(title: 'Flow · مراحل الجمل (أتمتة)', children: [
      const Hint('كل مرحلة ليها مجال ومستوى وطول ومدة بالأيام. الطالب بيمشي عليهم بالترتيب لوحده. دندنة بتسحب من المرحلة الحالية. اضغط Save تحت عشان تتحفظ.'),
      for (var i = 0; i < _flow.length; i++)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: i == cu ? kAc : kGbd, width: i == cu ? 2 : 1)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${i + 1}${i == cu ? ' · المرحلة الحالية ✓' : ''}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _dd(_doms, ss(((_flow[i]['domains'] as List?) ?? ['general']).first), null, (v) => _flow[i]['domains'] = [v.isEmpty ? 'general' : v]),
              _dd(_levels, ss(((_flow[i]['levels'] as List?) ?? []).isEmpty ? '' : (_flow[i]['levels'] as List).first), 'أي مستوى', (v) => _flow[i]['levels'] = v.isEmpty ? [] : [v]),
              _dd(_lens, ss(((_flow[i]['len'] as List?) ?? []).isEmpty ? '' : (_flow[i]['len'] as List).first), 'أي طول', (v) => _flow[i]['len'] = v.isEmpty ? [] : [v]),
              _dd(const [['mix', 'يومي + Jargon'], ['everyday', 'يومي بس'], ['jargon', 'Jargon بس']], ss(_flow[i]['style'] ?? 'mix'), null, (v) => _flow[i]['style'] = v),
              SizedBox(width: 70, child: TextFormField(key: ValueKey('d$i${_flow[i]['days']}'), initialValue: '${_flow[i]['days'] ?? 30}', keyboardType: TextInputType.number, style: const TextStyle(color: Th.cream), decoration: _dec(), onChanged: (v) => _flow[i]['days'] = (int.tryParse(v) ?? 30).clamp(1, 365))),
              const Text('يوم', style: TextStyle(color: kInk2, fontSize: 12)),
              if (i > 0) GestureDetector(onTap: () => setState(() { final x = _flow.removeAt(i); _flow.insert(i - 1, x); }), child: const Icon(Icons.arrow_upward, color: Th.cream, size: 20)),
              GestureDetector(onTap: () => setState(() => _flow.removeAt(i)), child: const Icon(Icons.delete_outline, color: Color(0xFFF87171), size: 20)),
            ]),
          ]),
        ),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _btn('+ مرحلة', () => setState(() => _flow.add({'domains': ['general'], 'levels': [], 'len': [], 'style': 'mix', 'days': 30}))),
        _btn('ابدأ الـFlow من النهارده', () => setState(() => _flowStart = DateTime.now().toIso8601String().substring(0, 10))),
      ]),
      Hint(_flow.isNotEmpty ? 'بدأ: ${_flowStart ?? 'هيبدأ عند أول حفظ'}' : 'مفيش مراحل.'),
    ]);
  }

  Future<void> _gen(int n) async {
    if (n < 1 || n > 50) {
      setState(() => _dnMsg = 'اكتب رقم من 1 لـ 50');
      return;
    }
    if (_busy) return;
    setState(() { _busy = true; _dnMsg = 'بجهّز…'; });
    try {
      final x = await Adm.rpc('admin_dandana_generate', {'p_trainee': r['id'], 'p_n': n});
      if (x is! num) throw Exception('حصل خطأ');
      final it = await Adm.get('dandana_items?trainee_id=eq.${r['id']}&select=*&order=sent_on.desc,id.desc&limit=60');
      _dn = it is List ? it : _dn;
      _dnMsg = x > 0 ? 'اتبعت $x جملة + notification ✓' : 'مفيش جمل متاحة بالـSpecifications دي';
    } catch (e) {
      _dnMsg = '❌ $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _dandana() => ACard(title: 'دندنة · جمل الطالب', children: [
        const Hint('الجمل بتتسحب من Phrases bucket على حسب Specifications، وبتروح للطالب مع notification.'),
        _lab('ابعت دلوقتي (Generate)'),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final k in [5, 10, 15, 20]) _btn('$k جمل', () => _gen(k)),
          SizedBox(width: 90, child: TextField(controller: _dnN, keyboardType: TextInputType.number, style: const TextStyle(color: Th.cream), decoration: _dec('رقم تاني'))),
          _btn('ابعت', () => _gen(int.tryParse(_dnN.text) ?? 0)),
        ]),
        if (_dnMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_dnMsg, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 13))),
        if (_dn.isNotEmpty) _lab('اللي اتبعت (آخر ${_dn.length})'),
        for (final i in _dn)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kGbd)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ss(i['text']), textDirection: TextDirection.ltr, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
                if (ss(i['ar']).isNotEmpty) Text(ss(i['ar']), style: const TextStyle(color: kInk2, fontSize: 12.5)),
                Text('${i['sent_on']}${i['heard_at'] != null ? ' · سمعها' : ''}', style: const TextStyle(color: kInk2, fontSize: 11)),
              ])),
              GestureDetector(
                onTap: () async {
                  try {
                    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(backgroundColor: const Color(0xFF1A1A1E), title: const Text('تمسح الجملة دي من عند الطالب؟', style: TextStyle(color: Th.cream, fontSize: 15)), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح'))]));
                    if (ok != true) return;
                    await Adm.delete('dandana_items?id=eq.${Uri.encodeComponent('${i['id']}')}');
                    setState(() => _dn.removeWhere((x) => '${x['id']}' == '${i['id']}'));
                  } catch (e) {
                    setState(() => _dnMsg = '❌ $e');
                  }
                },
                child: const Icon(Icons.delete_outline, color: Color(0xFFF87171), size: 20),
              ),
            ]),
          ),
      ]);

  Widget _stat() => ACard(title: 'إحصائيات', children: [
        KV('الاشتراك', egp(nn(r['subscription']))),
        KV('متأخر', egp(nn(r['past_due']))),
        KV('مدفوع مقدّمًا', egp(nn(r['pre_pay_due']))),
        KV('آخر شهر اتدفع', ss(r['paid_month']).isEmpty ? '—' : ss(r['paid_month'])),
        KV('تاريخ الانضمام', ss(r['joining_date']).isEmpty ? '—' : ss(r['joining_date'])),
        KV('أول جلسة', ss(r['first_session']).isEmpty ? '—' : ss(r['first_session'])),
        const Hint('إحصائيات الشغل والدخل التفصيلية في Dashboard › Overall.'),
      ]);

  @override
  Widget build(BuildContext context) {
    final nm = ss(r['trainee']);
    Widget body;
    switch (_tab) {
      case 'gen': body = _general(); break;
      case 'cur': body = CurSwitch(row: widget.row, old: Column(children: [_flowCard(), _dandana()])); break;
      case 'stat': body = _stat(); break;
      case 'spec': body = Column(children: [_spec(), _flowCard()]); break;
      default:
        body = _fields(_tab, _tabs.firstWhere((t) => t[0] == _tab)[1]);
    }
    final needSave = !{'gen', 'stat'}.contains(_tab);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Th.cream, title: Text(nm, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kAc))
          : Column(children: [
              SizedBox(
                height: 48,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [for (final t in _tabs) Padding(padding: const EdgeInsets.only(left: 6, top: 6, bottom: 6), child: _chip(t[1], _tab == t[0], () => setState(() => _tab = t[0])))]),
              ),
              Expanded(child: ListView(padding: const EdgeInsets.all(14), children: [
                body,
                if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_msg, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))),
                if (needSave) Align(alignment: AlignmentDirectional.centerStart, child: _btn('Save', _busy ? null : _save, pri: true)),
                const SizedBox(height: 40),
              ])),
            ]),
    );
  }
}
