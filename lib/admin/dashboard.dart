import 'package:flutter/material.dart';
import 'employees.dart';
import 'open_tab.dart';
import 'overall.dart';
import 'waves.dart';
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

  Widget _soon(String t) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.construction_outlined, size: 42, color: Th.line2), const SizedBox(height: 10), Text(t, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16)), const SizedBox(height: 4), const Hint('بيتنقل في الخطوة الجاية.')]));

  @override
  Widget build(BuildContext context) {
    final tabs = ['Open', 'Overall', 'Employees', 'Batches', 'Archive'];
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
          _soon('Archive — جاري البناء (هتتفعّل أرشفة تلقائية أسبوعية بعد ٣٠ يوم)'),
        ]),
      ),
    ]);
  }
}
