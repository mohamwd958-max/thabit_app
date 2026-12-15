import 'adm.dart';

/// Reads the free-text schedule fields of basic_info (days_a_week, session_time, session_tz).
class Sched {
  static const _names = ['sat', 'sun', 'mon', 'tue', 'wed', 'thu', 'fri'];

  /// 0 = Saturday … 6 = Friday.
  static Set<int> days(dynamic v) {
    final s = ss(v).toLowerCase();
    final found = [for (final m in RegExp(r'sat|sun|mon|tue|wed|thu|fri').allMatches(s)) _names.indexOf(m.group(0)!)];
    if (found.isEmpty) return {};
    if ((s.contains('till') || s.contains(' to ')) && found.length >= 2) {
      final out = <int>{};
      for (var i = found.first; i != (found.last + 1) % 7; i = (i + 1) % 7) {
        out.add(i);
      }
      return out;
    }
    return found.toSet();
  }

  static int todayIdx([DateTime? d]) => ((d ?? DateTime.now()).weekday + 1) % 7; // Dart: Mon=1 … Sun=7 → Sat=0

  /// Minutes since midnight in Cairo time ("4:45 PM CLT", "7:00 am", "9:00 PM"), or null.
  static int? minutes(dynamic time, dynamic tz) {
    final s = ss(time).toLowerCase();
    final m = RegExp(r'(\d{1,2})\s*:\s*(\d{2})\s*(am|pm)?').firstMatch(s);
    if (m == null) return null;
    var h = int.parse(m.group(1)!);
    final mi = int.parse(m.group(2)!), ap = m.group(3);
    if (ap == 'pm' && h < 12) h += 12;
    if (ap == 'am' && h == 12) h = 0;
    var t = h * 60 + mi;
    if (!s.contains('clt')) {
      final z = ss(tz);
      if (z == 'Asia/Riyadh') t -= 60; // Riyadh is UTC+3, Cairo UTC+2 in winter
    }
    return (t % 1440 + 1440) % 1440;
  }

  static bool isDay(Map r, DateTime d) => days(r['days_a_week']).contains(todayIdx(d));
  static bool isToday(Map r) => days(r['days_a_week']).contains(todayIdx());
}
