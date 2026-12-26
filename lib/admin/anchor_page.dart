import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import 'adm.dart';
import 'status.dart' show randTag;
import 'ui.dart';
import 'anchor_kit.dart';

/// Per-trainee "Anchor": a quick voice/photo capture, kept simple on purpose — no task
/// attached to it, just saved for a given day so the trainer can come back to it any time
/// (usually early in the week). Organized like Notes: a tab per month, newest day on top.
/// The trainer adds these himself by default; he can also open a time-limited window
/// (24h/48h) letting the trainee add exactly one recording/photo of their own — once the
/// trainee taps upload (or the window runs out), that window is spent.
class AnchorPage extends StatefulWidget {
  final String tid, name;
  const AnchorPage({super.key, required this.tid, required this.name});
  @override
  State<AnchorPage> createState() => _AnchorPageState();
}

class _AnchorPageState extends State<AnchorPage> {
  bool _loaded = false;
  String _err = '';
  List<String> _months = [];
  String _curMonth = '';
  Map<String, List<Map<String, dynamic>>> _byDay = {}; // day -> anchors, newest first
  Map<String, dynamic>? _permit; // latest permit row
  String _phone = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  String _dayStr(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _ym(String day) => day.length >= 7 ? day.substring(0, 7) : day;
  String _monthLabel(String m) {
    final p = m.split('-');
    return p.length < 2 ? m : 'شهر ${int.tryParse(p[1]) ?? p[1]} · ${p[0]}';
  }

  Future<void> _load() async {
    try {
      final rows = await Adm.all('session_anchors?select=*&trainee_id=eq.${widget.tid}&order=day.desc,created_at.desc');
      final permits = await Adm.get('anchor_permits?trainee_id=eq.${widget.tid}&order=id.desc&limit=1') as List;
      final info = await Adm.get('basic_info?select=preferred_phone&id=eq.${widget.tid}&limit=1') as List;

      final byDay = <String, List<Map<String, dynamic>>>{};
      for (final r in rows) byDay.putIfAbsent(ss(r['day']), () => []).add(r);

      final today = _today();
      final days = {...byDay.keys, today}.toList();
      final byMonth = <String, List<String>>{};
      for (final d in days) byMonth.putIfAbsent(_ym(d), () => []).add(d);
      for (final m in byMonth.keys) byMonth[m]!.sort((a, b) => b.compareTo(a));
      final months = byMonth.keys.toList()..sort();

      if (!mounted) return;
      setState(() {
        _byDay = byDay;
        _months = months;
        _curMonth = _ym(today);
        _daysByMonth = byMonth;
        _permit = permits.isNotEmpty ? Map<String, dynamic>.from(permits.first as Map) : null;
        _phone = info.isNotEmpty ? ss((info.first as Map)['preferred_phone']) : '';
        _loaded = true;
        _err = '';
      });
    } catch (e) {
      if (mounted) setState(() { _loaded = true; _err = '$e'; });
    }
  }

  Map<String, List<String>> _daysByMonth = {};

  bool get _permitActive {
    final p = _permit;
    if (p == null || p['used'] == true) return false;
    final exp = DateTime.tryParse(ss(p['expires_at']));
    return exp != null && exp.isAfter(DateTime.now());
  }

  Future<void> _grant(int hours) async {
    try {
      await Adm.post('anchor_permits', {'trainee_id': widget.tid, 'expires_at': DateTime.now().toUtc().add(Duration(hours: hours)).toIso8601String()});
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتفتح للطالب لمدة $hours ساعة ✓')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _openPermitSheet() async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141416),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (c) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('فتح الأنكر للطالب', style: TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          const Text('هيقدر يضيف تسجيل أو صورة واحدة بس خلال المدة دي. أول ما يدوس "رفع" أو تنتهي المدة، الفرصة بتتقفل.', style: TextStyle(color: kInk2, fontSize: 12.5)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, children: [
            for (final h in [24, 48, 72]) OutlinedButton(onPressed: () { Navigator.pop(c); _grant(h); }, child: Text('$h ساعة')),
          ]),
        ]),
      ),
    );
  }

  Future<void> _addFor(String day) async {
    if (await addAnchorFlow(context, tid: widget.tid, day: day)) {
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظ ✓')));
    }
  }

  Future<void> _addOtherDay() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2024), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d == null) return;
    await _addFor(_dayStr(d));
  }

  String _url(Map a) => '$sbUrl/storage/v1/object/public/${a['bucket']}/${a['path']}';

  String _waDigits(String raw) {
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return '';
    if (d.startsWith('00')) d = d.substring(2);
    if (d.startsWith('0')) d = '20${d.substring(1)}';
    return d;
  }

  Future<void> _shareWhatsapp(Map a) async {
    final url = _url(a);
    final caption = ss(a['title']).isEmpty ? url : '${a['title']}\n$url';
    final d = _waDigits(_phone);
    final uri = Uri.parse(d.isEmpty ? 'https://wa.me/?text=${Uri.encodeComponent(caption)}' : 'https://wa.me/$d?text=${Uri.encodeComponent(caption)}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _copyLink(Map a) async {
    await Clipboard.setData(ClipboardData(text: _url(a)));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخ الرابط ✓')));
  }

  Future<void> _shareInMessenger(Map a) async {
    try {
      await Adm.post('trainee_messages', {
        'trainee': widget.name,
        'sender': 'trainer',
        'kind': a['kind'] == 'voice' ? 'audio' : (a['kind'] == 'photo' ? 'image' : 'file'),
        'body': ss(a['title']).isEmpty ? null : ss(a['title']),
        'media_bucket': a['bucket'],
        'media_path': a['path'],
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتبعت في المرسال ✓')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget _anchorTile(Map<String, dynamic> a) {
    final media = const {'voice', 'photo', 'video', 'file'}.contains('${a['kind']}');
    return AnchorView(a: a, extra: [
      if (media) OutlinedButton.icon(onPressed: () => _shareInMessenger(a), icon: const Icon(Icons.send, size: 14), label: const Text('المرسال', style: TextStyle(fontSize: 11.5))),
      if (media) OutlinedButton.icon(onPressed: () => _shareWhatsapp(a), icon: const Icon(Icons.chat, size: 14, color: Color(0xFF25D366)), label: const Text('واتساب', style: TextStyle(fontSize: 11.5, color: Color(0xFF25D366)))),
      if (media) OutlinedButton.icon(onPressed: () => _copyLink(a), icon: const Icon(Icons.link, size: 14), label: const Text('نسخ الرابط', style: TextStyle(fontSize: 11.5))),
      OutlinedButton.icon(onPressed: () => _del(a), icon: const Icon(Icons.delete_outline, size: 14, color: Color(0xFFEF4444)), label: const Text('مسح', style: TextStyle(fontSize: 11.5, color: Color(0xFFEF4444)))),
    ]);
  }

  Future<void> _del(Map a) async {
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(backgroundColor: const Color(0xFF1B1B1F), title: const Text('تمسح الأنكر ده؟', style: TextStyle(color: Th.cream, fontSize: 15)), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('لأ')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('امسح'))]));
    if (ok != true) return;
    try {
      await Adm.delete('session_anchors?id=eq.${a['id']}');
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget _dayCell(String day) {
    final items = _byDay[day] ?? const [];
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(day, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 13.5)),
          const Spacer(),
          TextButton.icon(onPressed: () => _addFor(day), icon: const Icon(Icons.add, size: 16), label: const Text('أنكر')),
        ]),
        if (items.isEmpty) const Hint('مفيش أنكر في اليوم ده.') else for (final a in items) _anchorTile(a),
      ]),
    );
  }

  Widget _monthTab(String m) {
    final days = _daysByMonth[m] ?? const [];
    if (days.isEmpty) return const Center(child: Hint('مفيش أيام في الشهر ده لسه.'));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 90), children: [for (final d in days) _dayCell(d)]);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return Scaffold(appBar: AppBar(title: Text('Anchor · ${widget.name}')), body: const Center(child: CircularProgressIndicator(color: Th.ink)));
    if (_err.isNotEmpty) {
      return Scaffold(appBar: AppBar(title: Text('Anchor · ${widget.name}')), body: Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('تعذّر التحميل: $_err', style: const TextStyle(color: Th.cream), textAlign: TextAlign.center))));
    }
    final idx = _months.indexOf(_curMonth).clamp(0, _months.isEmpty ? 0 : _months.length - 1);
    return DefaultTabController(
      length: _months.isEmpty ? 1 : _months.length,
      initialIndex: idx,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Anchor · ${widget.name}'),
          actions: [IconButton(onPressed: _addOtherDay, icon: const Icon(Icons.add)), IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(86),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(children: [
                  Icon(_permitActive ? Icons.lock_open : Icons.lock_outline, size: 14, color: _permitActive ? const Color(0xFFF59E0B) : kInk2),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _permitActive ? 'مفتوح للطالب لغاية ${ss(_permit!['expires_at']).substring(0, 16).replaceFirst('T', ' ')}' : (_permit != null && _permit!['used'] == true ? 'آخر فرصة اتستخدمت' : 'مقفول دلوقتي'),
                      style: TextStyle(color: _permitActive ? const Color(0xFFF59E0B) : kInk2, fontSize: 11.5),
                    ),
                  ),
                  TextButton(onPressed: _openPermitSheet, child: const Text('افتح للطالب', style: TextStyle(fontSize: 11.5))),
                ]),
              ),
              if (_months.isNotEmpty) TabBar(isScrollable: true, labelColor: Th.cream, unselectedLabelColor: kInk2, indicatorColor: kAc, tabs: [for (final m in _months) Tab(text: _monthLabel(m))]),
            ]),
          ),
        ),
        body: _months.isEmpty ? const Center(child: Hint('مفيش حاجة لسه.')) : TabBarView(children: [for (final m in _months) _monthTab(m)]),
      ),
    );
  }
}
