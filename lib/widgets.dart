import 'dart:ui';
import 'package:flutter/material.dart';
import 'strings.dart';
import 'theme.dart';

/// Frosted glass panel (the website's blurred cards).
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double fill;
  final double border;
  final bool blur;
  const Glass({super.key, required this.child, this.radius = 28, this.padding = EdgeInsets.zero, this.fill = 0.09, this.border = 0.16, this.blur = true});

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: blur ? Color.fromRGBO(255, 255, 255, fill) : Color.fromRGBO(24, 24, 28, 0.62),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Color.fromRGBO(255, 255, 255, border)),
      ),
      child: child,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(filter: ImageFilter.blur(sigmaX: blur ? 22 : 0.01, sigmaY: blur ? 22 : 0.01), child: box),
    );
  }
}

/// Small round language switch (about the size of the logo): shows the letter of the language you will switch to.
class LangButton extends StatelessWidget {
  const LangButton({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(valueListenable: lang, builder: (context, _, __) => _btn());
  }

  Widget _btn() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setLang(isAr ? 'en' : 'ar'),
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0x1FFFFFFF),
          border: Border.all(color: const Color(0x3DFFFFFF)),
        ),
        child: Text(
          isAr ? 'E' : 'ع',
          textAlign: TextAlign.center,
          textHeightBehavior: const TextHeightBehavior(applyHeightToFirstAscent: false, applyHeightToLastDescent: false),
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: isAr ? 14 : 16, color: Th.cream, height: 1.0, leadingDistribution: TextLeadingDistribution.even),
        ),
      ),
    );
  }
}

/// Cream primary button (website's main button).
class CreamButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool busy;
  final double height;
  const CreamButton({super.key, required this.text, this.onTap, this.busy = false, this.height = 58});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Material(
        color: Th.cream,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: busy ? null : onTap,
          child: Center(
            child: busy
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Th.onInk))
                : Text(text, style: const TextStyle(color: Th.onInk, fontWeight: FontWeight.w800, fontSize: 17)),
          ),
        ),
      ),
    );
  }
}
