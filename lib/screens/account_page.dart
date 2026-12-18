import 'package:flutter/material.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets.dart';

/// Student "account" screen — reached by tapping the avatar circle on Home.
/// Used to just log out immediately; now it only shows info (language, attendance
/// type, plan…) and logging out is one explicit, confirmed action inside it.
class AccountPage extends StatelessWidget {
  final Map<String, dynamic> profile;
  final Future<void> Function() onLogout;
  const AccountPage({super.key, required this.profile, required this.onLogout});

  String _s(String k) {
    final v = profile[k];
    if (v is String) return v.trim();
    if (v is num) return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    return '';
  }

  String get _name {
    for (final k in ['name', 'trainee', 'full_name', 'username']) {
      final v = _s(k);
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  String get _attendance {
    switch (_s('attendance_type')) {
      case 'full':
        return t('full_time');
      case 'part':
        return t('part_time');
      default:
        return t('acc_unknown');
    }
  }

  Widget _row(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Expanded(child: Text(label, style: const TextStyle(color: Th.muted, fontSize: 14.5, fontWeight: FontWeight.w600))),
        Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(color: Th.cream, fontSize: 14.5, fontWeight: FontWeight.w700))),
      ]),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141416),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(t('acc_logout_q'), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
        content: Text(t('acc_logout_sub'), style: const TextStyle(color: Th.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t('cancel'), style: const TextStyle(color: Th.muted, fontWeight: FontWeight.w700))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(t('logout'), style: const TextStyle(color: Th.danger, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok == true) await onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, _, __) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          title: Text(t('acc_title'), style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800)),
          iconTheme: const IconThemeData(color: Th.cream),
        ),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(18), children: [
            Center(
              child: Column(children: [
                Container(
                  width: 74,
                  height: 74,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Th.pill, shape: BoxShape.circle, border: Border.all(color: const Color(0x24FFFFFF))),
                  child: Text(_name.isEmpty ? '؟' : _name.characters.first, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 26, color: Th.cream)),
                ),
                const SizedBox(height: 12),
                if (_name.isNotEmpty) Text(_name, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 19)),
              ]),
            ),
            const SizedBox(height: 22),
            Glass(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(t('acc_lang'), style: const TextStyle(color: Th.muted, fontSize: 14.5, fontWeight: FontWeight.w600))),
                  const LangButton(),
                ]),
                const Divider(height: 1, color: Color(0x1AFFFFFF)),
                _row(t('acc_type'), _attendance),
                const Divider(height: 1, color: Color(0x1AFFFFFF)),
                _row(t('acc_status'), _s('status_as_of_today')),
                _row(t('acc_plan'), _s('current_plan').isNotEmpty ? _s('current_plan') : _s('subscription')),
                _row(t('acc_days'), _s('days_a_week')),
                _row(t('acc_time'), _s('session_time')),
              ]),
            ),
            const SizedBox(height: 28),
            SizedBox(
              height: 54,
              child: OutlinedButton.icon(
                onPressed: () => _confirmLogout(context),
                icon: const Icon(Icons.logout, color: Th.danger, size: 18),
                label: Text(t('logout'), style: const TextStyle(color: Th.danger, fontWeight: FontWeight.w800)),
                style: OutlinedButton.styleFrom(side: const BorderSide(color: Th.danger)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
