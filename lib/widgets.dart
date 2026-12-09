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
  const Glass({super.key, required this.child, this.radius = 28, this.padding = EdgeInsets.zero, this.fill = 0.09, this.border = 0.16});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Color.fromRGBO(255, 255, 255, fill),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Color.fromRGBO(255, 255, 255, border)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Small round language switch: shows the letter of the language you will switch to (E or ع).
class LangButton extends StatelessWidget {
  const LangButton({super.key});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setLang(isAr ? 'en' : 'ar'),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Glass(
          radius: 22,
          child: Center(child: Text(isAr ? 'E' : 'ع', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Th.cream, height: 1.1))),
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
