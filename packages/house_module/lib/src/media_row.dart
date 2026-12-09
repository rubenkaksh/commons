import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

/// Width of a [MediaTile] unless it says otherwise.
const mediaTileWidth = 168.0;

const _hues = [
  Color(0xFFA9540F),
  Color(0xFF2A3270),
  Color(0xFF6B2F8E),
  Color(0xFF17635A),
  Color(0xFF8A2F45),
  Color(0xFF3F5E23),
];

/// One poster: a square picture, a title, an optional subtitle, and optional
/// overlays. Data-agnostic: callers pass plain values.
///
/// The picture is [poster] if given, else [image], else [icon] on a tinted
/// square, else the title's initial. A failing [image] falls back the same way.
class MediaTile extends StatelessWidget {
  const MediaTile({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle = '',
    this.image,
    this.icon,
    this.poster,
    this.badge,
    this.topEnd,
    this.footer,
    this.tooltip = '',
    this.width = mediaTileWidth,
    this.radius = 14,
    this.titleStyle,
    this.subtitleStyle,
  });

  final String title;
  final VoidCallback? onTap;

  /// The line under the title; empty leaves it out.
  final String subtitle;

  final ImageProvider? image;
  final IconData? icon;

  /// A ready-made picture; replaces [image] and [icon].
  final Widget? poster;

  /// A small label at the picture's top start (a rank, "New").
  final String? badge;

  /// A widget at the picture's top end (a star button). Gets its own taps.
  final Widget? topEnd;

  /// A widget under the text (a Run button).
  final Widget? footer;

  /// Empty shows the title.
  final String tooltip;

  final double width;
  final double radius;
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;

  Widget _fallback(BuildContext context) {
    final hue = _hues[title.codeUnits.fold(0, (a, b) => a + b) % _hues.length];
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      key: const ValueKey('media-tile-icon'),
      color: Color.lerp(hue, scheme.surface, 0.86)!,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest.shortestSide * 0.52;
          return Center(
            child: icon != null
                ? Icon(icon, size: size, color: hue)
                : Text(
                    title.isEmpty ? '?' : title.characters.first.toUpperCase(),
                    style: TextStyle(
                      fontSize: size,
                      height: 1,
                      color: hue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          );
        },
      ),
    );
  }

  Widget _picture(BuildContext context) {
    if (poster != null) return poster!;
    final art = image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: art == null
          ? _fallback(context)
          : Image(
              key: const ValueKey('media-tile-image'),
              image: art,
              fit: BoxFit.cover,
              errorBuilder: (ctx, _, _) => _fallback(ctx),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip.isEmpty ? title : tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: SizedBox(
        width: width,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  SizedBox.square(dimension: width, child: _picture(context)),
                  if (badge != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: CircleAvatar(
                        key: const ValueKey('media-tile-badge'),
                        radius: 13,
                        backgroundColor: scheme.surface,
                        child: Text(
                          badge!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  if (topEnd != null)
                    Positioned(right: 4, top: 4, child: topEnd!),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    titleStyle ??
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      subtitleStyle ??
                      TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                ),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }
}

/// A row heading: icon, title and an optional line under it.
class MediaRowHeader extends StatelessWidget {
  const MediaRowHeader({
    super.key,
    required this.icon,
    required this.title,
    this.note = '',
    this.titleStyle,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String note;
  final TextStyle? titleStyle;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: iconColor ?? scheme.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  style:
                      titleStyle ??
                      Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          if (note.isNotEmpty)
            Text(
              note,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

/// A sideways strip of tiles. A mouse can drag it as well as a trackpad.
class MediaTileStrip extends StatefulWidget {
  const MediaTileStrip({super.key, required this.children, this.spacing = 14});

  final List<Widget> children;
  final double spacing;

  @override
  State<MediaTileStrip> createState() => _MediaTileStripState();
}

class _MediaTileStripState extends State<MediaTileStrip> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context).copyWith(
      scrollbars: false,
      dragDevices: PointerDeviceKind.values.toSet(),
    ),
    child: Scrollbar(
      controller: _controller,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: widget.spacing,
          children: widget.children,
        ),
      ),
    ),
  );
}

/// A titled horizontal row of [MediaTile]s. With no [tiles] it shows
/// [emptyMessage] under the heading instead of a blank strip.
class MediaRow extends StatelessWidget {
  const MediaRow({
    super.key,
    required this.icon,
    required this.title,
    required this.tiles,
    this.note = '',
    this.emptyMessage = 'Nothing here yet.',
    this.emptyIcon = Icons.inbox_outlined,
    this.titleStyle,
  });

  final IconData icon;
  final String title;
  final String note;
  final List<Widget> tiles;
  final String emptyMessage;
  final IconData emptyIcon;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaRowHeader(
          icon: icon,
          title: title,
          note: note,
          titleStyle: titleStyle,
        ),
        if (tiles.isEmpty)
          Container(
            key: const ValueKey('media-row-empty'),
            constraints: const BoxConstraints(minHeight: 120),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(emptyIcon, size: 32, color: scheme.onSurfaceVariant),
                const SizedBox(height: 8),
                Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          MediaTileStrip(children: tiles),
      ],
    );
  }
}
