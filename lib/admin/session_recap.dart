import 'package:flutter/material.dart';
import '../theme.dart';
import 'ui.dart';

const _metricLabels = {
  'attendance': 'Attendance',
  'attitude': 'Attitude',
  'soft_skills': 'Soft skills',
  'performance': 'Performance',
  'revision': 'Review (المراجعة)',
  'compliance': 'Compliance (الالتزام)',
};

String recapTimeRange(Map<String, dynamic> r) {
  String fmt(dynamic t) {
    final s = '${t ?? ''}';
    if (s.length < 5) return '';
    return s.substring(0, 5);
  }
  final a = fmt(r['start_time']), b = fmt(r['end_time']);
  return (a.isEmpty && b.isEmpty) ? '' : '$a – $b';
}

/// Read-only recap of a recorded session — exactly what was saved, no editing.
/// Shared between the Timeline (tap a day → see it as-is) and Notes (a small
/// copy of the session's recap next to the trainer's own note for that day).
class SessionRecap extends StatelessWidget {
  final Map<String, dynamic> row;
  final bool compact;
  const SessionRecap({super.key, required this.row, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final summary = row['summary'];
    final metrics = (summary is Map ? summary['metrics'] : null) as Map?;
    final cells = (summary is Map ? summary['cells'] : null) as List?;
    final next = summary is Map ? '${summary['next'] ?? ''}' : '';
    final title = '${row['title'] ?? ''}', sub = '${row['sub_title'] ?? ''}';
    final range = recapTimeRange(row);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Text('جلسة #${row['session_number'] ?? ''}', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: compact ? 13.5 : 16)),
        if (range.isNotEmpty) ...[const SizedBox(width: 8), Text(range, style: const TextStyle(color: kInk2, fontSize: 12.5))],
      ]),
      if (title.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(title, style: TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: compact ? 13 : 14.5))),
      if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: const TextStyle(color: kInk2, fontSize: 12.5))),
      if (metrics != null && metrics.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 6, children: [
          for (final e in metrics.entries)
            if ('${e.value}'.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(8)),
                child: Text('${_metricLabels[e.key] ?? e.key}: ${e.value}/10', style: const TextStyle(color: Th.cream, fontSize: 11.5)),
              ),
        ]),
      ],
      if (!compact && cells != null && cells.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('📒 Log الجلسة', style: TextStyle(color: kInk2, fontWeight: FontWeight.w700, fontSize: 12.5)),
        for (final c in cells) Padding(padding: const EdgeInsets.only(top: 3), child: Text('• $c', style: const TextStyle(color: Th.cream, fontSize: 13))),
      ],
      if (!compact && next.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('➡ المرة الجاية: $next', style: const TextStyle(color: Th.cream, fontSize: 13))),
    ]);
  }
}

Future<void> showSessionRecap(BuildContext context, Map<String, dynamic> row) {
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
                Text('${row['day'] ?? ''}', style: const TextStyle(color: kInk2, fontSize: 13)),
                const Spacer(),
                IconButton(onPressed: () => Navigator.of(c).pop(), icon: const Icon(Icons.close, color: kInk2, size: 20)),
              ]),
              SessionRecap(row: row),
            ]),
          ),
        ),
      ),
    ),
  );
}

/// Read-only view of every "separated" session of one day, stacked, divider between
/// each — shared by the Timeline ("جلسات منفصلة" day header) and the Notes page.
Future<void> showDayRecap(BuildContext context, String day, List<Map<String, dynamic>> sessions) {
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
