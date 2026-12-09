import 'package:flutter/material.dart';
import '../api.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_screen.dart';

/// Native admin panel (first look): header, quick stats, tabs. Overall / Open / Timeline are placeholders for now;
/// Students is live from the database.
class AdminScreen extends StatefulWidget {
  final StaffSession session;
  final Future<void> Function() onLogout;
  const AdminScreen({super.key, required this.session, required this.onLogout});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<Map<String, dynamic>>? _rows;
  int _tab = 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await adminStudents(widget.session.access);
    if (mounted) setState(() => _rows = r);
  }

  bool _active(Map<String, dynamic> r) => '${r['status_as_of_today'] ?? ''}'.toLowerCase() == 'active';

  Widget _stat(String label, String value, Color c) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Th.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: Th.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: c)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12.5, color: Th.muted, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget _tabBtn(int i, String label) {
    final on = _tab == i;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: on ? Th.cream : Colors.transparent, borderRadius: BorderRadius.circular(14)),
          child: Text(label, textAlign: TextAlign.center, maxLines: 1, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: on ? Th.onInk : Th.muted)),
        ),
      ),
    );
  }

  Widget _soonBody(IconData icon, String label) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 46, color: Th.line2),
        const SizedBox(height: 12),
        Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Th.cream)),
        const SizedBox(height: 6),
        Text(t('soon'), style: const TextStyle(color: Th.muted)),
      ]),
    );
  }

  Widget _students() {
    if (_rows == null) return const Center(child: CircularProgressIndicator(color: Th.cream));
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        itemCount: _rows!.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final r = _rows![i];
          final a = _active(r);
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Th.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: Th.line)),
            child: Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: a ? const Color(0xFF22C55E) : Th.muted, shape: BoxShape.circle)),
              const SizedBox(width: 12),
              Expanded(child: Text('${r['trainee'] ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Th.cream))),
              Text('${r['subscription'] ?? ''}', style: const TextStyle(color: Th.muted, fontWeight: FontWeight.w700)),
            ]),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _rows?.length ?? 0, act = _rows?.where(_active).length ?? 0;
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Row(textDirection: TextDirection.ltr, children: [
                Image.asset('assets/logo_white.png', width: 30, height: 30),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (ctx) => HomeScreen(profile: const {'trainee': 'Admin'}, onLogout: () async => Navigator.of(ctx).pop()),
                  )),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0x33FFFFFF))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.home_outlined, size: 15, color: Th.cream),
                      const SizedBox(width: 4),
                      Text(t('back_home'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Th.cream)),
                    ]),
                  ),
                ),
                const SizedBox(width: 10),
                const LangButton(),
                IconButton(onPressed: widget.onLogout, tooltip: t('logout'), icon: const Icon(Icons.logout, size: 20, color: Th.muted)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: Row(children: [
                Text(t('admin_title'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Th.cream)),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0x2622C55E), borderRadius: BorderRadius.circular(10)),
                  child: Text(t(widget.session.role == 'admin' ? 'role_admin' : 'role_trainer'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF4ADE80))),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(children: [
                _stat(t('stat_total'), _rows == null ? '–' : '$total', Th.cream),
                const SizedBox(width: 12),
                _stat(t('stat_active'), _rows == null ? '–' : '$act', const Color(0xFF4ADE80)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: Th.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: Th.line)),
                child: Row(children: [_tabBtn(0, t('tab_overall')), _tabBtn(1, t('tab_open')), _tabBtn(2, t('tab_timeline')), _tabBtn(3, t('students'))]),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(_tab),
                  child: switch (_tab) {
                    0 => _soonBody(Icons.insights_outlined, t('tab_overall')),
                    1 => _soonBody(Icons.timer_outlined, t('tab_open')),
                    2 => _soonBody(Icons.timeline, t('tab_timeline')),
                    _ => _students(),
                  },
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
