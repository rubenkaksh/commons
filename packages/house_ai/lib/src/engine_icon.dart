import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'engine.dart';

/// Distinct icon and tint per opencode agent; unknown agents get a robot.
const Map<String, (IconData, Color)> _juniorIcons = {
  'architect': (Icons.architecture, Color(0xFF6A4FB3)),
  'build': (Icons.construction, Color(0xFFB0681A)),
  'cursor': (Icons.ads_click, Color(0xFF1F6FB2)),
  'flash': (Icons.bolt, Color(0xFFB8860B)),
  'gamer-pro': (Icons.sports_esports, Color(0xFFA0367A)),
  'hunter': (Icons.track_changes, Color(0xFF2E7D4F)),
  'hunter-pro': (Icons.gps_fixed, Color(0xFF1B6B5A)),
  'orchestrator': (Icons.account_tree, Color(0xFF8A4B2A)),
  'research': (Icons.science, Color(0xFF3E5BA9)),
  'scout': (Icons.explore, Color(0xFF2C7A8C)),
  'scribe': (Icons.edit_note, Color(0xFF7A5A2E)),
  'subagent': (Icons.call_split, Color(0xFF5E6B78)),
};

const claudeOrange = Color(0xFFC15F3C);

/// The engine's own icon: a Claude mark with a tier letter for Claude models,
/// a distinct glyph per junior.
class EngineIcon extends StatelessWidget {
  const EngineIcon(this.engine, {super.key, this.size = 22});
  final ChatEngine engine;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Widget icon;
    if (engine.kind == EngineKind.claude) {
      icon = Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: const _ClaudeMarkPainter(claudeOrange),
          ),
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF12222C),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                engine.name[0].toUpperCase(),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      final (data, tint) =
          _juniorIcons[engine.name] ?? (Icons.smart_toy, const Color(0xFF5E6B78));
      icon = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(size * 0.25),
        ),
        child: Icon(data, size: size * 0.72, color: Colors.white),
      );
    }
    return Opacity(
      opacity: engine.available ? 1 : 0.45,
      child: Semantics(label: engine.label, child: icon),
    );
  }
}

/// A radial burst, the shape of the Claude mark.
class _ClaudeMarkPainter extends CustomPainter {
  const _ClaudeMarkPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final p = Paint()
      ..color = color
      ..strokeWidth = r * 0.26
      ..strokeCap = StrokeCap.round;
    const n = 10;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final len = i.isEven ? r * 0.92 : r * 0.7;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (r * 0.18), c + d * len, p);
    }
  }

  @override
  bool shouldRepaint(_ClaudeMarkPainter old) => old.color != color;
}
