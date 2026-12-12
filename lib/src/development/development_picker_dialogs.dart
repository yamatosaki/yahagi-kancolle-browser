import 'package:flutter/material.dart';

import '../account/account_session.dart';

/// Root dialog routes can outlive the account-keyed workbench that opened them.
final class DevelopmentPickerDialogs {
  DevelopmentPickerDialogs(AccountSession session)
    : _session = session,
      _scope = session.current;

  final AccountSession _session;
  final AccountScope _scope;
  final _routes = <Route<dynamic>>{};
  bool _disposed = false;

  bool get isCurrent => !_disposed && _session.isCurrent(_scope);

  Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
  }) async {
    if (!isCurrent || !context.mounted) return null;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<T>(
      context: context,
      barrierDismissible: false,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (context) =>
          isCurrent ? builder(context) : const SizedBox.shrink(),
    );
    _routes.add(route);
    try {
      final result = await navigator.push<T>(route);
      return isCurrent && context.mounted ? result : null;
    } finally {
      _routes.remove(route);
    }
  }

  void dispose() {
    _disposed = true;
    if (_routes.isEmpty) return;
    final routes = _routes.toList().reversed;
    _routes.clear();
    // Invalidate callbacks immediately, then remove only our own routes once
    // the Navigator is no longer rebuilding. Search sits above the target list.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final route in routes) {
        if (route.isActive) route.navigator?.removeRoute(route);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
