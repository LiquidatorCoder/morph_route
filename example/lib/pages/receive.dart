import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets.dart';

// Broken in the middle so it never wraps unevenly.
const _address = 'MR4K 9QF2 7XHD\n3NWA 8PLC 5TEV';

class ReceivePage extends StatelessWidget {
  const ReceivePage({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: BottomAction(
        child: FilledButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: _address.replaceAll('\n', ' ')));
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(content: Text('Address copied')));
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copy address'),
        ),
      ),
      body: PageBody(
        title: 'Receive',
        onClose: onClose,
        children: [
          CardBox(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 224),
                    child: const AspectRatio(
                      aspectRatio: 1,
                      child: DecoratedBox(
                        // Dark on white in both themes, like a printed code.
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.all(Radius.circular(16)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CustomPaint(painter: _CodePainter()),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Label('Your address (demo, not scannable)'),
                const SizedBox(height: 4),
                const Text(
                  _address,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, fontFeatures: tabularFigures),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A fixed pattern that reads as a scan code: three corner squares and noise.
class _CodePainter extends CustomPainter {
  const _CodePainter();

  static const _cells = 25;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.shortestSide / _cells;
    final paint = Paint()..color = Palette.light.ink;
    final random = math.Random(7);

    void square(int x, int y, int side, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x * cell, y * cell, side * cell, side * cell), Radius.circular(cell)),
      Paint()..color = color,
    );

    const corners = [(0, 0), (_cells - 7, 0), (0, _cells - 7)];
    for (var y = 0; y < _cells; y++) {
      for (var x = 0; x < _cells; x++) {
        final filled = random.nextBool();
        final reserved = corners.any((c) => x >= c.$1 - 1 && x <= c.$1 + 7 && y >= c.$2 - 1 && y <= c.$2 + 7);
        if (filled && !reserved) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
      }
    }
    for (final (x, y) in corners) {
      square(x, y, 7, Palette.light.ink);
      square(x + 1, y + 1, 5, Colors.white);
      square(x + 2, y + 2, 3, Palette.accent);
    }
  }

  @override
  bool shouldRepaint(_CodePainter oldDelegate) => false;
}
