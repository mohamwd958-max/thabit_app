import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Dashboard > Trainers: create a trainer login, give him a batch (existing or new) or single students.
/// Every move shows where the people are now and asks before it happens.
class TrainersTab extends StatefulWidget {
  const TrainersTab({super.key});
  @override
  State<TrainersTab> createState() => _TrainersTabState();
}

class _TrainersTabState extends State<TrainersTab> {
  List<Map<String, dynamic>> _tr = [], _waves = [], _stu = [];
  bool _loading = true;
  String _msg = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, dynamic>> _l(dynamic v) => (v as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.get('trainers?select=*&order=created_at.asc'),
        Adm.get('waves?select=id,name,trainer_id&order=id.asc'),
        Adm.get('basic_info?select=id,trainee,wave_id,trainer_id&order=trainee.asc&limit=2000'),
      ]);
      if (!mounted) return;
      setState(() {
        _tr = _l(r[0]);
        _waves = _l(r[1]);
        _stu = _l(r[2]).where((s) => ss(s['trainee']).toLowerCase().trim() != 'thabit mock').toList();
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _msg = '❌ $e'; });
    }
  }

  void _say(String m) {
    if (mounted) setState(() => _msg = m);
  }

  String? _trainerOf(Map s) {
    if (s['trainer_id'] != null) return ss(s['trainer_id']);
    final w = _waves.where((w) => '${w['id']}' == '${s['wave_id']}');
    return w.isEmpty || w.first['trainer_id'] == null ? null : ss(w.first['trainer_id']);
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF141416),
          title: Text(title, style: const TextStyle(color: Th.cream, fontSize: 16)),
          content: SingleChildScrollView(child: Text(body, style: const TextStyle(color: Th.cream, fontSize: 13.5, height: 1.6))),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لأ')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('تمام، انقل'))],
        ),
      ) ==
      true;

  Future<void> _create() async {
    final n = TextEditingController(), u = TextEditingController(), p = TextEditingController();
    InputDecoration d(String h) => InputDecoration(hintText: h);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: const Text('مدرب جديد', style: TextStyle(color: Th.cream, fontSize: 16)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: n, style: const TextStyle(color: Th.cream), decoration: d('الاسم')),
          TextField(controller: u, style: const TextStyle(color: Th.cream), decoration: d('Username (إنجليزي)'), autocorrect: false),
          TextField(controller: p, style: const TextStyle(color: Th.cream), decoration: d('Password (8+ حروف)'), autocorrect: false),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('اعمله'))],
      ),
    );
    if (ok != true) return;
    try {
      final r = await Adm.rpc('admin_create_trainer', {'p_name': n.text, 'p_username': u.text, 'p_password': p.text});
      _say('اتعمل ✓ بيدخل من البورتال العادي بـ ${r['username']} والباسورد اللي كتبته');
      await _load();
    } catch (e) {
      _say('❌ ${'$e'.replaceAll('Exception: ', '')}');
    }
  }

  Future<void> _password(Map t) async {
    final p = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: Text('باسورد جديد · ${ss(t['name'])}', style: const TextStyle(color: Th.cream, fontSize: 16)),
        content: TextField(controller: p, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: '8+ حروف'), autocorrect: false),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('احفظ'))],
      ),
    );
    if (ok != true) return;
    try {
      await Adm.rpc('admin_trainer_password', {'p_id': ss(t['user_id']), 'p_password': p.text});
      _say('الباسورد اتغيّر ✓');
    } catch (e) {
      _say('❌ ${'$e'.replaceAll('Exception: ', '')}');
    }
  }

  Future<void> _toggle(Map t) async {
    try {
      await Adm.rpc('admin_trainer_active', {'p_id': ss(t['user_id']), 'p_on': t['active'] != true});
      await _load();
    } catch (e) {
      _say('❌ $e');
    }
  }

  /// Whole batch -> this trainer, after showing who is in it and who has it now.
  Future<void> _giveBatch(Map t) async {
    final id = await _pickWave('اختار Batch تديها لـ ${ss(t['name'])}');
    if (id == null) return;
    try {
      final pv = await Adm.rpc('admin_transfer_preview', {'p_trainer': ss(t['user_id']), 'p_wave': id});
      final w = pv['wave'] as Map?;
      final st = _l(pv['students']);
      final cur = w == null || w['trainer'] == null ? 'مفيش مدرب' : ss(w['trainer']);
      if (w != null && ss(w['trainer_id']) == ss(t['user_id'])) {
        _say('الـ Batch دي أصلًا مع ${ss(t['name'])} — مفيش حاجة هتتغيّر.');
        return;
      }
      final body = '${ss(w?['name'])} دلوقتي مع: $cur\nهتتنقل بالكامل لـ ${ss(t['name'])} (${st.length} طالب):\n${st.map((s) => '• ${ss(s['name'])}${s['trainer'] != null && ss(s['trainer_id']) != ss(w?['trainer_id']) ? ' (مع ${ss(s['trainer'])} حاليًا)' : ''}').join('\n')}';
      if (!await _confirm('نقل Batch كاملة', body)) return;
      final r = await Adm.rpc('admin_transfer', {'p_trainer': ss(t['user_id']), 'p_wave': id});
      _say('اتنقلت ✓ ${r['moved']} طالب بقوا مع ${ss(r['trainer'])}');
      await _load();
    } catch (e) {
      _say('❌ ${'$e'.replaceAll('Exception: ', '')}');
    }
  }

  Future<void> _newBatch(Map t) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: Text('Batch جديدة لـ ${ss(t['name'])}', style: const TextStyle(color: Th.cream, fontSize: 16)),
        content: TextField(controller: c, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'اسم الـ Batch (اختياري)')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('اعملها'))],
      ),
    );
    if (ok != true) return;
    try {
      final r = await Adm.rpc('admin_create_batch_for', {'p_trainer': ss(t['user_id']), 'p_name': c.text});
      _say('اتعملت ${ss(r['name'])} ✓ وهي مع ${ss(t['name'])} (مش ظاهرة للزوار لحد ما تفعّلها)');
      await _load();
    } catch (e) {
      _say('❌ ${'$e'.replaceAll('Exception: ', '')}');
    }
  }

  /// Chosen students -> this trainer, optionally into another batch (they leave the old one).
  Future<void> _moveStudents(Map t) async {
    final picked = await _pickStudents(ss(t['user_id']));
    if (picked == null || picked.isEmpty) return;
    final toWave = await _pickWave('تنقلهم لأنهي Batch؟ (أو سيبها زي ما هي)', allowNone: true);
    try {
      final pv = await Adm.rpc('admin_transfer_preview', {'p_trainer': ss(t['user_id']), 'p_trainees': picked.toList(), 'p_to_wave': toWave});
      final st = _l(pv['students']);
      final tw = pv['to_wave'] as Map?;
      final lines = <String>[];
      var change = 0;
      for (final s in st) {
        final here = s['wave'] == null ? 'من غير Batch' : ss(s['wave']);
        final with_ = s['trainer'] == null ? 'مفيش مدرب' : ss(s['trainer']);
        final sameT = s['same_trainer'] == true, sameW = tw == null || s['same_wave'] == true;
        if (sameT && sameW) {
          lines.add('• ${ss(s['name'])}: موجود أصلًا في $here مع ${ss(t['name'])} — مفيش حاجة هتتغيّر');
        } else {
          change++;
          lines.add('• ${ss(s['name'])}: موجود دلوقتي في $here (مع $with_) ← هننقله ${tw != null && !sameW ? 'إلى ${ss(tw['name'])} ' : ''}مع ${ss(t['name'])}');
        }
      }
      if (change == 0) {
        _say('كل اللي اخترتهم أصلًا في المكان ده. مفيش نقل.');
        return;
      }
      if (!await _confirm('نقل طلبة', lines.join('\n'))) return;
      final r = await Adm.rpc('admin_transfer', {'p_trainer': ss(t['user_id']), 'p_trainees': picked.toList(), 'p_to_wave': toWave});
      _say('اتنقل ✓ ${r['moved']} طالب مع ${ss(r['trainer'])}');
      await _load();
    } catch (e) {
      _say('❌ ${'$e'.replaceAll('Exception: ', '')}');
    }
  }

  Future<int?> _pickWave(String title, {bool allowNone = false}) async {
    int? out;
    var chosen = false;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        title: Text(title, style: const TextStyle(color: Th.cream, fontSize: 15)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(shrinkWrap: true, children: [
            if (allowNone) ListTile(dense: true, title: const Text('سيبهم في Batch بتاعتهم', style: TextStyle(color: Th.cream)), onTap: () { chosen = true; Navigator.pop(c); }),
            for (final w in _waves)
              ListTile(
                dense: true,
                title: Text(ss(w['name']), style: const TextStyle(color: Th.cream)),
                subtitle: Text(_trName(w['trainer_id']), style: const TextStyle(color: kInk2, fontSize: 11.5)),
                onTap: () { out = nn(w['id']).toInt(); chosen = true; Navigator.pop(c); },
              ),
          ]),
        ),
      ),
    );
    return chosen ? out : (allowNone ? null : null);
  }

  String _trName(dynamic id) {
    if (id == null) return 'من غير مدرب';
    final t = _tr.where((t) => ss(t['user_id']) == ss(id));
    return t.isEmpty ? '—' : ss(t.first['name']);
  }

  Future<Set<String>?> _pickStudents(String trainerId) async {
    final sel = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: const Color(0xFF141416),
          title: const Text('اختار الطلبة', style: TextStyle(color: Th.cream, fontSize: 15)),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              for (final s in _stu)
                CheckboxListTile(
                  dense: true,
                  value: sel.contains(ss(s['id'])),
                  onChanged: (v) => set(() => v == true ? sel.add(ss(s['id'])) : sel.remove(ss(s['id']))),
                  title: Text(ss(s['trainee']), style: const TextStyle(color: Th.cream)),
                  subtitle: Text('${_wName(s['wave_id'])} · ${_trName(_trainerOf(s))}', style: const TextStyle(color: kInk2, fontSize: 11.5)),
                ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('كمّل'))],
        ),
      ),
    );
    return ok == true ? sel : null;
  }

  String _wName(dynamic id) {
    final w = _waves.where((w) => '${w['id']}' == '$id');
    return w.isEmpty ? 'من غير Batch' : ss(w.first['name']);
  }

  Widget _btn(String l, VoidCallback f) => OutlinedButton(onPressed: f, style: OutlinedButton.styleFrom(side: const BorderSide(color: kGbd), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)), child: Text(l, style: const TextStyle(color: Th.cream, fontSize: 12.5, fontWeight: FontWeight.w700)));

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Th.cream));
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Align(alignment: AlignmentDirectional.centerStart, child: FilledButton(onPressed: _create, child: const Text('+ مدرب جديد'))),
        if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg, style: const TextStyle(color: Th.cream, fontSize: 13))),
        if (_tr.isEmpty) const Padding(padding: EdgeInsets.only(top: 14), child: Hint('مفيش مدربين لسه.')),
        for (final t in _tr)
          Builder(builder: (_) {
            final id = ss(t['user_id']);
            final ws = _waves.where((w) => ss(w['trainer_id']) == id).toList();
            final n = _stu.where((s) => _trainerOf(s) == id).length;
            return ACard(title: '${ss(t['name'])}  ·  @${ss(t['username'])}${t['active'] == true ? '' : '  (موقوف)'}', children: [
              Text('Batches: ${ws.isEmpty ? '—' : ws.map((w) => ss(w['name'])).join(' · ')}   |   طلبة: $n', style: const TextStyle(color: kInk2, fontSize: 12.5)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _btn('اديله Batch موجودة', () => _giveBatch(t)),
                _btn('Batch جديدة له', () => _newBatch(t)),
                _btn('انقل طلبة له', () => _moveStudents(t)),
                _btn('باسورد', () => _password(t)),
                _btn(t['active'] == true ? 'إيقاف' : 'تفعيل', () => _toggle(t)),
              ]),
            ]);
          }),
      ]),
    );
  }
}
