import 'package:flutter/material.dart';

import 'state.dart';

/// Rebuilds [child] whenever the data changes.
///
/// The four tabs live in an IndexedStack so switching is instant, and that
/// also means every tab stays mounted. The shell's rebuild does not reach
/// inside its children, so a tab that reads reports in its own `build` would
/// keep showing the numbers from the moment it was first built. This wrapper
/// subscribes each tab to [AppState] so it refreshes itself.
class InstrumentedTab extends StatelessWidget {
  const InstrumentedTab({
    super.key,
    required this.name,
    required this.child,
    required this.state,
  });

  /// Used by tests and logs to tell tabs apart.
  final String name;
  final Widget child;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: ValueKey(name),
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) => child,
      ),
    );
  }
}
