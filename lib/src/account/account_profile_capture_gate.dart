import 'dart:async';

import '../bridge/captured_api_event.dart';
import '../senka/senka_catalog.dart';
import 'account_profiles.dart';

/// Checks the selected WebView and account before dispatching a game response
/// to the application's shared account-specific consumers.
final class AccountProfileCaptureGate {
  const AccountProfileCaptureGate({
    required this.accounts,
    required this.surfaceAvailable,
    required this.captureSessionId,
    this.onInvalidPort,
  });

  final AccountProfilesController accounts;
  final bool Function() surfaceAvailable;
  final String Function() captureSessionId;
  final void Function(DateTime capturedAt)? onInvalidPort;

  static const _portPath = '/kcsapi/api_port/port';
  static const _memberPath = '/kcsapi/api_get_member/basic';
  static const _requirementsPath = '/kcsapi/api_get_member/require_info';
  static const _startupPath = '/kcsapi/api_start2/getData';

  FutureOr<bool> accept(CapturedApiEvent event) {
    if (!surfaceAvailable()) return false;
    if (!accounts.available) return true;
    if (event.source == CaptureSource.manual ||
        event.captureSessionId != captureSessionId()) {
      return false;
    }

    final path = event.path;
    final identityRejected = accounts.identityRejected;
    if (path != _portPath && path != _memberPath && path != _requirementsPath) {
      return path == _startupPath || !identityRejected;
    }
    final envelope = event.decodedEnvelope;
    final data = envelope?['api_data'];
    if (path == _requirementsPath &&
        data is Map &&
        !data.containsKey('api_basic')) {
      return !identityRejected;
    }
    final basic = path == _memberPath
        ? data
        : (data is Map ? data['api_basic'] : null);
    if (!_isDmmCapture(event.sourceOrigin)) return false;
    final identity = basic is Map ? basic : null;
    final id = int.tryParse('${identity?['api_member_id']}');
    final result = event.apiResult;
    final undecodable = result == null && envelope == null;
    if (id == null || id <= 0) {
      // A bad port from the current trusted capture can invalidate estimates
      // without establishing an account or reaching the game-state reducer.
      if (path == _portPath &&
          !identityRejected &&
          (result == 1 || undecodable)) {
        onInvalidPort?.call(event.capturedAt);
      }
      return false;
    }
    if (result != 1) return false;

    if (identityRejected && path != _portPath) return false;
    if (path == _memberPath) {
      return !accounts.adding && accounts.allowsIdentity(id);
    }
    if (path == _requirementsPath) return accounts.allowsIdentity(id);
    final nickname = identity?['api_nickname'];
    return _confirmPort(event, id, nickname is String ? nickname : '');
  }

  Future<bool> _confirmPort(
    CapturedApiEvent event,
    int id,
    String nickname,
  ) async {
    final selection = accounts.selectionGeneration;
    bool isCurrentSource() =>
        surfaceAvailable() &&
        accounts.available &&
        accounts.selectionGeneration == selection &&
        event.captureSessionId == captureSessionId();
    try {
      await accounts.confirmPort(
        memberId: id,
        admiralName: nickname,
        serverName: senkaServerName(event.sourceOrigin, unknown: ''),
        isCurrentSource: isCurrentSource,
      );
    } catch (_) {
      return false;
    }
    return isCurrentSource() &&
        accounts.currentVerified &&
        accounts.allowsIdentity(id);
  }

  static bool _isDmmCapture(String sourceOrigin) {
    final origin = Uri.tryParse(sourceOrigin);
    if (origin == null ||
        origin.scheme != 'https' ||
        origin.port != 443 ||
        origin.userInfo.isNotEmpty) {
      return false;
    }
    return const [
      'kancolle-server.com',
      'dmm.com',
      'dmm.co.jp',
    ].any((root) => origin.host == root || origin.host.endsWith('.$root'));
  }
}
