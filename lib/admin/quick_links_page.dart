import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Links: a personal library of frequently-shared links (the placement page, etc.) —
/// nothing to do with "Open > Links" (that one manages live Space share-links).
/// Pick one or more here and Copy or Share them anywhere (WhatsApp, Instagram, any app),
/// instead of digging for the link every time.
class QuickLinksPage extends StatefulWidget {
  const QuickLinksPage({super.key});
  @override
  State<QuickLinksPage> createState() => _QuickLinksPageState();
}

class _QuickLinksPageState extends State<QuickLinksPage> {
  List<Map<String, dynamic>> _rows = [];
  final Set<int> _sel = {};
  bool _loaded = false;
  String _err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Adm.get('quick_links?select=*&order=pos.asc,created_at.asc');
      if (!mounted) return;
      setState(() {
        _rows = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _loaded = true;
        _err = '';
      });
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    }
  }

  Future<void> _add() async {
    final label = TextEditingController(), url = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('لينك جديد', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: label, autofocus: true, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'الاسم (مثلاً: صفحة البلايسمنت)', hintStyle: TextStyle(color: kInk2))),
          const SizedBox(height: 10),
          TextField(controller: url, keyboardType: TextInputType.url, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(hintText: 'https://…', hintStyle: TextStyle(color: kInk2))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: kAc), onPressed: () => Navigator.pop(c, true), child: const Text('حفظ', style: TextStyle(color: Colors.black))),
        ],
      ),
    );
    if (ok != true || label.text.trim().isEmpty || url.text.trim().isEmpty) return;
    try {
      await Adm.post('quick_links', {'label': label.text.trim(), 'url': url.text.trim(), 'pos': _rows.length});
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _del(int id) async {
    try {
      await Adm.delete('quick_links?id=eq.$id');
      setState(() => _sel.remove(id));
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  String _selText() => _sel
      .map((id) => _rows.firstWhere((x) => x['id'] == id, orElse: () => {}))
      .map((r) => '${ss(r['label'])}\n${ss(r['url'])}')
      .join('\n\n');

  void _copySel() {
    if (_sel.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _selText()));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ ✓')));
  }

  void _shareSel() {
    if (_sel.isEmpty) return;
    SharePlus.instance.share(ShareParams(text: _selText()));
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded && _err.isEmpty) return const Center(child: CircularProgressIndicator(color: kAc));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          const Text('اللينكات', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)),
          const Spacer(),
          if (_sel.isNotEmpty) ...[
            IconButton(onPressed: _copySel, icon: const Icon(Icons.copy, color: kAc), tooltip: 'نسخ المختار'),
            IconButton(onPressed: _shareSel, icon: const Icon(Icons.share, color: kAc), tooltip: 'شير المختار'),
          ],
          IconButton(onPressed: _add, icon: const Icon(Icons.add, color: kAc), tooltip: 'إضافة لينك'),
        ]),
      ),
      if (_err.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(_err, style: const TextStyle(color: Colors.redAccent))),
      Expanded(
        child: _rows.isEmpty
            ? const Center(child: Text('مفيش لينكات لسه. دوس + فوق تضيف واحد.', style: TextStyle(color: kInk2)))
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                itemCount: _rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, i) {
                  final r = _rows[i];
                  final id = r['id'] as int;
                  final on = _sel.contains(id);
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => on ? _sel.remove(id) : _sel.add(id)),
                    onLongPress: () => _del(id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration: BoxDecoration(
                        color: on ? const Color(0x2234D399) : const Color(0xFF141416),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: on ? kAc : kGbd),
                      ),
                      child: Row(children: [
                        Icon(on ? Icons.check_circle : Icons.circle_outlined, color: on ? kAc : kInk2, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(ss(r['label']), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text(ss(r['url']), style: const TextStyle(color: kInk2, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                        IconButton(
                          onPressed: () { Clipboard.setData(ClipboardData(text: ss(r['url']))); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ ✓'))); },
                          icon: const Icon(Icons.copy, size: 18, color: kInk2),
                        ),
                        IconButton(onPressed: () => SharePlus.instance.share(ShareParams(text: ss(r['url']))), icon: const Icon(Icons.share, size: 18, color: kInk2)),
                      ]),
                    ),
                  );
                },
              ),
      ),
      const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text('اضغط ضغطة طويلة على أي لينك عشان تمسحه.', style: TextStyle(color: kInk2, fontSize: 11))),
    ]);
  }
}
