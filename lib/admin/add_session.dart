import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'session_review.dart';
import 'ui.dart';

/// Add a session by hand (any day, either start/end or a duration), then fill in the full recap page.
class AddSessionPage extends StatefulWidget {
  final String tid, name;
  const AddSessionPage({super.key, required this.tid, required this.name});
  @override
  State<AddSessionPage> createState() => _AddSessionPageState();
}

class _AddSessionPageState extends State<AddSessionPage> {
  DateTime _day = DateTime.now();
  TimeOfDay _from = const TimeOfDay(hour: 12, minute: 0), _to = const TimeOfDay(hour: 13, minute: 0);
  bool _byDur = true, _busy = false;
  int? _dur = 15;
  final _custom = TextEditingController();
  String _msg = '';

  // same-day sessions already recorded for this trainee: when present, a new one
  // added here is a "separated session" continuing the same day, and defaults to
  // the same title/sub-title unless the admin types different ones.
  List<Map<String, dynamic>> _sameDay = [];
  bool _sameDayLoaded = false;

  @override
  void initState() {
    super.initState();
    _checkSameDay();
  }

  String _y(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _t(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  Future<void> _checkSameDay() async {
    try {
      final r = await Adm.get('session_live?select=session_number,title,sub_title&trainee_id=eq.${widget.tid}&day=eq.${_y(_day)}&order=session_number.desc') as List;
      if (!mounted) return;
      setState(() {
        _sameDay = r.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _sameDayLoaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _sameDayLoaded = true);
    }
  }

  Future<void> _go() async {
    int mins;
    TimeOfDay from = _from, to;
    if (_byDur) {
      mins = int.tryParse(_custom.text.trim()) ?? _dur ?? 0;
      if (mins < 1 || mins > 600) { setState(() => _msg = '⚠ اختار مدة أو اكتب دقايق (1–600)'); return; }
      final total = from.hour * 60 + from.minute + mins;
      to = TimeOfDay(hour: (total ~/ 60).clamp(0, 23), minute: total >= 1440 ? 59 : total % 60);
    } else {
      to = _to;
      mins = minsBetween(_t(from), _t(to));
      if (mins == 0) { setState(() => _msg = '⚠ النهاية لازم تبقى بعد البداية'); return; }
    }
    setState(() { _busy = true; _msg = ''; });
    try {
      final a = await Adm.get('daily_supply?select=session_number&trainee_id=eq.${widget.tid}&order=session_number.desc.nullslast&limit=1') as List;
      final b = await Adm.get('session_live?select=session_number&trainee_id=eq.${widget.tid}&order=session_number.desc.nullslast&limit=1') as List;
      final n = [if (a.isNotEmpty) nn(a.first['session_number']), if (b.isNotEmpty) nn(b.first['session_number'])].fold<num>(0, (x, y) => x > y ? x : y).toInt() + 1;
      // separated session on the same day: default the title/sub-title to the latest
      // same-day session's, so it continues it unless the admin edits it in the next page.
      final prev = _sameDay.isEmpty ? null : _sameDay.first;
      final rows = await Adm.postRet('session_live', {
        'trainee_id': widget.tid,
        'day': _y(_day),
        'session_number': n,
        'start_time': _t(from),
        'end_time': _t(to),
        'status': 'pending',
        if (prev != null) 'title': prev['title'],
        if (prev != null) 'sub_title': prev['sub_title'],
      });
      final id = '${(rows as List).first['id']}';
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SessionReviewPage(id: id, name: widget.name)));
    } catch (e) {
      if (mounted) setState(() { _busy = false; _msg = '❌ $e'; });
    }
  }

  Widget _chip(String l, bool on, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? kAc : kGbd), color: on ? kAc.withOpacity(.14) : null),
          child: Text(l, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      );

  Widget _btn(String l, VoidCallback f) => OutlinedButton(onPressed: f, child: Text(l, style: const TextStyle(color: Th.cream)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('أضيف جلسة · ${widget.name}')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          ACard(title: 'اليوم', children: [
            _btn(_y(_day), () async {
              final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2024), lastDate: DateTime.now().add(const Duration(days: 1)));
              if (d != null) {
                setState(() { _day = d; _sameDayLoaded = false; _sameDay = []; });
                _checkSameDay();
              }
            }),
            if (_sameDayLoaded && _sameDay.isNotEmpty) ...[
              const SizedBox(height: 10),
              Hint('📌 اليوم ده فيه ${_sameDay.length} جلسة منفصلة اتسجّلت قبل كده (آخر واحدة: #${_sameDay.first['session_number']}${'${_sameDay.first['title'] ?? ''}'.isNotEmpty ? ' · ${_sameDay.first['title']}' : ''}). الجلسة الجديدة هتتسجّل كجلسة منفصلة تانية في نفس اليوم، وهتاخد نفس العنوان تلقائي لو ما غيّرتوش في الصفحة اللي بعدها.'),
            ],
          ]),
          ACard(title: 'الوقت', children: [
            Wrap(spacing: 8, children: [_chip('مش متأكد، بالتقريب', _byDur, () => setState(() => _byDur = true)), _chip('من – إلى بالظبط', !_byDur, () => setState(() => _byDur = false))]),
            const SizedBox(height: 10),
            if (_byDur) ...[
              const Hint('مش متأكد من وقت البداية أو النهاية بالظبط؟ قولي كانت قد إيه تقريبًا.'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final m in [15, 30, 50, 60, 100]) _chip('$m د', _custom.text.isEmpty && _dur == m, () => setState(() { _dur = m; _custom.clear(); }))]),
              const SizedBox(height: 8),
              TextField(controller: _custom, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'أو اكتب الدقايق بإيدك')),
              const SizedBox(height: 8),
              const Hint('الساعة هتتظبط في الصفحة اللي بعدها (البداية والنهاية)، وتقدر تعدّلها بإيدك في أي وقت.'),
            ] else
              Row(children: [
                Expanded(child: _btn('من ${_from.format(context)}', () async { final t = await showTimePicker(context: context, initialTime: _from); if (t != null) setState(() => _from = t); })),
                const SizedBox(width: 8),
                Expanded(child: _btn('إلى ${_to.format(context)}', () async { final t = await showTimePicker(context: context, initialTime: _to); if (t != null) setState(() => _to = t); })),
              ]),
          ]),
          if (_msg.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_msg, style: const TextStyle(color: Th.cream))),
          const SizedBox(height: 8),
          FilledButton(onPressed: _busy ? null : _go, child: Text(_busy ? '…' : 'كمّل للتفاصيل (العنوان، اللي خدناه، المراجعة…)')),
        ]),
      );
}
