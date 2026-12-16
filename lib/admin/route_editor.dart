import 'package:flutter/material.dart';
import '../theme.dart';
import 'ui.dart';

/// "خط السير": what the trainer wants from the student, with a display style and a live mirror of what the student sees.
class RouteData {
  String style;
  final List<TextEditingController> items, done, nxt;
  RouteData({this.style = 'dots', List<String>? init, List<String>? did, List<String>? next})
      : nxt = (next == null || next.isEmpty ? [''] : next).map((e) => TextEditingController(text: e)).toList(),
        items = (init == null || init.isEmpty ? [''] : init).map((e) => TextEditingController(text: e)).toList(),
        done = (did == null || did.isEmpty ? [''] : did).map((e) => TextEditingController(text: e)).toList();
  static List<String> _t(List<TextEditingController> l) => l.map((c) => c.text.trim()).where((t) => t.isNotEmpty).toList();
  List<String> get texts => _t(items);
  List<String> get doneTexts => _t(done);
  List<String> get nextTexts => _t(nxt);
  Map<String, dynamic>? toJson() => texts.isEmpty && doneTexts.isEmpty && nextTexts.isEmpty ? null : {'style': style, 'items': texts, 'done': doneTexts, 'n_items': nextTexts};
  static RouteData from(dynamic j) {
    List<String> l(dynamic v) => v is List ? v.map((e) => '$e').toList() : [];
    if (j is Map) return RouteData(style: '${j['style'] ?? 'dots'}', init: l(j['items']), did: l(j['done']), next: l(j['n_items']));
    return RouteData();
  }
}

const _styles = {'dots': 'نقط', 'numbers': 'أرقام', 'inline': 'متصلة', 'circles': 'دوائر'};
const _gold = Color(0xFFB07A3C);

class RouteEditor extends StatefulWidget {
  final RouteData data;
  final bool compact;
  final String doneLabel, itemsLabel, nextLabel;
  const RouteEditor({super.key, required this.data, this.compact = false, this.doneLabel = '✅ What we did · اللي عملناه', this.itemsLabel = '🎯 Asked of the student · المطلوب', this.nextLabel = '➡ What\'s next · بعد كده'});
  @override
  State<RouteEditor> createState() => _RouteEditorState();
}

class _RouteEditorState extends State<RouteEditor> {
  RouteData get d => widget.data;

  InputDecoration _dec(String h) => InputDecoration(isDense: true, hintText: h, hintStyle: const TextStyle(color: kInk2), filled: true, fillColor: const Color(0x14FFFFFF), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)));

  Widget _preview(List<String> t) {
    if (t.isEmpty) return const Text('اكتب حاجة فوق وهتظهر هنا', style: TextStyle(color: kInk2, fontSize: 12));
    const tx = TextStyle(color: Colors.white, fontSize: 13);
    switch (d.style) {
      case 'numbers':
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (var i = 0; i < t.length; i++) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('${i + 1}  ${t[i]}', style: tx))]);
      case 'inline':
        return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 6, children: [
          for (var i = 0; i < t.length; i++) ...[
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: _gold)), child: Text(t[i], style: tx)),
            if (i < t.length - 1) const Text('←', style: TextStyle(color: _gold)),
          ]
        ]);
      case 'circles':
        return Column(children: [
          for (var i = 0; i < t.length; i++) ...[
            Container(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: _gold, width: 1.5)), child: Text(t[i], style: tx)),
            if (i < t.length - 1) Container(width: 2, height: 12, color: _gold),
          ]
        ]);
      default:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final s in t) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Container(width: 6, height: 6, decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle)), const SizedBox(width: 8), Flexible(child: Text(s, style: tx))]))]);
    }
  }

  Widget _list(String title, List<TextEditingController> l, String hint, [Color col = Th.cream]) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 10),
        Text(title, style: TextStyle(color: col, fontSize: 13, fontWeight: FontWeight.w800)),
        for (var k = 0; k < l.length; k++)
          Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
            Expanded(child: TextField(controller: l[k], onChanged: (_) => setState(() {}), style: const TextStyle(color: Th.cream), decoration: _dec(hint))),
            IconButton(onPressed: () => setState(() { if (l.length > 1) { l.removeAt(k); } else { l[0].clear(); } }), icon: const Icon(Icons.close, color: kInk2, size: 18)),
          ])),
        TextButton(onPressed: () => setState(() => l.add(TextEditingController())), child: const Text('+ ضيف خطوة')),
      ]);

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (!widget.compact) ...[const Text('خط السير · اللي عملناه واللي مطلوب (بيفضل متسجّل)', style: TextStyle(color: kInk2, fontSize: 12)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        for (final e in _styles.entries)
          ChoiceChip(label: Text(e.value), selected: d.style == e.key, onSelected: (_) => setState(() => d.style = e.key), selectedColor: kAc, labelStyle: TextStyle(color: d.style == e.key ? const Color(0xFF04231A) : Th.cream, fontWeight: FontWeight.w700), backgroundColor: Colors.transparent, side: const BorderSide(color: kGbd)),
      ])],
      _list(widget.doneLabel, d.done, 'مثلا: راجعنا الأفعال', const Color(0xFF34D399)),
      _list(widget.itemsLabel, d.items, 'مثلا: نتهجأ الكلمات', const Color(0xFFF87171)),
      _list(widget.nextLabel, d.nxt, 'مثلا: الجلسة الجاية نبدأ بالنبرة', const Color(0xFFFB923C)),
      if (!widget.compact) ...[const Text('كده هيظهر للطالب 👇', style: TextStyle(color: kInk2, fontSize: 12)),
      const SizedBox(height: 6),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF0E0E0E), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
        child: Directionality(textDirection: TextDirection.rtl, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (d.doneTexts.isNotEmpty) ...[const Text('اللي عملناه', style: TextStyle(color: kInk2, fontSize: 11)), const SizedBox(height: 4), _preview(d.doneTexts), const SizedBox(height: 10)],
          if (d.texts.isNotEmpty) ...[const Text('المطلوب منك', style: TextStyle(color: kInk2, fontSize: 11)), const SizedBox(height: 4), _preview(d.texts)],
          if (d.nextTexts.isNotEmpty) ...[const SizedBox(height: 10), const Text('بعد كده', style: TextStyle(color: kInk2, fontSize: 11)), const SizedBox(height: 4), _preview(d.nextTexts)],
          if (d.doneTexts.isEmpty && d.texts.isEmpty && d.nextTexts.isEmpty) _preview(const []),
        ])),
      )],
    ]);
  }
}
