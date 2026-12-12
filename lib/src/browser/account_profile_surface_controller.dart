import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'game_browser_controller.dart';
import 'native_game_webview_contract.dart';

final class MethodChannelAccountProfiles {
  const MethodChannelAccountProfiles({
    this.channel = const MethodChannel(nativeGameWebViewMethodChannelName),
  });

  final MethodChannel channel;

  Future<bool> isSupported() async {
    try {
      return await channel.invokeMethod<bool>('accountProfilesSupported') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> clear(String? profileName) => channel.invokeMethod<void>(
    'clearAccountProfile',
    <String, Object?>{'profileName': profileName},
  );
}

/// Replaces the native surface in place, without restarting the application.
/// Its previous EventChannel subscription and native view must retire before
/// the replacement can subscribe or the profile's browsing data can be cleared.
final class AccountProfileSurfaceController extends ChangeNotifier {
  AccountProfileSurfaceController({
    required this.browser,
    required this.clearProfile,
    this.onRetiring,
    Future<void> Function()? waitForUnmount,
    this.startupTimeout = const Duration(seconds: 35),
  }) : _waitForUnmount = waitForUnmount ?? _endOfFrame;

  final GameBrowserController browser;
  final Future<void> Function(String?) clearProfile;
  final VoidCallback? onRetiring;
  final Future<void> Function() _waitForUnmount;
  final Duration startupTimeout;
  Future<void> _operationTail = Future<void>.value();
  Future<void>? _unmount;
  Future<void>? _retirement;
  Completer<void>? _ready;
  String? _profileName;
  bool _showsSurface = true;
  int _revision = 0;
  int _nextBinding = 0;
  int _visibleBinding = 0;

  String? get profileName => _profileName;
  bool get showsSurface => _showsSurface;
  bool get acceptsCaptures => _showsSurface && _visibleBinding == _nextBinding;
  int get revision => _revision;

  static Future<void> _endOfFrame() => WidgetsBinding.instance.endOfFrame;

  /// Applied during app setup, before the initial surface is built.
  void useInitialProfile(String? value) => _profileName = value;

  void onPrepared(int revision) {
    final ready = _ready;
    if (revision == _revision && ready != null && !ready.isCompleted) {
      ready.complete();
    }
  }

  void onCreateFailed(int revision, Object error) {
    final ready = _ready;
    if (revision == _revision && ready != null && !ready.isCompleted) {
      ready.completeError(error);
    }
  }

  void onRetired(int revision, Future<void> cleanup) {
    if (revision == _revision) _retirement = cleanup;
  }

  Future<void> switchTo(String? name, {Uri? home}) {
    final binding = _fenceCaptures();
    return _serialize(() => _replace(name, binding: binding, home: home));
  }

  Future<void> clear(String? name) {
    if (name == _profileName && _showsSurface) {
      _fenceCaptures();
    }
    return _serialize(() async {
      if (name == _profileName && _showsSurface) {
        if (acceptsCaptures) _fenceCaptures();
        await _suspend();
        await browser.resetForNewSurface();
      }
      await clearProfile(name);
    });
  }

  int _fenceCaptures() {
    final binding = ++_nextBinding;
    onRetiring?.call();
    return binding;
  }

  Future<void> _serialize(Future<void> Function() action) {
    final result = _operationTail.then((_) => action());
    _operationTail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _replace(String? name, {required int binding, Uri? home}) async {
    await _suspend();
    await browser.resetForNewSurface(home: home);
    final ready = Completer<void>();
    final startup = ready.future.timeout(startupTimeout);
    _ready = ready;
    _profileName = name;
    _showsSurface = true;
    _visibleBinding = binding;
    _revision += 1;
    notifyListeners();
    try {
      await startup;
    } finally {
      if (identical(_ready, ready)) _ready = null;
    }
  }

  Future<void> _suspend() async {
    if (_showsSurface) {
      _showsSurface = false;
      notifyListeners();
      _unmount = _waitForUnmount();
    }
    final unmount = _unmount;
    if (unmount != null) {
      await unmount.timeout(startupTimeout);
      if (identical(_unmount, unmount)) _unmount = null;
    }
    final retirement = _retirement;
    if (retirement != null) {
      await retirement.timeout(startupTimeout);
      if (identical(_retirement, retirement)) _retirement = null;
    }
  }
}
