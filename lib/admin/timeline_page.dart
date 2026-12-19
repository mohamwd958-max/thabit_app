import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'add_session.dart';
import 'session_recap.dart';
import 'ui.dart';

/// Per-trainee Timeline: every session ever recorded (session_live), newest first,
/// with a button to add one by hand (any day, not just today) — goes straight into
/// the same AddSessionPage → SessionReviewPage flow "أضيف جلسة" already uses.
class TimelinePage extends StatefulWidget {
  final String tid, name;
  const TimelinePage({super.key, required this.tid, required this.name});
  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  List<Map<String, dynamic>> _rows = [];
  bool _loaded = false;
  String _err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.all('session_live?select=id,day,session_number,title,sub_title,status,start_time,end_time,summary&trainee_id=eq.${widget.tid}&order=day.desc,session_number.desc&limit=500');
      if (!mounted) return;
      setState(() {
        _rows = r;
        _loaded = true;
        _err = '';
      });
    } catch (e) {
      if (mounted) setState(() { _loaded = true; _err = '$e'; });
    }
  }

  Future<void> _add() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AddSessionPage(tid: widget.tid, name: widget.name)));
    _load();
  }

  // Read-only — exactly what was recorded, no editing here (editing the Log stays
  // in "سجل الجلسات"). Tap one session to see it alone, or the day's header to see
  // every separated session of that day one after another.
  Future<void> _open(Map<String, dynamic> r) => showSessionRecap(context, r);

  Future<void> _openDay(String day, List<Map<String, dynamic>> sessions) {
    return showDialog(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: const Color(0xFF141416),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(child: Text(day, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16))),
                  IconButton(onPressed: () => Navigator.of(c).pop(), icon: const Icon(Icons.close, color: kInk2, size: 20)),
                ]),
                for (var i = 0; i < sessions.length; i++) ...[
                  if (i > 0) const Divider(height: 22, color: kGbd),
                  SessionRecap(row: sessions[i]),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Color _statusColor(String s) => switch (s) {
        'done' => kAc,
        'pending' => const Color(0xFFF59E0B),
        'missed' => const Color(0xFFEF4444),
        _ => kGbd,
      };

  String _statusLabel(String s) => switch (s) {
        'done' => 'خلصت',
        'pending' => 'لسه',
        'missed' => 'فاتت',
        _ => s,
      };

  @override
  Widget build(BuildContext context) {
    // group by day so sessions on the same day sit under one date header
    final byDay = <String, List<Map<String, dynamic>>>{};
    for (final r in _rows) {
      byDay.putIfAbsent('${r['day']}', () => []).add(r);
    }
    final days = byDay.keys.toList();
    return Scaffold(
      appBar: AppBar(
        title: Text('Timeline · ${widget.name}'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('أضيف جلسة يدوي')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator(color: Th.ink))
          : _err.isNotEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('تعذّر تحميل الـ Timeline: $_err', style: const TextStyle(color: Th.cream), textAlign: TextAlign.center)))
              : _rows.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('مفيش جلسات متسجّلة لسه.', style: TextStyle(color: kInk2)),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('أضيف أول جلسة')),
                      ]),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                      itemCount: days.length,
                      itemBuilder: (context, i) {
                        final day = days[i];
                        final sessions = byDay[day]!;
                        return GestureDetector(
                          onTap: sessions.length > 1 ? () => _openDay(day, sessions) : null,
                          child: ACard(title: sessions.length > 1 ? '$day (${sessions.length} جلسات منفصلة)' : day, children: [
                          for (final r in sessions)
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _open(r),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Row(children: [
                                  Container(width: 9, height: 9, margin: const EdgeInsets.only(left: 10), decoration: BoxDecoration(color: _statusColor('${r['status']}'), shape: BoxShape.circle)),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text('جلسة #${r['session_number'] ?? ''}${('${r['title'] ?? ''}'.isNotEmpty) ? ' · ${r['title']}' : ''}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 14.5)),
                                      if ('${r['sub_title'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('${r['sub_title']}', style: const TextStyle(color: kInk2, fontSize: 12.5), maxLines: 2, overflow: TextOverflow.ellipsis)),
                                    ]),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(99)),
                                    child: Text(_statusLabel('${r['status']}'), style: const TextStyle(color: kInk2, fontSize: 11)),
                                  ),
                                  const Icon(Icons.chevron_left, color: kInk2, size: 18),
                                ]),
                              ),
                            ),
                        ]));
                      },
                    ),
    );
  }
}
