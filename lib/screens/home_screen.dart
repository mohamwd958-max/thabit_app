import 'package:flutter/material.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';

class _Item {
  final String key;
  final IconData icon;
  const _Item(this.key, this.icon);
}

const _train = [
  _Item('compass', Icons.explore_outlined),
  _Item('dash', Icons.monitor_heart_outlined),
  _Item('ydict', Icons.menu_book_outlined),
  _Item('res', Icons.folder_open_outlined),
  _Item('dict', Icons.spellcheck),
  _Item('mirror', Icons.record_voice_over_outlined),
  _Item('space', Icons.edit_note),
  _Item('library', Icons.video_library_outlined),
  _Item('passist', Icons.mic_none),
];
const _gen = [_Item('translate', Icons.translate)];

/// Screen 2: Home. Same sections and buttons as the website's sidebar.
class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> profile;
  final Future<void> Function() onLogout;
  const HomeScreen({super.key, required this.profile, required this.onLogout});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _q = '';

  String get _name {
    for (final k in ['name', 'trainee', 'full_name', 'username']) {
      final v = widget.profile[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return '';
  }

  List<_Item> _filter(List<_Item> l) =>
      _q.isEmpty ? l : l.where((i) => t('i_${i.key}').toLowerCase().contains(_q.toLowerCase())).toList();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) {
        final a = _filter(_train), b = _filter(_gen);
        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      _name.isEmpty ? t('hello') : '${t('hello')} $_name',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const LangButton(),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: t('logout'),
                    onPressed: widget.onLogout,
                    icon: const Icon(Icons.logout, color: Th.muted),
                  ),
                ]),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (v) => setState(() => _q = v.trim()),
                  decoration: InputDecoration(
                    hintText: t('search'),
                    hintStyle: const TextStyle(color: Th.muted),
                    prefixIcon: const Icon(Icons.search, color: Th.muted),
                  ),
                ),
                const SizedBox(height: 22),
                if (a.isEmpty && b.isEmpty)
                  Padding(padding: const EdgeInsets.only(top: 30), child: Center(child: Text(t('none'), style: const TextStyle(color: Th.muted)))),
                if (a.isNotEmpty) _Section(title: t('sec_train'), items: a),
                if (b.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _Section(title: t('sec_gen'), items: b),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<_Item> items;
  const _Section({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(title, style: const TextStyle(color: Th.muted, fontWeight: FontWeight.w700, fontSize: 13)),
      ),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: Th.gap,
        crossAxisSpacing: Th.gap,
        childAspectRatio: 0.95,
        children: [for (final i in items) _Tile(item: i)],
      ),
    ]);
  }
}

class _Tile extends StatelessWidget {
  final _Item item;
  const _Tile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Th.card,
      borderRadius: BorderRadius.circular(Th.rCard),
      child: InkWell(
        borderRadius: BorderRadius.circular(Th.rCard),
        onTap: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('soon')))),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(Th.rCard), border: Border.all(color: Th.line)),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(item.icon, size: 28, color: Th.ink),
            const SizedBox(height: 8),
            Text(t('i_${item.key}'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}
