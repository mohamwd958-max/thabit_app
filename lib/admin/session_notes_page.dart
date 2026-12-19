import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'session_recap.dart';
import 'ui.dart';

/// Per-trainee Notes: a free note for any day (related to sessions), grouped into
/// month tabs, newest day on top inside each month — with a read-only copy of
/// that day's recorded session(s) (if any) right next to the note, for reference.
/// "Today" and "yesterday" are always shown even with nothing saved yet, so the
/// trainer can always add a note for them straight away.
class SessionNotesPage extends StatefulWidget {
  final String tid, name;
  const SessionNotesPage({super.key, required this.tid, required this.name});
  @override
  State<SessionNotesPage> createState() => _SessionNotesPageState();
}

class _SessionNotesPageState extends State<SessionNotesPage> {
  bool _loaded = false;
  String _err = '';
  List<String> _months = [];
  String _curMonth = '';
  Map<String, List<String>> _daysByMonth = {}; // month -> days, newest first
  Map<String, List<Map<String, dynamic>>> _sessions = {}; // day -> sessions
  final Map<String, TextEditingController> _ctrl = {};
  final Map<String, bool> _dirty = {};
  final Map<String, bool> _saving = {};
  final Map<String, Timer?> _deb = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) c.dispose();
    for (final t in _deb.values) t?.cancel();
    super.dispose();
  }

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  String _dayStr(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _ym(String day) => day.length >= 7 ? day.substring(0, 7) : day;

  String _monthLabel(String m) {
    final p = m.split('-');
    if (p.length < 2) return m;
    return 'شهر ${int.tryParse(p[1]) ?? p[1]} · ${p[0]}';
  }

  String _dayLabel(String day) {
    final today = _today();
    final y = _dayStr(DateTime.now().subtract(const Duration(days: 1)));
    if (day == today) return '$day (النهاردة)';
    if (day == y) return '$day (إمبارح)';
    return day;
  }

  Future<void> _load() async {
    try {
      final notesRows = await Adm.all('session_notes?select=day,body&trainee_id=eq.${widget.tid}&order=day.desc');
      final sesRows = await Adm.all('session_live?select=id,day,session_number,title,sub_title,status,start_time,end_time,summary&trainee_id=eq.${widget.tid}&order=day.desc,session_number.desc');

      final notes = <String, String>{};
      for (final r in notesRows) notes[ss(r['day'])] = ss(r['body']);

      final sessions = <String, List<Map<String, dynamic>>>{};
      for (final r in sesRows) sessions.putIfAbsent(ss(r['day']), () => []).add(r);

      final today = _today();
      final yesterday = _dayStr(DateTime.now().subtract(const Duration(days: 1)));
      final days = {...notes.keys, ...sessions.keys, today, yesterday}.toList()..sort((a, b) => b.compareTo(a));

      final byMonth = <String, List<String>>{};
      for (final d in days) byMonth.putIfAbsent(_ym(d), () => []).add(d);
      final months = byMonth.keys.toList()..sort();

      for (final d in days) {
        _ctrl[d] ??= TextEditingController(text: notes[d] ?? '');
        _dirty[d] ??= false;
      }

      if (!mounted) return;
      setState(() {
        _months = months;
        _curMonth = _ym(today);
        _daysByMonth = byMonth;
        _sessions = sessions;
        _loaded = true;
        _err = '';
      });
    } catch (e) {
      if (mounted) setState(() { _loaded = true; _err = '$e'; });
    }
  }

  void _onChanged(String day, String v) {
    _dirty[day] = true;
    _deb[day]?.cancel();
    _deb[day] = Timer(const Duration(milliseconds: 700), () => _save(day));
    setState(() {});
  }

  Future<void> _save(String day) async {
    if (!mounted) return;
    setState(() => _saving[day] = true);
    try {
      await Adm.upsert('session_notes?on_conflict=trainee_id,day', {
        'trainee_id': widget.tid,
        'day': day,
        'body': _ctrl[day]?.text.trim() ?? '',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (mounted) setState(() { _dirty[day] = false; _saving[day] = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _saving[day] = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر الحفظ: $e')));
      }
    }
  }

  Future<void> _addDay() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d == null) return;
    final k = _dayStr(d);
    _ctrl[k] ??= TextEditingController();
    _dirty[k] ??= false;
    final m = _ym(k);
    setState(() {
      _daysByMonth.putIfAbsent(m, () => []);
      if (!_daysByMonth[m]!.contains(k)) {
        _daysByMonth[m]!.add(k);
        _daysByMonth[m]!.sort((a, b) => b.compareTo(a));
      }
      if (!_months.contains(m)) {
        _months.add(m);
        _months.sort();
      }
      _curMonth = m;
    });
  }

  Widget _dayCell(String day) {
    final ses = _sessions[day] ?? const [];
    final dirty = _dirty[day] == true, saving = _saving[day] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd), color: const Color(0x0DFFFFFF)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_dayLabel(day), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 13.5))),
          if (saving) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: kAc))
          else if (dirty) const Icon(Icons.circle, size: 8, color: Color(0xFFF59E0B))
          else if ((_ctrl[day]?.text ?? '').isNotEmpty) const Icon(Icons.check_circle, size: 15, color: kAc),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: _ctrl[day],
          minLines: 1,
          maxLines: 6,
          style: const TextStyle(color: Th.cream, fontSize: 13.5),
          decoration: const InputDecoration(
            isDense: true,
            hintText: 'اكتب نوتس اليوم ده… (مثلاً: خلصنا جلسة النهاردة)',
            hintStyle: TextStyle(color: kInk2, fontSize: 12.5),
            border: OutlineInputBorder(borderSide: BorderSide(color: kGbd)),
            enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: kGbd)),
            focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: kAc)),
            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
          onChanged: (v) => _onChanged(day, v),
          onEditingComplete: () => _save(day),
        ),
        if (ses.isNotEmpty) ...[
          const Divider(height: 22, color: kGbd),
          GestureDetector(
            onTap: () => ses.length > 1 ? showDayRecap(context, day, ses) : showSessionRecap(context, ses.first),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.description_outlined, size: 14, color: kInk2),
                const SizedBox(width: 6),
                Text(ses.length > 1 ? 'نسخة من ${ses.length} جلسات منفصلة · اضغط لعرض الكل' : 'نسخة من الجلسة · اضغط لعرض الكل', style: const TextStyle(color: kInk2, fontSize: 11.5, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 6),
              SessionRecap(row: ses.first, compact: true),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _monthTab(String m) {
    final days = _daysByMonth[m] ?? const [];
    if (days.isEmpty) return const Center(child: Hint('مفيش أيام في الشهر ده لسه.'));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [for (final d in days) _dayCell(d)]);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return Scaffold(appBar: AppBar(title: Text('نوتس · ${widget.name}')), body: const Center(child: CircularProgressIndicator(color: Th.ink)));
    if (_err.isNotEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text('نوتس · ${widget.name}')),
        body: Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('تعذّر تحميل النوتس: $_err', style: const TextStyle(color: Th.cream), textAlign: TextAlign.center))),
      );
    }
    final idx = _months.indexOf(_curMonth).clamp(0, _months.isEmpty ? 0 : _months.length - 1);
    return DefaultTabController(
      length: _months.isEmpty ? 1 : _months.length,
      initialIndex: idx,
      child: Scaffold(
        appBar: AppBar(
          title: Text('نوتس · ${widget.name}'),
          actions: [IconButton(onPressed: _addDay, icon: const Icon(Icons.add)), IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
          bottom: _months.isEmpty
              ? null
              : TabBar(isScrollable: true, labelColor: Th.cream, unselectedLabelColor: kInk2, indicatorColor: kAc, tabs: [for (final m in _months) Tab(text: _monthLabel(m))]),
        ),
        body: _months.isEmpty ? const Center(child: Hint('مفيش حاجة لسه.')) : TabBarView(children: [for (final m in _months) _monthTab(m)]),
      ),
    );
  }
}
