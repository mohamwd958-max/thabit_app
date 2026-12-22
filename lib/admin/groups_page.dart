import 'dart:async';
import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'status.dart';
import 'ui.dart';

String _t(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// Messenger > Groups (trainer side): create, open, settings.
class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});
  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  List<Map<String, dynamic>> _g = [];
  List<Map<String, dynamic>> _students = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.get('msg_groups?select=*&order=created_at.desc'),
        Adm.get('basic_info?select=id,trainee,status_as_of_today&limit=2000'),
      ]);
      if (!mounted) return;
      setState(() {
        _g = (r[0] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _students = (r[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).where((s) => ss(s['trainee']).isNotEmpty).toList()
          ..sort((a, b) => ss(a['trainee']).compareTo(ss(b['trainee'])));
        _loaded = true;
      });
    } catch (e) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _create() async {
    final ok = await showGroupEditor(context, _students, null);
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Th.cream, title: const Text('المجموعات', style: TextStyle(fontWeight: FontWeight.w800))),
        floatingActionButton: FloatingActionButton(onPressed: _create, backgroundColor: kAc, foregroundColor: Colors.black, child: const Icon(Icons.add)),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator(color: kAc))
            : _g.isEmpty
                ? const Center(child: Hint('مفيش مجموعات لسه. دوس + عشان تعمل واحدة.'))
                : ListView(children: [
                    for (final g in _g)
                      ListTile(
                        leading: Avatar(ss(g['name']), path: ss(g['avatar']), r: 24),
                        title: Text(ss(g['name']), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w700)),
                        subtitle: Text(g['closed'] == true ? 'مقفولة' : (ss(g['description']).isEmpty ? 'مجموعة' : ss(g['description'])), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kInk2, fontSize: 12.5)),
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => GroupChatPage(group: g, students: _students)));
                          _load();
                        },
                      ),
                  ]),
      );
}

/// create (g == null) or edit a group: name, description, who may send, members.
Future<bool?> showGroupEditor(BuildContext context, List<Map<String, dynamic>> students, Map<String, dynamic>? g) async {
  final name = TextEditingController(text: ss(g?['name']));
  final desc = TextEditingController(text: ss(g?['description']));
  String mode = ss(g?['send_mode']).isEmpty ? 'all' : ss(g!['send_mode']);
  final members = <String>{};
  final senders = <String>{};
  if (g != null) {
    final r = await Adm.get('msg_group_members?select=trainee_id,can_send&group_id=eq.${g['id']}');
    for (final m in (r as List)) {
      members.add(ss(m['trainee_id']));
      if (m['can_send'] == true) senders.add(ss(m['trainee_id']));
    }
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF111111),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SizedBox(
        height: MediaQuery.of(c).size.height * .88,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 16, 18, 12 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(children: [
            Text(g == null ? 'مجموعة جديدة' : 'إعدادات المجموعة', style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 17)),
            TextField(controller: name, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'الاسم', labelStyle: TextStyle(color: kInk2))),
            TextField(controller: desc, style: const TextStyle(color: Th.cream), decoration: const InputDecoration(labelText: 'الوصف', labelStyle: TextStyle(color: kInk2))),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              Pill('الكل يرد', mode == 'all', () => set(() => mode = 'all')),
              Pill('أنا بس', mode == 'admin_only', () => set(() => mode = 'admin_only')),
              Pill('ناس معينة', mode == 'custom', () => set(() => mode = 'custom')),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Text('الأعضاء (${members.length})', style: const TextStyle(color: kInk2, fontSize: 12.5)),
              const Spacer(),
              TextButton(onPressed: () => set(() { members..clear()..addAll(students.map((s) => ss(s['id']))); }), child: const Text('كل ثابت')),
              TextButton(onPressed: () => set(() { members.clear(); senders.clear(); }), child: const Text('مسح')),
            ]),
            Expanded(
              child: ListView(children: [
                for (final s in students)
                  CheckboxListTile(
                    dense: true,
                    value: members.contains(ss(s['id'])),
                    onChanged: (v) => set(() {
                      if (v == true) {
                        members.add(ss(s['id']));
                      } else {
                        members.remove(ss(s['id']));
                        senders.remove(ss(s['id']));
                      }
                    }),
                    title: Text(ss(s['trainee']), style: const TextStyle(color: Th.cream)),
                    secondary: mode == 'custom' && members.contains(ss(s['id']))
                        ? IconButton(icon: Icon(Icons.edit, size: 18, color: senders.contains(ss(s['id'])) ? kAc : kInk2), onPressed: () => set(() { senders.contains(ss(s['id'])) ? senders.remove(ss(s['id'])) : senders.add(ss(s['id'])); }))
                        : null,
                  ),
              ]),
            ),
            Row(children: [
              if (g != null)
                TextButton(
                  onPressed: () async {
                    await Adm.rpc('admin_group_delete', {'p_group': g['id']});
                    if (c.mounted) Navigator.pop(c, true);
                  },
                  child: const Text('مسح المجموعة', style: TextStyle(color: Colors.redAccent)),
                ),
              const Spacer(),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty) return;
                  try {
                    if (g == null) {
                      await Adm.rpc('admin_group_create', {'p_name': name.text, 'p_desc': desc.text, 'p_mode': mode, 'p_members': members.toList()});
                    } else {
                      await Adm.patch('msg_groups?id=eq.${g['id']}', {'name': name.text.trim(), 'description': desc.text.trim().isEmpty ? null : desc.text.trim(), 'send_mode': mode});
                      await Adm.rpc('admin_group_members', {'p_group': g['id'], 'p_ids': members.toList(), 'p_senders': senders.toList()});
                    }
                    if (c.mounted) Navigator.pop(c, true);
                  } catch (e) {
                    if (c.mounted) ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('تعذّر الحفظ: $e')));
                  }
                },
                child: const Text('حفظ'),
              ),
            ]),
          ]),
        ),
      ),
    ),
  );
}

