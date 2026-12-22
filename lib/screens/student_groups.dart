import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme.dart';
import 'student_api.dart';

String _s(dynamic v) => v == null ? '' : '$v';

String _tm(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

ImageProvider? _img(String? u) {
  if (u == null || u.isEmpty) return null;
  if (u.startsWith('data:')) {
    try {
      return MemoryImage(base64Decode(u.substring(u.indexOf(',') + 1)));
    } catch (_) {
      return null;
    }
  }
  return NetworkImage(u);
}

class StAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double r;
  const StAvatar(this.name, {super.key, this.url, this.r = 20});
  @override
  Widget build(BuildContext context) {
    final p = _img(url);
    return CircleAvatar(
      radius: r,
      backgroundColor: const Color(0x1FFFFFFF),
      backgroundImage: p,
      child: p == null ? Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: r * .8)) : null,
    );
  }
}

/// Tap a picture: the picture alone with the description under it. Tap the name to give this person a private name
/// (only you see it); "To default" brings the real name back. The picture can't be changed from here.
Future<void> showPersonCard(BuildContext context, String token, String? id) async {
  Map<String, dynamic> p;
  try {
    p = Map<String, dynamic>.from(await trpc('trainee_person', token, {'p_id': id}) as Map);
  } catch (_) {
    return;
  }
  if (!context.mounted) return;
  await showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => GestureDetector(
        onTap: () => Navigator.pop(c),
        child: Material(
          color: Colors.transparent,
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              StAvatar(_s(p['name']), url: _s(p['avatar']), r: 90),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: p['can_rename'] != true
                    ? null
                    : () async {
                        final t = TextEditingController(text: _s(p['name']));
                        final v = await showDialog<String>(
                          context: c,
                          builder: (d) => AlertDialog(
                            title: const Text('اسم خاص بيك'),
                            content: TextField(controller: t, autofocus: true),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(d, ''), child: const Text('To default')),
                              TextButton(onPressed: () => Navigator.pop(d, t.text), child: const Text('حفظ')),
                            ],
                          ),
                        );
                        if (v == null) return;
                        try {
                          await trpc('trainee_alias_set', token, {'p_target': id, 'p_alias': v});
                          p = Map<String, dynamic>.from(await trpc('trainee_person', token, {'p_id': id}) as Map);
                          set(() {});
                        } catch (_) {}
                      },
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(_s(p['name']), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
                  if (p['can_rename'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.edit, size: 15, color: Colors.white54)),
                ]),
              ),
              if (_s(p['alias']).isNotEmpty) Text('الاسم الأصلي: ${_s(p['default_name'])}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
              if (_s(p['bio']).isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(32, 10, 32, 0), child: Text(_s(p['bio']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5))),
            ]),
          ),
        ),
      ),
    ),
  );
}

/// "My account": my picture, my name and my description — everybody sees them.
class StudentAccountPage extends StatefulWidget {
  final String token;
  const StudentAccountPage({super.key, required this.token});
  @override
  State<StudentAccountPage> createState() => _StudentAccountPageState();
}

