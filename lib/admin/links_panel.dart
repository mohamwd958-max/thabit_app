import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

const _kBoard = 'https://mohamwd958-max.github.io/portal.github.io/board.html?l=';

/// Open > Links: every shared Space link — who is inside, time left, and controls
/// (pause / resume, unlock the pen, extend, remove).
class LinksPanel extends StatefulWidget {
  const LinksPanel({super.key});
  @override
  State<LinksPanel> createState() => _LinksPanelState();
}

class _LinksPanelState extends State<LinksPanel> {
  List<Map<String, dynamic>> _rows = [];
  bool _loaded = false;
  String _err = '';
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.rpc('admin_space_links');
      if (!mounted) return;
      setState(() {
        _rows = (r is List ? r : const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _loaded = true;
        _err = '';
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  Future<void> _do(String token, String action) async {
    try {
      await Adm.rpc('admin_space_link_set', {'p_token': token, 'p_action': action});
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  String _left(Map x) {
    final e = DateTime.tryParse(ss(x['expires_at']));
    if (ss(x['expires_at']).isEmpty) return 'من غير مدة';
    final d = e!.difference(DateTime.now());
    if (d.isNegative) return 'خلص';
    final h = d.inHours, m = d.inMinutes % 60;
    return h >= 24 ? 'باقي ${d.inDays} يوم و${h % 24} س' : 'باقي $h س و$m د';
  }

  @override
  Widget build(BuildContext context) {
    if (_err.isNotEmpty) return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_err, style: const TextStyle(color: kInk2))));
    if (!_loaded) return const Center(child: CircularProgressIndicator(color: kAc));
    if (_rows.isEmpty) return const Center(child: Hint('مفيش links. اعمل واحد من Space ← مساحة متدرب ← زرار الرابط.'));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _rows.length,
      itemBuilder: (_, i) {
        final x = _rows[i];
        final tk = ss(x['token']);
        final live = x['live'] == true, paused = x['paused'] == true, locked = x['locked'] == true;
        final inside = nn(x['inside']).toInt();
        final who = ss(x['trainee']).isEmpty ? 'مساحتي' : ss(x['trainee']);
        final status = paused ? 'موقوف' : (!live ? 'خلص' : 'شغّال');
        final col = live ? const Color(0xFF16A34A) : (paused ? const Color(0xFFF59E0B) : const Color(0xFFDC2626));
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border.all(color: kGbd), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text(who, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 14.5))),
              Text(status, style: TextStyle(color: col, fontWeight: FontWeight.w700, fontSize: 12)),
            ]),
            const SizedBox(height: 6),
            Text('${_left(x)} · جوّه دلوقتي: $inside${locked ? ' · القلم مقفول (3 محاولات غلط)' : ''}', style: const TextStyle(color: kInk2, fontSize: 12.5)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Pill('نسخ الرابط', false, () async {
                await Clipboard.setData(ClipboardData(text: '$_kBoard$tk'));
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ')));
              }),
              Pill(paused ? 'تشغيل' : 'إيقاف', false, () => _do(tk, paused ? 'resume' : 'pause')),
              if (locked) Pill('فتح القلم', false, () => _do(tk, 'unlock')),
              Pill('+24 ساعة', false, () => _do(tk, 'extend')),
              Pill('بدون مدة', false, () => _do(tk, 'nolimit')),
              Pill('إلغاء نهائي', false, () => _do(tk, 'delete')),
            ]),
          ]),
        );
      },
    );
  }
}
