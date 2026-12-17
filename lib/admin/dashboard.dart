import 'package:flutter/material.dart';
import 'employees.dart';
import 'open_tab.dart';
import 'overall.dart';
import 'waves.dart';
import 'trainers_tab.dart';
import 'ui.dart';
import '../theme.dart';

/// Dashboard page: Open / Overall / Employees / Batches / Archive, same order as the website.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _tab = 0;
  int _open = 0;

  Widget _soon(String t) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
            const Icon(Icons.construction_outlined, size: 42, color: Th.line2),
            const SizedBox(height: 10),
            Text(t, textAlign: TextAlign.center, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16, height: 1.6)),
            const SizedBox(height: 6),
            const Text('بيتنقل في الخطوة الجاية.', textAlign: TextAlign.center, style: TextStyle(color: kInk2, fontSize: 13)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tabs = ['Open', 'Overall', 'Employees', 'Batches', 'Archive', 'Trainers'];
    return Column(children: [
      SizedBox(
        height: 46,
        child: Directionality(textDirection: TextDirection.ltr, child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: tabs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) => Center(
            child: Pill(tabs[i], _tab == i, () => setState(() => _tab = i),
                badge: i == 0 && _open > 0 ? Container(padding: const EdgeInsets.symmetric(horizontal: 5), constraints: const BoxConstraints(minWidth: 17, minHeight: 17), alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFEF4444), borderRadius: BorderRadius.circular(9)), child: Text('$_open', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))) : null),
          ),
        )),
      ),
      Expanded(
        child: IndexedStack(index: _tab, children: [
          OpenTab(onCount: (n) {
            if (n != _open) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() => _open = n) : null);
          }),
          const OverallTab(),
          const EmployeesTab(),
          const WavesTab(),
          _soon('الأرشيف — جاري البناء\nهتتفعّل أرشفة تلقائية أسبوعية بعد ٣٠ يوم'),
          const TrainersTab(),
        ]),
      ),
    ]);
  }
}
