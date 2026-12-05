import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, PointerDeviceKind;

import 'package:flutter/material.dart';

import '../theme/component_themes.dart';
import '../theme/presets/theme_preset.dart';
import '../theme/typography.dart';

/// Renders [screen] on a phone mock-up, themed with [preset].
///
/// The screen runs in its own nested [MaterialApp] laid out at [phoneSize],
/// with a status bar and gesture navigation insets, so it behaves like a real
/// app screen (navigation, overlays, safe areas) while the surrounding UI is
/// unaffected. The phone scales down to fit the space it is given, never up,
/// and a caption names the preset, the mode and the scale.
///
/// Changing [preset] or [brightness] morphs the theme in place, keeping the
/// screen's state; with [MediaQueryData.disableAnimations] it switches at
/// once.
class ThemePresetScreenPreview extends StatelessWidget {
  const ThemePresetScreenPreview({
    super.key,
    required this.preset,
    required this.brightness,
    required this.screen,
    this.fontFamily,
  });

  /// Logical size of the previewed phone screen (an Android phone).
  static const Size phoneSize = Size(412, 917);

  final ThemePreset preset;
  final Brightness brightness;
  final Widget screen;

  /// Font family the previewed app bundles, e.g. `'Montserrat'`.
  ///
  /// Applied to the text theme before the component themes are built, so
  /// buttons, app bars and navigation labels use it too. The host app must
  /// bundle the font. `null` keeps the design-system default.
  final String? fontFamily;

