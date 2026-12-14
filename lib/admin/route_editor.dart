import 'package:flutter/material.dart';
import '../theme.dart';
import 'ui.dart';

/// "خط السير": what the trainer wants from the student, with a display style and a live mirror of what the student sees.
class RouteData {
  String style;
  final List<TextEditingController> items;
  RouteData({this.style = 'dots', List<String>? init}) : items = (init ?? ['']).map((e) => TextEditingController(text: e)).toList();
  List<String> get texts => items.map((c) => c.text.trim()).where((t) => t.isNotEmpty).toList();
  Map<String, dynamic>? toJson() => texts.isEmpty ? null : {'style': style, 'items': texts};
  static RouteData from(dynamic j) {
    if (j is Map && j['items'] is List) return RouteData(style: '${j['style'] ?? 'dots'}', init: (j['items'] as List).map((e) => '$e').toList());
    return RouteData();
  }
}

const _styles = {'dots': 'نقط', 'numbers': 'أرقام', 'inline': 'متصلة', 'circles': 'دوائر'};
const _gold = Color(0xFFB07A3C);

class RouteEditor extends StatefulWidget {
  final RouteData data;
  const RouteEditor({super.key, required this.data});
  @override
  State<RouteEditor> createState() => _RouteEditorState();
}

class _RouteEditorState extends State<RouteEditor> {
  RouteData get d => widget.data;

  InputDecoration _dec(String h) => InputDecoration(isDense: true, hintText: h, hintStyle: const TextStyle(color: kInk2), filled: true, fillColor: const Color(0x14FFFFFF), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kGbd)));

  Widget _preview() {
    final t = d.texts;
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

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('خط السير · عايز من الطالب إيه؟', style: TextStyle(color: kInk2, fontSize: 12)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, children: [
        for (final e in _styles.entries)
          ChoiceChip(label: Text(e.value), selected: d.style == e.key, onSelected: (_) => setState(() => d.style = e.key), selectedColor: kAc, labelStyle: TextStyle(color: d.style == e.key ? const Color(0xFF04231A) : Th.cream, fontWeight: FontWeight.w700), backgroundColor: Colors.transparent, side: const BorderSide(color: kGbd)),
      ]),
      for (var k = 0; k < d.items.length; k++)
        Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [
          Expanded(child: TextField(controller: d.items[k], onChanged: (_) => setState(() {}), style: const TextStyle(color: Th.cream), decoration: _dec('مثلا: نتهجأ الكلمات'))),
          IconButton(onPressed: () => setState(() { if (d.items.length > 1) { d.items.removeAt(k); } else { d.items[0].clear(); } }), icon: const Icon(Icons.close, color: kInk2, size: 18)),
        ])),
      TextButton(onPressed: () => setState(() => d.items.add(TextEditingController())), child: const Text('+ ضيف خطوة')),
      const Text('كده هيظهر للطالب 👇', style: TextStyle(color: kInk2, fontSize: 12)),
      const SizedBox(height: 6),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF0E0E0E), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
        child: Directionality(textDirection: TextDirection.rtl, child: Align(alignment: d.style == 'circles' ? Alignment.center : Alignment.centerRight, child: _preview())),
      ),
    ]);
  }
}
