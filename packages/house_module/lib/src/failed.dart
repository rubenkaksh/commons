import 'package:flutter/widgets.dart';

/// State House shows for a room whose module threw in `attach`.
class ModuleFailedState {
  const ModuleFailedState(this.moduleId, this.reason);

  final String moduleId;
  final String reason;

  @override
  String toString() => 'Failed($moduleId: $reason)';
}

/// Minimal Failed(reason) view with Retry. House may replace it with a styled
/// one; this keeps the contract package self-contained. Uses only widgets-layer
/// primitives (no Material), so it works under any host.
class ModuleFailed extends StatelessWidget {
  const ModuleFailed({super.key, required this.state, required this.onRetry});

  final ModuleFailedState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${state.moduleId} failed to start'),
            Text(state.reason),
            GestureDetector(
              key: const ValueKey('module-failed-retry'),
              onTap: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