class GroupChatPage extends StatefulWidget {
  final Map<String, dynamic> group;
  final List<Map<String, dynamic>> students;
  const GroupChatPage({super.key, required this.group, required this.students});
  @override
  State<GroupChatPage> createState() => _GroupChatPageState();
}

class _GroupChatPageState extends State<GroupChatPage> {
  List<Map<String, dynamic>> _m = [];
  Map<String, String> _names = {};
  final _txt = TextEditingController();
  final _sc = ScrollController();
  Timer? _poll;
  int _pinHours = 0; // 0 = none, else hours
  bool _todo = false;

  String get _gid => ss(widget.group['id']);

  @override
  void initState() {
    super.initState();
    _names = {for (final s in widget.students) ss(s['id']): ss(s['trainee'])};
    _load();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        Adm.get('msg_group_msgs?select=*&group_id=eq.$_gid&order=id.asc&limit=500'),
        Adm.get('msg_group_todo_done?select=msg_id,trainee_id,done_at&msg_id=in.(${((await Adm.get('msg_group_msgs?select=id&group_id=eq.$_gid&is_todo=eq.true')) as List).map((e) => e['id']).join(',')})'),
      ]);
      if (!mounted) return;
      final done = <String, List<Map<String, dynamic>>>{};
      for (final d in (r[1] as List)) {
        done.putIfAbsent('${d['msg_id']}', () => []).add(Map<String, dynamic>.from(d as Map));
      }
      final at = _sc.hasClients && _sc.position.pixels >= _sc.position.maxScrollExtent - 60;
      setState(() {
        _m = (r[0] as List).map((e) => Map<String, dynamic>.from(e as Map)..['_done'] = done['${e['id']}'] ?? []).toList();
      });
      if (at) WidgetsBinding.instance.addPostFrameCallback((_) { if (_sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent); });
    } catch (_) {}
  }

  Future<void> _send() async {
    final t = _txt.text.trim();
    if (t.isEmpty) return;
    _txt.clear();
    try {
      await Adm.rpc('admin_group_send', {'p_group': _gid, 'p_kind': 'text', 'p_body': t, 'p_pin_hours': _pinHours == 0 ? null : _pinHours, 'p_todo': _todo});
      setState(() { _pinHours = 0; _todo = false; });
      await _load();
      WidgetsBinding.instance.addPostFrameCallback((_) { if (_sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent); });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر الإرسال: $e')));
    }
  }

  Future<void> _menu(Map<String, dynamic> m) async {
    final a = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF111111),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final h in const [48, 72, 96]) ListTile(title: Text('تثبيت ${h ~/ 24} أيام', style: const TextStyle(color: Th.cream)), onTap: () => Navigator.pop(c, 'pin$h')),
          if (ss(m['pinned_until']).isNotEmpty) ListTile(title: const Text('إلغاء التثبيت', style: TextStyle(color: Th.cream)), onTap: () => Navigator.pop(c, 'unpin')),
          ListTile(title: const Text('مسح الرسالة', style: TextStyle(color: Colors.redAccent)), onTap: () => Navigator.pop(c, 'del')),
        ]),
      ),
    );
    if (a == null) return;
    final id = m['id'];
    if (a == 'del') {
      await Adm.rpc('admin_group_msg_delete', {'p_id': id});
    } else if (a == 'unpin') {
      await Adm.rpc('admin_group_pin', {'p_id': id, 'p_hours': null});
    } else {
      await Adm.rpc('admin_group_pin', {'p_id': id, 'p_hours': int.parse(a.substring(3))});
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc();
    final pinned = _m.where((x) => ss(x['pinned_until']).isNotEmpty && (DateTime.tryParse(ss(x['pinned_until']))?.isAfter(now) ?? false)).toList();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Th.cream,
        title: Text(ss(widget.group['name']), style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              final r = await showGroupEditor(context, widget.students, widget.group);
              if (r == true && mounted) Navigator.pop(context);
            },
          ),
          IconButton(
            icon: Icon(widget.group['closed'] == true ? Icons.lock : Icons.lock_open),
            onPressed: () async {
              final to = !(widget.group['closed'] == true);
              await Adm.patch('msg_groups?id=eq.$_gid', {'closed': to});
              if (mounted) { setState(() => widget.group['closed'] = to); }
            },
          ),
        ],
      ),
      body: Column(children: [
        if (pinned.isNotEmpty)
          Container(
            width: double.infinity,
            color: const Color(0x1AFFFFFF),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text('📌 ${ss(pinned.last['body'])}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.cream, fontSize: 13)),
          ),
        Expanded(
          child: ListView.builder(
            controller: _sc,
            padding: const EdgeInsets.all(14),
            itemCount: _m.length,
            itemBuilder: (_, i) {
              final m = _m[i];
              final mine = m['sender_trainee'] == null;
              final who = mine ? 'أنت' : (_names[ss(m['sender_trainee'])] ?? '—');
              final done = (m['_done'] as List).cast<Map<String, dynamic>>();
              return GestureDetector(
                onLongPress: () => _menu(m),
                child: Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
                    decoration: BoxDecoration(color: mine ? const Color(0x2634D399) : const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (!mine) Text(who, style: const TextStyle(color: kAc, fontWeight: FontWeight.w700, fontSize: 12)),
                      if (m['is_todo'] == true) const Text('✅ مطلوب', style: TextStyle(color: kAc, fontSize: 12, fontWeight: FontWeight.w700)),
                      Text(ss(m['body']), style: const TextStyle(color: Th.cream, fontSize: 15)),
                      if (m['is_todo'] == true && done.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('خلّصوا: ${done.map((d) => '${_names[ss(d['trainee_id'])] ?? '—'} ${_t(ss(d['done_at']))}').join(' · ')}', style: const TextStyle(color: kInk2, fontSize: 11.5)),
                        ),
                      Text('${ss(m['pinned_until']).isNotEmpty ? '📌 ' : ''}${_t(ss(m['created_at']))}', style: const TextStyle(color: kInk2, fontSize: 10.5)),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
            child: Column(children: [
              Row(children: [
                Pill(_pinHours == 0 ? '📌 تثبيت' : '📌 ${_pinHours ~/ 24} أيام', _pinHours != 0, () => setState(() => _pinHours = _pinHours == 0 ? 48 : (_pinHours >= 96 ? 0 : _pinHours + 24))),
                const SizedBox(width: 8),
                Pill('✅ مطلوب', _todo, () => setState(() => _todo = !_todo)),
              ]),
              Row(children: [
                Expanded(child: TextField(controller: _txt, style: const TextStyle(color: Th.cream), minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'اكتب…', hintStyle: TextStyle(color: kInk2)))),
                IconButton(onPressed: _send, icon: const Icon(Icons.send, color: kAc)),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
