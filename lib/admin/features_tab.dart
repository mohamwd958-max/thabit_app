import 'package:flutter/material.dart';
import '../theme.dart';
import 'adm.dart';
import 'ui.dart';

/// Which buttons a student sees: on, hidden (button removed), or under maintenance (hammer).
const kFeatures = [
  ['compass', 'البوصلة', true],
  ['dash', 'الجلسات والملخصات', true],
  ['feed', 'الإشعارات', true],
  ['messenger', 'الماسنجر', true],
  ['ydict', 'قاموسك', true],
  ['res', 'الموارد', true],
  ['calendar', 'التقويم', true],
  ['finance', 'المالية', true],
  ['dict', 'القاموس', false],
  ['mirror', 'غرفة المماراة', false],
  ['space', 'المساحة الحرة', false],
  ['library', 'مكتبة الوسائط', false],
  ['passist', 'مساعد النطق', false],
  ['translate', 'الترجمة', false],
  ['store', 'المتجر', false],
  ['support', 'الدعم', false],
  ['view', 'المراجعة', false],
];

const _states = [['on', 'شغّال'], ['hidden', 'مخفي'], ['maintenance', 'تحت التعديل 🔨']];

class FeaturesTab extends StatefulWidget {
  final String traineeId, name;
  const FeaturesTab({super.key, required this.traineeId, required this.name});
  @override
  State<FeaturesTab> createState() => _FeaturesTabState();
}

class _FeaturesTabState extends State<FeaturesTab> {
  bool _all = false, _loading = true;
  String _msg = '';
  final Map<String, String> _mine = {}, _every = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await Adm.get('thabit_feature_flags?select=trainee_id,feature,state&or=(trainee_id.is.null,trainee_id.eq.${widget.traineeId})') as List;
      _mine.clear();
      _every.clear();
      for (final x in rows) {
        final m = Map<String, dynamic>.from(x as Map);
        (m['trainee_id'] == null ? _every : _mine)['${m['feature']}'] = '${m['state']}';
      }
    } catch (e) {
      _msg = 'التحميل ماتمّش: $e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Map<String, String> get _cur => _all ? _every : _mine;

  Future<void> _set(String f, String s) async {
    final before = _cur[f] ?? 'on';
    setState(() {
      if (s == 'on') {
        _cur.remove(f);
      } else {
        _cur[f] = s;
      }
      _msg = '';
    });
    try {
      final tid = _all ? null : widget.traineeId;
      if (s == 'on') {
        await Adm.delete('thabit_feature_flags?feature=eq.$f&${tid == null ? 'trainee_id=is.null' : 'trainee_id=eq.$tid'}');
      } else {
        await Adm.upsert('thabit_feature_flags?on_conflict=trainee_key,feature', {'trainee_id': tid, 'feature': f, 'state': s, 'updated_at': DateTime.now().toUtc().toIso8601String()});
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (before == 'on') {
            _cur.remove(f);
          } else {
            _cur[f] = before;
          }
          _msg = 'ماتحفظش: $e';
        });
      }
    }
  }

  Widget _chip(String t, bool on, VoidCallback f, {Color? c}) => GestureDetector(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(color: on ? (c ?? kAc) : const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(18)),
          child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? Colors.black : Th.cream)),
        ),
      );

  Widget _row(List f) {
    final k = '${f[0]}', own = _mine[k], all = _every[k];
    final cur = _cur[k] ?? 'on';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${f[1]}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Th.cream)),
          if (f[2] == true) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.star, size: 13, color: Th.acc)),
        ]),
        const SizedBox(height: 8),
        Wrap(runSpacing: 6, children: [for (final s in _states) _chip('${s[1]}', cur == s[0], () => _set(k, '${s[0]}'), c: s[0] == 'on' ? kAc : (s[0] == 'hidden' ? Th.muted : Th.acc))]),
        if (!_all && own == null && all != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('متأثر بإعداد «كل الطلبة»: ${_states.firstWhere((s) => s[0] == all)[1]}', style: const TextStyle(fontSize: 11, color: Th.muted))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: kAc)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        _chip('الطالب ده بس', !_all, () => setState(() => _all = false)),
        _chip('كل الطلبة', _all, () => setState(() => _all = true)),
      ]),
      const SizedBox(height: 6),
      Text(_all ? 'التغيير هنا بيتطبّق على كل الطلبة اللي مفيش لهم إعداد خاص.' : 'التغيير هنا على ${widget.name} بس، ومحدش تاني بيشوفه.', style: const TextStyle(fontSize: 11.5, color: Th.muted)),
      const SizedBox(height: 4),
      const Text('مخفي: الزرار بيختفي خالص. تحت التعديل: الزرار موجود بس بيفتح شاشة المطرقة. بيتحفظ على طول، والطالب بيشوفه في أقل من دقيقة.', style: TextStyle(fontSize: 11.5, color: Th.muted)),
      const SizedBox(height: 10),
      for (final f in kFeatures) _row(f),
      if (_msg.isNotEmpty) Text(_msg, style: const TextStyle(color: Th.danger)),
    ]);
  }
}
