import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_module/house_module.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49,
  0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06,
  0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44,
  0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xFF, 0xFF, 0x3F, 0x00, 0x05, 0xFE, 0x02,
  0xFE, 0xA7, 0x35, 0x81, 0x84, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44,
  0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  testWidgets('row shows its title and note', (tester) async {
    await tester.pumpWidget(
      _wrap(
        MediaRow(
          icon: Icons.star,
          title: 'Most opened',
          note: 'By count',
          tiles: [MediaTile(title: 'Set A', icon: Icons.music_note, onTap: () {})],
        ),
      ),
    );
    expect(find.text('Most opened'), findsOneWidget);
    expect(find.text('By count'), findsOneWidget);
    expect(find.text('Set A'), findsOneWidget);
  });

  testWidgets('every tile draws an icon, an image or an initial', (tester) async {
    await tester.pumpWidget(
      _wrap(
        MediaRow(
          icon: Icons.star,
          title: 'Row',
          tiles: [
            MediaTile(title: 'Icon', icon: Icons.piano, onTap: () {}),
            MediaTile(title: 'Plain', onTap: () {}),
            MediaTile(
              title: 'Pic',
              image: MemoryImage(_png),
              onTap: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.piano), findsOneWidget);
    expect(find.text('P'), findsOneWidget);
    expect(find.byKey(const ValueKey('media-tile-icon')), findsNWidgets(2));
    expect(find.byKey(const ValueKey('media-tile-image')), findsOneWidget);
  });

  testWidgets('tap fires, subtitle and badge show', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(
        MediaRow(
          icon: Icons.star,
          title: 'Row',
          tiles: [
            MediaTile(
              title: 'Set A',
              subtitle: 'Live 2026',
              badge: '1',
              icon: Icons.album,
              onTap: () => taps++,
            ),
          ],
        ),
      ),
    );
    expect(find.text('Live 2026'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text('Set A'));
    expect(taps, 1);
  });

  testWidgets('top-end widget takes its own tap', (tester) async {
    var taps = 0;
    var stars = 0;
    await tester.pumpWidget(
      _wrap(
        MediaTile(
          title: 'T',
          icon: Icons.album,
          onTap: () => taps++,
          topEnd: IconButton(
            key: const Key('star'),
            onPressed: () => stars++,
            icon: const Icon(Icons.star),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('star')));
    expect(stars, 1);
    expect(taps, 0);
  });

  testWidgets('empty row shows a message and icon, no tiles', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const MediaRow(
          icon: Icons.star,
          title: 'Recently opened',
          tiles: [],
          emptyMessage: 'Open a set to see it here.',
        ),
      ),
    );
    expect(find.byKey(const ValueKey('media-row-empty')), findsOneWidget);
    expect(find.text('Open a set to see it here.'), findsOneWidget);
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.byType(MediaTile), findsNothing);
  });
}
