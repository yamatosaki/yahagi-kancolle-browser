import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../account/account_profiles.dart';
import '../senka/senka_catalog.dart';
import '../theme/app_palette.dart';
import '../widgets/standalone_text_input_dialog.dart';
import '../widgets/top_notice.dart';
import 'settings_ui_helpers.dart';

String savedAccountLabel(AppLocalizations l10n, SavedAccountProfile profile) {
  if (profile.alias case final alias?) return alias;
  if (profile.usesNewAccountAlias) return l10n.accountNewAlias;
  return profile.admiralName.isNotEmpty
      ? profile.admiralName
      : '${profile.memberId}';
}

enum _AccountAction { rename, remove }

enum _GameChange { regular, cancelAdd, useExisting }

class AccountManagementPage extends StatelessWidget with SettingsUIHelpers {
  const AccountManagementPage({
    super.key,
    required this.controller,
    this.onOpenGame,
    this.isBattleActive,
  });

  final AccountProfilesController controller;
  final VoidCallback? onOpenGame;
  final bool Function()? isBattleActive;

  bool get _ready => controller.available && !controller.busy;
  bool get _canChange => _ready && !controller.adding;
  bool get _canCancel => !controller.busy && controller.adding;

  bool _canOpenGame(_GameChange change) => switch (change) {
    _GameChange.regular => _canChange,
    _GameChange.cancelAdd => _canCancel,
    _GameChange.useExisting =>
      _ready && controller.issue == AccountProfileIssue.duplicateAccount,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return TopNoticeHost(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final current = controller.current;
          final others = controller.accounts.where(
            (account) => account.memberId != current?.memberId,
          );
          final background = appColor(context, const Color(0xff0d1a26));
          return Scaffold(
            backgroundColor: background,
            appBar: AppBar(
              title: Text(l10n.accountManagement),
              backgroundColor: background,
              actions: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: Center(
                    child: FilledButton.icon(
                      key: const Key('account-add'),
                      style: FilledButton.styleFrom(
                        backgroundColor: appColor(
                          context,
                          const Color(0xffd4a85f),
                        ),
                        foregroundColor: appOnAccentColor(
                          context,
                          const Color(0xff332914),
                        ),
                        minimumSize: const Size(36, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      onPressed: _canChange
                          ? () => _openGame(context, controller.add)
                          : null,
                      icon: const Icon(Icons.person_add_alt_1, size: 18),
                      label: Text(l10n.accountAdd),
                    ),
                  ),
                ),
              ],
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (controller.adding) ...[
                    buildCard(
                      child: buildActionTile(
                        title: l10n.accountPendingAdd,
                        subtitle: l10n.accountPendingAddDescription,
                        trailing: TextButton(
                          key: const Key('account-cancel-add'),
                          onPressed: _canCancel
                              ? () => _openGame(
                                  context,
                                  controller.cancelAdd,
                                  change: _GameChange.cancelAdd,
                                )
                              : null,
                          child: Text(l10n.accountCancelAdd),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (_buildIssue(context, l10n) case final issue?) ...[
                    issue,
                    const SizedBox(height: 24),
                  ],
                  buildSectionTitle(l10n.accountCurrent),
                  buildCard(
                    child: current == null
                        ? buildActionTile(title: l10n.accountNoCurrent)
                        : _buildAccount(
                            context,
                            l10n,
                            current,
                            isCurrent: true,
                          ),
                  ),
                  if (others.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    buildSectionTitle(l10n.accountOthers),
                    buildCard(
                      child: Column(
                        children: [
                          for (final (index, account) in others.indexed) ...[
                            if (index != 0)
                              Divider(
                                color: appColor(
                                  context,
                                  const Color(0xff294052),
                                ),
                                height: 1,
                              ),
                            _buildAccount(context, l10n, account),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget? _buildIssue(BuildContext context, AppLocalizations l10n) {
    final issue = controller.issue;
    final matchingAccount = controller.issueAccount;
    return switch (issue) {
      null => null,
      AccountProfileIssue.duplicateAccount => buildCard(
        child: buildActionTile(
          title: l10n.accountDuplicate,
          subtitle: matchingAccount == null ? null : l10n.accountUseExisting,
          trailing: matchingAccount == null
              ? null
              : const Icon(Icons.chevron_right),
          onTap:
              matchingAccount != null && _canOpenGame(_GameChange.useExisting)
              ? () => _openGame(
                  context,
                  () => controller.switchTo(matchingAccount.memberId),
                  change: _GameChange.useExisting,
                )
              : null,
        ),
      ),
      AccountProfileIssue.identityMismatch => buildCard(
        child: buildActionTile(title: l10n.accountIdentityMismatch),
      ),
      AccountProfileIssue.failed => buildCard(
        child: buildActionTile(title: l10n.accountOperationFailed),
      ),
    };
  }

  Widget _buildAccount(
    BuildContext context,
    AppLocalizations l10n,
    SavedAccountProfile account, {
    bool isCurrent = false,
  }) {
    final label = savedAccountLabel(l10n, account);
    final host = account.serverName;
    final server = host.isEmpty
        ? ''
        : senkaServerName(
            host.contains('://') ? host : 'https://$host',
            unknown: host,
          );
    final subtitle = [
      if (account.admiralName.isNotEmpty && account.admiralName != label)
        account.admiralName,
      if (server.isNotEmpty) server,
    ].join(' · ');
    final isSignedIn = isCurrent && controller.currentVerified;

    return buildActionTile(
      key: ValueKey('account-row-${account.memberId}'),
      title: label,
      titleKey: ValueKey('account-label-${account.memberId}'),
      subtitle: subtitle.isEmpty ? null : subtitle,
      onTap: _canChange && (!isCurrent || account.needsLogin)
          ? () => _openGame(
              context,
              isCurrent
                  ? controller.retryCurrent
                  : () => controller.switchTo(account.memberId),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (account.needsLogin)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 5),
              child: Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: appColor(context, const Color(0xffe0a35f)),
              ),
            ),
          Text(
            account.needsLogin
                ? l10n.accountNeedsLogin
                : isSignedIn
                ? l10n.accountLoggedIn
                : l10n.accountSaved,
            style: appTextStyle(
              context,
              SettingsTileTypography.description.copyWith(
                color: account.needsLogin
                    ? const Color(0xffe0a35f)
                    : isSignedIn
                    ? const Color(0xff70c7bc)
                    : null,
              ),
            ),
          ),
          PopupMenuButton<_AccountAction>(
            key: ValueKey('account-menu-${account.memberId}'),
            tooltip: '${l10n.accountManagement} · $label',
            enabled: _canChange,
            onSelected: (action) {
              if (action == _AccountAction.rename) {
                _rename(context, l10n, account, label);
              } else {
                _remove(context, l10n, account, label);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _AccountAction.rename,
                child: Text(l10n.accountRename),
              ),
              PopupMenuItem(
                value: _AccountAction.remove,
                child: Text(l10n.accountRemove),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openGame(
    BuildContext context,
    Future<void> Function() operation, {
    _GameChange change = _GameChange.regular,
  }) async {
    if (!_canOpenGame(change)) return;
    if (change != _GameChange.cancelAdd && isBattleActive?.call() == true) {
      final l10n = AppLocalizations.of(context)!;
      if (!await _confirm(
        context,
        title: l10n.accountManagement,
        body: l10n.gameRenderingModeBattleWarning,
        action: l10n.confirm,
      )) {
        return;
      }
      if (!context.mounted || !_canOpenGame(change)) return;
    }

    final page = ModalRoute.of(context);
    if (!await _run(context, operation)) return;
    if (!context.mounted || page?.isCurrent != true) return;
    Navigator.of(context).pop();
    onOpenGame?.call();
  }

  Future<void> _rename(
    BuildContext context,
    AppLocalizations l10n,
    SavedAccountProfile account,
    String label,
  ) async {
    if (!_canChange) return;
    final alias = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => StandaloneTextInputDialog(
        title: l10n.accountRename,
        label: l10n.accountAliasLabel,
        initialValue: label,
        fieldKey: const Key('account-alias-field'),
        cancelKey: const Key('account-alias-cancel'),
        confirmKey: const Key('account-alias-confirm'),
        cancelLabel: l10n.cancel,
        confirmLabel: l10n.confirm,
        inputFormatters: [LengthLimitingTextInputFormatter(40)],
        validate: (value) => value.isEmpty ? l10n.accountAliasRequired : null,
      ),
    );
    if (!context.mounted || alias == null || !_canChange) return;
    await _run(context, () => controller.rename(account.memberId, alias));
  }

  Future<void> _remove(
    BuildContext context,
    AppLocalizations l10n,
    SavedAccountProfile account,
    String label,
  ) async {
    if (!_canChange) return;
    final isCurrent = controller.current?.memberId == account.memberId;
    final wasInBattle = isCurrent && isBattleActive?.call() == true;
    final description = l10n.accountRemoveDescription(label);
    final confirmed = await _confirm(
      context,
      title: l10n.accountRemoveTitle,
      body: wasInBattle
          ? '$description\n\n${l10n.gameRenderingModeBattleWarning}'
          : description,
      action: l10n.accountRemove,
    );
    if (!context.mounted || !confirmed || !_canChange) return;
    if (!wasInBattle &&
        controller.current?.memberId == account.memberId &&
        isBattleActive?.call() == true) {
      TopNotice.show(
        context,
        message: l10n.gameRenderingModeBattleWarning,
        tone: TopNoticeTone.warning,
      );
      return;
    }
    if (await _run(context, () => controller.remove(account.memberId)) &&
        context.mounted) {
      TopNotice.show(
        context,
        message: l10n.accountRemoved,
        tone: TopNoticeTone.success,
      );
    }
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(body),
            backgroundColor: appColor(context, const Color(0xff142735)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(action),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _run(
    BuildContext context,
    Future<void> Function() operation,
  ) async {
    try {
      await operation();
      return true;
    } catch (_) {
      if (context.mounted) {
        TopNotice.show(
          context,
          message: AppLocalizations.of(context)!.accountOperationFailed,
          tone: TopNoticeTone.error,
        );
      }
      return false;
    }
  }
}
