import 'package:flutter/material.dart';

/// Colours the chat panel paints with. Apps map their own palette to this.
class ChatPalette {
  const ChatPalette({
    required this.panel,
    required this.panel2,
    required this.ink,
    required this.ink2,
    required this.line,
    required this.accent,
    required this.accentInk,
    required this.amberBg,
    required this.amberInk,
    required this.red,
    required this.redBg,
    required this.redInk,
  });

  final Color panel, panel2, ink, ink2, line;
  final Color accent, accentInk;
  final Color amberBg, amberInk;
  final Color red, redBg, redInk;

  static const light = ChatPalette(
    panel: Color(0xFFF8FAFB),
    panel2: Color(0xFFEEF3F5),
    ink: Color(0xFF12222C),
    ink2: Color(0xFF4A5C67),
    line: Color(0xFFCDD8DE),
    accent: Color(0xFF0D2B3A),
    accentInk: Color(0xFFEAF3F7),
    amberBg: Color(0xFFF8D9B5),
    amberInk: Color(0xFF7A3B00),
    red: Color(0xFFB3201C),
    redBg: Color(0xFFF4C9C5),
    redInk: Color(0xFF7A1411),
  );
}