class _StudentAccountPageState extends State<StudentAccountPage> {
  final _name = TextEditingController(), _bio = TextEditingController();
  String _avatar = '', _real = '';
  bool _loaded = false, _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = Map<String, dynamic>.from(await trpc('trainee_profile_get', widget.token) as Map);
      if (!mounted) return;
      setState(() {
        _real = _s(p['name']);
        _name.text = _s(p['nickname']).isEmpty ? _real : _s(p['nickname']);
        _bio.text = _s(p['bio']);
        _avatar = _s(p['avatar']);
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _pick() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 320, maxHeight: 320, imageQuality: 85);
    if (x == null) return;
    final url = 'data:image/jpeg;base64,${base64Encode(await x.readAsBytes())}';
    try {
      final ok = await trpc('trainee_set_avatar', widget.token, {'p_url': url});
      if (ok == true && mounted) setState(() => _avatar = url);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('معرفناش نحفظ الصورة، جرّب تاني')));
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await trpc('trainee_profile_save', widget.token, {'p_nickname': _name.text.trim() == _real ? '' : _name.text.trim(), 'p_bio': _bio.text});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظ ✓')));
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('معرفناش نحفظ، جرّب تاني')));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Th.card, title: const Text('My account', style: TextStyle(fontWeight: FontWeight.w800))),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(22), children: [
                Center(
                  child: GestureDetector(
                    onTap: _pick,
                    child: Stack(children: [
                      StAvatar(_name.text, url: _avatar, r: 56),
                      Positioned(right: 0, bottom: 0, child: Container(padding: const EdgeInsets.all(6), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.camera_alt, size: 16, color: Colors.black))),
                    ]),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(controller: _name, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'الاسم اللي بيظهر للناس')),
                const SizedBox(height: 12),
                TextField(controller: _bio, maxLines: 3, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'الوصف (بيظهر لما حد يدوس على صورتك)')),
                const SizedBox(height: 20),
                FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ')),
              ]),
      );
}

class StudentGroupsPage extends StatefulWidget {
  final String token;
  const StudentGroupsPage({super.key, required this.token});
  @override
  State<StudentGroupsPage> createState() => _StudentGroupsPageState();
}

class _StudentGroupsPageState extends State<StudentGroupsPage> {
  List<Map<String, dynamic>> _g = [];
  bool _loaded = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await trpc('trainee_groups', widget.token);
      if (mounted) setState(() { _g = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(); _loaded = true; });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Th.card, title: const Text('المجموعات', style: TextStyle(fontWeight: FontWeight.w800))),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : _g.isEmpty
                ? const Center(child: Text('مفيش مجموعات لسه.', style: TextStyle(color: Th.muted)))
                : ListView(children: [
                    for (final g in _g)
                      ListTile(
                        leading: StAvatar(_s(g['name']), url: _s(g['avatar']), r: 24),
                        title: Text(_s(g['name']), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        subtitle: Text(g['closed'] == true ? 'مقفولة' : _s((g['last'] as Map?)?['body']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Th.muted, fontSize: 12.5)),
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => StudentGroupChat(token: widget.token, group: g)));
                          _load();
                        },
                      ),
                  ]),
      );
}

class StudentGroupChat extends StatefulWidget {
  final String token;
  final Map<String, dynamic> group;
  const StudentGroupChat({super.key, required this.token, required this.group});
  @override
  State<StudentGroupChat> createState() => _StudentGroupChatState();
}

class _StudentGroupChatState extends State<StudentGroupChat> {
  List<Map<String, dynamic>> _m = [];
  Map<String, dynamic> _pics = {};
  String _adminPic = '', _myId = '';
  final _txt = TextEditingController();
  final _sc = ScrollController();
  Timer? _t;
  bool _first = true;

  String get _gid => _s(widget.group['id']);

