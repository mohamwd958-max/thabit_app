import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';

/// Shown instead of a feature that is under maintenance: a swinging hammer.
class MaintenancePage extends StatefulWidget {
  final String title;
  const MaintenancePage({super.key, required this.title});
  @override
  State<MaintenancePage> createState() => _MaintenancePageState();
}

class _MaintenancePageState extends State<MaintenancePage> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Th.cream, title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedBuilder(
              animation: _a,
              builder: (_, __) => Transform.rotate(angle: -.7 + _a.value * 1.1, alignment: Alignment.bottomRight, child: const Text('🔨', style: TextStyle(fontSize: 72))),
            ),
            const SizedBox(height: 18),
            const Text('الصفحة دي تحت التعديل', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Th.cream)),
            const SizedBox(height: 6),
            const Text('بنظبطها عشانك، وهترجع قريب.', style: TextStyle(fontSize: 13.5, color: Th.muted)),
            SizedBox(height: math.max(0, 20)),
          ]),
        ),
      );
}
