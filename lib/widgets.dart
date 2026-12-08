import 'package:flutter/material.dart';
import 'strings.dart';
import 'theme.dart';

/// Small AR / EN switch, same idea as the website's top bar.
class LangButton extends StatelessWidget {
  const LangButton({super.key});
  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => lang.value = isAr ? 'en' : 'ar',
      style: TextButton.styleFrom(
        foregroundColor: Th.ink,
        backgroundColor: Th.chip,
        minimumSize: const Size(44, 36),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: Text(isAr ? 'EN' : 'ع', style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }
}
