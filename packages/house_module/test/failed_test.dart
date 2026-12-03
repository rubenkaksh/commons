import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_module/house_module.dart';

void main() {
  testWidgets('ModuleFailed shows reason and Retry fires', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      ModuleFailed(
        state: const ModuleFailedState('revenue', 'db locked'),
        onRetry: () => retried++,
      ),
    );
    expect(find.text('db locked'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('module-failed-retry')));
    expect(retried, 1);
  });
}