  ThemeData _deviceTheme() {
    final String? family = fontFamily;
    final ThemeData base;
    if (family == null) {
      base = preset.themeFor(brightness);
    } else {
      // Same assembly as ThemePreset.themeFor, with the family applied first.
      final ColorScheme scheme = preset.schemeFor(brightness);
      base = ComponentThemes.build(
        colorScheme: scheme,
        textTheme: AppTypography.textTheme(scheme).apply(fontFamily: family),
        brightness: brightness,
      );
    }
    // A phone preview: Android conventions and 48dp touch targets, even when
    // the host runs on desktop or the web.
    return base.copyWith(
      platform: TargetPlatform.android,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }

  InlineSpan _caption(ThemeData host, int percent) {
    final String mode = brightness == Brightness.light ? 'Light' : 'Dark';
    return TextSpan(
      children: <InlineSpan>[
        TextSpan(
          text: preset.name,
          style: host.textTheme.labelLarge?.copyWith(
            color: host.colorScheme.onSurface,
          ),
        ),
        TextSpan(
          text:
              ' · $mode · ${phoneSize.width.round()} × '
              '${phoneSize.height.round()} dp · $percent%',
          style: host.textTheme.bodyMedium?.copyWith(
            color: host.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData host = Theme.of(context);
    final MediaQueryData hostMedia =
        MediaQuery.maybeOf(context) ?? const MediaQueryData();
    final ColorScheme hardware = preset.schemeFor(Brightness.dark);

    final Widget app = MediaQuery(
      data: hostMedia.copyWith(
        size: phoneSize,
        padding: _Phone.systemBars,
        viewPadding: _Phone.systemBars,
        viewInsets: EdgeInsets.zero,
        platformBrightness: brightness,
        displayFeatures: const <DisplayFeature>[],
      ),
      child: MaterialApp(
        // A different screen needs a fresh navigator; a preset change does
        // not, so the screen keeps its state while the theme morphs.
        key: ValueKey<Type>(screen.runtimeType),
        debugShowCheckedModeBanner: false,
        theme: _deviceTheme(),
        themeAnimationStyle: hostMedia.disableAnimations
            ? AnimationStyle.noAnimation
            : _Phone.themeMotion,
        scrollBehavior: const _TouchScrollBehavior(),
        builder: (BuildContext context, Widget? child) =>
            _SystemBars(camera: hardware.surfaceContainerLowest, child: child),
        home: screen,
      ),
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label:
          '${preset.name}, '
          '${brightness == Brightness.light ? 'light' : 'dark'} mode, '
          'phone preview',
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          // The one-line caption is measured first; the phone gets the rest.
          final double captionHeight = _lineHeight(
            context,
            _caption(host, _Phone.captionMeasurePercent),
          );
          final double reserved = _Phone.captionGap + captionHeight;
          final bool showCaption =
              !box.hasBoundedHeight || box.maxHeight > reserved;
          final double scale = _fitScale(box, showCaption ? reserved : 0);
          final int percent = (scale * 100).round();
          return Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              SizedBox.fromSize(
                size: _Phone.frameSize * scale,
                child: _PhoneFrame(
                  scale: scale,
                  hardware: hardware,
                  shadow: host.colorScheme.shadow,
                  child: app,
                ),
              ),
              if (showCaption) ...<Widget>[
                const SizedBox(height: _Phone.captionGap),
                SizedBox(
                  height: captionHeight,
                  child: ExcludeSemantics(
                    child: Text.rich(
                      _caption(host, percent),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// Largest scale, at most 100%, at which the frame fits [box] above
  /// [reserved] logical pixels.
  static double _fitScale(BoxConstraints box, double reserved) {
    final double byWidth = box.maxWidth / _Phone.frameSize.width;
    final double byHeight =
        (box.maxHeight - reserved) / _Phone.frameSize.height;
    final double scale = math.min(1, math.min(byWidth, byHeight));
    return math.max(0, scale);
  }

  /// Height of [span] laid out as one line the way [Text.rich] would here.
  static double _lineHeight(BuildContext context, InlineSpan span) {
    final DefaultTextStyle inherited = DefaultTextStyle.of(context);
    final TextPainter painter = TextPainter(
      text: TextSpan(style: inherited.style, children: <InlineSpan>[span]),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      textHeightBehavior:
          DefaultTextHeightBehavior.maybeOf(context) ??
          inherited.textHeightBehavior,
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final double height = painter.height;
    painter.dispose();
    return height;
  }
}

/// M3 4dp spacing grid.
abstract final class _Space {
  static const double xs = 4;
  static const double md = 12;
  static const double lg = 16;
  static const double xxl = 24;
  static const double x24l = 96;
}

/// M3 shape scale corner radii.
abstract final class _Radius {
  static const double extraLarge = 28;
}

/// Geometry and motion of the phone mock-up, in logical pixels at 100%.
abstract final class _Phone {
  static const double bezel = _Space.md;

  /// Screen corners use the M3 extra-large shape; the body follows them.
  static const double screenRadius = _Radius.extraLarge;
  static const double outerRadius = screenRadius + bezel;

  static final Size frameSize =
      ThemePresetScreenPreview.phoneSize + const Offset(2 * bezel, 2 * bezel);

  /// Resting elevation of the device at 100% (M3 level 5).
  static const double elevation = 12;

  static const double statusBarHeight = _Space.xxl;
  static const double gestureBarHeight = _Space.xxl;
  static const EdgeInsets systemBars = EdgeInsets.only(
    top: statusBarHeight,
    bottom: gestureBarHeight,
  );
  static const double statusBarInset = _Space.xxl;
  static const double statusIconSize = _Space.lg;
  static const double statusIconGap = _Space.xs;
  static const double cameraSize = _Space.md;
  static const Size gestureHandle = Size(_Space.x24l, _Space.xs);

  static const double captionGap = _Space.md;

  /// Widest scale the caption shows ("100%"), measured to reserve its line.
  static const int captionMeasurePercent = 100;

  static const AnimationStyle themeMotion = AnimationStyle(
    duration: Durations.short4,
    curve: Easing.standard,
  );
}

/// Device body: a bezel in the preset's dark neutrals (the same hardware in
/// light and dark mode) with a rim and an elevation shadow scaled with it.
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({
    required this.scale,
    required this.hardware,
    required this.shadow,
    required this.child,
  });

  final double scale;
  final ColorScheme hardware;
  final Color shadow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PhysicalShape(
      clipper: ShapeBorderClipper(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_Phone.outerRadius * scale),
        ),
      ),
      elevation: _Phone.elevation * scale,
      color: hardware.surfaceContainerHigh,
      shadowColor: shadow,
      clipBehavior: Clip.antiAlias,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: _Phone.frameSize,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.all(
                  Radius.circular(_Phone.outerRadius),
                ),
                side: BorderSide(
                  color: hardware.outlineVariant,
                  strokeAlign: BorderSide.strokeAlignInside,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(_Phone.bezel),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(
                  Radius.circular(_Phone.screenRadius),
                ),
                child: SizedBox.fromSize(
                  size: ThemePresetScreenPreview.phoneSize,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Status bar, camera cut-out and gesture handle drawn over the app, in the
/// app's own theme colours. Decorative: no hits, no semantics.
class _SystemBars extends StatelessWidget {
  const _SystemBars({required this.camera, required this.child});

  final Color camera;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme c = theme.colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child ?? const SizedBox.shrink(),
        PositionedDirectional(
          top: 0,
          start: 0,
          end: 0,
          height: _Phone.statusBarHeight,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: DefaultTextStyle(
                style: (theme.textTheme.labelLarge ?? const TextStyle())
                    .copyWith(color: c.onSurface),
                child: IconTheme(
                  data: IconThemeData(
                    color: c.onSurface,
                    size: _Phone.statusIconSize,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: _Phone.statusBarInset,
                        ),
                        child: Row(
                          spacing: _Phone.statusIconGap,
                          children: <Widget>[
                            Text('9:30'),
                            Spacer(),
                            Icon(Icons.signal_wifi_4_bar),
                            Icon(Icons.signal_cellular_4_bar),
                            Icon(Icons.battery_full),
                          ],
                        ),
                      ),
                      SizedBox.square(
                        dimension: _Phone.cameraSize,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: camera,
                            shape: const CircleBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _Phone.gestureBarHeight,
          child: IgnorePointer(
            child: Center(
              child: SizedBox.fromSize(
                size: _Phone.gestureHandle,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: c.onSurfaceVariant,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A phone scrolls by dragging, including with a mouse on a desktop host.
class _TouchScrollBehavior extends MaterialScrollBehavior {
  const _TouchScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.invertedStylus,
  };
}
