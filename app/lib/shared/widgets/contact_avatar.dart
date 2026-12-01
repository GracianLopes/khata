import 'package:flutter/material.dart';

import '../../core/utils.dart';

class ContactAvatar extends StatelessWidget {
  const ContactAvatar({super.key, required this.name, this.size = 44});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(name);
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: color.withValues(alpha: 0.16),
      child: Text(
        initials(name),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      ),
    );
  }

  static Color _colorFor(String name) {
    if (name.isEmpty) return const Color(0xFF64748B);
    final hash = name.codeUnits.fold<int>(0, (acc, c) => acc + c);
    final hue = (hash * 47) % 360;
    return HSLColor.fromAHSL(1, hue.toDouble(), 0.5, 0.45).toColor();
  }
}
