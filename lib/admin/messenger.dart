import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'chat.dart';
import 'status.dart';
import 'account_sheet.dart';
import 'groups_page.dart';
import 'assistant_chat.dart';
import 'ui.dart';

/// Messenger: every student conversation (trainee_messages). Loads the whole history, page by page, and checks the count.
class MessengerPage extends StatefulWidget {
  const MessengerPage({super.key});
  @override
  State<MessengerPage> createState() => _MessengerPageState();
}

class _MessengerPageState extends State<MessengerPage> {
  List<Map<String, dynamic>>? _all;
  List<Map<String, dynamic>> _students = [];
  int _server = -1;
  String _err = '', _q = '';
  Timer? _tm;
  Map<String, Map<String, dynamic>> _prof = {};
  Set<String> _arch = {};
  List<Map<String, dynamic>> _st = [];
  bool _showArch = false;
  Map<String, dynamic>? _asLast;

  @override
  void initState() {
    super.initState();
    _load();
    _loadAsst();
    _tm = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _tm?.cancel();
    super.dispose();
  }

  List<Map<String, dynamic>> _reacts = [];

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.all('trainee_messages?select=*&order=id.asc'),
        Adm.count('trainee_messages?select=id'),
        Adm.get('basic_info?select=id,trainee,status_as_of_today,most_recent_picture_url&limit=2000'),
        Adm.get('msg_profiles?select=*&limit=2000').catchError((_) => []),
        Adm.get('msg_conv_meta?select=*&archived=eq.true&limit=2000').catchError((_) => []),
        Adm.get('msg_status?select=*&expires_at=gt.${Uri.encodeComponent(DateTime.now().toUtc().toIso8601String())}&order=created_at.asc&limit=500').catchError((_) => []),
        Adm.get('trainee_msg_marks?select=trainee_id,message_id,side,emoji,created_at&kind=eq.react&order=created_at.desc&limit=400').catchError((_) => []),
      ]);
      if (!mounted) return;
      setState(() {
        _all = r[0] as List<Map<String, dynamic>>;
        _server = r[1] as int;
        _students = (r[2] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _prof = {for (final x in (r[3] as List)) ss(x['trainee']): Map<String, dynamic>.from(x as Map)};
        for (final st in _students) {
          final pic = ss(st['most_recent_picture_url']);
          final n = ss(st['trainee']);
          if (pic.isEmpty || n.isEmpty) continue;
          final p = _prof.putIfAbsent(n, () => <String, dynamic>{'trainee': n});
          if (ss(p['avatar_path']).isEmpty) p['avatar_path'] = pic;
        }
        _arch = {for (final x in (r[4] as List)) ss(x['trainee'])};
        _st = (r[5] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _reacts = (r[6] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _err = '';
      });
    } catch (e) {
      if (mounted && _all == null) setState(() => _err = '$e');
    }
  }

  Future<void> _loadAsst() async {
    try {
      await Asst.ensureMonthly();
      final r = await Adm.get('asst_msgs?order=id.desc&limit=1') as List;
      if (mounted) setState(() => _asLast = r.isEmpty ? null : Map<String, dynamic>.from(r.first as Map));
    } catch (_) {}
  }

  Widget _asstRow() {
    final l = _asLast, pending = l != null && ss(l['role']) == 'asst' && (l['options'] as List?)?.isNotEmpty == true;
    return GestureDetector(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const AsstPage()));
        _loadAsst();
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: const Color(0x1434D399), borderRadius: BorderRadius.circular(16), border: Border.all(color: kAc.withOpacity(.5))),
        child: Row(children: [
          const CircleAvatar(radius: 22, backgroundColor: Color(0x3334D399), child: Icon(Icons.auto_awesome, color: kAc)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Assistant', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
            Text(l == null ? 'مراجعة المدفوعات وتفاصيل الطلبة' : ss(l['body']).replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12.5)),
          ])),
          if (pending) Container(width: 10, height: 10, decoration: const BoxDecoration(color: kAc, shape: BoxShape.circle)),
        ]),
      ),
    );
  }

  Future<void> _addStatus() async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const StatusComposer()));
    if (ok == true) _load();
  }

  Future<void> _openStatus(String author) async {
    final it = _st.where((x) => ss(x['author']) == author).toList();
    if (it.isEmpty) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => StatusViewer(author: author, items: it, mine: author == kAdminAuthor)));
    _load();
  }

  Future<void> _convMenu(String n, String? id) async {
    final arch = _arch.contains(n), av = ss(_prof[n]?['avatar_path']);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xF01A1A1E),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(14), child: Text(n, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 16))),
          if (av.isNotEmpty) ListTile(leading: const Icon(Icons.account_circle_outlined, color: Th.cream), title: const Text('عرض الصورة', style: TextStyle(color: Th.cream)), onTap: () { Navigator.pop(c); showDialog<void>(context: context, builder: (_) => Dialog(backgroundColor: Colors.black, insetPadding: EdgeInsets.zero, child: InteractiveViewer(child: Image.network(publicUrl(av))))); }),
          if (ss(_prof[n]?['bio']).isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 8), child: Text(ss(_prof[n]!['bio']), style: const TextStyle(color: kInk2, fontSize: 13))),
          ListTile(
            leading: Icon(arch ? Icons.unarchive_outlined : Icons.archive_outlined, color: Th.cream),
            title: Text(arch ? 'إلغاء الأرشفة' : 'أرشفة المحادثة', style: const TextStyle(color: Th.cream)),
            onTap: () async {
              Navigator.pop(c);
              try {
                await Adm.upsert('msg_conv_meta', {'trainee': n, 'archived': !arch, 'updated_at': DateTime.now().toUtc().toIso8601String()});
                await _load();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
              }
            },
          ),
          ListTile(leading: const Icon(Icons.groups_outlined, color: kInk2), title: const Text('ضمّه في جروب (قريبًا)', style: TextStyle(color: kInk2)), onTap: () => Navigator.pop(c)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_err.isNotEmpty) return Center(child: Text('❌ $_err', style: const TextStyle(color: Th.cream)));
    if (_all == null) return const Center(child: CircularProgressIndicator(color: kAc));
    final by = <String, List<Map<String, dynamic>>>{};
    for (final m in _all!) {
      (by[ss(m['trainee'])] ??= []).add(m);
    }
    final ids = {for (final s in _students) ss(s['trainee']): '${s['id']}'};
    final names = <String>{...by.keys, ..._students.where((s) => ss(s['status_as_of_today']).toLowerCase().startsWith('active')).map((s) => ss(s['trainee']))}..removeWhere((n) => n.isEmpty);
    int un(String n) => (by[n] ?? []).where((m) => m['sender'] == 'trainee' && m['read_at'] == null).length;
    /// WhatsApp style: when the newest thing in the chat is a reaction, the list says who reacted to what.
    String? reactLine(String n, List<Map<String, dynamic>> ms, String? id) {
      if (id == null) return null;
      final rs = _reacts.where((x) => ss(x['trainee_id']) == id).toList();
      if (rs.isEmpty) return null;
      final r = rs.first;
      if (ss(r['created_at']).compareTo(ss(ms.last['created_at'])) <= 0) return null;
      final m = ms.where((x) => '${x['id']}' == ss(r['message_id'])).toList();
      final t = m.isEmpty ? '' : prevOf(m.first);
      final who = ss(r['side']) == 'trainer' ? 'أنت' : n;
      return '$who تفاعل ${ss(r['emoji'])} على «${t.length > 28 ? '${t.substring(0, 28)}…' : t}»';
    }
    String last(String n) => (by[n] ?? []).isEmpty ? '' : ss(by[n]!.last['created_at']);
    final archivedCount = names.where(_arch.contains).length;
    final list = names.where((n) => _showArch == _arch.contains(n)).where((n) => _q.isEmpty || n.toLowerCase().contains(_q.toLowerCase()) || ss(_prof[n]?['nickname']).toLowerCase().contains(_q.toLowerCase())).toList()
      ..sort((a, b) {
        final y = last(b).compareTo(last(a));
        return y != 0 ? y : a.compareTo(b);
      });
    final ok = _server < 0 || _server == _all!.length;
    return RefreshIndicator(
      color: Th.onInk,
      backgroundColor: Th.cream,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 30), children: [
        TextField(onChanged: (v) => setState(() => _q = v), style: const TextStyle(color: Th.cream), decoration: InputDecoration(hintText: 'Search for a trainee…', hintStyle: const TextStyle(color: kInk2), prefixIcon: const Icon(Icons.search, color: kInk2), isDense: true, filled: true, fillColor: const Color(0x0DFFFFFF), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kGbd)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kGbd)))),
        Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('${_all!.length} رسالة · ${by.length} محادثة${ok ? ' · كله اتحمّل ✓' : ' · ⚠ السيرفر فيه $_server'}', style: TextStyle(color: ok ? kInk2 : const Color(0xFFF87171), fontSize: 12))),
        if (!_showArch) _asstRow(),
        if (!_showArch) ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const CircleAvatar(radius: 22, backgroundColor: Color(0x1FFFFFFF), child: Icon(Icons.groups_outlined, color: Th.cream)),
          title: const Text('المجموعات', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
          subtitle: const Text('اعمل مجموعة وأضف ناس وتحكم في مين يرد', style: TextStyle(color: kInk2, fontSize: 12)),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupsPage())),
        ),
        if (!_showArch) ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Avatar(ss(_prof[kAdminProfile]?['nickname']).isEmpty ? 'أنا' : ss(_prof[kAdminProfile]?['nickname']), path: ss(_prof[kAdminProfile]?['avatar_path']), r: 22),
          title: Text(ss(_prof[kAdminProfile]?['nickname']).isEmpty ? 'حسابك' : ss(_prof[kAdminProfile]?['nickname']), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
          subtitle: const Text('حسابك · الاسم والصورة والوصف', style: TextStyle(color: kInk2, fontSize: 12)),
          onTap: () => showAccountSheet(context, _prof[kAdminProfile] ?? <String, dynamic>{}, _load),
        ),
        if (!_showArch) StatusStrip(items: _st, profiles: _prof, onAdd: _addStatus, onOpen: _openStatus),
        if (archivedCount > 0 || _showArch) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(() => _showArch = !_showArch), icon: Icon(_showArch ? Icons.arrow_back : Icons.archive_outlined, size: 18), label: Text(_showArch ? 'رجوع للمحادثات' : 'المؤرشف ($archivedCount)'))),
        for (final n in list)
          GestureDetector(
            onLongPress: () => _convMenu(n, ids[n]),
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatPage(name: n, bio: ss(_prof[n]?['bio']), id: ids[n], count: (by[n] ?? []).length, avatar: ss(_prof[n]?['avatar_path']))));
              _load();
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(16), border: Border.all(color: kGbd)),
              child: Row(children: [
                Avatar(n, path: ss(_prof[n]?['avatar_path']), r: 22, ring: _st.any((x) => ss(x['author']) == n) ? kAc : null),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ss(_prof[n]?['nickname']).isEmpty ? n : '${_prof[n]!['nickname']}', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
                  if (ss(_prof[n]?['nickname']).isNotEmpty) Text(n, style: const TextStyle(color: kInk2, fontSize: 11)),
                  Text((by[n] ?? []).isEmpty ? 'مفيش رسايل' : (reactLine(n, by[n]!, ids[n]) ?? '${by[n]!.last['sender'] == 'trainer' ? 'أنت: ' : ''}${prevOf(by[n]!.last)}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12.5)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (last(n).isNotEmpty) Text(hhmm(tOf(last(n))), style: const TextStyle(color: kInk2, fontSize: 11)),
                  if (un(n) > 0) Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: kAc, borderRadius: BorderRadius.circular(99)), child: Text('${un(n)}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 11))),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}
