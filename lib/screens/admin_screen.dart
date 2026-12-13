import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../api.dart';
import '../strings.dart';
import '../theme.dart';
import '../admin/ui.dart';
import '../widgets.dart';
import '../admin/dashboard.dart';
import '../admin/updates_page.dart';
import '../admin/messenger.dart';
import '../admin/notes_page.dart';
import '../admin/chat.dart';
import '../admin/island.dart';
import '../admin/adm.dart';
import '../admin/schedule.dart';
import '../admin/session_review.dart';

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
    _poll = Timer.periodic(const Duration(seconds: 8), (_) => _checkMsgs());
    _checkMsgs();
    _sessPoll = Timer.periodic(const Duration(seconds: 60), (_) => _checkSessions());
    Future.delayed(const Duration(seconds: 6), _checkSessions);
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

  static const _bar = <(String, String, IconData)>[
    ('dash', 'Dashboard', Icons.grid_view_outlined),
    ('msg', 'Messenger', Icons.chat_bubble_outline),
    ('ann', 'Updates', Icons.notifications_none),
    ('g:bk', 'Buckets', Icons.inventory_2_outlined),
    ('voi', 'Upload voices', Icons.file_upload_outlined),
    ('rep', 'Inbound', Icons.outlined_flag),
    ('tt', 'Timeline', Icons.calendar_today_outlined),
    ('arc', 'Archive', Icons.star_border),
    ('space', 'Space', Icons.window_outlined),
    ('dlog', 'Dev log', Icons.outlined_flag),
    ('ai', 'Assistant', Icons.smart_toy_outlined),
    ('notes', 'Notes', Icons.sticky_note_2_outlined),
  ];
  static const _bucketItems = <(String, String)>[
    ('path:cur', 'المسار والمنهج'),
    ('path:words', 'مستودع الكلمات'),
    ('sup', 'Support resources'),
    ('prot', 'Protocols'),
    ('phr', 'Phrases bucket'),
  ];
  String _page = 'dash';
  final ValueNotifier<IslandMsg?> _island = ValueNotifier(null);
  Timer? _poll, _sessPoll;
  final Set<String> _asked = {};
  int _lastMsg = -1;

  /// New student messages while the app is open: shown inside the app (no system notification).
  Future<void> _checkMsgs() async {
    try {
      final d = await Adm.get('trainee_messages?select=id,trainee,kind,body&sender=eq.trainee&order=id.desc&limit=5') as List;
      if (d.isEmpty) return;
      final top = (d.first['id'] as num).toInt();
      if (_lastMsg < 0) {
        _lastMsg = top;
        return;
      }
      final fresh = d.where((e) => (e['id'] as num) > _lastMsg).toList();
      _lastMsg = top;
      if (fresh.isEmpty || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final m = Map<String, dynamic>.from(fresh.first as Map);
      final n = fresh.length;
      _island.value = IslandMsg(ss(m['trainee']), n > 1 ? '$n رسايل جديدة' : prevOf(m), () => _openChat(ss(m['trainee'])));
    } catch (_) {}
  }

  /// Session time arrived and nothing is running: ask (never punch in by itself).
  Future<void> _checkSessions() async {
    try {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final now = DateTime.now(), today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}', nowMin = now.hour * 60 + now.minute;
      final st = (await Adm.get('basic_info?select=id,trainee,status_as_of_today,days_a_week,session_time,session_tz&limit=1000') as List).where((x) => RegExp(r'^active', caseSensitive: false).hasMatch(ss((x as Map)['status_as_of_today']).trim()) && ss(x['trainee']).toLowerCase().trim() != 'thabit mock');
      final live = {for (final x in await Adm.get('session_live?day=eq.$today&status=in.(running,pending,done)&select=trainee_id') as List) ss((x as Map)['trainee_id'])};
      final sup = {for (final x in await Adm.get('daily_supply?supply_date=eq.$today&select=trainee_id') as List) ss((x as Map)['trainee_id'])};
      final skip = {for (final x in await Adm.get('asst_skips?to_day=gte.$today&from_day=lte.$today&select=trainee_id') as List) ss((x as Map)['trainee_id'])};
      for (final s in st) {
        final id = ss(s['id']), t = Sched.minutes(s['session_time'], s['session_tz']);
        if (t == null || !Sched.isToday(s) || nowMin < t || nowMin > t + 45 || live.contains(id) || sup.contains(id) || skip.contains(id) || _asked.contains('$today|$id')) continue;
        _asked.add('$today|$id');
        _island.value = IslandMsg('وقت جلسة ${ss(s['trainee'])}', 'اضغط عشان Punch in', () async {
          if (!mounted) return;
          final ok = await showDialog<bool>(
            context: context,
            builder: (d) => AlertDialog(
              backgroundColor: const Color(0xFF17171A),
              title: Text('Punch in لـ ${ss(s['trainee'])}؟', style: const TextStyle(color: Th.cream, fontSize: 16)),
              actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('مش دلوقتي')), FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('يالّا بينا'))],
            ),
          );
          if (ok == true) {
            try { await SessionOps.punchIn(id); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
          }
        });
        break;
      }
    } catch (_) {}
  }

  Future<void> _openChat(String name) async {
    String? id;
    try {
      final r = await Adm.get('basic_info?select=id&trainee=eq.${Uri.encodeComponent(name)}&limit=1') as List;
      if (r.isNotEmpty) id = '${r.first['id']}';
    } catch (_) {}
    if (!mounted) return;
    setState(() => _page = 'msg');
    Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(name: name, id: id, count: 8)));
  }
  bool _isBucket(String id) => _bucketItems.any((e) => e.$1 == id);
  bool _sub = false;

  static const _ac = Color(0xFF34D399), _pn = Color(0xF01A1A1E), _gbd = Color(0x24FFFFFF), _gbg = Color(0x14FFFFFF), _ink2 = Color(0xB3ECE8DF);

  Widget _barItem(String id, String label, IconData ic, {bool out = false}) {
    final on = !out && (_page == id || (id == 'g:bk' && _page.startsWith('path') || id == 'g:bk' && ['sup', 'prot', 'phr'].contains(_page)));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (out) {
          widget.onLogout();
        } else if (id == 'g:bk') {
          setState(() {
            if (!_isBucket(_page)) _page = 'path:cur';
            _sub = false;
          });
        } else {
          setState(() {
            _page = id;
            _sub = false;
          });
        }
      },
      child: Container(
        constraints: const BoxConstraints(minWidth: 70),
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: on || (id == 'g:bk' && _sub) ? _gbg : Colors.transparent, borderRadius: BorderRadius.circular(14)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ic, size: 21, color: on || (id == 'g:bk' && _sub) ? _ac : (out ? _ink2 : Th.cream)),
          const SizedBox(height: 4),
          Text(label, maxLines: 1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: on || (id == 'g:bk' && _sub) ? _ac : (out ? _ink2 : Th.cream))),
        ]),
      ),
    );
  }

  Widget _bottomBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(color: _pn, border: Border(top: BorderSide(color: _gbd))),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final e in _bar) _barItem(e.$1, e.$2, e.$3),
            _barItem('__out', 'Sign out', Icons.logout, out: true),
          ]),
        ),
      ),
    );
  }

  Widget _subPanel() {
    return Positioned(
      left: 12,
      bottom: 76 + MediaQuery.of(context).padding.bottom,
      width: min(320, MediaQuery.of(context).size.width - 24),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: _pn, borderRadius: BorderRadius.circular(22), border: Border.all(color: _gbd), boxShadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 40, offset: Offset(0, 14))]),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 6), child: Align(alignment: Alignment.centerLeft, child: Text('Buckets', style: TextStyle(fontSize: 11, color: _ink2, fontWeight: FontWeight.w700)))),
          for (final it in _bucketItems)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                _page = it.$1;
                _sub = false;
              }),
              child: Container(height: 44, alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 14), child: Text(it.$2, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _page == it.$1 ? _ac : Th.cream))),
            ),
        ]),
      ),
    );
  }

  String _title(String id) {
    for (final e in _bar) {
      if (e.$1 == id) return e.$2;
    }
    for (final e in _bucketItems) {
      if (e.$1 == id) return e.$2;
    }
    return id;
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
  void dispose() {
    _poll?.cancel();
    _sessPoll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _rows?.length ?? 0, act = _rows?.where(_active).length ?? 0;
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          bottom: false,
          child: Stack(children: [
            Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Row(textDirection: TextDirection.ltr, children: [
                Image.asset('assets/logo_white.png', width: 30, height: 30),
                const Spacer(),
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
            const SizedBox(height: 10),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey(_isBucket(_page) ? 'bk' : _page),
                  child: _page == 'dash'
                      ? const DashboardPage()
                      : _page == 'notes'
                          ? const NotesPage()
                      : _page == 'msg'
                          ? const MessengerPage()
                      : _page == 'ann'
                          ? const UpdatesPage()
                      : _isBucket(_page)
                          ? Column(children: [
                              SizedBox(
                                height: 46,
                                child: Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.symmetric(horizontal: 18),
                                    itemCount: _bucketItems.length,
                                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                                    itemBuilder: (_, i) => Center(child: Pill(_bucketItems[i].$2, _page == _bucketItems[i].$1, () => setState(() => _page = _bucketItems[i].$1))),
                                  ),
                                ),
                              ),
                              Expanded(child: _soonBody(Icons.construction_outlined, _title(_page))),
                            ])
                          : _soonBody(Icons.construction_outlined, _title(_page)),
                ),
              ),
            ),
            _bottomBar(),
            ]),
            InAppIsland(msg: _island),
          ]),
        ),
      ),
    );
  }
}
