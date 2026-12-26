import 'package:flutter/material.dart';
import 'package:record/record.dart';
import '../theme.dart';

/// WebView's own onPermissionRequest "grant" only approves the request inside the
/// WebView sandbox; on Android it does nothing unless the app has ALSO been granted
/// the real OS-level RECORD_AUDIO runtime permission at least once, otherwise
/// getUserMedia('audio') still fails with NotReadableError even though it looks
/// "granted". AudioRecorder().hasPermission() is what actually triggers that
/// system permission dialog the first time. Safe to call for any request type
/// (camera included) — it only ever asks for the mic, never blocks anything.
Future<void> webviewGrantPermission(dynamic request) async {
  try { await AudioRecorder().hasPermission(); } catch (_) {}
  try { request.grant(); } catch (_) {}
}

const kAc = Color(0xFF34D399);
const kGbd = Color(0x24FFFFFF);
const kInk2 = Color(0xB3ECE8DF);

class ACard extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  const ACard({super.key, this.title, required this.children});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(22), border: Border.all(color: kGbd)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(title!, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Th.cream))),
        ...children,
      ]),
    );
  }
}

class KV extends StatelessWidget {
  final String k, v;
  const KV(this.k, this.v, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(k, style: const TextStyle(color: kInk2, fontSize: 13.5))),
          const SizedBox(width: 10),
          Flexible(child: Text(v, textAlign: TextAlign.end, style: const TextStyle(color: Th.cream, fontWeight: FontWeight.w800, fontSize: 13.5))),
        ]),
      );
}

class PBar extends StatelessWidget {
  final double p;
  const PBar(this.p, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(value: (p / 100).clamp(0.0, 1.0), minHeight: 6, color: kAc, backgroundColor: kGbd),
        ),
      );
}

class Hint extends StatelessWidget {
  final String t;
  const Hint(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(t, style: const TextStyle(color: kInk2, fontSize: 12.5, height: 1.5)));
}

class Pill extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  final Widget? badge;
  const Pill(this.label, this.on, this.onTap, {super.key, this.badge});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(color: on ? Th.cream : const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? Th.cream : kGbd)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: on ? Th.onInk : Th.cream)),
            if (badge != null) ...[const SizedBox(width: 6), badge!],
          ]),
        ),
      );
}
