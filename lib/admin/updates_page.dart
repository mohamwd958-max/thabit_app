import 'package:flutter/material.dart';
import '../theme.dart';
import 'obligations.dart';
import 'ui.dart';
import 'waves.dart';

/// Updates: Updates / Tasks / Monthly obligations / Batch (same four tabs as the website).
class UpdatesPage extends StatefulWidget {
  const UpdatesPage({super.key});
  @override
  State<UpdatesPage> createState() => _UpdatesPageState();
}

class _UpdatesPageState extends State<UpdatesPage> {
  int _tab = 2;
  static const _tabs = ['Updates', 'Tasks', 'Monthly obligations', 'Batch'];

  Widget _soon(String t) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.construction_outlined, size: 42, color: Th.line2), const SizedBox(height: 10), Text(t, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)), const SizedBox(height: 4), const Hint('بيتنقل في الخطوة الجاية.')]));

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(
        height: 46,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: _tabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => Center(child: Pill(_tabs[i], _tab == i, () => setState(() => _tab = i))),
          ),
        ),
      ),
      Expanded(
        child: IndexedStack(index: _tab, children: [
          _soon('Updates'),
          _soon('Tasks'),
          const ObligationsTab(),
          const WavesTab(),
        ]),
      ),
    ]);
  }
}