  @override
  void initState() {
    super.initState();
    _people();
    trpc('trainee_profile_get', widget.token).then((r) { if (mounted) setState(() => _myId = _s((r as Map)['id'])); }).catchError((_) {});
    _load();
    _t = Timer.periodic(const Duration(seconds: 4), (_) => _load());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _people() async {
    try {
      final r = Map<String, dynamic>.from(await trpc('trainee_group_people', widget.token, {'p_group': _gid}) as Map);
      if (mounted) setState(() { _pics = Map<String, dynamic>.from((r['members'] as Map?) ?? {}); _adminPic = _s(r['admin']); });
    } catch (_) {}
  }

  Future<void> _load() async {
    try {
      final r = await trpc('trainee_group_msgs', widget.token, {'p_group': _gid, 'p_after': 0});
      if (!mounted) return;
      final atEnd = _first || (_sc.hasClients && _sc.position.pixels >= _sc.position.maxScrollExtent - 80);
      setState(() => _m = (r as List).map((e) => Map<String, dynamic>.from(e as Map)).toList());
      if (atEnd) WidgetsBinding.instance.addPostFrameCallback((_) { if (_sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent); });
      _first = false;
    } catch (_) {}
  }

  Future<void> _send() async {
    final t = _txt.text.trim();
    if (t.isEmpty) return;
    _txt.clear();
    try {
      await trpc('trainee_group_send', widget.token, {'p_group': _gid, 'p_kind': 'text', 'p_body': t});
      await _load();
      WidgetsBinding.instance.addPostFrameCallback((_) { if (_sc.hasClients) _sc.jumpTo(_sc.position.maxScrollExtent); });
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مش مسموح تبعت هنا')));
    }
  }

  Future<void> _done(Map<String, dynamic> m, bool on) async {
    try {
      await trpc('trainee_group_todo_done', widget.token, {'p_msg': m['id'], 'p_on': on});
      _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final pinned = _m.where((x) => x['pinned'] == true).toList();
    final can = widget.group['can_send'] == true && widget.group['closed'] != true;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Th.card, title: Text(_s(widget.group['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: Column(children: [
        if (pinned.isNotEmpty)
          Container(width: double.infinity, color: const Color(0x1AFFFFFF), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), child: Text('📌 ${_s(pinned.last['body'])}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13))),
        Expanded(
          child: ListView.builder(
            controller: _sc,
            padding: const EdgeInsets.all(12),
            itemCount: _m.length,
            itemBuilder: (_, i) {
              final m = _m[i];
              final mine = m['mine'] == true;
              final isAdmin = m['admin'] == true;
              final pic = isAdmin ? _adminPic : _s(_pics[_s(m['sender_id'])]);
              final done = (m['done_by'] as List?)?.cast<Map>() ?? const [];
              final iDid = _myId.isNotEmpty && done.any((d) => _s(d['id']) == _myId);
              return Row(
                mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (!mine) GestureDetector(onTap: () => showPersonCard(context, widget.token, isAdmin ? null : _s(m['sender_id'])), child: Padding(padding: const EdgeInsets.only(right: 6, bottom: 8), child: StAvatar(_s(m['sender']), url: pic, r: 15))),
                  Flexible(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: mine ? const Color(0xFF005C4B) : const Color(0xFF202C33), borderRadius: BorderRadius.circular(14)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (!mine) Text(_s(m['sender']), style: const TextStyle(color: Color(0xFF34D399), fontWeight: FontWeight.w700, fontSize: 12)),
                        if (m['todo'] == true) const Text('✅ مطلوب', style: TextStyle(color: Color(0xFF34D399), fontSize: 12, fontWeight: FontWeight.w700)),
                        Text(_s(m['body']), style: const TextStyle(color: Colors.white, fontSize: 15)),
                        if (m['todo'] == true) ...[
                          if (done.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('خلّصوا: ${done.map((d) => '${_s(d['name'])} ${_tm(_s(d['at']))}').join(' · ')}', style: const TextStyle(color: Colors.white54, fontSize: 11.5))),
                          Padding(padding: const EdgeInsets.only(top: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [
                            TextButton(onPressed: () => _done(m, true), child: const Text('تم ✓')),
                            if (iDid) TextButton(onPressed: () => _done(m, false), child: const Text('تراجع')),
                          ])),
                        ],
                        Text('${m['pinned'] == true ? '📌 ' : ''}${_tm(_s(m['at']))}', style: const TextStyle(color: Colors.white54, fontSize: 10.5)),
                      ]),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: !can
              ? Padding(padding: const EdgeInsets.all(12), child: Text(widget.group['closed'] == true ? 'المجموعة مقفولة' : 'الإرسال هنا مقفول ليك', style: const TextStyle(color: Th.muted)))
              : Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                  child: Row(children: [
                    Expanded(child: TextField(controller: _txt, style: const TextStyle(color: Colors.white), minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'اكتب…'))),
                    IconButton(onPressed: _send, icon: const Icon(Icons.send, color: Color(0xFF34D399))),
                  ]),
                ),
        ),
      ]),
    );
  }
}
