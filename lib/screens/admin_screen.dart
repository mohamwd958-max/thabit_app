import 'package:flutter/material.dart';
import '../api.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_screen.dart';

/// First native admin screen: the student list. More sections (Overall, Open, Timeline...) come next.
class AdminScreen extends StatefulWidget {
  final StaffSession session;
  final Future<void> Function() onLogout;
  const AdminScreen({super.key, required this.session, required this.onLogout});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<Map<String, dynamic>>? _rows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await adminStudents(widget.session.access);
    if (mounted) setState(() => _rows = r);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(children: [
                Expanded(child: Text(t('admin_title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Th.cream))),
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
                const SizedBox(width: 8),
                const LangButton(),
                IconButton(onPressed: widget.onLogout, tooltip: t('logout'), icon: const Icon(Icons.logout, color: Th.muted)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Align(alignment: AlignmentDirectional.centerStart, child: Text('${t('students')}${_rows == null ? '' : ' (${_rows!.length})'}', style: const TextStyle(color: Th.muted, fontWeight: FontWeight.w700))),
            ),
            Expanded(
              child: _rows == null
                  ? const Center(child: CircularProgressIndicator(color: Th.cream))
                  : RefreshIndicator(
                      color: Th.onInk,
                      backgroundColor: Th.cream,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                        itemCount: _rows!.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final r = _rows![i];
                          final st = '${r['status_as_of_today'] ?? ''}';
                          final active = st.toLowerCase() == 'active';
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: Th.pill, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x1AFFFFFF))),
                            child: Row(children: [
                              Container(width: 10, height: 10, decoration: BoxDecoration(color: active ? const Color(0xFF22C55E) : Th.muted, shape: BoxShape.circle)),
                              const SizedBox(width: 12),
                              Expanded(child: Text('${r['trainee'] ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Th.cream))),
                              Text('${r['subscription'] ?? ''}', style: const TextStyle(color: Th.muted, fontWeight: FontWeight.w700)),
                            ]),
                          );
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
