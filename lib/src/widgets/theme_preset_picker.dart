import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/presets/theme_preset.dart';
import '../theme/presets/theme_presets.dart';

// Design tokens for the picker, kept in one place (4dp base scale).

abstract final class _Space {
  static const double hairline = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;

  /// Gap above a section heading; deliberately larger than the gap below it.
  static const double section = 40;
}

abstract final class _Radius {
  static const double card = 16;
  static const double pill = 999;
}

abstract final class _Size {
  /// Narrowest a card may get before the grid drops a column; keeps every
  /// role label in the swatch strip unclipped.
  static const double minCardWidth = 280;
  static const double roleBand = 64;
  static const double toneBand = 24;
  static const double badge = 24;
  static const double badgeIcon = 16;
  static const double badgeRing = 2;
  static const double restBorder = 1;
  static const double selectedBorder = 2;
  static const double focusRing = 3;
  static const double focusGap = 2;
}

abstract final class _Tone {
  /// Primary wash laid over a selected card's surface.
  static const double selectedWash = 0.08;
  static const double hoverShadow = 0.08;
  static const double selectedShadow = 0.14;
  static const double ambientShadow = 0.06;
}

abstract final class _Motion {
  static const Duration state = Duration(milliseconds: 200);
  static const Curve curve = Curves.easeOutCubic;

  /// Scale the selected badge grows from.
  static const double badgeFrom = 0.6;

  static Duration of(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : state;
}

/// A titled section of presets inside a [ThemePresetPicker].
@immutable
class ThemePresetGroup {
  const ThemePresetGroup({
    required this.title,
    required this.presets,
    this.description,
  });

  final String title;
  final String? description;
  final List<ThemePreset> presets;

  /// [ThemePreset.source] of the curated `flex_color_scheme` sets.
  static const String flexSource = 'flex_color_scheme';

  /// Workspace palettes first, then the `flex_color_scheme` sets. Empty
  /// groups are left out.
  static List<ThemePresetGroup> defaultsFor(List<ThemePreset> presets) {
    final List<ThemePreset> workspace = <ThemePreset>[
      for (final ThemePreset p in presets)
        if (p.source != flexSource) p,
    ];
    final List<ThemePreset> flex = <ThemePreset>[
      for (final ThemePreset p in presets)
        if (p.source == flexSource) p,
    ];
    return <ThemePresetGroup>[
      if (workspace.isNotEmpty)
        ThemePresetGroup(
          title: 'Workspace palettes',
          description: 'Palettes already used by apps in this workspace.',
          presets: workspace,
        ),
      if (flex.isNotEmpty)
        ThemePresetGroup(
          title: 'Flex color schemes',
          description: 'Curated open-source schemes from flex_color_scheme.',
          presets: flex,
        ),
    ];
  }
}

/// Scrollable, sectioned grid of selectable [ThemePreset]s.
///
/// Each card leads with a strip of the preset's own colour roles (primary,
/// secondary, tertiary and their container tones) for [brightness]; the card
/// chrome follows the ambient [Theme], so a host that themes itself with the
/// selected preset previews that preset everywhere.
class ThemePresetPicker extends StatelessWidget {
  const ThemePresetPicker({
    super.key,
    required this.selectedId,
    required this.onSelected,
    this.brightness = Brightness.light,
    this.presets,
    this.groups,
    this.header,
    this.padding = const EdgeInsets.all(_Space.lg),
    this.controller,
  });

  final String? selectedId;
  final ValueChanged<ThemePreset> onSelected;
  final Brightness brightness;

  /// Defaults to [ThemePresets.all]; grouped with
  /// [ThemePresetGroup.defaultsFor]. Ignored when [groups] is set.
  final List<ThemePreset>? presets;

  /// Explicit sections, shown in order.
  final List<ThemePresetGroup>? groups;

