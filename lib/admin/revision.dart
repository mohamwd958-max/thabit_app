import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Dashboard > Revision: spaced-review settings for everyone, custom per student, and a 14-day preview.
class RevisionTab extends StatefulWidget {
  const RevisionTab({super.key});
  @override
  State<RevisionTab> createState() => _RevisionTabState();
}

class _RevisionTabState extends State<RevisionTab> {
  Map<String, dynamic> _cfg = {};
  List<Map<String, dynamic>> _stu = [];
  final Set<String> _sel = {};
  final _cap = TextEditingController(text: '12');
  bool _t14 = true, _t30 = true;
  String _pid = '', _msg = '';
  Map<String, dynamic>? _pv;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _applyAll() {
    final all = (_cfg['all'] is Map ? _cfg['all'] : {'daily_cap': 12, 'tail': [14, 30]}) as Map;
    _cap.text = '${nn(all['daily_cap']) == 0 ? 12 : nn(all['daily_cap']).toInt()}';
    final tail = ((all['tail'] as List?) ?? []).map((e) => nn(e).toInt()).toList();
    _t14 = tail.contains(14);
    _t30 = tail.contains(30);
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Adm.rpc('admin_revision_get', {}), Adm.get('basic_info?select=id,trainee&order=trainee.asc')]);
      if (!mounted) return;
      setState(() {
        _cfg = r[0] is Map ? Map<String, dynamic>.from(r[0] as Map) : {};
        _stu = (r[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _applyAll();
        _loaded = true;
      });
    } catch (e) {
      if (mounted) setState(() => _msg = '❌ $e');
    }
  }

  Map<String, dynamic> _params() => {
        'daily_cap': (int.tryParse(_cap.text.trim()) ?? 12).clamp(3, 40),
        'tail': [if (_t14) 14, if (_t30) 30],
      };

  Future<void> _do(String a) async {
    try {
      if (a == 'saveall') {
        await Adm.rpc('admin_revision_set', {'p_scope': 'all', 'p_params': {'off_dow': [4, 5], ..._params()}});
        _msg = 'اتحفظ للجميع ✓';
      } else if (a == 'savesel') {
        if (_sel.isEmpty) {
          setState(() => _msg = 'اختار طالب الأول.');
          return;
        }
        final p = _params();
        for (final id in _sel) {
          await Adm.rpc('admin_revision_set', {'p_scope': id, 'p_params': p});
        }
        _msg = 'اتطبّق على ${_sel.length} ✓';
      } else if (a == 'resetsel') {
        for (final id in _sel) {
          await Adm.rpc('admin_revision_set', {'p_scope': id, 'p_params': null});
        }
        _msg = 'رجعوا للافتراضي ✓';
      } else if (a == 'preview') {
        if (_pid.isEmpty) {
          setState(() => _msg = 'اختار طالب.');
          return;
        }
        setState(() => _msg = 'جاري التحميل…');
        final r = await Adm.rpc('admin_revision_preview', {'p_tid': _pid, 'p_days': 14});
        _pv = r is Map ? Map<String, dynamic>.from(r) : null;
        _msg = '';
      }
      final c = await Adm.rpc('admin_revision_get', {});
      _cfg = c is Map ? Map<String, dynamic>.from(c) : {};
    } catch (e) {
      _msg = '❌ $e';
    }
    if (mounted) setState(() {});
  }

  Widget _btn(String t, VoidCallback f, {bool ac = false}) => GestureDetector(
        onTap: f,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: ac ? kAc : Colors.transparent, borderRadius: BorderRadius.circular(12), border: ac ? null : Border.all(color: kGbd)), child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: ac ? const Color(0xFF04231A) : Th.cream))),
      );

  static const _wd = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

  @override
  Widget build(BuildContext context) {
    final days = ((_pv?['days'] as List?) ?? []).map((e) => e as Map).toList();
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: [
        if (!_loaded) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator(color: Th.cream))),
        if (_loaded) ...[
          const Text('🔁 Revision · للجميع', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Th.cream)),
          const Hint('أيام الدراسة: السبت–الأربعاء. الخميس والجمعة والإجازات وأيام الغياب بتتخطّاها المراجعة. أقل فرق بين مراجعتين 24 ساعة.'),
          Row(children: [
            const Text('الحد الأقصى في اليوم', style: TextStyle(color: Th.cream)),
            const SizedBox(width: 10),
            SizedBox(width: 70, child: TextField(controller: _cap, keyboardType: TextInputType.number, textAlign: TextAlign.center, style: const TextStyle(color: Th.cream))),
          ]),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Text('مراجعات بعيدة بعد: ', style: TextStyle(color: Th.cream)),
            Checkbox(value: _t14, activeColor: kAc, onChanged: (v) => setState(() => _t14 = v ?? false)),
            const Text('14 يوم', style: TextStyle(color: Th.cream)),
            Checkbox(value: _t30, activeColor: kAc, onChanged: (v) => setState(() => _t30 = v ?? false)),
            const Text('30 يوم', style: TextStyle(color: Th.cream)),
          ]),
          const SizedBox(height: 6),
          Align(alignment: AlignmentDirectional.centerStart, child: _btn('حفظ للجميع', () => _do('saveall'), ac: true)),
          const SizedBox(height: 20),
          const Text('مخصص', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Th.cream)),
          const Hint('اختار طالب أو أكتر، وعدّل الأرقام اللي فوق، واضغط «طبّق على المختارين».'),
          Container(
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kGbd)),
            child: ListView(shrinkWrap: true, children: [
              for (final s in _stu)
                CheckboxListTile(dense: true, activeColor: kAc, value: _sel.contains('${s['id']}'), onChanged: (v) => setState(() => v == true ? _sel.add('${s['id']}') : _sel.remove('${s['id']}')), title: Text('${ss(s['trainee'])}${_cfg['${s['id']}'] != null ? ' · مخصص' : ''}', style: const TextStyle(color: Th.cream, fontSize: 14))),
            ]),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [_btn('طبّق على المختارين', () => _do('savesel'), ac: true), _btn('رجّعهم للافتراضي', () => _do('resetsel'))]),
          const SizedBox(height: 20),
          const Text('معاينة جدول طالب', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Th.cream)),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: _pid.isEmpty ? null : _pid,
            dropdownColor: const Color(0xFF1A1A1E),
            hint: const Text('اختار طالب…', style: TextStyle(color: kInk2)),
            style: const TextStyle(color: Th.cream),
            items: [for (final s in _stu) DropdownMenuItem(value: '${s['id']}', child: Text(ss(s['trainee'])))],
            onChanged: (v) => setState(() => _pid = v ?? ''),
          ),
          const SizedBox(height: 8),
          Align(alignment: AlignmentDirectional.centerStart, child: _btn('اعرض', () => _do('preview'), ac: true)),
          for (final d in days)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: d['day'] == _pv?['today'] ? kAc : const Color(0xFF374151))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${d['day']} ${_wd[(DateTime.tryParse('${d['day']}T12:00:00Z')?.weekday ?? 1) - 1]}${d['day'] == _pv?['today'] ? ' · النهارده' : ''} · ${(d['items'] as List).length}', style: const TextStyle(fontWeight: FontWeight.w800, color: Th.cream, fontSize: 13)),
                const SizedBox(height: 4),
                for (final i in ((d['items'] as List).take(12)).map((e) => e as Map))
                  Text('${i['kind'] == 'carry' ? '↪ ' : (i['kind'] == 'tail' ? '· ' : '')}${(ss(i['t'])).length > 40 ? ss(i['t']).substring(0, 40) : ss(i['t'])}${i['done'] == true ? ' ✓' : ''}', style: const TextStyle(color: kInk2, fontSize: 12.5, height: 1.6)),
                if ((d['items'] as List).length > 12) Text('… +${(d['items'] as List).length - 12}', style: const TextStyle(color: kInk2, fontSize: 12.5)),
              ]),
            ),
          if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_msg, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700))),
        ],
      ]),
    );
  }
}
