// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get gameStartupCheckTitle => '起動チェック';

  @override
  String get gameStartupCheckDescription => '起動の各段階と進捗、接続に関する案内を表示します。';

  @override
  String get gameStartupCheckSaveFailed => '起動チェックの設定を保存できませんでした。もう一度お試しください。';

  @override
  String get gameStartupLoadingResources => 'ゲームリソースを読み込み中';

  @override
  String gameStartupResourceRequests(int count) {
    return '$count 件のリクエスト';
  }

  @override
  String get gameStartupPreparingStep => '接続準備';

  @override
  String get gameStartupPageStep => '起動画面';

  @override
  String get gameStartupGameStep => 'ゲーム起動';

  @override
  String get gameStartupPreparing => '接続を準備しています';

  @override
  String get gameStartupPage => '起動画面を読み込んでいます';

  @override
  String get gameStartupLoadingGame => 'ゲームを起動しています';

  @override
  String get gameStartupStalled => '20 秒間読み込みが進んでいません。そのまま待つか、再読み込みできます。';

  @override
  String get gameStartupConnectionDetails => '接続の詳細';

  @override
  String get gameStartupStageLabel => '失敗した段階';

  @override
  String get gameStartupHostLabel => 'ホスト';

  @override
  String get gameStartupCodeLabel => 'エラーコード';

  @override
  String get gameStartupCopyDetails => 'エラーの詳細をコピー';

  @override
  String get gameStartupDetailsCopied => 'エラーの詳細をコピーしました';

  @override
  String get gameStartupCopyFailed => 'コピーできませんでした。もう一度お試しください。';

  @override
  String get gameStartupLocalHttpProxyUnavailable => 'ローカル HTTP プロキシに接続できません';

  @override
  String get gameStartupLocalHttpProxyHelp =>
      'ローカルプロキシが起動していることと、アドレスとポートの設定を確認してから再試行してください。';

  @override
  String get gameStartupPageNetworkError => 'ゲームの起動画面を読み込めません';

  @override
  String get gameStartupPageAccessDenied => 'ゲームの起動画面へのアクセスが拒否されました';

  @override
  String get gameStartupPageServerError => 'ゲームの起動サーバーが一時的に応答できません';

  @override
  String get gameStartupPageTimedOut => 'ゲームページの読み込みがタイムアウトしました。もう一度お試しください。';

  @override
  String get gameStartupGadgetError => 'ゲームの起動スクリプトを読み込めません';

  @override
  String gameWebViewStartupFailed(String errorType) {
    return 'ゲームページの起動に失敗：$errorType';
  }

  @override
  String gameWebViewPageLoadFailed(String code) {
    return 'ゲームページの読み込みに失敗 [$code]。再読み込みするかネットワークを確認してください。';
  }

  @override
  String gameWebViewPagePreparationFailed(String errorType) {
    return 'ゲームページの準備に失敗：$errorType';
  }

  @override
  String gameWebViewCaptureModeUpdateFailed(String errorType) {
    return 'キャプチャモードの更新に失敗：$errorType';
  }

  @override
  String gameWebViewNetworkRetryFailed(String errorType) {
    return 'ネットワークの再試行に失敗：$errorType';
  }

  @override
  String get debuffReminderTitle => '装甲破砕通知';

  @override
  String get debuffReminderSourcePort => '母港';

  @override
  String get debuffReminderSourceBattleResult => '戦闘結果';

  @override
  String get debuffReminderSourceAirDefense => '基地防空';

  @override
  String debuffReminderMessage(String source) {
    return '$source：ギミック解除・装甲破砕の合図を検出しました。';
  }

  @override
  String get debuffReminderSectionTitle => 'ゲーム内リマインダー';

  @override
  String get debuffReminderSettingTitle => '装甲破砕リマインダー';

  @override
  String get debuffReminderSettingSubtitle =>
      'ギミック解除・装甲破砕の合図を検出すると通知します。どちらの通知方法でも端末が振動します。';

  @override
  String get debuffReminderStyleDialog => '確認ダイアログ（初期設定）';

  @override
  String get debuffReminderStyleTopNotice => '上部のお知らせ';

  @override
  String get cameraAvoidanceTitle => 'カメラ回避';

  @override
  String get cameraAvoidanceDesc => 'カメラ側の画面の余白を調整します。画面を反転すると、自動で反対側に切り替わります。';

  @override
  String get cameraAvoidanceDistance => '回避距離';

  @override
  String get operationProtectionTitle => '誤操作防止';

  @override
  String get confirmBeforeExitTitle => 'アプリを離れる前に確認';

  @override
  String get confirmBeforeExitDescription => '戻るキーや戻るジェスチャーでアプリを離れる前に確認します。';

  @override
  String get confirmBeforeExitSaveFailed => '確認設定を保存できませんでした。もう一度お試しください。';

  @override
  String get appExitConfirmTitle => 'ホーム画面に戻りますか？';

  @override
  String get appExitConfirmDescription => 'プレイ中のゲームはバックグラウンドに移ります。';

  @override
  String get appExitStay => 'ゲームを続ける';

  @override
  String get appExitToDesktop => 'ホーム画面に戻る';

  @override
  String get appExitFailed => 'ホーム画面に戻れませんでした。もう一度お試しください。';

  @override
  String get enterGameFullscreen => 'ゲームを全画面表示';

  @override
  String get exitGameFullscreen => '全画面表示を終了';

  @override
  String get exitFullscreenShort => '解除';

  @override
  String get exitFullscreenConfirmTitle => 'ゲームの全画面表示を終了しますか？';

  @override
  String get exitFullscreenConfirmDescription =>
      '全画面表示を終了すると、操作パネルとツールバーの表示に戻ります。';

  @override
  String get exitFullscreenSkipConfirmation => '次回から表示しない';

  @override
  String get exitFullscreenConfirmAction => '終了する';

  @override
  String get gameFullscreenHint => 'フローティングボタンまたは戻るキーで解除できます。ボタンはドラッグで移動できます';

  @override
  String get gameFullscreenUnavailable => '解除ボタンを表示できないため、通常表示に戻しました';

  @override
  String get questCompletionNotice => '達成した任務があります';

  @override
  String questCompletionCount(int count) {
    return '達成済み・報酬未受領の任務が$count件';
  }

  @override
  String get resourceTrend90d => '90日';

  @override
  String get resourceTrendInventoryTitle => '在庫推移';

  @override
  String get resourceTrendCustomize => '表示する資源';

  @override
  String get resourceTrendAtLeastOne => '資源を1つ以上選んでください';

  @override
  String get resourceTrendBuildMaterial => '高速建造材';

  @override
  String get resourceTrendRepairMaterial => '高速修復材';

  @override
  String get resourceTrendDevMaterial => '開発資材';

  @override
  String get resourceTrendImproveMaterial => '改修資材';

  @override
  String get resourceTrendLatest => '最新の在庫';

  @override
  String get resourceTrendChange => '期間の増減';

  @override
  String resourceTrendBaseline(String time) {
    return '増減の基準：$time JST';
  }

  @override
  String resourceTrendObserved(String time) {
    return '最終記録：$time JST';
  }

  @override
  String get resourceTrendPartial => '開始時点の記録がないため、最初の記録から増減を計算';

  @override
  String get resourceTrendInsufficient => '比較できる記録が不足しています';

  @override
  String get resourceTrendNoPeriodData => 'この期間には資源の記録がありません';

  @override
  String get resourceTrendLoadError => '資源の記録を読み込めませんでした';

  @override
  String get resourceTrendSaveError => '資源の表示設定を保存できませんでした';

  @override
  String get resourceTrendInspect => 'スライドで確認';

  @override
  String get resourceTrendExpand => 'グラフを拡大';

  @override
  String get resourceTrendSampled =>
      '長期間のグラフでも山と谷を残して表示します。指で選ぶと、その時点の実際の記録値を確認できます。';

  @override
  String get resourceTrendLocalScale => '縦軸は在庫の範囲に合わせて拡大・縮小';

  @override
  String get resourceTrendBaseShort => '基準';

  @override
  String get diagnosticLoggingSection => 'クライアント診断ログ';

  @override
  String get diagnosticLoggingTitle => 'クライアント診断ログを記録';

  @override
  String get diagnosticLoggingDesc =>
      '性能とエラーの概要のみを記録し、アカウント、パスワード、ログイン情報は含みません';

  @override
  String get diagnosticLoggingSaveFailed =>
      '診断ログの設定を保存できませんでした。記録状態を確認してから、もう一度お試しください。';

  @override
  String get telemetryAnonymousStatsTitle => '匿名の端末および利用統計';

  @override
  String get telemetrySaveFailed =>
      '設定を保存できなかったため、統計を停止しています。再起動すると以前の設定に戻る可能性があります。保存を再試行してください。';

  @override
  String get telemetryRetrySave => '統計設定の保存を再試行';

  @override
  String get telemetryAnonymousStatsDesc =>
      'アプリの品質向上と最適化のため、端末情報と描画モードを含む匿名の利用統計を送信します。アカウントや個人情報は一切含みません。';

  @override
  String get diagnosticPrivacyTitle => 'プライバシー保護診断';

  @override
  String get diagnosticPrivacyDesc =>
      'エクスポート前に内容を再検査します。ログにはアカウント、パスワード、Cookie、トークン、リクエスト本文、レスポンス本文、チャット内容、スクリーンショットを記録せず、自動送信もしません。';

  @override
  String get diagnosticStatusEnabled => '記録中';

  @override
  String get diagnosticStatusDisabled => '記録停止中';

  @override
  String diagnosticStorageUsage(String size) {
    return 'ローカルログ使用量：$size';
  }

  @override
  String get exportDiagnosticFile => '診断ファイルを書き出す';

  @override
  String get saveDiagnosticFile => '端末に保存';

  @override
  String get shareDiagnosticFile => '診断ファイルを共有';

  @override
  String get diagnosticSaveConfirmTitle => '診断ファイルを保存しますか？';

  @override
  String get diagnosticSaveConfirmDesc =>
      'プライバシーチェック済みの JSON ファイルを作成します。保存先フォルダーのみを選択してください。ファイル名は自動生成され、変更できません。';

  @override
  String get diagnosticSaveAction => 'フォルダーを選択';

  @override
  String diagnosticSaveSucceeded(String fileName) {
    return '保存しました：$fileName';
  }

  @override
  String get diagnosticSaveFailed => '診断ファイルの保存に失敗しました';

  @override
  String get diagnosticShareConfirmTitle => '診断ファイルを共有しますか？';

  @override
  String get diagnosticShareConfirmDesc =>
      'プライバシーチェック済みの JSON ファイルを作成し、システムの共有画面を開きます。送信先をご確認ください。';

  @override
  String get diagnosticShareAction => '共有';

  @override
  String get diagnosticShareFailed => '診断ファイルの共有に失敗しました';

  @override
  String get clearDiagnosticData => '診断ログを削除';

  @override
  String get diagnosticExportConfirmTitle => '診断ファイルを書き出しますか？';

  @override
  String get diagnosticExportConfirmDesc =>
      '1つの JSON ファイルを作成し、システムの共有画面を開きます。ファイルにはクライアント性能、エラー概要、匿名の端末実行情報のみが含まれます。送信先をご確認ください。';

  @override
  String get diagnosticExportAction => '書き出す';

  @override
  String get diagnosticClearConfirmTitle => '診断ログを削除しますか？';

  @override
  String get diagnosticClearConfirmDesc =>
      'アプリ内の診断ログと一時的な書き出しファイルを削除します。保存または共有済みのファイルはご自身で削除してください。';

  @override
  String get diagnosticClearFailed => '診断データを削除できませんでした。再試行してください。';

  @override
  String get diagnosticExportFailed => '診断ファイルの書き出しに失敗しました';

  @override
  String get langKo => '한국어';

  @override
  String get langEn => 'English';

  @override
  String get dataVersionLabel => 'データバージョン';

  @override
  String get dataLastCheckedLabel => '最終確認';

  @override
  String get dataNotChecked => '未確認';

  @override
  String get sortieMapDataTitle => '海域データ';

  @override
  String get enemyDataTitle => '敵艦データ';

  @override
  String dataCatalogUpToDate(String version) {
    return 'データは最新版です。\nバージョン：$version';
  }

  @override
  String dataCatalogUpdated(String before, String after) {
    return 'データを更新しました。\n$before → $after';
  }

  @override
  String get dataCatalogIncompatible => 'アプリを更新してから、もう一度お試しください。';

  @override
  String get dataCatalogValidationFailed => '更新データの検証に失敗しました。現在のデータを継続使用します。';

  @override
  String get dataCatalogStorageFailed => '更新データを保存できませんでした。';

  @override
  String get dataCatalogNetworkFailed =>
      'ネットワーク経由の更新に失敗しました。しばらくしてから再試行してください。';

  @override
  String get questLocalProgress => 'ローカル進捗';

  @override
  String questServerProgress(String progress) {
    return 'サーバー進捗：$progress';
  }

  @override
  String get appTitle => 'ヤハギ';

  @override
  String get game => 'ゲーム';

  @override
  String get fleet => '艦隊';

  @override
  String get expedition => '遠征';

  @override
  String get repair => '入渠';

  @override
  String get construction => '建造';

  @override
  String get quests => '任務';

  @override
  String get battleRecords => '航海日誌';

  @override
  String get settings => '設定';

  @override
  String get settingsTitle => '設定';

  @override
  String get layoutSettings => 'UIとレイアウト';

  @override
  String get themeColorTitle => 'テーマカラー';

  @override
  String get themeClassicDark => '標準ダーク';

  @override
  String get themeSeaSaltTeal => 'シーソルト';

  @override
  String get themeClearSkyBlue => 'スカイブルー';

  @override
  String get uiFontSizeTitle => '画面の文字サイズ';

  @override
  String get uiFontSizeDescription => '標準はシステム設定に従います。';

  @override
  String get uiFontSizeSystem => '標準（システムに従う）';

  @override
  String get uiFontSizeSmall => '小';

  @override
  String get uiFontSizeMedium => '中';

  @override
  String get uiFontSizeLarge => '大';

  @override
  String get uiDisplaySizeTitle => 'UIの表示サイズ';

  @override
  String get uiDisplaySizeDesc => '上部バー・ナビゲーションバー・情報バーの表示密度を調整します。';

  @override
  String get uiDisplaySizeNormal => '標準';

  @override
  String get uiDisplaySizeCompact => 'コンパクト';

  @override
  String get uiDisplaySizeMinimal => 'ミニマル';

  @override
  String get panelResourcesExpand => '資源を展開';

  @override
  String get panelResourcesCollapse => '資源を折りたたむ';

  @override
  String get panelResourcesCollapsedItems => '折りたたみ時に表示';

  @override
  String get panelResourcesCollapsedItemsReset => 'デフォルトに戻す';

  @override
  String get minimalResourcePositionTitle => '資源の位置';

  @override
  String get minimalResourcePositionDesc =>
      'ミニマル表示でスマートフォンを横向きにしたときの資源の表示位置を選びます。情報バーの上部、ゲーム画面の上、または画面下部に表示できます。';

  @override
  String get minimalResourcePositionPanel => '情報バー';

  @override
  String get minimalResourcePositionTopBar => '上部バー';

  @override
  String get minimalResourcePositionBottomBar => '下部バー';

  @override
  String get gameAreaRatio => 'ゲーム画面の比率';

  @override
  String get infoPanelWidth => '情報パネルの幅（縦画面では無効）';

  @override
  String get autoZoom => '推奨表示比率を適用（ゲームとメニューの比率 67:33）';

  @override
  String get enhancedDamagePulse => '損傷パルス表示を強化';

  @override
  String get enhancedDamagePulseDesc =>
      '小破・中破・大破に応じて色、速度、艦娘画像内の光を強調します。オフにすると通常表示になります。';

  @override
  String get informationPanelOnLeft => '機能エリアを左側に表示';

  @override
  String get informationPanelOnLeftDesc => 'オフの場合は右側に表示します。縦画面では上下配置を維持します。';

  @override
  String get workspaceMenuOnRight => 'メニューバーを右側に表示';

  @override
  String get workspaceMenuOnRightDesc => 'オフの場合はメニューバーを左側に表示します。';

  @override
  String get language => '言語 (Language)';

  @override
  String get networkSettings => 'ネットワーク設定';

  @override
  String get networkStatus => 'ネットワーク状態';

  @override
  String get proxyNotSupported =>
      'この端末の Android System WebView はアプリ内プロキシ設定に対応していません。\nシステムネットワークまたは端末全体に適用する VPN を使用してください。';

  @override
  String get systemNetwork => 'システムネットワーク / VPN';

  @override
  String get systemNetworkDesc => 'アプリ内プロキシを使用せず、システムのネットワークに従います。';

  @override
  String get httpProxy => 'HTTP プロキシ';

  @override
  String get httpProxyDesc => 'カスタム HTTP プロキシに接続します。';

  @override
  String get socks5Proxy => 'SOCKS5 プロキシ';

  @override
  String get socks5ProxyDesc => 'カスタム SOCKS5 プロキシに接続します。';

  @override
  String get hostAddress => 'ホストアドレス (IP またはドメイン)';

  @override
  String get hostHint => '例: 192.168.1.10';

  @override
  String get port => 'ポート';

  @override
  String get currentSavedMode => '現在保存されているモード';

  @override
  String get vpnStatus => 'VPN 状態';

  @override
  String get vpnActive => 'VPNが検出されました';

  @override
  String get vpnInactive => 'VPNは検出されていません';

  @override
  String get testConnection => '接続テスト';

  @override
  String get applySettings => '設定を適用してゲームを再読み込み';

  @override
  String get restoreSystemNetwork => 'システムネットワークに戻す';

  @override
  String get gameSafety => '大破警告';

  @override
  String get battleSafetySectionTitle => 'ゲームの安全確認';

  @override
  String get blockSortieTitle => '大破進撃警告';

  @override
  String get blockSortieDesc =>
      '出撃・進撃リクエストへの応答を受けた後、出撃艦隊に大破した旗艦以外の艦（退避艦を除く）がいる場合、確認が必要な警告を表示します。出撃・進撃リクエストを遮断したり、自動で撤退したりすることはありません。';

  @override
  String get storageAndCache => 'ストレージとキャッシュ';

  @override
  String get logoutAndClear => 'ログアウト / アカウント情報の消去';

  @override
  String get logoutAndClearDesc => 'ゲームのログイン状態をクリアします。次回起動時に再ログインが必要です。';

  @override
  String get accountManagement => 'アカウント管理';

  @override
  String get accountCurrent => '現在のアカウント';

  @override
  String get accountOthers => 'ほかのアカウント';

  @override
  String get accountNoCurrent => 'ログインしていません';

  @override
  String accountSavedCount(int count) {
    return '$count 件のアカウントを保存済み';
  }

  @override
  String get accountAdd => 'アカウントを追加';

  @override
  String get accountNewAlias => '新しいアカウント';

  @override
  String get accountPendingAdd => 'アカウントの追加中';

  @override
  String get accountPendingAddDescription =>
      'DMMにログインしてゲームを開始してください。提督情報を取得すると追加されます。';

  @override
  String get accountCancelAdd => '追加を取り消す';

  @override
  String get accountSaved => '保存済み';

  @override
  String get accountNeedsLogin => '再ログインが必要';

  @override
  String get accountLoggedIn => 'ログイン済み';

  @override
  String get accountRetryLogin => '再ログインする';

  @override
  String get accountRename => '表示名を変更';

  @override
  String get accountAliasLabel => 'アカウントの表示名';

  @override
  String get accountAliasRequired => '表示名を入力してください。';

  @override
  String get accountRemove => 'この端末から削除';

  @override
  String get accountRemoveTitle => 'この端末からアカウントを削除しますか？';

  @override
  String accountRemoveDescription(String name) {
    return 'この端末に保存された「$name」のログイン情報を消去します。再度追加すると、これまでの記録を確認できます。';
  }

  @override
  String get accountRemoved => 'この端末からアカウントを削除しました。';

  @override
  String get accountOperationFailed => 'アカウントの操作に失敗しました。再度お試しください。';

  @override
  String get accountDuplicate => 'このアカウントは追加済みです。';

  @override
  String get accountIdentityMismatch => '選択したアカウントでログインしてください。';

  @override
  String get accountAdded => 'アカウントを追加しました。アカウント管理から表示名を変更できます。';

  @override
  String get accountUseExisting => '追加済みのアカウントに切り替える';

  @override
  String accountSelected(String name) {
    return '現在のアカウント：$name';
  }

  @override
  String get accountManagementUnavailable =>
      'アカウント管理には、Yahagi（DMM公式）接続とネイティブゲーム画面を使用し、データ取得を有効にしてください。';

  @override
  String get clearQuestCache => '任務データのキャッシュを消去';

  @override
  String get clearQuestCacheDesc =>
      '端末に保存された個人情報を除いた任務データを消去します。アプリを再起動し、ゲーム内の任務画面を開くと再取得できます。';

  @override
  String get clearWebCache => 'ブラウザのWebキャッシュを消去';

  @override
  String get clearWebCacheDesc => 'WebView エンジンが保持する一時的なページやスクリプトデータを消去します。';

  @override
  String get baseSenkaResetTitle => '素戦果をリセット';

  @override
  String get baseSenkaResetDesc =>
      '今月の累計素戦果を 0.00 にします。EO・任務・その他の戦果データには影響しません。';

  @override
  String get baseSenkaResetConfirmTitle => '素戦果をリセット';

  @override
  String get baseSenkaResetConfirmDesc =>
      '今月の累計素戦果をリセットしますか？日別の EO・任務報酬は保持され、以後の経験値増分は 0.00 から加算されます。';

  @override
  String get baseSenkaResetSuccess => '今月の累計素戦果をリセットしました';

  @override
  String get baseSenkaManualTitle => '素戦果を手動入力';

  @override
  String baseSenkaCurrentValue(String value) {
    return '今月の累計：$value 戦果';
  }

  @override
  String get baseSenkaManualDialogTitle => '今月の累計素戦果を入力';

  @override
  String get baseSenkaManualInputLabel => '今月の累計素戦果';

  @override
  String get baseSenkaManualInvalid => '0 以上の数値を小数点以下 2 桁まで入力してください';

  @override
  String baseSenkaSetSuccess(String value) {
    return '今月の累計素戦果を $value に設定しました';
  }

  @override
  String get baseSenkaSaveFailed => '素戦果を保存できませんでした。もう一度お試しください';

  @override
  String get senkaTodaySorties => '本日の出撃';

  @override
  String get fleetBrief => '編成情報';

  @override
  String get fleetTransportPoints => '通常（戦車）輸送量';

  @override
  String get fleetTransportOrdinary => '通常輸送';

  @override
  String get fleetTransportTank => '戦車輸送';

  @override
  String fleetTransportPairedValues(int normal, int tank) {
    return '$normal（$tank）';
  }

  @override
  String get fleetCombinedTransportPoints => '連合輸送量';

  @override
  String get fleetShowTransportDetails => '輸送量の詳細を表示';

  @override
  String get fleetTransportContribution => '艦隊基礎TP';

  @override
  String get fleetTransportTotal => '合計';

  @override
  String get fleetTransportKinuBonus => '鬼怒改二の内蔵補正';

  @override
  String fleetTransportRankValues(int s, int a) {
    return 'S：$s（A：$a）';
  }

  @override
  String get expeditionBrief => '遠征情報';

  @override
  String get repairBrief => '修理概要';

  @override
  String get repairDockMode => '入渠';

  @override
  String get anchorageRepairMode => '泊地';

  @override
  String get idle => '空き';

  @override
  String get inactive => '待機';

  @override
  String get repairing => '修理中';

  @override
  String get outOfRepairRange => '修理範囲外';

  @override
  String get unableToRepair => '修理不可';

  @override
  String get constructionBrief => '建造情報';

  @override
  String get questBrief => '任務情報';

  @override
  String get preSortieCheck => '出撃前チェック';

  @override
  String get sortieExperience => '出撃経験値';

  @override
  String get sortieCheckShipsMode => '艦娘';

  @override
  String get sortieCheckMapsMode => '海域';

  @override
  String get mapHpGauges => '海域ゲージ';

  @override
  String get noMapGaugeData => '海域ゲージデータがありません';

  @override
  String get noMapGaugeDataHint => 'ゲーム内で出撃海域を開いて同期してください';

  @override
  String get showClearedMaps => '攻略済みを表示';

  @override
  String get allMapsCleared => 'すべての海域を攻略済みです';

  @override
  String get forecast => '戦闘予測';

  @override
  String get waitingForSortieData => '出撃データ待機中';

  @override
  String get standby => '待機';

  @override
  String get compact => '簡潔';

  @override
  String get detailed => '詳細';

  @override
  String get questDesc => '任務詳細';

  @override
  String get questRewards => '任務報酬';

  @override
  String get accepted => '受注済';

  @override
  String get completed => '完了';

  @override
  String get updatedAt => '更新';

  @override
  String get questDaily => 'デイリー';

  @override
  String get questWeekly => 'ウィークリー';

  @override
  String get questMonthly => 'マンスリー';

  @override
  String get questOneTime => '単発';

  @override
  String get questOther => '他';

  @override
  String get questUnknown => '不明';

  @override
  String get inProgress => '進行中';

  @override
  String get clearWebCacheConfirmTitle => 'ブラウザのWebキャッシュを消去';

  @override
  String get clearWebCacheConfirmDesc =>
      'ブラウザのWebキャッシュを消去しますか？WebView が保持する一時データを削除します。ダウンロード済みのローカルリソースには影響しません。';

  @override
  String get confirmClear => '消去する';

  @override
  String get captureMode => 'データキャプチャモード';

  @override
  String get gameAndSound => 'ゲームとサウンド';

  @override
  String get gameSound => 'ゲームのサウンド';

  @override
  String get aboutApp => 'ヤハギについて';

  @override
  String editionVersion(String number) {
    return '学習版 $number';
  }

  @override
  String get disclaimerTitle => '免責事項 (DISCLAIMER)';

  @override
  String get disclaimerP1 =>
      '本プロジェクトは、プログラミング技術の交流と学習を目的として開発された、完全非営利かつ非公式のサードパーティ製汎用ブラウザツールです。「艦隊これくしょん -艦これ-」の公式や関連権利者とは一切関係ありません。';

  @override
  String get disclaimerP2 =>
      '本ソフトウェアは、ゲームサーバーの通信データに介入せず、遮断、再送、改ざんも行わず、プレイヤーに代わってゲーム操作を実行しません。原作者はソフトウェアの品質について、明示的にも黙示的にもいかなる保証も行いません（バグが一切ないこと、適合性、システムの安定性の保証を含みますが、これらに限りません）。';

  @override
  String get disclaimerP3 =>
      '本ソフトウェアの使用、または使用できないことによって生じた端末の破損、データ喪失、アカウント停止のリスク、その他の直接的または間接的な利益の損失について、原作者はいかなる法的・連帯責任も負いません。「技術学習」以外の目的で使用した場合に生じる著作権の争いや利用規約違反などのリスクは、すべて利用者の自己責任となります。';

  @override
  String get viewOnGitHub => 'GitHubを見る';

  @override
  String get officialWebsite => '公式サイト';

  @override
  String get checkForUpdates => '更新を確認';

  @override
  String get openSourceLicense => 'ライセンス: MIT License';

  @override
  String get harmonyOsSansNotice =>
      'このアプリは HarmonyOS Sans フォントを使用しています。© 2021 Huawei Device Co., Ltd.';

  @override
  String get newVersionFound => '🚀 新しいバージョンが見つかりました！';

  @override
  String get currentVersionLabel => '現在のバージョン';

  @override
  String get latestVersionLabel => '最新バージョン';

  @override
  String get updateContent => '更新内容:';

  @override
  String get later => '後で';

  @override
  String get goDownload => 'ダウンロードへ';

  @override
  String get alreadyLatest => '最新版です';

  @override
  String get alreadyLatestDesc => '現在のバージョンは最新です。';

  @override
  String get noRelease => 'リリースなし';

  @override
  String get noReleaseDesc => 'GitHub リポジトリにはまだリリースがありません。';

  @override
  String get checkFailed => '確認に失敗しました';

  @override
  String get networkError => 'ネットワークエラー';

  @override
  String get networkErrorDesc => '更新の確認中にエラーが発生しました。後でもう一度お試しください。';

  @override
  String get externalLinkOpenFailed => 'リンクを開けません。ブラウザがインストールされているか確認してください。';

  @override
  String get noUpdateLog => '更新ログなし';

  @override
  String get battleWarningOff => 'オフ';

  @override
  String get battleWarningConfirm => '警告を有効化';

  @override
  String get advanceWarningDisplayModeTitle => '警告の表示方法';

  @override
  String get advanceWarningAlwaysConfirm => '常に確認';

  @override
  String get advanceWarningSmart => 'スマート通知';

  @override
  String get advanceWarningSmartDescription =>
      '大破艦すべてに使用可能なダメコンが残っていると確認できた場合は上部に通知し、それ以外は確認ダイアログを表示します。';

  @override
  String get advanceWarningAlwaysConfirmDescription => '大破を検出すると確認ダイアログを表示。';

  @override
  String get advanceWarningTimingModeTitle => '警告のタイミング';

  @override
  String get advanceWarningTimingModeDescription => '変更は次回の出撃から適用。';

  @override
  String get advanceWarningPostBattle => '戦闘結果後に警告';

  @override
  String get advanceWarningAfterAdvance => '進撃後に警告';

  @override
  String get advanceWarningBothTimings => '両方で警告';

  @override
  String get advanceWarningAfterAdvanceDescription => '進撃成功後に大破を確認。';

  @override
  String get advanceWarningPostBattleDescription => '戦闘結果後に大破を確認。';

  @override
  String get advanceWarningBothTimingsDescription => '戦闘結果後と進撃成功後に大破を確認。';

  @override
  String get advanceWarningTimingRequired => '警告のタイミングを少なくとも1つ選択してください。';

  @override
  String get advanceWarningPostBattleOnlyWarning => '進撃成功後は大破状態を確認しなくなります。';

  @override
  String get postBattleDamageControlEquippedBody =>
      '戦闘終了時点で大破している艦がいます。該当艦と残りのダメコンを確認してください。';

  @override
  String get postBattleDamageControlDangerBody =>
      '戦闘終了時点で大破している艦がいます！ 次の戦闘に進まず、ゲーム画面で状態を確認してください。';

  @override
  String get advanceWarningDamageControlActive => '大破艦にダメコン装備あり';

  @override
  String get advanceWarningReloadGame => 'ゲーム再読み込み';

  @override
  String get advanceWarningReloadFrame => 'フレーム再読み込み';

  @override
  String get advanceWarningRefreshFailed =>
      '再読み込みが完了していません。ゲームの状態と装備を確認してください。';

  @override
  String get logoutSnackbar => 'ログアウトしてアカウント情報を消去しました。';

  @override
  String get logoutConfirmTitle => 'ログアウトしてアカウント情報を消去';

  @override
  String get logoutConfirmDesc =>
      'アプリ内ゲームページの Cookie、ローカルストレージ、キャッシュを消去してログイン画面へ戻ります。続行しますか？';

  @override
  String get logoutSucceeded => 'ログアウトしました。再度ログインしてください。';

  @override
  String get logoutFailed => 'ログアウトに失敗しました。しばらくしてからもう一度お試しください。';

  @override
  String get questCacheCleared => '任務データのローカルキャッシュを消去しました';

  @override
  String get webCacheCleared => 'ブラウザのWebキャッシュを消去しました';

  @override
  String get clearLogbook => '航海日誌データの消去';

  @override
  String get clearLogbookDesc =>
      'ローカルに保存された出撃、遠征、建造、開発、除籍、資源記録を消去します。この操作は元に戻せません。';

  @override
  String get clearLogbookConfirmTitle => '航海日誌データの消去';

  @override
  String get clearLogbookConfirmDesc =>
      '航海日誌のデータをすべて消去しますか？出撃、遠征、建造、開発、除籍、資源記録が削除されます。この操作は元に戻せません。';

  @override
  String get logbookCleared => '航海日誌データをすべて消去しました';

  @override
  String get antiCatbomb => '通信切断時の再試行（猫対策）';

  @override
  String get antiCatbombDesc =>
      '有効にすると、ネットワーク切断などでゲームのリクエストが失敗した場合、アプリがゲームを一時停止して再試行を続け、エラー画面（猫）が出るのを防ぎます。';

  @override
  String get close => '閉じる';

  @override
  String get cancel => 'キャンセル';

  @override
  String get confirm => '確認';

  @override
  String get waitingForData => 'データ待機中';

  @override
  String get fleetNoShips => '現在の艦隊に艦娘がいません';

  @override
  String get unorganized => '未編成';

  @override
  String get speed => '速力';

  @override
  String get totalLevel => '合計Lv';

  @override
  String get firepower => '火力';

  @override
  String get torpedo => '雷装';

  @override
  String get antiAir => '対空';

  @override
  String get antiSub => '対潜';

  @override
  String get airPower => '制空';

  @override
  String get los => '索敵';

  @override
  String get avgCondition => '最低コンディション';

  @override
  String get losDetail => '索敵詳細';

  @override
  String get totalLos => '索敵合計';

  @override
  String get specialAttack => '特殊攻撃';

  @override
  String get unknownShip => '未知の艦娘';

  @override
  String get unknownClass => '未知の艦種';

  @override
  String get needsResupply => '補給が必要';

  @override
  String get fuel => '燃料';

  @override
  String get ammo => '弾薬';

  @override
  String get hp => '耐久';

  @override
  String get waitingForEquip => '装備データの更新待ち';

  @override
  String get fastSpeed => '高速';

  @override
  String get slowSpeed => '低速';

  @override
  String get gotIt => 'OK';

  @override
  String get unknownEquip => '未知の装備';

  @override
  String get noBonusStats => '装備ステータスなし';

  @override
  String get condition => 'コンディション';

  @override
  String get noExpeditionFleet => '遠征中の艦隊はありません';

  @override
  String get expeditionInProgress => '遠征中';

  @override
  String get progress => '進行度';

  @override
  String get unlocked => '未開放';

  @override
  String get notRepairing => '入渠していません';

  @override
  String get repairProgress => '修理進行度';

  @override
  String get cost => '消費';

  @override
  String get notConstructing => '建造していません';

  @override
  String get lsc => '大型艦建造';

  @override
  String get normalConstruct => '通常建造';

  @override
  String get constructing => '建造中';

  @override
  String get constructProgress => '建造進行度';

  @override
  String get constructComplete => '建造完了';

  @override
  String get allRatings => 'すべての評価';

  @override
  String get noBattleRecords => '戦闘記録がありません';

  @override
  String get autoRecordHint => '出撃後に自動で記録されます。追加の操作は不要です';

  @override
  String get thisSortie => '今回の出撃';

  @override
  String get historicalRecords => '過去の戦果';

  @override
  String get resourceTrend => '資源推移';

  @override
  String get expeditionIncome => '遠征収益';

  @override
  String get noHistoricalRecords => '過去の戦果はありません';

  @override
  String get none => 'なし';

  @override
  String get unknownNode => '未知のマス';

  @override
  String get noResourceRecords => '資源記録がありません';

  @override
  String get resourceTrend24h => '24時間';

  @override
  String get resourceTrend7d => '7日';

  @override
  String get resourceTrend30d => '30日';

  @override
  String get resourceTrendAll => 'すべての記録';

  @override
  String get resourceTrendMainGroup => '4種の資源';

  @override
  String get resourceTrendAuxGroup => '補助資源';

  @override
  String get gadgetBypass => 'ゲームリソースミラーとIP制限回避';

  @override
  String get gadgetBypassDesc =>
      '有効にすると、ゲームクライアントの静的リソースをミラー経由で読み込みます。DMM の地域制限への互換処理は自動で動作し、このスイッチの影響を受けません。';

  @override
  String get gadgetBypassEnable => 'ミラー経由の読み込みを有効にする';

  @override
  String get gadgetBypassEndpoint => 'ミラーエンドポイント';

  @override
  String get endpointCustom => 'カスタム';

  @override
  String get gadgetBypassStatusOn => '有効';

  @override
  String get gadgetBypassStatusOff => '無効';

  @override
  String get gadgetBypassUnsupported => 'この端末では非対応（Android 8.0+ が必要）';

  @override
  String get gadgetBypassClearCache => 'キャッシュをクリア';

  @override
  String get gadgetBypassError => '迂回設定に失敗しました';

  @override
  String get gadgetBypassDiagnose => '403 とミラー接続を確認';

  @override
  String get gadgetBypassDiagnosing => '診断中...';

  @override
  String get gadgetBypassW00g => 'クライアントサーバー (w00g)';

  @override
  String get gadgetBypassEndpointProbe => 'ミラーエンドポイント';

  @override
  String get gadgetBypassKcsapi => 'ゲームデータAPI (kcsapi)';

  @override
  String get gadgetBypassReachable => '接続OK';

  @override
  String get gadgetBypassUnreachable => '接続不可';

  @override
  String get resourceTrendChart => '資源推移 (直近 100 件)';

  @override
  String get steel => '鋼材';

  @override
  String get bauxite => 'ボーキ';

  @override
  String get noExpeditionRecords => '遠征記録がありません';

  @override
  String get expeditionIncomeChart => '遠征収益統計 (直近 7 日間)';

  @override
  String get langZh => '简体中文';

  @override
  String get langZhHant => '繁體中文';

  @override
  String get langJa => '日本語';

  @override
  String get node => 'マス';

  @override
  String get friend => '自軍';

  @override
  String get enemy => '敵軍';

  @override
  String get drop => 'ドロップ';

  @override
  String get inExpedition => '遠征中';

  @override
  String get unknownProgress => '進行度不明';

  @override
  String get waitingForPortDataDescription => '母港に移動するかリロードすると更新されます';

  @override
  String get fleetNotFormed => '未編成';

  @override
  String get fleetStandby => '母港待機';

  @override
  String get shipsCount => '隻';

  @override
  String get noValue => 'なし';

  @override
  String get lineOfSight => '索敵';

  @override
  String get averageCondition => '最低コンディション';

  @override
  String get moraleRecoveryCountdown => '回復カウントダウン';

  @override
  String get moraleRecovered => '回復済み';

  @override
  String get moraleLookupTitle => '士気確認';

  @override
  String get moraleLookupBriefTitle => '士気概要';

  @override
  String get moraleLookupTeams => '編成';

  @override
  String get moraleLookupPresets => '編成記録';

  @override
  String get moraleLookupFleets => '現在の艦隊';

  @override
  String get moraleLookupPresetHelp => 'ゲーム内の「編成記録」を開くと読み込めます。';

  @override
  String get moraleLookupNoPresets => '保存された編成はありません';

  @override
  String get moraleLookupNoTrackedTeams => '士気確認で「この編成を通知」をオンにすると表示されます。';

  @override
  String get moraleLookupAwaitingFleet => '艦隊データを待っています';

  @override
  String get moraleLookupNoShips => '艦娘がいません';

  @override
  String get moraleLookupLowest => '最低士気';

  @override
  String get moraleLookupRecovery => '回復まで';

  @override
  String get moraleLookupMorale => '士気';

  @override
  String get moraleLookupShip => '艦娘';

  @override
  String get moraleLookupShipType => '艦種';

  @override
  String get moraleLookupSortie => '出撃中';

  @override
  String get moraleLookupExpedition => '遠征中';

  @override
  String get moraleLookupPartialSortie => '出撃艦あり';

  @override
  String get moraleLookupPartialExpedition => '遠征艦あり';

  @override
  String get moraleLookupTrack => 'この編成を通知';

  @override
  String get moraleLookupOn => 'ON';

  @override
  String get moraleLookupOff => 'OFF';

  @override
  String get moraleLookupThreshold => '通知しきい値';

  @override
  String get moraleLookupThresholdRange => '0～49 の整数を入力してください';

  @override
  String moraleLookupEstimatedRecovery(String teamName, int minimum) {
    return '$teamName の士気が回復（推定）・最低 $minimum';
  }

  @override
  String moraleLookupConfirmedRecovery(String teamName, int minimum) {
    return '$teamName の士気が回復・最低 $minimum';
  }

  @override
  String get moraleRecoveryNoticeSettingLabel => '士気確認';

  @override
  String moraleRecoveryNoticeCount(int count) {
    return '疲労回復通知（$count 編成）';
  }

  @override
  String moraleRecoveryNoticeEstimated(String fleetName, int minimumCondition) {
    return '$fleetName・最低コンディション $minimumCondition 到達見込み';
  }

  @override
  String moraleRecoveryNoticeConfirmed(String fleetName, int minimumCondition) {
    return '$fleetName・最低コンディションが $minimumCondition に到達';
  }

  @override
  String get toggleMoraleMetric => '最低コンディションと回復カウントダウンを切り替える';

  @override
  String get losDetails => '索敵詳細';

  @override
  String get airPowerDetails => '制空詳細';

  @override
  String get minimumValue => '最小';

  @override
  String get maximumValue => '最大';

  @override
  String get withoutBonus => '熟練度補正なし';

  @override
  String get showAirPowerDetails => '制空詳細を表示';

  @override
  String get unknownShipType => '未知の艦種';

  @override
  String get needsSupply => '補給が必要';

  @override
  String get equipmentDataWaiting => '装備データの更新待ち';

  @override
  String get highSpeed => '高速';

  @override
  String get lowSpeed => '低速';

  @override
  String get unknownEquipment => '未知の装備';

  @override
  String get noAdditionalStats => '装備ステータスなし';

  @override
  String get fatigue => 'コンディション';

  @override
  String get startupUpdateTitle => '新しいバージョン';

  @override
  String get backgroundAudio => 'バックグラウンドで音声を再生';

  @override
  String get backgroundAudioDesc => 'オンにすると、アプリがバックグラウンドに移動してもゲーム音声を再生します。';

  @override
  String get backgroundGameRetention => 'バックグラウンドでゲームを維持';

  @override
  String get backgroundGameRetentionDesc =>
      'ゲーム中は常駐通知を表示し、アプリ切り替え後にセッションが終了される可能性を減らします。電池消費が増える場合があります。';

  @override
  String get backgroundGameRetentionNotificationTitle => '矢矧はバックグラウンドで実行中';

  @override
  String get backgroundGameRetentionNotificationBody =>
      'ゲームセッションを維持中 · タップしてゲームに戻る';

  @override
  String get screenAwake => '画面を常にオン';

  @override
  String get screenAwakeDesc => 'オンにすると、アプリの使用中は画面が自動消灯しません。電池消費が増える場合があります。';

  @override
  String get gameToolbar => 'ゲームツールバー';

  @override
  String get toolbarAutoHide => '自動的に隠す';

  @override
  String get toolbarPersistent => '常に表示';

  @override
  String get back => '戻る';

  @override
  String get reload => '再読み込み';

  @override
  String get home => 'ホームに戻る';

  @override
  String get enterDmm => 'DMM ログインへ';

  @override
  String get enableGameAudio => 'ゲーム音声をオン';

  @override
  String get disableGameAudio => 'ゲーム音声をオフ';

  @override
  String get takeScreenshot => 'スクリーンショット';

  @override
  String get screenshotSaving => 'ゲーム画面を保存しています…';

  @override
  String get fitGameScreen => '表示を画面に合わせる';

  @override
  String get collapseToolbar => 'ツールバーを閉じる';

  @override
  String get editDone => '編集を完了';

  @override
  String get retryWithSystemNetwork => 'システムネットワークで再試行';

  @override
  String get displayMode => '表示モード';

  @override
  String get displayAuto => '自動';

  @override
  String get displayLandscape => '横画面';

  @override
  String get displayPortrait => '縦画面';

  @override
  String get allRanks => 'すべての評価';

  @override
  String battleFleetSummary(
    int friendAlive,
    int friendTotal,
    int enemyAlive,
    int enemyTotal,
  ) {
    return '味方 $friendAlive/$friendTotal　敵 $enemyAlive/$enemyTotal';
  }

  @override
  String dropLabel(String name) {
    return 'ドロップ：$name';
  }

  @override
  String get item => 'アイテム';

  @override
  String get friendFinalStatus => '味方艦隊の最終状態';

  @override
  String get enemyFinalStatus => '敵艦隊の最終状態';

  @override
  String get enemyFleet => '敵艦隊';

  @override
  String airStateLabel(String label) {
    return '制空：$label';
  }

  @override
  String get postBattleWarningTitle => '大破安全警告';

  @override
  String get advanceWarningMissingHeadline => 'ダメコンを装備していない大破艦がいます！';

  @override
  String get advanceWarningUnknownHeadline => '大破艦のダメコン装備状況が不明です！';

  @override
  String get advanceWarningEquippedHeadline =>
      '大破艦はダメコンを装備しています。残りの装備を確認してください。';

  @override
  String get advanceWarningEquippedBody =>
      '大破艦がいる状態で進撃を選択しました。艦船と残りのダメコンを確認してください。';

  @override
  String get advanceWarningMissing => 'ダメコン未装備';

  @override
  String get advanceWarningUnknown => 'ダメコン装備状況不明。ゲーム内の装備を確認してください';

  @override
  String advanceWarningEquipped(String items) {
    return '装備：$items';
  }

  @override
  String get advanceWarningPersonnel => '応急修理要員';

  @override
  String get advanceWarningGoddess => '応急修理女神';

  @override
  String advanceWarningShipPosition(int fleet, int position) {
    return '第$fleet艦隊・$position番艦';
  }

  @override
  String get advanceWarningMuteSortie => '今回の出撃では再度通知しない';

  @override
  String get postBattleWarningHeadline => '出撃艦隊に大破艦がいます！';

  @override
  String get postBattleWarningBody =>
      '大破艦がいる状態で進撃しました！直ちに操作を止め、次の戦闘へ進まないでください。';

  @override
  String get acknowledgeAndRetreat => '了解しました';

  @override
  String get postBattleWarningBanner => '戦闘後の安全警告：出撃艦隊に大破艦がいます。撤退してください！';

  @override
  String get noActiveExpedition => '遠征中の艦隊はありません';

  @override
  String get noSortieWarnings => '出撃警告はありません';

  @override
  String preSortieCriticalWarning(String fleetName) {
    return '$fleetName に大破艦がいます。出撃を中止してください！';
  }

  @override
  String preSortieSupplyWarning(String fleetName) {
    return '$fleetName に未補給の艦娘がいます';
  }

  @override
  String preSortieFatigueWarning(String fleetName) {
    return '$fleetName に疲労が回復していない艦娘がいます';
  }

  @override
  String preSortieMainEquipmentWarning(String fleetName, String shipNames) {
    return '$fleetName 装備不足（主スロット）：$shipNames';
  }

  @override
  String preSortieExtraEquipmentWarning(String fleetName, String shipNames) {
    return '$fleetName 装備不足（補強増設スロット）：$shipNames';
  }

  @override
  String get noPinnedQuests => '現在進行中の任務はありません';

  @override
  String get questsNeedSync => '任務画面を開いて情報を同期してください';

  @override
  String get questAwaitingConfirmation => '目標達成（確認待ち）';

  @override
  String get waitingQuestData => '任務データ待機中';

  @override
  String get waitingQuestDataDesc => 'ゲーム内の任務一覧を開くと、受注中の任務が自動的に同期されます';

  @override
  String get diagnosticsAndAbout => '診断とアプリ情報';

  @override
  String get safetyBoundary => '安全上の制限';

  @override
  String get applyingNetworkSettings => 'ネットワーク設定を適用しています…';

  @override
  String networkSettingsApplied(String message) {
    return 'ネットワーク設定を適用しました：$message';
  }

  @override
  String get clearingProxy => 'アプリ内プロキシを解除しています…';

  @override
  String get systemNetworkRestored => 'システムネットワークに戻しました。';

  @override
  String screenshotSaved(String path) {
    return 'ゲーム画面をギャラリーに保存しました：$path';
  }

  @override
  String get screenshotFailed => 'ゲーム画面の保存に失敗しました。しばらくしてからもう一度お試しください。';

  @override
  String startupUpdateMessage(String version) {
    return 'ヤハギ $version がリリースされました。';
  }

  @override
  String get gameStatusError => 'ゲーム状態エラー';

  @override
  String get gameStatusErrorDesc => 'Web ページまたは取得状態に異常があります。設定の診断情報を確認してください。';

  @override
  String get browserOnlyCaptureOff => '閲覧専用モード · データ取得オフ';

  @override
  String get browserOnlyCaptureOffDesc => 'ゲームは動作を続けますが、艦隊・任務・戦闘情報の更新は停止します。';

  @override
  String capturedCount(int count) {
    return '$count 件取得済み';
  }

  @override
  String get waitingKcsapi => '/kcsapi/ の応答を待機中';

  @override
  String get ignoredNonTargetMessage => '対象外メッセージを無視しました';

  @override
  String get readOnlyNoActions => '読み取り専用';

  @override
  String get readOnlyNoActionsDesc => 'クリック、補給、編成、出撃、任務受領を自動実行しません。';

  @override
  String get noCookieRead => 'Cookie を読み取りません';

  @override
  String get noCookieReadDesc =>
      'JS ブリッジは API パス、機密パラメーターを除いたリクエスト情報、応答などのゲームデータを取得します。Cookie は読み取りません。';

  @override
  String get browserIdle => 'Web ページ待機中';

  @override
  String get browserLoading => 'Web ページ読み込み中';

  @override
  String get browserReady => 'Web ページ準備完了';

  @override
  String get browserFailed => 'Web ページ読み込み失敗';

  @override
  String get capturePreparing => 'ゲームAPIの通信キャプチャを準備中';

  @override
  String get captureReady => '取得準備完了';

  @override
  String get captureActive => 'ゲームAPIの通信をキャプチャ中';

  @override
  String get captureUnsupported => 'この WebView はフレームをまたぐ通信キャプチャに対応していません';

  @override
  String get captureFailed => 'ゲームAPIの通信キャプチャを開始できませんでした';

  @override
  String get captureCheckingDesc => 'Android WebView が通信キャプチャに対応しているか確認しています。';

  @override
  String get captureReadyDesc => '/kcsapi/ の応答待機中です。ゲームは通常どおり操作できます。';

  @override
  String get portCaptureVerified => '母港 API の確認に成功しました';

  @override
  String get captureReceived => 'ゲームAPIの応答を受信しました。';

  @override
  String captureLatest(String path) {
    return '最新の取得：$path';
  }

  @override
  String get captureUnsupportedDesc => 'ゲームは動作しますが、現在の端末では Web 閲覧のみ利用できます。';

  @override
  String get captureFailedDesc => 'ゲームは動作します。ページを再読み込みして再試行できます。';

  @override
  String networkApplyFailed(String code, String message) {
    return '設定に失敗しました [$code]：$message';
  }

  @override
  String networkRestoreFailed(String code, String message) {
    return '復元に失敗しました [$code]：$message';
  }

  @override
  String get tcpConnection => 'TCP 接続';

  @override
  String get gameService => 'ゲームサービス';

  @override
  String get externalNetwork => 'Google（外部ネットワーク）';

  @override
  String get statusUnknown => '不明';

  @override
  String get statusSuccess => '成功';

  @override
  String get statusFailed => '失敗';

  @override
  String get statusSkipped => 'スキップ';

  @override
  String get formula33 => '33式';

  @override
  String fatigueValue(int value) {
    return 'コンディション $value';
  }

  @override
  String get fcdMapSectionTitle => 'データ更新';

  @override
  String get fcdMapDataTitle => '戦闘予測データ';

  @override
  String fcdMapDataVersion(String version) {
    return 'データバージョン：$version';
  }

  @override
  String fcdMapLastChecked(String time) {
    return '最終確認：$time';
  }

  @override
  String get fcdMapNeverChecked => '最終確認：未確認';

  @override
  String fcdMapSource(String source) {
    return '更新元：$source';
  }

  @override
  String get fcdMapAttribution => 'データ提供：poi FCD（MIT）';

  @override
  String get fcdMapCheckUpdates => '戦闘予測データの更新を確認';

  @override
  String get fcdMapUpToDate => '戦闘予測データは最新です。';

  @override
  String fcdMapUpdated(String oldVersion, String newVersion) {
    return '戦闘予測データを $oldVersion から $newVersion に更新し、すぐに適用しました。';
  }

  @override
  String get fcdMapNetworkError => 'データ更新元に接続できません。しばらくしてから再試行してください。';

  @override
  String get fcdMapValidationError => 'ダウンロードしたデータを検証できなかったため、現在のバージョンを保持しました。';

  @override
  String get fcdMapStorageError => 'データを保存できなかったため、現在のバージョンを保持しました。';

  @override
  String get questCatalogDataTitle => '任務データ';

  @override
  String questCatalogDataVersion(String version) {
    return 'データバージョン：$version';
  }

  @override
  String get questCatalogNeverChecked => '最終確認：未確認';

  @override
  String questCatalogLastChecked(String time) {
    return '最終確認：$time';
  }

  @override
  String get questCatalogCheckUpdates => '任務データの更新を確認';

  @override
  String get questCatalogUpToDate => '任務データは最新です。';

  @override
  String questCatalogUpdated(String oldVersion, String newVersion) {
    return '任務データを $oldVersion から $newVersion に更新し、すぐに適用しました。';
  }

  @override
  String get questCatalogNetworkError => '任務データの更新元に接続できません。後でもう一度お試しください。';

  @override
  String get questCatalogValidationError =>
      'ダウンロードした任務データを検証できませんでした。現在のバージョンを保持します。';

  @override
  String get questCatalogStorageError => '任務データを保存できませんでした。現在のバージョンを保持します。';

  @override
  String get gameFrameRateTitle => 'ゲームフレームレート';

  @override
  String get gameFrameRateAutomatic => '自動';

  @override
  String get gameFrameRateStable60 => '60 FPS';

  @override
  String get gameFrameRateStable60Desc => '常に 60 FPS で動作し、自動的に下げません。';

  @override
  String get gameFrameRateStable30 => '30 FPS';

  @override
  String get gameFrameRateStable30Desc => '常に 30 FPS で動作し、消費電力と発熱を抑えます。';

  @override
  String get gameFrameRateHighRefresh => '高リフレッシュレート';

  @override
  String get gameFrameRateHighRefreshDesc =>
      '60 FPS の制限を解除し、画面のリフレッシュレートに追従します。消費電力や発熱が増える場合があります。';

  @override
  String get gameFrameRateHighRefreshDialogTitle => '高リフレッシュレートモードを有効にしますか？';

  @override
  String get gameFrameRateHighRefreshDialogBody =>
      '高リフレッシュレートモードはゲームのフレームレートを変更します。消費電力や発熱が増えたり、アニメーションが乱れたりする場合があります。アカウントへの影響には不明な点もあります。リスクを理解したうえで有効にしてください。';

  @override
  String get gameFrameRateHighRefreshDialogConfirm => 'リスクを理解して有効にする';

  @override
  String get gameFrameRateAutomaticDesc =>
      '上限を 60 FPS とし、不安定な動作が続く場合や、システムの省電力モードが有効な場合、端末の発熱時には自動的に 30 FPS へ下げます。';

  @override
  String get gameFrameRateUnsupported =>
      '現在の Android WebView はフレームレート調整に対応していないため、ゲーム本来のフレームレートを維持します。';

  @override
  String get gameRenderingModeTitle => 'ゲーム描画モード';

  @override
  String get gameRenderingModeStandard => '軽量モード';

  @override
  String get gameRenderingModeStandardDesc =>
      'Flutter PlatformView + Texture Layer + WebGL。画面合成の負荷を軽減します。端末によっては表示やタッチ操作に問題が生じることがあります。';

  @override
  String get gameRenderingModeCompatibility => 'バランスモード';

  @override
  String get gameRenderingModeCompatibilityDesc =>
      'Flutter PlatformView + Hybrid Composition + WebGL。ゲーム性能と端末互換性を両立します。';

  @override
  String get gameRenderingModeCanvas => '互換モード';

  @override
  String get gameRenderingModeCanvasDesc =>
      'Flutter PlatformView + Hybrid Composition + Canvas。WebGL を回避し、GPU / WebGL の互換性問題を優先的に解決します。描画性能が低下する場合があります。';

  @override
  String get gameRenderingModeNativeActivity => 'ネイティブ独立描画（推奨）';

  @override
  String get gameRenderingModeNativeActivityDesc =>
      'Activity Direct WebView + WebGL。理論上、合成負荷が低く、ネイティブ互換性に優れています。';

  @override
  String get gameRenderingModeConfirmTitle => 'ゲーム描画モードを切り替えますか？';

  @override
  String get gameRenderingModeConfirmMessage =>
      '描画モードを切り替えるとアプリが自動的に再起動し、ゲームページが再読み込みされます。進行中の操作を終了してから切り替えてください。';

  @override
  String get gameRenderingModeBattleWarning =>
      '戦闘中の可能性があります。今切り替えると戦闘画面が中断されるため、戦闘終了後の変更を推奨します。';

  @override
  String get gameRenderingModeChanging => 'ゲームページを再構築しています…';

  @override
  String get gameRenderingModeApplied => '描画モードを切り替えました。';

  @override
  String get gameRenderingModeFailed => '切り替えに失敗しました。現在の設定を維持するか、安全なモードへ戻しました。';

  @override
  String get nativeGameSurfaceSwitchRenderingModeHint =>
      '現在の端末はこのモードに対応していません。左側のメニューをスクロールし、【設定 - ゲーム動作】で描画モードを切り替えてください。';

  @override
  String nativeGameSurfacePageInitializationFailed(
    String stage,
    String errorType,
  ) {
    return 'ゲーム画面の初期化に失敗しました [$stage]：$errorType';
  }

  @override
  String get senka => '戦果';

  @override
  String get ownedInventory => '保有一覧';

  @override
  String get improvement => '改修';

  @override
  String get briefing => '概要';

  @override
  String get check => 'チェック';

  @override
  String get restoreDefaultOrder => '既定の並び順に戻す';

  @override
  String get sortAscending => '昇順';

  @override
  String get sortDescending => '降順';

  @override
  String sortPriority(int priority) {
    return '第$priority優先';
  }

  @override
  String get sortLockedState => 'ロック済み';

  @override
  String get sortTemporaryState => '一時ソート';

  @override
  String get sortHeaderHint => '選択で並び順を切替。長押しまたは Shift+Enter でロック';

  @override
  String get sortHeaderLockedHint => '選択で昇順・降順を切替。長押しまたは Shift+Enter でロック解除';

  @override
  String get sortLockAction => '次の優先順位としてロック';

  @override
  String get sortUnlockAction => '現在のソートロックを解除';

  @override
  String get settingsTabScreen => '外観とレイアウト';

  @override
  String get settingsTabSound => 'サウンド';

  @override
  String get settingsTabBattle => '出撃と戦闘';

  @override
  String get settingsTabNotification => '通知とリマインダー';

  @override
  String get settingsTabNetwork => 'ネットワークと接続';

  @override
  String get settingsTabData => 'データ管理';

  @override
  String get settingsTabAboutSupport => '情報とサポート';

  @override
  String get notificationSectionSystem => 'システム通知の状態';

  @override
  String get notificationSectionSystemDesc =>
      '通知と正確なアラームの権限を許可すると、画面ロック中やバックグラウンドでも遠征・入渠などの通知を定刻に表示し、システムの省電力制御による遅延を防げます。該当項目をタップすると、システム設定で直接有効にできます。';

  @override
  String get notificationPermissionGranted => '通知権限は許可されています';

  @override
  String get notificationPermissionDenied => '通知権限が許可されていません';

  @override
  String get notificationExactAlarmGranted => '正確なアラームは許可されています';

  @override
  String get notificationExactAlarmDenied => '正確なアラームは未許可です。省電力互換モードを使用します';

  @override
  String get notificationChannelsEnabled => '通知チャンネルは利用可能です';

  @override
  String get notificationChannelsDisabled => '通知チャンネルがシステムで無効です';

  @override
  String get notificationSectionGeneral => '全体通知サービス';

  @override
  String get notificationEnableMaster => '通知サービスを有効化';

  @override
  String get notificationSound => '通知音';

  @override
  String get notificationVibration => '振動通知';

  @override
  String get notificationSectionOngoing => 'バックグラウンドで進行状況を常時表示';

  @override
  String get notificationOngoingLive => '常駐リアルタイム進行状況カード';

  @override
  String get notificationProgress => '進捗バー';

  @override
  String get notificationPercent => '割合(%)';

  @override
  String get notificationCountdown => 'カウントダウン';

  @override
  String get notificationSectionTypes => '通知種別とタイミング';

  @override
  String get notificationExpedition => '遠征';

  @override
  String get notificationRepair => '入渠';

  @override
  String get notificationAnchorage => '泊地';

  @override
  String get notificationConstruction => '建造';

  @override
  String get notificationMorale => '疲労 / キラ付け';

  @override
  String get notificationPunctual => '定刻';

  @override
  String get notificationPreempt30s => '30秒前';

  @override
  String get notificationPreempt60s => '60秒前';

  @override
  String get notificationPreempt120s => '2分前';

  @override
  String get notificationRepairPunctual => '定刻';

  @override
  String get notificationAnchorage20m => '20分経過時の初回修理';

  @override
  String get notificationAnchorageFull => '全回復';

  @override
  String get notificationAnchorageBoth => '両方通知';

  @override
  String get frameRateSettingsSection => 'フレームレート設定';

  @override
  String get battleAlertsSection => '戦闘通知';

  @override
  String get battleDamageVibration => '戦闘損傷時の振動通知';

  @override
  String get battleDamageVibrationDesc => '味方艦娘が戦闘中に中破または大破になったとき振動で通知します。';

  @override
  String get battleStatusEffectsSection => '戦闘ステータス効果';

  @override
  String get battleStatusEffectsEnabled => 'ステータス効果を有効化';

  @override
  String get battleStatusEffectsEnabledDesc => '損傷点滅、損傷振動、士気キラキラをまとめてオン／オフします。';

  @override
  String get battleEffectDisplayScope => '画面表示範囲';

  @override
  String get battleEffectDisplayScopeDesc => '損傷点滅と士気キラキラを表示する艦娘画面を選びます。';

  @override
  String get battleEffectScopePredictionOnly => '戦闘予測のみ';

  @override
  String get battleEffectScopeFleetOnly => '編成のみ';

  @override
  String get battleEffectScopeAll => 'すべて';

  @override
  String get battleDamagePulse => '損傷点滅';

  @override
  String get battleDamagePulseDesc => '現在の耐久値に応じて、艦娘画像の枠を損傷段階別に点滅させます。';

  @override
  String get battleDamageVibrationEffect => '損傷振動';

  @override
  String get battleDamageVibrationEffectDesc => '味方艦が戦闘中に指定した損傷段階になった時点で振動します。';

  @override
  String get battleMoraleSparkle => '士気キラキラ効果';

  @override
  String get battleMoraleSparkleDesc =>
      'Cond 50 以上で艦娘画像の周囲に点滅または常時点灯する星を表示します。疲労顔と疲労警告には影響しません。';

  @override
  String get battleMoraleSparkleBlinking => '点滅';

  @override
  String get battleMoraleSparkleSteady => '常時点灯';

  @override
  String get battleEffectOff => 'オフ';

  @override
  String get battleEffectMinorOnly => '小破のみ';

  @override
  String get battleEffectModerateOnly => '中破のみ';

  @override
  String get battleEffectHeavyOnly => '大破のみ';

  @override
  String get battleEffectAll => 'すべて有効';

  @override
  String get battlePredictionSection => '戦闘予測';

  @override
  String get battleEnemyPreviewPortraits => '戦闘前の敵艦画像';

  @override
  String get battleEnemyPreviewPortraitsDesc => '戦闘予測に戦闘前の敵艦画像を表示します。';

  @override
  String get battleLastFormationHint => '前回選択した陣形を表示';

  @override
  String get battleLastFormationHintDesc =>
      '出撃マス到達時に、そのマスで前回使用した陣形を戦闘予測に表示します。';

  @override
  String get fleetInformationSyncTitle => '艦隊情報の同期';

  @override
  String get fleetInformationSyncImmediate => '即時同期';

  @override
  String get fleetInformationSyncSettlement => '戦闘結果で同期';

  @override
  String get fleetInformationSyncImmediateDesc =>
      '戦闘データを受信した時点で艦隊の耐久と応急修理要員・女神の消費を反映します。';

  @override
  String get fleetInformationSyncSettlementDesc =>
      '戦闘結果を受信した時点で艦隊の耐久と応急修理要員・女神の消費を反映します。';

  @override
  String get fleetInformationSyncSaveFailed => '保存に失敗しました。もう一度お試しください。';

  @override
  String get battleEnemyPreviewPosition => '戦闘前の敵艦予測の位置';

  @override
  String get battleEnemyPreviewPositionDesc => '戦闘前の敵艦予測を味方HPバーの上または下に表示します。';

  @override
  String get battleEnemyPreviewPositionAbove => '上';

  @override
  String get battleEnemyPreviewPositionBelow => '下';

  @override
  String get battleSectionOrder => '情報エリアの順序';

  @override
  String get battleSectionOrderDescription => '情報エリアの表示順序を調整します。';

  @override
  String get battleSectionOrderAdjust => '変更';

  @override
  String get battleSectionOrderHint => '上下の矢印で変更すると自動で保存されます';

  @override
  String get battleSectionSortieMap => '海域ミニマップ';

  @override
  String get battleSectionEnemyPreview => '敵艦予測';

  @override
  String get battleSectionPredictionResult => '予測結果';

  @override
  String get battleSectionOrderRestoreDefault => '既定に戻す';

  @override
  String get battleSectionOrderSaveFailed => '保存に失敗しました。もう一度お試しください。';

  @override
  String battleSectionOrderMoveUp(String section) {
    return '$sectionを上へ移動';
  }

  @override
  String battleSectionOrderMoveDown(String section) {
    return '$sectionを下へ移動';
  }

  @override
  String battleLastFormation(String formation) {
    return '前回：$formation';
  }

  @override
  String get improvementDatasetTitle => '改修計画データ';

  @override
  String improvementDatasetVersion(String version) {
    return 'データバージョン $version';
  }

  @override
  String get improvementDatasetNeverChecked => '手動確認はまだ行われていません';

  @override
  String improvementDatasetLastChecked(String time) {
    return '最終確認 $time';
  }

  @override
  String get improvementDatasetManualUpdate => '改修データを手動更新';

  @override
  String improvementDatasetUpToDate(String version) {
    return '最新のデータです（$version）';
  }

  @override
  String improvementDatasetUpdated(String oldVersion, String newVersion) {
    return '改修データを $oldVersion から $newVersion に更新し、画面へ反映しました。';
  }

  @override
  String improvementDatasetNetworkError(String version) {
    return 'ネットワーク接続に失敗したため、ローカルデータ（$version）を使用します。';
  }

  @override
  String improvementDatasetValidationError(String version) {
    return 'リモートデータの検証に失敗したため、ローカルデータ（$version）を維持しました。';
  }

  @override
  String improvementDatasetStorageError(String version) {
    return 'データの保存に失敗したため、ローカルデータ（$version）を維持しました。';
  }

  @override
  String get networkValidationHostEmpty => 'アドレスを入力してください';

  @override
  String get networkValidationControlCharacter => '改行や制御文字は使用できません';

  @override
  String get networkValidationHttpScheme => 'http:// は入力せず、サーバーアドレスのみ入力してください。';

  @override
  String get networkValidationSocksScheme =>
      'socks:// は入力せず、サーバーアドレスのみ入力してください。';

  @override
  String get networkValidationScheme => 'プロトコル名は入力できません';

  @override
  String get networkValidationPath => 'パスは入力できません';

  @override
  String get networkValidationCredentials => 'ユーザー名やパスワードは入力できません';

  @override
  String get networkValidationIpv6 => 'IPv6 アドレスの形式が正しくありません（使用できない文字が含まれています）';

  @override
  String get networkValidationPortEmpty => 'ポート番号を入力してください';

  @override
  String get networkValidationPortDecimal => 'ポート番号に小数は使用できません';

  @override
  String get networkValidationPortNegative => 'ポート番号に負数は使用できません';

  @override
  String get networkValidationPortZero => 'ポート番号に 0 は使用できません';

  @override
  String get networkValidationPortInteger => 'ポート番号は整数で入力してください';

  @override
  String get networkValidationPortRange => 'ポート番号は 1～65535 の範囲で入力してください';

  @override
  String get gadgetBypassRestricted => '制限あり';

  @override
  String get networkProxyOperationBusy => 'プロキシ設定を適用中です';

  @override
  String get networkUnknownProxyMode => '不明なプロキシモードです';

  @override
  String get shipGirl => '艦娘';

  @override
  String get equipment => '装備';

  @override
  String get inventoryTypeSuffix => ' 種類';

  @override
  String get inventoryFilterResults => '絞り込み結果 ';

  @override
  String get inventoryOwned => '保有';

  @override
  String get inventoryUnowned => '未保有';

  @override
  String unownedShipSummary(int count, int excluded) {
    return '$count隻表示・除外済み $excluded隻';
  }

  @override
  String get unownedShipExcludedLabel => '除外済み';

  @override
  String get unownedShipReminderHint =>
      'チェックを外した艦娘を入手すると、通知と振動でお知らせします。チェックを入れた艦娘は通知の対象外です。';

  @override
  String get clearNewShipExclusions => '除外を解除';

  @override
  String get resetFilter => '絞り込みをリセット';

  @override
  String unownedEquipmentSummary(int count) {
    return '未保有装備を $count個表示';
  }

  @override
  String get otherType => 'その他';

  @override
  String newShipFallbackName(int id) {
    return '艦娘 No.$id';
  }

  @override
  String get newShipAlertTitle => '未保有艦娘を発見';

  @override
  String newShipAlertBody(String names) {
    return '$names、ロックをお忘れなく';
  }

  @override
  String get acknowledge => '了解';

  @override
  String get shipName => '艦名';

  @override
  String get shipType => '艦種';

  @override
  String get level => 'レベル';

  @override
  String get armor => '装甲';

  @override
  String get luck => '運';

  @override
  String get evasion => '回避';

  @override
  String get lockedStatus => 'ロック';

  @override
  String get equipmentName => '装備名';

  @override
  String get equipmentTotalRemaining => '合計（残り）';

  @override
  String get equipmentImprovementProficiency => '改修／熟練度';

  @override
  String get equipmentOfficialId => '公式ID';

  @override
  String get equipmentInstanceId => 'インスタンスID';

  @override
  String get equipmentUsage => '装備状況';

  @override
  String get highSpeedPlus => '高速+';

  @override
  String get all => 'すべて';

  @override
  String get equipmentMainGun => '主砲';

  @override
  String get equipmentSecondaryGun => '副砲／高角砲';

  @override
  String get equipmentMachineGun => '機銃';

  @override
  String get equipmentTorpedo => '魚雷／甲標的';

  @override
  String get equipmentCarrierAircraft => '艦載機';

  @override
  String get equipmentSeaplane => '水上機';

  @override
  String get equipmentLandBasedAircraft => '陸上機';

  @override
  String get equipmentRadar => '電探';

  @override
  String get equipmentLandingTransport => '上陸／輸送';

  @override
  String get equipmentSupport => '補助／その他';

  @override
  String get questAll => '全任務';

  @override
  String get chineseTranslation => '中国語訳';

  @override
  String get searchQuest => '任務を検索';

  @override
  String get filterQuest => '任務を絞り込む';

  @override
  String get searchQuestHint => '番号・任務名・説明・報酬を検索（空白区切りでいずれかに一致）';

  @override
  String get questAvailable => '未受注';

  @override
  String get questAcceptedOnly => '受注済みのみ（報酬待ちを含む）';

  @override
  String get questClaimable => '報酬待ち';

  @override
  String get questInferredCompleted => '完了推定';

  @override
  String get questStateUnknown => '状態不明';

  @override
  String get questFilterHelp =>
      '解放済みには未受注・遂行中・報酬待ち、未解放には状態不明、完了には報酬待ちと完了推定を含みます。';

  @override
  String get questNoResults => '条件に一致する任務がありません';

  @override
  String get questNoResultsHint => '検索内容を変更するか、絞り込みを解除してください。';

  @override
  String questResultsCount(int count) {
    return '全 $count 件';
  }

  @override
  String get clear => 'クリア';

  @override
  String get done => '完了';

  @override
  String get clearAll => 'すべてクリア';

  @override
  String get questType => '任務種別';

  @override
  String get allTypes => 'すべての種別';

  @override
  String get questFormation => '編成';

  @override
  String get questSortie => '出撃';

  @override
  String get questExercise => '演習';

  @override
  String get questSupplyRepair => '補給/入渠';

  @override
  String get questFactory => '工廠';

  @override
  String get questRemodeling => '改装';

  @override
  String get questPeriod => '任務周期';

  @override
  String get allPeriods => 'すべての周期';

  @override
  String get questSeasonal => 'クォータリー';

  @override
  String get questYearly => 'イヤーリー';

  @override
  String get unlockStatus => '解放状態';

  @override
  String get allStatuses => 'すべての状態';

  @override
  String get questUnlocked => '解放済み';

  @override
  String get questLocked => '未解放';

  @override
  String get noDescription => '説明はありません';

  @override
  String get completionConditions => '達成条件';

  @override
  String get questEligibleFleets => '編成条件を満たしている艦隊：';

  @override
  String get questNoEligibleFleet => '条件を満たす艦隊なし';

  @override
  String get questEligibleFleetFirst => '第一艦隊';

  @override
  String get questEligibleFleetSecond => '第二艦隊';

  @override
  String get questEligibleFleetThird => '第三艦隊';

  @override
  String get questEligibleFleetFourth => '第四艦隊';

  @override
  String get questRelations => '関連任務';

  @override
  String get prerequisiteQuests => '前提任務';

  @override
  String get followingQuests => '後続任務';

  @override
  String get notCompleted => '未達成';

  @override
  String get gameResourceCacheTitle => 'ゲームリソースのローカルキャッシュ';

  @override
  String get gameResourceCacheDesc =>
      'リソースは「艦隊これくしょん -艦これ-」公式サーバーから取得します。キャッシュはいつでも削除できます。';

  @override
  String get gameResourceCacheNone => '一時キャッシュ';

  @override
  String get gameResourceCacheNoneDesc =>
      'リソースは事前ダウンロードせず、プレイ中に必要な分だけキャッシュします。保存期間は最長 7 日、使用量は最大 2 GB で、期限切れまたは上限超過時に自動削除されます。';

  @override
  String get gameResourceCacheLight => '軽量キャッシュ';

  @override
  String get gameResourceCacheLightDesc =>
      '起動ファイル、よく使う UI、保有艦娘の立ち絵と装備リソースをキャッシュします。';

  @override
  String get gameResourceCacheFull => 'ローカルキャッシュ';

  @override
  String get gameResourceCacheFullDesc =>
      '基本リソース（約 5.72 GB）を事前ダウンロードします。完了を待たずにダウンロードしながらプレイできます。新しいコンテンツはプレイ中に自動でキャッシュします。';

  @override
  String get gameResourceCacheStart => 'ダウンロード開始';

  @override
  String get gameResourceCachePause => '一時停止';

  @override
  String get gameResourceCacheResume => '再開';

  @override
  String get gameResourceCacheCheck => '整合性を確認';

  @override
  String get gameResourceCacheRepair => '不足・破損を修復';

  @override
  String get gameResourceCacheClear => 'ローカルキャッシュを削除';

  @override
  String get gameResourceCacheIntegrityComplete => 'キャッシュに不足や破損はありません';

  @override
  String get gameResourceCacheMissing => '不足';

  @override
  String get gameResourceCacheDamaged => '破損';

  @override
  String get gameResourceCacheOutdated => '確認待ち';

  @override
  String get gameResourceCacheItems => '件';

  @override
  String gameResourceCacheStoredSize(String size) {
    return 'キャッシュ済み $size';
  }

  @override
  String gameResourceCacheIntegritySummary(
    int missing,
    int damaged,
    int pending,
  ) {
    return '不足 $missing 件・破損 $damaged 件・確認待ち $pending 件';
  }

  @override
  String get gameResourceCachePendingRetained =>
      '確認待ちのリソースは端末内に保持され、自動的には削除されません。';

  @override
  String get gameResourceCacheDownloadConfirmTitle => 'キャッシュをダウンロードしますか？';

  @override
  String get gameResourceCacheDownloadConfirmDesc =>
      '選択したモードのリソースを公式サーバーから一括取得します。いつでも一時停止・再開できます。';

  @override
  String get gameResourceCacheMobileConfirmDesc =>
      '現在モバイル回線を使用しています。通信量を消費して今回のダウンロードを続けますか？';

  @override
  String get gameResourceCacheWaitingForWifi => 'Wi-Fi を待機しています。接続後に自動で再開します。';

  @override
  String get gameResourceCachePreloadProxyBlocked =>
      'Kanxy との併用中は事前ダウンロードを一時停止します。Kanxy VPN を切断し、Yahagi のネットワーク設定をシステムネットワークに戻すと再開できます。';

  @override
  String get gameResourceCacheManifestNotReady =>
      'リソースの一覧がまだ準備できていません。ゲームを開き、一覧が読み込まれてからダウンロードしてください。';

  @override
  String get gameResourceCacheKanxyClearAndReload =>
      'Kanxy キャッシュを削除してゲームを再読み込み';

  @override
  String get gameResourceCacheKanxyReloaded =>
      'Yahagi の Kanxy リソースキャッシュを削除し、ゲームを再読み込みしました。';

  @override
  String get gameResourceCacheKanxyCleared =>
      'Yahagi の Kanxy リソースキャッシュを削除しました。ゲームを手動で再読み込みしてください。';

  @override
  String get gameResourceCacheClearConfirmTitle => 'ゲームリソースキャッシュを削除しますか？';

  @override
  String get gameResourceCacheClearConfirmDesc =>
      'ダウンロード済みリソースを削除します。モード設定は保持されます。';

  @override
  String get gameResourceCacheCapacityBlocked =>
      '空き容量が不足しているか、ゲームリソースキャッシュが 50 GB の上限に達しています。';

  @override
  String get gameResourceCacheActionFailed =>
      'キャッシュ操作を完了できませんでした。しばらくしてからお試しください。';

  @override
  String get gameResourceCacheUnsupported =>
      '現在の Android WebView はゲームリソースのローカルキャッシュに対応していません。WebView を更新してください。';

  @override
  String get gameResourceCacheUnavailable =>
      'ローカルキャッシュの初期化または整理に失敗しました。空き容量を確認してアプリを再起動してください。ゲームの閲覧は続けられます。';

  @override
  String get gameResourceCacheManifestFailed =>
      '事前ダウンロード用リストの読み込みに失敗しました。ゲームに入ると再試行できます。';

  @override
  String get confirmGameRefreshTitle => 'ゲームを更新しますか？';

  @override
  String get gameRefreshDialogDescription =>
      'ゲームを更新しますか？\n\n「ゲームページを更新」はブラウザーの更新と同じです。\n「ゲームを再読み込み」はゲームフレームだけを再読み込みするため通常は高速ですが、猫や通信エラーが発生する可能性があります。自己責任で使用してください。';

  @override
  String get refreshGamePage => 'ゲームページを更新';

  @override
  String get reloadGame => 'ゲームを再読み込み';

  @override
  String get frameRefreshShortcutLabel => 'ゲームフレームを更新';

  @override
  String get frameRefreshShortcutConfirmTitle => 'ゲームフレームを更新しますか？';

  @override
  String get frameRefreshShortcutConfirmDescription =>
      'ゲームフレームだけを再読み込みするため通常は高速ですが、猫や通信エラーが発生する可能性があります。自己責任で使用してください。';

  @override
  String get frameRefreshShortcutSkipConfirmation => '次回から表示しない';

  @override
  String get frameRefreshShortcutConfirmAction => '更新する';

  @override
  String get gameFrameNotFound => 'ゲームフレームが見つかりません。ゲームに入ってから再試行してください。';

  @override
  String get gameHtmlWrapNotFound => 'ゲーム本体が見つかりません。読み込みを待ってから再試行してください。';

  @override
  String get gameFrameReloadBlocked =>
      'ゲームフレームを再読み込みできませんでした。しばらくしてから再試行してください。';

  @override
  String get gameFrameReloadUnsupported =>
      '現在の端末の Android WebView は古いため、子フレームへのスクリプト注入に対応していません。';

  @override
  String get logbookResourceDrop => '資源ドロップ';

  @override
  String get logbookItemDrop => 'アイテムドロップ';

  @override
  String get logbookResourceNode => '資源マス';

  @override
  String get logbookFriendFormation => '味方陣形';

  @override
  String get logbookEnemyFormation => '敵陣形';

  @override
  String get logbookAirSuperiority => '制空状態';

  @override
  String get airSuperiorityParity => '航空均衡';

  @override
  String get airSuperioritySecured => '制空権確保';

  @override
  String get airSuperiorityAdvantage => '航空優勢';

  @override
  String get airSuperiorityDisadvantage => '航空劣勢';

  @override
  String get airSuperiorityLost => '制空権喪失';

  @override
  String get logbookHeavyDamageShips => '大破艦娘';

  @override
  String get gameConnectorTitle => 'ゲーム接続';

  @override
  String get gameConnectorYahagi => 'Yahagi 接続';

  @override
  String get gameConnectorYahagiDesc => 'DMM公式のログインページを開きます。';

  @override
  String get gameConnectorOoi => 'OOI 接続（実験的）';

  @override
  String get gameConnectorOoiDesc =>
      'ooi.moe のログイン画面をそのまま開き、モード 1・3・4 を選択できます。';

  @override
  String get gameConnectorConfirmTitle => 'ゲーム接続を切り替えますか？';

  @override
  String get gameConnectorOoiRisk =>
      'ログイン情報は第三者サイトの ooi.moe に送信されます。Yahagi がアカウント名やパスワードを読み取ったり、保存・自動入力したりすることはありません。';

  @override
  String get gameConnectorActiveWarning =>
      '切り替えると現在のゲーム画面が閉じ、選択した接続先のログインページに戻ります。';

  @override
  String get gameConnectorApplied => 'ゲーム接続を切り替えました。';

  @override
  String get gameConnectorSaveFailed => '接続設定を保存できなかったため、現在の接続を維持します。';

  @override
  String get gameConnectorNavigationFailed =>
      '接続設定は保存されましたが、ログイン画面を開けませんでした。もう一度お試しください。';

  @override
  String get gameConnectorNavigationRestored =>
      '選択した接続先を開けなかったため、元の接続設定に戻しました。';

  @override
  String get kcwikiReportSection => 'KCWiki データ提供';

  @override
  String get kcwikiReportTitle => 'KCWiki のデータ収集に協力する';

  @override
  String get kcwikiReportDisabledDesc =>
      '初期設定はオフです。オフの間は収集・整形・通信を行わず、ゲームやローカル機能に影響しません。';

  @override
  String get kcwikiReportEnabledDesc =>
      '有効です。ルート分岐、任務の前提条件、戦闘、友軍艦隊、基地航空隊・空襲、装備改修のデータのみを送信します。';

  @override
  String get kcwikiReportConfirmTitle => 'KCWiki データ提供を有効にしますか？';

  @override
  String get kcwikiReportConfirmDesc =>
      '有効にすると、設定済みの HTTPS 送信先にルート分岐、任務の前提条件、戦闘、友軍艦隊、基地航空隊・空襲、装備改修の記録を送信します。ログイントークン、Cookie、リクエストヘッダーは送信しません。送信に失敗してもゲームは続けられます。';

  @override
  String get kcwikiReportUnavailable =>
      '安全な HTTPS 送信先が設定されていないため、データ提供を有効にできません。';

  @override
  String get kcwikiReportEnable => '任意で有効化';

  @override
  String get kcwikiReportSaveFailed =>
      'KCWiki データ提供の設定を保存できませんでした。もう一度お試しください。';

  @override
  String kcwikiReportCaptureFailed(String error) {
    return 'KCWiki データ収集の切り替えに失敗しました：$error';
  }

  @override
  String get kcwikiReportWaiting => '有効です。提供できるデータを待っています。';

  @override
  String kcwikiReportProcessing(String module, String time) {
    return '送信中：$module · $time';
  }

  @override
  String kcwikiReportParseRecovered(String time) {
    return '大きなデータの解析タイムアウトから復旧し、後続処理を再開しました · $time';
  }

  @override
  String kcwikiReportFailureHttp(String status) {
    return 'HTTP $status';
  }

  @override
  String get kcwikiReportFailureTimeout => '接続タイムアウト';

  @override
  String get kcwikiReportFailureNetwork => 'ネットワークエラー';

  @override
  String get kcwikiReportFailureBodyTooLarge => '1回の送信上限を超えました';

  @override
  String get kcwikiReportFailureQueueFull => '端末内の待機キューが上限です';

  @override
  String get kcwikiReportFailureLocal => '端末内処理エラー';

  @override
  String kcwikiReportCounters(int succeeded, int failed, int dropped) {
    return '成功 $succeeded · 失敗 $failed · 破棄 $dropped';
  }

  @override
  String kcwikiReportLastSuccess(
    String module,
    String time,
    int succeeded,
    int failed,
    int dropped,
  ) {
    return '直近の送信成功：$module · $time · 成功 $succeeded · 失敗 $failed · 破棄 $dropped';
  }

  @override
  String kcwikiReportLastFailure(
    String module,
    String status,
    String time,
    int succeeded,
    int failed,
    int dropped,
  ) {
    return '直近の送信失敗：$module（$status）· $time · 成功 $succeeded · 失敗 $failed · 破棄 $dropped';
  }

  @override
  String get landBaseBrief => '基地航空隊概要';

  @override
  String get landBaseNoData => 'データなし';

  @override
  String landBaseAreaFallback(int areaId) {
    return '海域 $areaId';
  }

  @override
  String landBaseUnitCount(int count) {
    return '航空隊 $count隊';
  }

  @override
  String get landBaseRange => '行動半径';

  @override
  String get landBaseActionSortie => '出撃';

  @override
  String get landBaseActionAirDefense => '防空';

  @override
  String get landBaseActionRest => '休息';

  @override
  String get landBaseActionRetreat => '退避';

  @override
  String get landBaseMissingPlanes => '未補充';

  @override
  String get landBaseRelocating => '配置転換中';

  @override
  String get senkaInfoTab => '戦果情報';

  @override
  String get senkaCalendarTab => '戦果カレンダー';

  @override
  String get senkaCalculatorTab => '戦果計算';

  @override
  String get senkaSaveFailedWarning => '戦果データを保存できませんでした。再起動すると失われる可能性があります';

  @override
  String get senkaLatestRanking => '最新ランキングの戦果';

  @override
  String get senkaTarget => '目標戦果';

  @override
  String senkaGap(String value) {
    return '目標まであと $value 戦果';
  }

  @override
  String senkaOver(String value) {
    return '目標を $value 戦果超過';
  }

  @override
  String get senkaPlannedEo => '予定 EO';

  @override
  String get senkaPlannedQuest => '予定任務';

  @override
  String get senkaDailyRequired => '1日あたりの必要戦果';

  @override
  String get senkaTodayRemaining => '本日の残り';

  @override
  String get senkaUnsettledDelta => '集計後の増加分';

  @override
  String get senkaAvailableDaysIncludingToday => '残り日数（今日を含む）';

  @override
  String get senkaProjected => '予想戦果';

  @override
  String get senkaUnit => '戦果';

  @override
  String senkaInputTitle(String label) {
    return '$labelを入力';
  }

  @override
  String get senkaInvalidNumber => '有効な数値を入力してください';

  @override
  String get senkaPlannedEoReward => '予定 EO 戦果報酬';

  @override
  String get senkaPlannedQuestReward => '予定任務戦果報酬';

  @override
  String get senkaTotal => '合計';

  @override
  String get senkaEoRewards => 'EO 戦果報酬';

  @override
  String get senkaQuarterlyQuests => 'クォータリー戦果任務';

  @override
  String get senkaAnnualQuests => 'イヤーリー戦果任務';

  @override
  String get senkaOneTimeQuests => '単発戦果任務';

  @override
  String get senkaRewardLegend =>
      '黄＋✕：保留（予想に含めない）、緑＋✓：完了予定（予想に含める）、灰＋○：完了済み（重複計算しない）。';

  @override
  String get senkaRewardDeferred => '保留';

  @override
  String get senkaRewardPlanned => '完了予定（予想に計上）';

  @override
  String get senkaRewardCompleted => '完了済み';

  @override
  String senkaCalendarTitle(int year, int month) {
    return '$year年$month月 戦果カレンダー';
  }

  @override
  String senkaCalendarSummary(String recorded, String base) {
    return '今月の記録 $recorded · 素戦果 $base';
  }

  @override
  String get senkaExperience => '経験値';

  @override
  String get senkaQuest => '任務';

  @override
  String senkaCalendarCell(int year, int month, int day, String value) {
    return '$year年$month月$day日、戦果$value';
  }

  @override
  String get senkaServer => '所属サーバー';

  @override
  String get senkaRanking => '戦果ランキング';

  @override
  String get senkaRank => '順位';

  @override
  String senkaUpdated(String time) {
    return '更新：$time';
  }

  @override
  String get senkaOrder => '順位';

  @override
  String get senkaChange => '変化';

  @override
  String get senkaCurrent => '現在';

  @override
  String get senkaSortieStats => '出撃海域統計';

  @override
  String get senkaLatestRecord => '最終記録';

  @override
  String get senkaMonthSorties => '今月の出撃';

  @override
  String get senkaBossArrivals => 'ボス到達';

  @override
  String get senkaSWins => 'S勝利';

  @override
  String get senkaMonth => '今月';

  @override
  String get senkaToday => '今日';

  @override
  String get senkaShowHiddenAreas => '非表示海域を表示';

  @override
  String get senkaShowHidden => '非表示の海域も表示';

  @override
  String get senkaArea => '海域';

  @override
  String get senkaBoss => 'Boss';

  @override
  String get senkaSorties => '出撃';

  @override
  String get senkaResult => 'S / A';

  @override
  String get senkaActions => '操作';

  @override
  String senkaFavoriteArea(String map) {
    return '海域 $map をお気に入りにする';
  }

  @override
  String senkaHideArea(String map) {
    return '海域 $map を非表示にする';
  }

  @override
  String get senkaUnknownServer => '不明なサーバー';

  @override
  String get toolbox => 'ツールボックス';

  @override
  String get fleetExport => 'データエクスポート';

  @override
  String get otherTools => 'その他';

  @override
  String get noro6 => 'noro6';

  @override
  String get jervis => 'Jervis';

  @override
  String get exportToNoro6 => 'noro6 へエクスポート';

  @override
  String get exportToNoro6Mirror => 'noro6（中国向けミラー）へエクスポート';

  @override
  String get exportToJervis => 'Jervis へエクスポート';

  @override
  String get eventLandBasesOnly => 'イベント海域の基地航空隊のみ出力';

  @override
  String get landBaseExportLimitHint =>
      'DeckBuilder は一度に最大3隊まで対応します。絞り込みを解除した場合は取得順の先頭3隊を出力します。';

  @override
  String get fleetExportText => '艦隊エクスポートテキスト';

  @override
  String get deckBuilderV4 => 'DeckBuilder v4';

  @override
  String get refreshExportText => '更新';

  @override
  String get copyExportText => 'テキストをコピー';

  @override
  String get openInSystemBrowser => 'システムの既定ブラウザーで開く';

  @override
  String get otherToolsComingSoon => 'その他の機能は順次開発中です';

  @override
  String get otherToolsHint => '今後の補助ツールはここに追加されます。';

  @override
  String get waitingForPortData => '母港データを待っています';

  @override
  String get externalFleetToolOpenFailed =>
      '外部艦隊ツールを開けません。ブラウザーがインストールされているか確認してください。';

  @override
  String get fleetExportCopied => '艦隊エクスポートテキストをコピーしました。';

  @override
  String get fleetExportCopyFailed => 'コピーできませんでした。しばらくしてからもう一度お試しください。';

  @override
  String equipmentCompatibilitySummary(int owned, int all) {
    return '装備可能：保有 $owned／全艦娘 $all';
  }

  @override
  String equipmentCompatibilityOwnedTab(int count) {
    return '保有艦娘 $count';
  }

  @override
  String equipmentCompatibilityAllTab(int count) {
    return '全艦娘 $count';
  }

  @override
  String equipmentCompatibilityOwnedCompact(int count) {
    return '所持 $count';
  }

  @override
  String equipmentCompatibilityAllCompact(int count) {
    return '全て $count';
  }

  @override
  String get equipmentCompatibilitySelectShipType => '艦種を選択';

  @override
  String get equipmentCompatibilitySearchHint => '艦娘を検索';

  @override
  String get equipmentCompatibilityAllSlots => '全スロット';

  @override
  String get equipmentCompatibilityRegularSlot => '通常スロット';

  @override
  String get equipmentCompatibilityExpansionSlot => '補強増設';

  @override
  String get equipmentCompatibilityBothSlots => '通常＋補強増設';

  @override
  String equipmentCompatibilityExpansionRequirement(int level) {
    return '補強増設は ★+$level 以上';
  }

  @override
  String equipmentCompatibilityOwnedLevels(String levels) {
    return 'Lv. $levels';
  }

  @override
  String equipmentCompatibilityFleetNumbers(String numbers) {
    return '第 $numbers 艦隊';
  }

  @override
  String get equipmentCompatibilityEmpty => '条件に一致する艦娘はいません';

  @override
  String equipmentCompatibilityOfficialId(int id) {
    return '装備 ID $id';
  }

  @override
  String equipmentCompatibilityOwnedCount(int count) {
    return '保有数 $count';
  }

  @override
  String equipmentCompatibilityRegularCount(int count) {
    return '通常枠 $count';
  }

  @override
  String equipmentCompatibilityExpansionCount(int count) {
    return '補強増設 $count';
  }

  @override
  String get equipmentCompatibilitySource => 'ルール出典：ゲーム公式マスターデータ';

  @override
  String get equipmentCompatibilityRulesWaiting => '装備ルールの更新を待っています';

  @override
  String get equipmentCompatibilityEmptyOwned => '装備可能な保有艦娘はいません';

  @override
  String get equipmentCompatibilityEmptyAll => '装備可能な艦娘形態が見つかりません';

  @override
  String equipmentCompatibilityCategory(String category) {
    return '分類：$category';
  }

  @override
  String equipmentCompatibilityShipClassId(int id) {
    return '艦級 #$id';
  }

  @override
  String get shipEquipmentCompatibilitySelectCategory => '装備カテゴリを選択';

  @override
  String get shipEquipmentCompatibilitySearchTitle => '装備を検索';

  @override
  String get shipEquipmentCompatibilitySearchHint => '装備名を入力';

  @override
  String shipEquipmentCompatibilityOwnedCount(int count) {
    return '所持 X$count';
  }

  @override
  String get shipEquipmentCompatibilityEmpty => '装備可能な装備が見つかりません';

  @override
  String get equipmentDevelopment => '装備開発';

  @override
  String get development => '開発';

  @override
  String get developmentCommandTitle => '開発指揮卓';

  @override
  String get developmentWorkbenchTitle => '開発ワークベンチ';

  @override
  String get developmentCalculator => '開発計算機';

  @override
  String get developmentFormula => '開発レシピ';

  @override
  String get developmentOutputProbability => '開発確率';

  @override
  String get developmentFinalProbability => '最終確率';

  @override
  String get developmentAvailableRecipes => '利用可能なレシピ';

  @override
  String get developmentPoolType => '開発テーブルの種類';

  @override
  String get developmentSelectSecretary => '秘書艦タイプを選択';

  @override
  String get developmentOtherSecretaryGroup => 'その他';

  @override
  String get developmentEquipmentType => '種類';

  @override
  String get developmentSecretary => '秘書艦';

  @override
  String get developmentFuelShort => '燃';

  @override
  String get developmentAmmoShort => '弾';

  @override
  String get developmentSteelShort => '鋼';

  @override
  String get developmentBauxiteShort => 'ボ';

  @override
  String get developmentOutputRate => '開発率';

  @override
  String get developmentEquipment => '装備';

  @override
  String get developmentCurrentFlagship => '現在の旗艦';

  @override
  String get developmentUseFlagship => '現在の旗艦を使用';

  @override
  String get developmentFlagshipUnsupported =>
      '現在の旗艦に対応する開発プールがないため、元の選択を維持しました';

  @override
  String get developmentSelectPool => '秘書艦タイプ';

  @override
  String get developmentCurrentRecipe => '現在のレシピ';

  @override
  String get developmentTargetEquipment => '目標装備';

  @override
  String get developmentChooseTarget => '目標装備を選択';

  @override
  String get developmentSearchEquipment => '装備を検索';

  @override
  String get developmentSearchHint => '装備名または ID';

  @override
  String get developmentAllTypes => 'すべての種類';

  @override
  String get developmentTargetDrops => '目標装備';

  @override
  String get developmentOtherDrops => 'その他の装備';

  @override
  String get developmentInsufficient => '資材不足';

  @override
  String get developmentReplaced => '置き換えられた装備';

  @override
  String get developmentRecommendations => 'おすすめレシピ';

  @override
  String get developmentNoTargets => '目標装備を選ぶとおすすめレシピを表示します';

  @override
  String get developmentNoResults => '目標装備すべてを開発候補に含むレシピはありません';

  @override
  String get developmentTargetRate => '目標装備の開発率';

  @override
  String get developmentFailureRate => '失敗率';

  @override
  String get developmentTotalResources => '資材合計';

  @override
  String get developmentApplyRecipe => 'レシピを適用';

  @override
  String get developmentDataError => '装備開発データの読み込みに失敗しました';

  @override
  String get developmentRetry => '再試行';

  @override
  String developmentSelectedCount(int count) {
    return '$count 件選択中';
  }

  @override
  String get developmentPoolBauxite => 'ボーキサイト系';

  @override
  String get developmentPoolAmmunition => '弾薬系';

  @override
  String get developmentPoolFuelSteel => '燃料・鋼材系';

  @override
  String get battlePredictionUnconfirmed =>
      'データ未確認：HP・予測は参考値です。ゲーム画面で確認してください。';

  @override
  String get mouseWheelCompatibility => '外付けマウスのホイール互換';

  @override
  String get mouseWheelCompatibilityDescription =>
      'ゲーム内でマウスホイールが反応しない場合にお試しください。すぐに反映され、クリックとタッチ操作も引き続き使えます。';

  @override
  String get mouseWheelCompatibilitySaveFailed => '設定を保存できませんでした。もう一度お試しください。';

  @override
  String get hdMode => 'HD モード';

  @override
  String get hdModeDescription =>
      '大画面端末向けに最適化した UI を使用します（8インチ以上を推奨）。小画面端末で無理に有効にすると、表示の乱れ、レイアウトのはみ出し、アプリのクラッシュなどが発生する可能性があります。';

  @override
  String get hdBottomLayout => 'HD 下部レイアウト';

  @override
  String get hdSplit => '1×1 を2つ';

  @override
  String get hdWide => '1×2 を1つ';

  @override
  String get hdLeftModule => '左パネル';

  @override
  String get hdRightModule => '右パネル';

  @override
  String get hdWideModule => '全幅パネル';

  @override
  String get hdCustomize => 'レイアウト編集';

  @override
  String get hdEditHint =>
      'ハンドルを長押しして並べ替えや下部への移動ができます。配置済みのパネルにドロップすると交換します。チェックで表示を切り替えます。';

  @override
  String get hdHalfWidth => '半幅 1×1';

  @override
  String get hdFullWidth => '全幅 1×2';

  @override
  String get hdDropArea => '機能パネルを配置できます';

  @override
  String get workspaceMenuPosition => 'メニューの位置';

  @override
  String get workspaceMenuPositionDesc => '「上」を選ぶと、ゲーム画面のすぐ下にメニューを表示します。';

  @override
  String get menuPositionTop => '上';

  @override
  String get menuPositionBottom => '下';

  @override
  String get menuPositionLeft => '左';

  @override
  String get menuPositionRight => '右';

  @override
  String get topNoticeSectionTitle => 'トップバー通知';

  @override
  String get topNoticeEnabledTitle => 'トップバー通知';

  @override
  String get topNoticeEnabledSubtitle => '「ヤハギ」の右側にゲーム内の通知を表示します';

  @override
  String get topNoticeDurationTitle => '表示時間';

  @override
  String get topNoticeDurationSubtitle => '通知を操作せずに自動で閉じるまでの時間';

  @override
  String get topNoticeDuration5s => '5秒 (デフォルト)';

  @override
  String get topNoticeDuration10s => '10秒';

  @override
  String get topNoticeDuration15s => '15秒';

  @override
  String get topNoticeGroupFleet => '出撃・遠征';

  @override
  String get topNoticeGroupOperation => '操作結果';

  @override
  String get topNoticeGroupOther => 'その他の通知';

  @override
  String get topNoticeKindSortieHeavyDamage => '出撃時の大破通知';

  @override
  String get topNoticeKindSortieSupply => '出撃時の補給通知';

  @override
  String get topNoticeKindExpeditionHeavyDamage => '遠征時の大破通知';

  @override
  String get topNoticeKindExpeditionSupply => '遠征時の補給通知';

  @override
  String get topNoticeKindExpeditionSuccess => '遠征の成功条件チェック';

  @override
  String get topNoticeKindSortieCapacity => '出撃時の空き枠通知';

  @override
  String get topNoticeKindEquipmentDevelopment => '装備開発';

  @override
  String get topNoticeKindEquipmentImprovement => '装備改修';

  @override
  String get topNoticeKindModernization => '近代化改修';

  @override
  String get topNoticeKindMarriage => 'ケッコンカッコカリ';

  @override
  String get topNoticeKindPracticeExperience => '演習経験値';

  @override
  String get topNoticeKindQuestCompletion => '任務達成';

  @override
  String questCompletionSingleNotice(String title) {
    return '任務達成：$title';
  }

  @override
  String questCompletionMultiNotice(int count) {
    return '$count件の任務が達成されました。任務画面で報酬を受け取ってください';
  }

  @override
  String questPendingConfirmationSingleNotice(String title) {
    return '任務目標達成（ゲーム側の確認待ち）：$title';
  }

  @override
  String questPendingConfirmationMultiNotice(int count) {
    return '$count件の任務目標を達成（ゲーム側の確認待ち）';
  }

  @override
  String noticeDevSuccess(String name) {
    return '$name の開発に成功しました';
  }

  @override
  String get noticeDevFailed => '装備開発に失敗しました';

  @override
  String get noticeDevFailedPenguin => '装備開発に失敗しました';

  @override
  String get noticeDevSlotFailed => '開発失敗';

  @override
  String get noticeDevDefaultName => '新装備';

  @override
  String get noticeEquipImproveSuccess => '装備改修に成功しました';

  @override
  String get noticeEquipImproveFailed => '装備改修に失敗しました';

  @override
  String get noticeModFailed => '近代化改修に失敗しました';

  @override
  String get noticeModSuccess => '近代化改修に成功しました';

  @override
  String noticeModSuccessDetail(String stats) {
    return '近代化改修成功：$stats';
  }

  @override
  String get noticeModSuccessMaxCap => '近代化改修成功 (能力値は既に上限です)';

  @override
  String get statFirepower => '火力';

  @override
  String get statTorpedo => '雷装';

  @override
  String get statAntiAir => '対空';

  @override
  String get statArmor => '装甲';

  @override
  String get statLuck => '運';

  @override
  String get statHp => '耐久';

  @override
  String get statAsw => '対潜';

  @override
  String noticeMarriageLuck(String arrow, int delta, int remaining) {
    return 'ケッコンカッコカリ：運 $arrow +$delta / +$remaining';
  }

  @override
  String noticeMarriageLuckMax(String arrow, int delta) {
    return 'ケッコンカッコカリ：運 $arrow +$delta / MAX';
  }

  @override
  String noticePracticeExp(int sExp, int aExp) {
    return '演習経験値（約）：S勝利 $sExp · A勝利 $aExp';
  }

  @override
  String noticePracticeExpCtBonus(int sExp, int aExp, String bonus) {
    return '演習経験値（約）：S勝利 $sExp · A勝利 $aExp (練巡 +$bonus)';
  }

  @override
  String get noticeSortieShipFull => '艦船保有数が上限に達しています！出撃しても新しい艦娘を入手できません';

  @override
  String noticeSortieShipLow(int count) {
    return '艦船の空き枠は残り $count 隻です。母港容量にご注意ください';
  }

  @override
  String get noticeSortieItemFull => '装備保有数が上限に達しています！出撃しても新しい装備を入手できません';

  @override
  String noticeSortieItemLow(int count) {
    return '装備の空き枠は残り $count 個です。母港容量にご注意ください';
  }

  @override
  String get noticeSortieShipAndItemFull =>
      '艦船・装備保有数が上限に達しています！出撃しても新しい艦娘と装備を入手できません';

  @override
  String noticeSortieShipAndItemLow(int shipCount, int itemCount) {
    return '艦船の空き枠は残り $shipCount 隻、装備は残り $itemCount 個です。母港容量にご注意ください';
  }

  @override
  String get noticeSortieExpansionSlotUnused => '艦隊に未使用の補強増設スロットがあります';

  @override
  String noticePreSortieCheckFailed(String reasons) {
    return '出撃前チェックで要確認：$reasons';
  }

  @override
  String get noticeSortieReasonUnresupplied => '補給未完了';

  @override
  String get noticeSortieReasonFatigue => '疲労艦あり（黄・赤の疲労マーク）';

  @override
  String get noticeSortieReasonMainSlot => '通常の装備スロットに空きあり';

  @override
  String get noticeSortieReasonExpansionSlot => '補強増設スロットに空きあり';

  @override
  String noticeSortieHeavyDamage(String fleets) {
    return '出撃注意：第 $fleets 艦隊に大破艦がいます';
  }

  @override
  String noticeSortieSupplyWarning(String fleets) {
    return '出撃注意：第 $fleets 艦隊が未補給です';
  }

  @override
  String noticeExpeditionHeavyDamage(String fleets) {
    return '遠征注意：第 $fleets 艦隊に大破艦がいます';
  }

  @override
  String noticeExpeditionPossibleFailure(int fleet, String expedition) {
    return '第 $fleet 艦隊の遠征（$expedition）は失敗する可能性があります';
  }

  @override
  String noticeExpeditionSupplyWarning(String fleets) {
    return '遠征注意：第 $fleets 艦隊が未補給です';
  }

  @override
  String get lockUi => 'レイアウトをロック';

  @override
  String get unlockUi => 'レイアウトのロックを解除';

  @override
  String get uiLockedToast => '画面レイアウトがロックされました（編集は無効、機能の切り替えは可能）';

  @override
  String get uiUnlockedToast => '画面レイアウトのロックを解除しました';

  @override
  String get uiLockTitle => '画面レイアウトをロック';

  @override
  String get uiLockDesc =>
      'ロック中はカードや上部リソースバーの長押し編集とナビゲーションのドラッグ並べ替えを無効にします。機能ページは通常どおり切り替えられます';

  @override
  String get filterVisibleItems => '表示項目の絞り込み';

  @override
  String get selectHeaderVisibleItems => '上部に表示する項目を選択';

  @override
  String get expCalculator => '経験値計算';

  @override
  String get expCalcShip => '艦娘';

  @override
  String get expCalcCurrentLevel => '現在レベル';

  @override
  String get expCalcTargetLevel => '目標レベル';

  @override
  String get expCalcMap => '海域';

  @override
  String get expCalcRank => '評価';

  @override
  String get expCalcBaseExp => '基本経験値';

  @override
  String get expCalcFlagship => '旗艦';

  @override
  String get expCalcMvp => 'MVP';

  @override
  String get expCalcMapExp => '海域経験値';

  @override
  String get expCalcRemainExp => '残り経験値';

  @override
  String get expCalcBattle => '戦闘';

  @override
  String get expCalcEmptyTrackList => '育成追跡リストはありません。上の＋で追加してください';

  @override
  String get expCalcBaseExpHelpTitle => '主要海域の基本経験値の目安';

  @override
  String get expCalcTrackAdded => '経験値追跡リストに追加しました';

  @override
  String get expCalcTrackDeleted => '経験値追跡リストから削除しました';

  @override
  String get expCalcTrackLoadFailed => '追跡リストを読み込めませんでした。タップして再試行してください';

  @override
  String get expCalcTrackSaveFailed => '追跡リストを保存できませんでした。再試行してください';

  @override
  String get expCalcFreeMode => '自由計算（艦娘指定なし）';

  @override
  String get expCalcAddNode => '戦闘マス追加 (連戦加算)';

  @override
  String get expCalcRemoveNode => 'マス削除';

  @override
  String get expCalcRouteTotal => '1出撃合計EXP';

  @override
  String get expCalcNodePoint => 'マス';

  @override
  String get expCalcRouteSummary => '出撃ルート';

  @override
  String get expCalcAddTrack => '追跡リストに追加';

  @override
  String get expCalcCompletedTag => '0 回 (達成済み)';

  @override
  String get expCalcCardView => 'カード';

  @override
  String get expCalcTableView => 'テーブル';

  @override
  String get expCalcTrackListTitle => '育成追跡リスト';

  @override
  String get expCalcAutoSyncHint => '母港更新時に残り経験値と周回数を自動再計算します';

  @override
  String get expCalcDelete => '削除';

  @override
  String get expCalcStep1Title => 'ステップ 1 · 艦娘と目標レベル';

  @override
  String get expCalcStep2Title => 'ステップ 2 · 出撃ルートと戦闘マスを設定';

  @override
  String get expCalcResultHudTitle => '出撃ルートの経験値試算';

  @override
  String get expCalcTargetGapLabel => '目標レベルまでの残り経験値';

  @override
  String get expCalcTargetAlignHint => '目標レベルに必要な経験値は経験値表から自動で設定されます';

  @override
  String get expCalcRouteSummaryPrefix => '現在のルート合計';

  @override
  String get expCalcCombatNodesSuffix => '戦';

  @override
  String get expCalcAccumulatedExpLabel => '累計EXP';

  @override
  String get customFontTitle => '画面のフォント';

  @override
  String get customFontDescription =>
      '好きなフォントを読み込み、プレビューして適用できます。TTF・OTF、最大32 MB。';

  @override
  String get customFontDefault => '標準フォント（システムの文字サイズ）';

  @override
  String get customFontImport => 'フォントを読み込む';

  @override
  String get customFontRestore => '標準に戻す';

  @override
  String get customFontPreviewTitle => 'フォントのプレビュー';

  @override
  String get customFontApply => 'フォントを適用';

  @override
  String get customFontPreviewSample => '艦隊情報 · 出撃記録 · 画面設定';

  @override
  String get customFontPreviewNote => '適用するとクライアント画面に反映され、再起動後も維持されます。';

  @override
  String get customFontImportFailed => 'フォントを読み込めません。有効なTTFまたはOTFファイルを選んでください。';

  @override
  String get customFontSaveFailed => 'フォント設定を保存できません。もう一度お試しください。';

  @override
  String get customFontUnsupported => 'このプラットフォームではフォントの読み込みに対応していません。';

  @override
  String get customFontTooLarge => 'フォントファイルは32 MB以下にしてください。';

  @override
  String get customFontLoadLimit =>
      'メモリ使用量を抑えるため、今回の起動中に切り替えられるフォント数の上限に達しました。別のフォントを適用するにはアプリを再起動してください。プレビューは引き続き利用できます。';

  @override
  String get customFontPreviewFailed => 'フォントのプレビューを作成できません。もう一度お試しください。';

  @override
  String get customFontPreviewRetry => '再プレビュー';

  @override
  String get browserMenuMute => 'ミュート';

  @override
  String get browserMenuUnmute => '音声オン';

  @override
  String get browserMenuScreenshot => 'スクショ';

  @override
  String get browserMenuFit => '表示修正';

  @override
  String get browserMenuFullscreen => '全画面';

  @override
  String get browserMenuHome => 'ホーム';

  @override
  String get browserMenuDismissHint => '外側をタップで閉じる';

  @override
  String summaryFleetHeavy(int count) {
    return '大破 $count';
  }

  @override
  String summaryFleetMedium(int count) {
    return '中破 $count';
  }

  @override
  String summaryFleetMinMorale(int value) {
    return '最低コンディション $value';
  }

  @override
  String summaryExpedition(int active, String time) {
    return '遠征中 $active/3 · 次の帰投まで $time';
  }

  @override
  String summaryRepair(int busy, int total, String time) {
    return '使用中 $busy/$total · 次の修理完了まで $time';
  }

  @override
  String summaryRepairBusy(int busy, int total) {
    return '使用中 $busy/$total';
  }

  @override
  String summaryConstruction(int done, int building) {
    return '完成 $done · 建造中 $building';
  }

  @override
  String summaryQuests(int done, int active) {
    return '達成可能 $done · 進行中 $active';
  }

  @override
  String summaryLandBase(int sortie, int defense) {
    return '出撃 $sortie · 防空 $defense';
  }

  @override
  String summaryWarnings(int count) {
    return '警告 $count';
  }

  @override
  String get questQueryTitle => '任務の検索・絞り込み';

  @override
  String questQueryScope(String scope) {
    return '検索範囲：$scope';
  }

  @override
  String questApplyQuery(int count) {
    return '$count 件の任務を表示';
  }

  @override
  String get questAccepted => '受注済み';

  @override
  String get questConditionsAndProgress => '達成条件・進捗';

  @override
  String get questSelectTask => '任務を選択して達成条件を確認';

  @override
  String get questBackToList => '任務一覧に戻る';

  @override
  String get questReturnToTarget => '対象の任務に戻る';

  @override
  String get questNoPrerequisites => 'データに直接の前提任務の記載がありません';

  @override
  String get questNoSuccessors => 'データに後続任務の記載がありません';

  @override
  String get japaneseOriginal => '日本語原文';

  @override
  String questQueryActive(int count) {
    return '$count 件の検索条件を適用中';
  }

  @override
  String get settingsTabRuntime => 'ゲーム動作';

  @override
  String get settingsGroupAppearance => '基本の外観';

  @override
  String get settingsGroupScreenAdaptation => '画面サイズへの対応';

  @override
  String get settingsGroupLayoutPosition => '配置と位置';

  @override
  String get settingsGroupContentCustomization => '表示内容のカスタマイズ';

  @override
  String get settingsGroupLayoutManagement => 'レイアウト管理';

  @override
  String get settingsOtherModuleDisplay => 'その他のカードの表示';

  @override
  String get settingsEditInformationLayout => '情報パネルの配置編集';

  @override
  String get settingsEditHdLayout => 'HDレイアウトの編集';

  @override
  String get settingsResetMenuOrder => 'メニューの順序をリセット';

  @override
  String get settingsResetCardOrder => 'カードの順序をリセット';

  @override
  String get settingsGroupPerformanceRendering => '描画とパフォーマンス';

  @override
  String get settingsGroupSubtitles => '字幕';

  @override
  String get settingsGroupScreenBackground => '画面とバックグラウンド動作';

  @override
  String get settingsGroupInformationCapture => 'ゲーム情報の読み取り';

  @override
  String get settingsFrameRefreshConfirm => 'フレーム再読込前に確認';

  @override
  String get settingsFrameRefreshConfirmDescription =>
      '上部バーからゲームフレームを再読み込みする前に確認します。';

  @override
  String get settingsFrameRefreshConfirmSaveFailed =>
      '再読込の確認設定を保存できませんでした。再試行してください。';

  @override
  String get settingsGroupDebuff => 'ギミック解除と装甲破砕';

  @override
  String get settingsGroupShipStatusFeedback => '艦娘の状態表示と振動';

  @override
  String get settingsGroupSystemNotifications => 'システム通知';

  @override
  String get settingsEnableSystemNotifications => 'システム通知を有効化';

  @override
  String get settingsSystemNotificationSound => 'システム通知音';

  @override
  String get settingsSystemNotificationVibration => 'システム通知の振動';

  @override
  String get settingsGroupDataUpdates => 'データの更新';

  @override
  String get settingsGroupDataSharingPrivacy => 'データ共有とプライバシー';

  @override
  String get settingsGroupClearLocalData => 'ローカルデータの削除';

  @override
  String get settingsGroupAccount => 'アカウント操作';

  @override
  String get settingsGroupDiagnosticsSupport => '診断とサポート';

  @override
  String get settingsStatusEnabled => '有効';

  @override
  String get settingsStatusDisabled => '無効';

  @override
  String get settingsFleetDisplayStandard => '通常の艦隊カード';

  @override
  String get settingsFleetDisplayHd => 'HD 2列の艦隊カード';

  @override
  String get briefingDisplayTitle => '概要の表示方式';

  @override
  String get briefingDisplayDescription =>
      '折りたたみ式では複数の項目を同時に展開でき、タブ式では上部のタブで項目を切り替えます。HD モードでは適用されません。';

  @override
  String get briefingDisplayAccordion => '折りたたみ式';

  @override
  String get briefingDisplayTabs => 'タブ式';

  @override
  String get briefingTabForecast => '予測';

  @override
  String get briefingTabFleet => '編成';

  @override
  String get briefingTabLandBase => '基地';

  @override
  String get briefingTabExpedition => '遠征';

  @override
  String get briefingTabRepair => '入渠';

  @override
  String get briefingTabConstruction => '建造';

  @override
  String get briefingTabQuests => '任務';

  @override
  String get briefingTabPreSortie => '確認';

  @override
  String get questProgressDataTitle => '任務進捗データ';

  @override
  String questProgressDataVersion(String version) {
    return 'データバージョン：$version';
  }

  @override
  String questProgressDataSource(String source) {
    return '取得元：$source';
  }

  @override
  String get questProgressBundledSource => 'Poi（内蔵）';

  @override
  String get questProgressCheckUpdates => '任務進捗データの更新を確認';

  @override
  String get questProgressChecking => '任務進捗データを確認中…';

  @override
  String get questProgressUpToDate => '任務進捗データは最新です。';

  @override
  String questProgressUpdated(String oldVersion, String newVersion) {
    return '任務進捗データを $oldVersion から $newVersion に更新しました。変更はすぐに反映されます。';
  }

  @override
  String get questProgressNetworkError =>
      '任務進捗データの取得元に接続できません。しばらくしてから再試行してください。';

  @override
  String get questProgressValidationError =>
      '任務進捗データを検証できませんでした。現在のバージョンを保持しています。';

  @override
  String get questProgressStorageError =>
      '任務進捗データを保存できませんでした。現在のバージョンを保持しています。';
}