  /// Scrolls with the grid, above the first section.
  final Widget? header;
  final EdgeInsetsGeometry padding;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final List<ThemePresetGroup> sections = <ThemePresetGroup>[
      for (final ThemePresetGroup g
          in groups ??
              ThemePresetGroup.defaultsFor(presets ?? ThemePresets.all))
        if (g.presets.isNotEmpty) g,
    ];
    // The header shares the grid's inset so both start on the same edge.
    final EdgeInsets inset = padding.resolve(Directionality.of(context));
    return CustomScrollView(
      controller: controller,
      slivers: <Widget>[
        if (header != null)
          SliverPadding(
            padding: inset.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(child: header),
          ),
        SliverPadding(
          padding: header == null ? inset : inset.copyWith(top: 0),
          sliver: SliverList.list(
            children: <Widget>[
              for (int i = 0; i < sections.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : _Space.section),
                  child: _PresetSection(
                    group: sections[i],
                    selectedId: selectedId,
                    brightness: brightness,
                    onSelected: onSelected,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PresetSection extends StatelessWidget {
  const _PresetSection({
    required this.group,
    required this.selectedId,
    required this.brightness,
    required this.onSelected,
  });

  final ThemePresetGroup group;
  final String? selectedId;
  final Brightness brightness;
  final ValueChanged<ThemePreset> onSelected;

  @override
  Widget build(BuildContext context) {
    final List<ThemePreset> items = group.presets;
    // A source shared by the whole section is said once, by its heading.
    final bool sharedSource = items
        .every((ThemePreset p) => p.source == items.first.source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SectionHeader(group: group),
        const SizedBox(height: _Space.lg),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final int columns = math.max(
              1,
              ((constraints.maxWidth + _Space.lg) /
                      (_Size.minCardWidth + _Space.lg))
                  .floor(),
            );
            final List<Widget> rows = <Widget>[];
            for (int start = 0; start < items.length; start += columns) {
              rows.add(
                Padding(
                  padding: EdgeInsets.only(top: start == 0 ? 0 : _Space.lg),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (int col = 0; col < columns; col++) ...<Widget>[
                          if (col > 0) const SizedBox(width: _Space.lg),
                          Expanded(
                            child: start + col < items.length
                                ? _PresetCard(
                                    preset: items[start + col],
                                    brightness: brightness,
                                    showSource: !sharedSource,
                                    selected:
                                        items[start + col].id == selectedId,
                                    onTap: () => onSelected(items[start + col]),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }
            return Column(children: rows);
          },
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.group});

  final ThemePresetGroup group;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme c = theme.colorScheme;
    final int count = group.presets.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          header: true,
          label: '${group.title}, $count ${count == 1 ? 'preset' : 'presets'}',
          excludeSemantics: true,
          child: Row(
            children: <Widget>[
              Flexible(
                child: Text(
                  group.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: c.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: _Space.sm),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(_Radius.pill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _Space.sm,
                    vertical: _Space.hairline,
                  ),
                  child: Text(
                    '$count',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: c.onSurfaceVariant,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (group.description != null) ...<Widget>[
          const SizedBox(height: _Space.xs),
          Text(
            group.description!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: c.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _PresetCard extends StatefulWidget {
  const _PresetCard({
    required this.preset,
    required this.brightness,
    required this.showSource,
    required this.selected,
    required this.onTap,
  });

  final ThemePreset preset;
  final Brightness brightness;
  final bool showSource;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_PresetCard> createState() => _PresetCardState();
}

class _PresetCardState extends State<_PresetCard> {
  bool _hovered = false;
  bool _focused = false;

  String get _meta => widget.showSource
      ? '${widget.preset.source} · ${widget.preset.id}'
      : widget.preset.id;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final Duration duration = _Motion.of(context);
    final bool selected = widget.selected;
    final bool showFocus =
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final BorderRadius radius = BorderRadius.circular(_Radius.card);

    final Color background = selected
        ? Color.alphaBlend(
            c.primary.withValues(alpha: _Tone.selectedWash),
            c.surfaceContainerLow,
          )
        : c.surfaceContainerLow;
    final Color borderColor = selected
        ? c.primary
        : _hovered
        ? c.outline
        : c.outlineVariant;
    final List<BoxShadow> shadow = selected
        ? <BoxShadow>[
            BoxShadow(
              color: c.shadow.withValues(alpha: _Tone.selectedShadow),
              offset: const Offset(0, _Space.xs),
              blurRadius: _Space.lg,
            ),
            BoxShadow(
              color: c.shadow.withValues(alpha: _Tone.ambientShadow),
              offset: const Offset(0, 1),
              blurRadius: _Space.xs,
            ),
          ]
        : _hovered
        ? <BoxShadow>[
            BoxShadow(
              color: c.shadow.withValues(alpha: _Tone.hoverShadow),
              offset: const Offset(0, _Space.hairline),
              blurRadius: _Space.sm,
            ),
          ]
        : const <BoxShadow>[];

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '${widget.preset.name}, $_meta. ${widget.preset.description}',
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: <Widget>[
          AnimatedContainer(
            duration: duration,
            curve: _Motion.curve,
            decoration: BoxDecoration(
              color: background,
              borderRadius: radius,
              boxShadow: shadow,
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: borderColor,
                width: selected ? _Size.selectedBorder : _Size.restBorder,
              ),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                fit: StackFit.passthrough,
                children: <Widget>[
                  ExcludeSemantics(
                    child: _CardContent(
                      preset: widget.preset,
                      scheme: widget.preset.schemeFor(widget.brightness),
                      meta: _meta,
                    ),
                  ),
                  Positioned.fill(
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        key: ValueKey<String>('preset_${widget.preset.id}'),
                        onTap: widget.onTap,
                        onHover: (bool v) => setState(() => _hovered = v),
                        onFocusChange: (bool v) =>
                            setState(() => _focused = v),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (showFocus)
            Positioned(
              left: -(_Size.focusGap + _Size.focusRing),
              top: -(_Size.focusGap + _Size.focusRing),
              right: -(_Size.focusGap + _Size.focusRing),
              bottom: -(_Size.focusGap + _Size.focusRing),
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: c.onSurface,
                      width: _Size.focusRing,
                    ),
                    borderRadius: BorderRadius.circular(
                      _Radius.card + _Size.focusGap + _Size.focusRing,
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            top: _Space.sm,
            right: _Space.sm,
            child: IgnorePointer(
              child: _SelectedBadge(visible: selected, duration: duration),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardContent extends StatelessWidget {
  const _CardContent({
    required this.preset,
    required this.scheme,
    required this.meta,
  });

  final ThemePreset preset;
  final ColorScheme scheme;
  final String meta;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme c = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SwatchStrip(scheme: scheme),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            _Space.lg,
            _Space.md,
            _Space.lg,
            _Space.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                preset.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: c.onSurface,
                ),
              ),
              const SizedBox(height: _Space.hairline),
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: c.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: _Space.sm),
              Text(
                preset.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: c.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The preset's accent roles as labelled blocks: primary leads at the widest
/// share, each role sits on its container tone.
class _SwatchStrip extends StatelessWidget {
  const _SwatchStrip({required this.scheme});

  /// Width shares of the primary and the two supporting roles.
  static const int _leadFlex = 3;
  static const int _supportFlex = 2;

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    Widget block(Color color, String? label, Color on, TextStyle? style) {
      return ColoredBox(
        color: color,
        child: label == null
            ? const SizedBox.expand()
            : Align(
                alignment: AlignmentDirectional.bottomStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _Space.sm,
                    vertical: _Space.xs,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: style?.copyWith(color: on),
                  ),
                ),
              ),
      );
    }

    Widget band(double height, List<(int, Widget)> blocks) {
      return SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (int flex, Widget child) in blocks)
              Expanded(flex: flex, child: child),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        band(_Size.roleBand, <(int, Widget)>[
          (
            _leadFlex,
            block(
              scheme.primary,
              'Primary',
              scheme.onPrimary,
              text.labelMedium,
            ),
          ),
          (
            _supportFlex,
            block(
              scheme.secondary,
              'Secondary',
              scheme.onSecondary,
              text.labelMedium,
            ),
          ),
          (
            _supportFlex,
            block(
              scheme.tertiary,
              'Tertiary',
              scheme.onTertiary,
              text.labelMedium,
            ),
          ),
        ]),
        band(_Size.toneBand, <(int, Widget)>[
          (
            _leadFlex,
            block(
              scheme.primaryContainer,
              'Containers',
              scheme.onPrimaryContainer,
              text.labelSmall,
            ),
          ),
          (
            _supportFlex,
            block(
              scheme.secondaryContainer,
              null,
              scheme.onSecondaryContainer,
              null,
            ),
          ),
          (
            _supportFlex,
            block(
              scheme.tertiaryContainer,
              null,
              scheme.onTertiaryContainer,
              null,
            ),
          ),
        ]),
      ],
    );
  }
}

class _SelectedBadge extends StatelessWidget {
  const _SelectedBadge({required this.visible, required this.duration});

  final bool visible;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: duration,
      curve: _Motion.curve,
      child: AnimatedScale(
        scale: visible ? 1 : _Motion.badgeFrom,
        duration: duration,
        curve: _Motion.curve,
        child: Container(
          width: _Size.badge,
          height: _Size.badge,
          decoration: BoxDecoration(
            color: c.primary,
            shape: BoxShape.circle,
            border: Border.all(color: c.surface, width: _Size.badgeRing),
          ),
          child: Icon(Icons.check, size: _Size.badgeIcon, color: c.onPrimary),
        ),
      ),
    );
  }
}
