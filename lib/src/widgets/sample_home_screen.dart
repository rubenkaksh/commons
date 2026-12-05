import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Home screen of a freshly forked app, used to preview theme presets.
///
/// Follows the "Compact/Home" screen of the forkable design language: a large
/// app bar on a top-level destination (no back arrow), a "Getting started"
/// hero, project cards of one style, the theme's colour roles and a
/// navigation bar. Colours and type come only from the ambient [Theme], so it
/// previews any preset; every text sets its on-colour explicitly so it stays
/// legible on whichever surface it sits.
class SampleHomeScreen extends StatefulWidget {
  const SampleHomeScreen({super.key});

  @override
  State<SampleHomeScreen> createState() => _SampleHomeScreenState();
}

/// M3 4dp spacing grid.
abstract final class _Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double x3l = 32;
  static const double x4l = 40;
  static const double x5l = 48;
  static const double x7l = 56;
}

/// M3 shape scale corner radii.
abstract final class _Radius {
  static const double medium = 12;
}

/// Semantic spacing and component sizes of this screen, on the [_Space] grid.
abstract final class _Layout {
  /// Side margin of the compact window class.
  static const double gutter = _Space.lg;

  static const double contentTop = _Space.sm;
  static const double contentBottom = _Space.xxl;

  /// Before a section label, and between the label and its content.
  static const double sectionGap = _Space.xxl;
  static const double headingGap = _Space.md;

  /// Between equivalent siblings: cards in a row, swatches.
  static const double siblingGap = _Space.md;

  /// Between a title and its supporting text.
  static const double textGap = _Space.xs;

  static const double heroPadding = _Space.xl;
  static const double heroIconGap = _Space.lg;
  static const double heroActionsGap = _Space.lg;
  static const double actionGap = _Space.sm;
  static const double heroTileSize = _Space.x5l;
  static const double heroIconSize = _Space.xxl;

  static const double cardPadding = _Space.lg;
  static const double cardIconGap = _Space.md;
  static const double cardTileSize = _Space.x4l;
  static const double cardIconSize = _Space.xl;

  static const double swatchRoleHeight = _Space.x7l;
  static const double swatchContainerHeight = _Space.x3l;
  static const double swatchInset = _Space.md;

  /// M3 medium shape: icon tiles, swatches, and cards when the theme sets no
  /// card shape.
  static const BorderRadius mediumRadius = BorderRadius.all(
    Radius.circular(_Radius.medium),
  );
}

