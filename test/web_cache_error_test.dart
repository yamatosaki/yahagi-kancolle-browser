import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yahagi_kancolle_browser/src/widgets/top_notice.dart';

import 'cleanup_fixture.dart';

void main() {
  testWidgets('BACKUP-021 detached browser never reports a successful clear', (
    tester,
  ) async {
    final port = BrowserProbe(() async {});
    final browser = await pumpWebSettings(tester, port: port);
    final strings = await openWebConfirmation(tester);
    browser.detachPort(port);
    expect(browser.hasAttachedPort, isFalse);
    await tester.tap(dialogText(strings.confirmClear));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(port.calls, isEmpty);
    expect(find.text(strings.webCacheCleared), findsNothing);
    expect(find.text(strings.gameResourceCacheActionFailed), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BACKUP-021 web clear failure stays local and allows retry', (
    tester,
  ) async {
    var reject = true;
    final port = BrowserProbe(() async {
      if (reject) throw StateError('synthetic native failure');
    });
    await pumpWebSettings(tester, port: port);
    final strings = await openWebConfirmation(tester);
    await tester.tap(dialogText(strings.confirmClear));
    await tester.pumpAndSettle();
    expect(port.calls, ['web']);
    expect(tester.takeException(), isNull);
    expect(find.text(strings.webCacheCleared), findsNothing);
    expect(find.text(strings.gameResourceCacheActionFailed), findsOneWidget);
    expect(find.textContaining('synthetic native failure'), findsNothing);
    expect(find.byKey(topNoticeKey), findsOneWidget);

    reject = false;
    await openWebConfirmation(tester);
    await tester.tap(dialogText(strings.confirmClear));
    await tester.pumpAndSettle();
    expect(port.calls, ['web', 'web']);
    expect(find.text(strings.webCacheCleared), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
