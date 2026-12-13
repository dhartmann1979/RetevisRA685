// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Die N8schicht
//
// Zeigt ein Lcd (128x64) als Display mit Rahmen, in der Farbe eines grünlich-grauen Monochrom-LCDs.
import 'package:material_ui/material_ui.dart';

import '../src/lcd.dart';

class LcdView extends StatelessWidget {
  final Lcd lcd;
  const LcdView(this.lcd, {super.key});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: (Lcd.w + 3) / (Lcd.h + 3),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: const Color(0xFF141816), borderRadius: BorderRadius.circular(6)),
          child: CustomPaint(painter: _LcdPainter(lcd)),
        ),
      );
}

class _LcdPainter extends CustomPainter {
  final Lcd lcd;
  _LcdPainter(this.lcd);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFC2CCB6));
    final sx = size.width / Lcd.w, sy = size.height / Lcd.h;
    final on = Paint()..color = const Color(0xFF1A201C);
    for (var y = 0; y < Lcd.h; y++) {
      for (var x = 0; x < Lcd.w; x++) {
        if (lcd.at(x, y)) canvas.drawRect(Rect.fromLTWH(x * sx, y * sy, sx + 0.3, sy + 0.3), on);
      }
    }
  }

  @override
  bool shouldRepaint(_LcdPainter old) => old.lcd != lcd;
}