class _SampleHomeScreenState extends State<SampleHomeScreen> {
  int _destination = 0;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          const _HomeAppBar(),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              _Layout.gutter,
              _Layout.contentTop,
              _Layout.gutter,
              _Layout.contentBottom,
            ),
            sliver: SliverList.list(
              children: const <Widget>[
                _GettingStartedCard(),
                SizedBox(height: _Layout.sectionGap),
                _SectionLabel('Your project'),
                SizedBox(height: _Layout.headingGap),
                _ProjectCards(),
                SizedBox(height: _Layout.sectionGap),
                _SectionLabel('Palette'),
                SizedBox(height: _Layout.headingGap),
                _Palette(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _destination,
        onDestinationSelected: (int i) => setState(() => _destination = i),
        animationDuration: reduceMotion ? Duration.zero : null,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

/// Large top app bar: a headline-sized "Home" that shrinks into the toolbar
/// on scroll. Home is a top-level destination, so there is no leading icon.
class _HomeAppBar extends StatelessWidget {
  const _HomeAppBar();

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    // M3 large variant: 64dp collapsed, 152dp expanded, headlineMedium title.
    return SliverAppBar.large(
      pinned: true,
      automaticallyImplyLeading: false,
      title: Text('Home', style: TextStyle(color: c.onSurface)),
      actions: <Widget>[
        IconButton(
          tooltip: 'Search',
          onPressed: () {},
          icon: const Icon(Icons.search),
        ),
        IconButton(
          tooltip: 'Account',
          onPressed: () {},
          icon: const Icon(Icons.account_circle_outlined),
        ),
      ],
    );
  }
}

/// The one high-emphasis block: tonal container (neutral when the scheme has
/// no distinct one), primary icon tile, headline, supporting text, a filled
/// primary action and a quiet dismiss.
class _GettingStartedCard extends StatelessWidget {
  const _GettingStartedCard();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme c = theme.colorScheme;
    final TextTheme text = theme.textTheme;
    // M3 sets the primary action on the primary container. Some schemes (the
    // shadcn ports, for one) make the two nearly equal, which would hide the
    // button and the icon tile, so those get the highest neutral container.
    final bool tonal =
        _contrast(c.primary, c.primaryContainer) >= _minControlContrast;
    final Color container = tonal
        ? c.primaryContainer
        : c.surfaceContainerHighest;
    final Color onContainer = tonal ? c.onPrimaryContainer : c.onSurface;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: container,
      shape: _cardShape(theme),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(_Layout.heroPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _IconTile(
              icon: Icons.fork_right,
              size: _Layout.heroTileSize,
              iconSize: _Layout.heroIconSize,
              background: c.primary,
              foreground: c.onPrimary,
            ),
            const SizedBox(height: _Layout.heroIconGap),
            Semantics(
              header: true,
              container: true,
              child: Text(
                'Getting started',
                style: text.titleLarge?.copyWith(color: onContainer),
              ),
            ),
            const SizedBox(height: _Layout.textGap),
            Text(
              'Fork the template, rename the package, then pick a theme.',
              style: text.bodyMedium?.copyWith(color: onContainer),
            ),
            const SizedBox(height: _Layout.heroActionsGap),
            Wrap(
              spacing: _Layout.actionGap,
              runSpacing: _Layout.actionGap,
              children: <Widget>[
                FilledButton(
                  onPressed: () {},
                  child: const Text('Start setup'),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: onContainer),
                  onPressed: () {},
                  child: const Text('Not now'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Text(
        label,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Two equal-height secondary cards; the theme card reports the typeface the
/// ambient theme actually uses, on a line of its own so it never breaks
/// mid-name.
class _ProjectCards extends StatelessWidget {
  const _ProjectCards();

  @override
  Widget build(BuildContext context) {
    final String? family = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final String typeface = family == null
        ? 'System font'
        : family.split('/').last;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _Layout.siblingGap,
        children: <Widget>[
          Expanded(
            child: _ProjectCard(
              icon: Icons.palette_outlined,
              title: 'Theme',
              supporting: '$typeface\nMaterial 3',
            ),
          ),
          const Expanded(
            child: _ProjectCard(
              icon: Icons.extension_outlined,
              title: 'Features',
              supporting: 'Auth, home and theme preview',
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.icon,
    required this.title,
    required this.supporting,
  });

  final IconData icon;
  final String title;
  final String supporting;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme c = theme.colorScheme;
    final TextTheme text = theme.textTheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: c.surface,
      shape: _cardShape(theme, side: BorderSide(color: c.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.all(_Layout.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _IconTile(
                  icon: icon,
                  size: _Layout.cardTileSize,
                  iconSize: _Layout.cardIconSize,
                  background: c.secondaryContainer,
                  foreground: c.onSecondaryContainer,
                ),
                const SizedBox(height: _Layout.cardIconGap),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(color: c.onSurface),
                ),
                const SizedBox(height: _Layout.textGap),
                Text(
                  supporting,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(color: c.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

typedef _Role = ({
  String name,
  Color color,
  Color onColor,
  Color container,
  Color onContainer,
});

/// Primary, secondary and tertiary roles with their containers, each label
/// set in its paired on-colour.
class _Palette extends StatelessWidget {
  const _Palette();

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final List<_Role> roles = <_Role>[
      (
        name: 'Primary',
        color: c.primary,
        onColor: c.onPrimary,
        container: c.primaryContainer,
        onContainer: c.onPrimaryContainer,
      ),
      (
        name: 'Secondary',
        color: c.secondary,
        onColor: c.onSecondary,
        container: c.secondaryContainer,
        onContainer: c.onSecondaryContainer,
      ),
      (
        name: 'Tertiary',
        color: c.tertiary,
        onColor: c.onTertiary,
        container: c.tertiaryContainer,
        onContainer: c.onTertiaryContainer,
      ),
    ];
    return Row(
      spacing: _Layout.siblingGap,
      children: <Widget>[
        for (final _Role role in roles) Expanded(child: _Swatch(role: role)),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.role});

  final _Role role;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextTheme text = theme.textTheme;
    return Semantics(
      label: '${role.name} colour and container',
      excludeSemantics: true,
      child: DecoratedBox(
        // Hairline keeps pale containers distinct from the page.
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: RoundedRectangleBorder(
            borderRadius: _Layout.mediumRadius,
            side: BorderSide(
              color: theme.colorScheme.outlineVariant,
              strokeAlign: BorderSide.strokeAlignInside,
            ),
          ),
        ),
        child: ClipRRect(
          borderRadius: _Layout.mediumRadius,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _SwatchBand(
                height: _Layout.swatchRoleHeight,
                color: role.color,
                alignment: AlignmentDirectional.bottomStart,
                padding: const EdgeInsets.all(_Layout.swatchInset),
                label: role.name,
                style: text.labelLarge?.copyWith(color: role.onColor),
              ),
              _SwatchBand(
                height: _Layout.swatchContainerHeight,
                color: role.container,
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(
                  horizontal: _Layout.swatchInset,
                ),
                label: 'Container',
                style: text.labelMedium?.copyWith(color: role.onContainer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwatchBand extends StatelessWidget {
  const _SwatchBand({
    required this.height,
    required this.color,
    required this.alignment,
    required this.padding,
    required this.label,
    required this.style,
  });

  final double height;
  final Color color;
  final AlignmentGeometry alignment;
  final EdgeInsetsGeometry padding;
  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      color: color,
      alignment: alignment,
      padding: padding,
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: _Layout.mediumRadius,
        ),
        child: Center(
          child: Icon(icon, size: iconSize, color: foreground),
        ),
      ),
    );
  }
}

/// WCAG 2.1 SC 1.4.11: least contrast of a control against what surrounds it.
const double _minControlContrast = 3;

/// WCAG contrast ratio of two opaque colours, from 1 to 21.
double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// The theme's card shape (the design system flattens all card variants to
/// one shape) with an optional outline.
ShapeBorder _cardShape(ThemeData theme, {BorderSide side = BorderSide.none}) {
  final ShapeBorder? themed = theme.cardTheme.shape;
  final OutlinedBorder base = themed is OutlinedBorder
      ? themed
      : const RoundedRectangleBorder(borderRadius: _Layout.mediumRadius);
  return base.copyWith(side: side);
}
