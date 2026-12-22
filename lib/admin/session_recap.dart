import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'session_review.dart';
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
    final h = int.tryParse(s.substring(0, 2));
    if (h == null) return s.substring(0, 5);
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${s.substring(3, 5)} ${h < 12 ? 'AM' : 'PM'}';
  }
  final a = fmt(r['start_time']), b = fmt(r['end_time']);
  return (a.isEmpty && b.isEmpty) ? '' : '$a – $b';
}

/// Read-only recap of a recorded session — exactly what was saved, no editing.
/// Shared between the Timeline (tap a day → see it as-is) and Notes (a small
/// copy of the session's recap next to the trainer's own note for that day).
class SessionRecap extends StatefulWidget {
  final Map<String, dynamic> row;
  final bool compact;
  /// Pencil button: opens the same page the session was filled in, to edit it.
  final VoidCallback? onEdit;
  const SessionRecap({super.key, required this.row, this.compact = false, this.onEdit});
  @override
  State<SessionRecap> createState() => _SessionRecapState();
}

class _SessionRecapState extends State<SessionRecap> {
  Map<String, dynamic>? _route;

  Map<String, dynamic> get row => widget.row;
  bool get compact => widget.compact;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  /// What we did / what is asked / what comes next: saved by day on the supply row (or its archive copy).
  Future<void> _loadRoute() async {
    final tid = '${row['trainee_id'] ?? ''}', day = '${row['day'] ?? ''}';
    if (tid.isEmpty || day.isEmpty) return;
    try {
      for (final t in ['daily_supply', 'archive']) {
        final r = await Adm.get('$t?select=route&trainee_id=eq.$tid&supply_date=eq.$day&limit=1');
        if (r is List && r.isNotEmpty && r.first['route'] is Map) {
          if (mounted) setState(() => _route = Map<String, dynamic>.from(r.first['route'] as Map));
          return;
        }
      }
    } catch (_) {}
  }

  List<String> _lst(String k) {
    final v = _route?[k];
    return v is List ? [for (final e in v) if ('$e'.trim().isNotEmpty) '$e'.trim()] : [];
  }

  Widget _block(String head, List<String> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(head, style: const TextStyle(color: kInk2, fontWeight: FontWeight.w700, fontSize: 12.5)),
        for (final c in items) Padding(padding: const EdgeInsets.only(top: 3), child: Text('• $c', style: const TextStyle(color: Th.cream, fontSize: 13.5, height: 1.4))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = row['summary'];
    final metrics = (summary is Map ? summary['metrics'] : null) as Map?;
    final cells = (summary is Map ? summary['cells'] : null) as List?;
    final title = '${row['title'] ?? ''}', sub = '${row['sub_title'] ?? ''}';
    final range = recapTimeRange(row);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Text('جلسة #${row['session_number'] ?? ''}', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: compact ? 13.5 : 16)),
        if (range.isNotEmpty) ...[const SizedBox(width: 8), Text(range, style: const TextStyle(color: kInk2, fontSize: 12.5))],
        const Spacer(),
        if (widget.onEdit != null) IconButton(onPressed: widget.onEdit, tooltip: 'تعديل الجلسة', visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, color: kAc, size: 20)),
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
      if (!compact) _block('✅ اللي عملناه', _lst('done')),
      if (!compact) _block('🎯 المطلوب من الطالب', _lst('items')),
      if (!compact) _block('➡ اللي بعد كده', _lst('n_items')),
      if (!compact && cells != null && cells.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text('📒 Log الجلسة', style: TextStyle(color: kInk2, fontWeight: FontWeight.w700, fontSize: 12.5)),
        for (final c in cells) Padding(padding: const EdgeInsets.only(top: 3), child: Text('• $c', style: const TextStyle(color: Th.cream, fontSize: 13))),
      ],
    ]);
  }
}

void _editSession(BuildContext context, Map<String, dynamic> row, String name, VoidCallback? after) async {
  Navigator.of(context).pop();
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionReviewPage(id: '${row['id']}', name: name)));
  after?.call();
}

Future<void> showSessionRecap(BuildContext context, Map<String, dynamic> row, {String name = '', VoidCallback? onChanged}) {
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
              SessionRecap(row: row, onEdit: name.isEmpty ? null : () => _editSession(c, row, name, onChanged)),
            ]),
          ),
        ),
      ),
    ),
  );
}

/// Read-only view of every "separated" session of one day, stacked, divider between
/// each — shared by the Timeline ("جلسات منفصلة" day header) and the Notes page.
Future<void> showDayRecap(BuildContext context, String day, List<Map<String, dynamic>> sessions, {String name = '', VoidCallback? onChanged}) {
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
                SessionRecap(row: sessions[i], onEdit: name.isEmpty ? null : () => _editSession(c, sessions[i], name, onChanged)),
              ],
            ]),
          ),
        ),
      ),
    ),
  );
}
