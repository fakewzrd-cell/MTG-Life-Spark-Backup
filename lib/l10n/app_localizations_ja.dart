// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Life Spark';

  @override
  String get navProfile => 'プロフ';

  @override
  String get navLobby => 'ロビー';

  @override
  String get navDecks => 'デッキ';

  @override
  String get navSettings => '設定';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsSectionGameplay => 'ゲームプレイ';

  @override
  String get settingsDefaultFormat => 'デフォルトのフォーマット';

  @override
  String settingsDefaultFormatSubtitle(String format) {
    return '$format · ホスト時に使用';
  }

  @override
  String get settingsDefaultStartingLife => 'デフォルトの初期ライフ';

  @override
  String settingsDefaultStartingLifeSubtitle(int life) {
    return 'ライフ $life · ホスト時に使用';
  }

  @override
  String get settingsSectionMisc => 'その他';

  @override
  String get settingsKeepDisplayAwake => '画面を常時点灯';

  @override
  String get settingsKeepDisplayAwakeSubtitle => '対戦中に画面がスリープしないようにします';

  @override
  String get settingsHideSystemBars => 'ナビ／ステータスバーを隠す';

  @override
  String get settingsHideSystemBarsSubtitle => '対戦中はフルスクリーン表示';

  @override
  String get settingsSectionAppearance => '外観';

  @override
  String get settingsDarkAppearance => 'ダーク表示';

  @override
  String get settingsDarkAppearanceSubtitle => '暗い背景を使います。オフにすると明るい画面になります。';

  @override
  String get settingsLanguage => '言語';

  @override
  String get settingsLanguageSystem => 'システムのデフォルト';

  @override
  String settingsLanguageSubtitle(String language) {
    return '$language';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languagePortugueseBrazil => 'Português (Brasil)';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageJapanese => '日本語';

  @override
  String get settingsSectionFeel => '操作感';

  @override
  String get settingsHapticFeedback => '触覚フィードバック';

  @override
  String get settingsHapticFeedbackSubtitle => 'ライフ変更やランクアップ時に振動';

  @override
  String get settingsShakeToUndo => '振って取り消し';

  @override
  String get settingsShakeToUndoSubtitle => '端末を振って直前のライフ変更を取り消します';

  @override
  String get settingsSectionData => 'データ';

  @override
  String get settingsCacheCommanderImages => '統率者画像をキャッシュ';

  @override
  String get settingsCacheCommanderImagesSubtitle => 'オフライン用に Scryfall 画像を保存';

  @override
  String get settingsClearImageCache => '画像キャッシュを削除';

  @override
  String get settingsClearImageCacheSubtitle => 'キャッシュしたカード画像の容量を解放';

  @override
  String get settingsSaveBackup => 'バックアップを保存';

  @override
  String get settingsSaveBackupSubtitle =>
      'プロフィール、デッキ、設定、最近の対戦、フィードバックをファイルに書き出します';

  @override
  String get settingsRestoreBackup => 'バックアップを復元';

  @override
  String get settingsRestoreBackupSubtitle =>
      '.lifespark ファイルからこの端末のデータを置き換えます';

  @override
  String get settingsSectionHelp => 'ヘルプ';

  @override
  String get settingsAbout => 'このアプリについて';

  @override
  String get settingsAboutSubtitle => 'Life Spark 作者からのメッセージ';

  @override
  String get settingsFeedback => 'フィードバック';

  @override
  String get settingsFeedbackSubtitle => 'ご意見・ご要望をお送りください';

  @override
  String get settingsReportBug => '不具合を報告';

  @override
  String settingsReportBugSubtitle(String email) {
    return '$email に問題を送る';
  }

  @override
  String get reportBugMailSubject => 'Life Spark 不具合報告';

  @override
  String reportBugClipboardFallback(
    String email,
    String subject,
    String message,
  ) {
    return '宛先: $email\\n件名: $subject\\n\\n$message';
  }

  @override
  String get settingsViewHubGuide => 'ハブガイドを見る';

  @override
  String get settingsViewHubGuideSubtitle => '対戦中のプレイ、スタック、検索、テーブルの使い方';

  @override
  String get settingsViewTutorialAgain => 'チュートリアルを再表示';

  @override
  String get settingsViewTutorialAgainSubtitle => '初期オンボーディングを再度起動';

  @override
  String get settingsBeta => 'ベータ';

  @override
  String get commonCancel => 'キャンセル';

  @override
  String get commonSave => '保存';

  @override
  String get commonAdd => '追加';

  @override
  String get commonRemove => '削除';

  @override
  String get commonClose => '閉じる';

  @override
  String get cardViewerFlip => '裏返す';

  @override
  String get commonTryAgain => '再試行';

  @override
  String get backupSaved => 'バックアップを保存しました。';

  @override
  String get backupSaveFailed => 'バックアップを保存できませんでした。';

  @override
  String backupRestoreTitle(String username) {
    return '$username を復元しますか？';
  }

  @override
  String get backupRestoreMessage =>
      '選択したバックアップで、この端末のプロフィール、デッキ、設定、最近の対戦、スパーク、振る舞いが置き換えられます。';

  @override
  String get backupRestoreConfirm => '復元';

  @override
  String backupRestored(String username) {
    return '$username のバックアップを復元しました。';
  }

  @override
  String get backupRestoreFailed => 'バックアップを復元できませんでした。ファイルを確認してもう一度お試しください。';

  @override
  String get cacheCleared => '画像キャッシュを削除しました。';

  @override
  String get cacheClearFailed => '画像キャッシュを削除できませんでした。';

  @override
  String get decksTitle => 'デッキ';

  @override
  String get decksAddDeck => 'デッキを追加';

  @override
  String get profileTitle => 'プロフィール';

  @override
  String get profileRecentGames => '最近の対戦';

  @override
  String get profileDeckPerformance => 'デッキ成績';

  @override
  String get lobbyTitle => 'ロビー';

  @override
  String get lobbyBadgeOffline => 'オフライン';

  @override
  String get lobbyBadgeWatch => 'ウォッチ対応';

  @override
  String get lobbyBadgeHost => '主催';

  @override
  String get lobbyBadgeJoin => '参加';

  @override
  String get oneViewTitle => 'One View';

  @override
  String get oneViewSubtitle => 'この端末をみんなで使います';

  @override
  String get ownViewTitle => 'Own View';

  @override
  String get ownViewSubtitle => '各プレイヤーが自分の端末を使います';

  @override
  String get lobbyHostGame => 'ホストする';

  @override
  String get lobbyHostGameSubtitle => 'セッションを作成 — 他の人が参加';

  @override
  String get lobbyJoinGame => '参加する';

  @override
  String get lobbyJoinGameSubtitle => '同じWi‑FiでホストのQRコードを読み取る';

  @override
  String get oneViewSetupTitle => 'One Viewの準備';

  @override
  String get oneViewPlayersLabel => 'プレイヤー';

  @override
  String get oneViewStartTable => 'テーブル開始';

  @override
  String get oneViewEmptySeat => 'タップして参加';

  @override
  String get oneViewClaimSeatTitle => '席を取る';

  @override
  String get oneViewSitAsMe => '自分のプロフィール';

  @override
  String get oneViewSitAsMeSubtitle => 'この端末のプロフィールを使う';

  @override
  String get oneViewLoadViaQr => 'プロフィールをスキャン';

  @override
  String get oneViewLoadViaQrSubtitle => '友達のQRをスキャン';

  @override
  String get oneViewSitAsGuest => 'ゲスト';

  @override
  String get oneViewSitAsGuestSubtitle => '名前を入力';

  @override
  String get oneViewGuestNameTitle => 'ゲスト名';

  @override
  String get oneViewGuestNameHint => '任意の名前';

  @override
  String get oneViewSitBlocked => 'そのプロフィールはすでに着席しているか、席が埋まっています。';

  @override
  String get oneViewSkipDeck => 'デッキなしで続ける';

  @override
  String get oneViewNoDecks => 'このフォーマットのデッキがまだありません。デッキで追加してください。';

  @override
  String get oneViewChangeDeck => 'デッキを変更';

  @override
  String get oneViewCardArt => 'カードアート';

  @override
  String get oneViewCardArtSubtitle => 'この席に統率者または任意のカードを表示';

  @override
  String get oneViewCardArtSearchHint => '統率者またはカードを検索';

  @override
  String get oneViewCardArtEmpty => '検索してこの席にアートを置きます';

  @override
  String get oneViewCardArtNone => 'カードが見つかりません';

  @override
  String get oneViewCardArtFailed => '検索できませんでした。接続を確認してください。';

  @override
  String get oneViewCardArtRemove => 'アートを外す';

  @override
  String get oneViewCardArtUseDeck => 'デッキを使う';

  @override
  String get oneViewClearSeat => '席を空ける';

  @override
  String get oneViewRename => '名前を変更';

  @override
  String get oneViewRenameHint => 'プレイヤー名';

  @override
  String get oneViewPoisonMinus => '毒 −';

  @override
  String get oneViewPoisonPlus => '毒 +';

  @override
  String oneViewPoisonCount(int count) {
    return '毒 $count';
  }

  @override
  String get oneViewResetLife => 'ライフをリセット';

  @override
  String get oneViewAddSeat => '席を追加';

  @override
  String get oneViewTableMenu => 'テーブルメニュー';

  @override
  String get oneViewEndTableTitle => 'One Viewを終了しますか？';

  @override
  String get oneViewEndTableBody => 'このテーブルのライフは消去されます。';

  @override
  String get oneViewEndTableConfirm => 'テーブルを終了';

  @override
  String get oneViewScanSitCode => '着席コードをスキャン';

  @override
  String get oneViewShowSitCode => '着席コードを表示';

  @override
  String get oneViewShowSitCodeSubtitle => '友達がこれをスキャンしてOne Viewに座れます';

  @override
  String get oneViewShowSitCodeBody =>
      'One ViewのテーブルでこのQRを見せてください。ホスト参加コードではありません。';

  @override
  String get oneViewMidGameSettings => 'テーブル設定';

  @override
  String get oneViewColorsTitle => 'チームカラー';

  @override
  String get oneViewColorsEmpty => '先に席を取ってからチームカラーを割り当ててください。';

  @override
  String get oneViewPlayerCountTitle => 'プレイヤー数';

  @override
  String get oneViewLayoutTitle => '座席レイアウト';

  @override
  String get oneViewLayoutFull => '全画面';

  @override
  String get oneViewLayoutStacked => '上下';

  @override
  String get oneViewLayoutSideBySide => '左右';

  @override
  String get oneViewLayoutOneOverTwo => '上が1、下が2';

  @override
  String get oneViewLayoutTwoOverOne => '上が2、下が1';

  @override
  String get oneViewLayoutOneBesideTwo => '左が1、右が2';

  @override
  String get oneViewLayoutTwoBesideOne => '左が2、右が1';

  @override
  String get oneViewLayoutGrid2x2 => '2×2';

  @override
  String get oneViewLayoutOneOverThree => '上が1、下が3';

  @override
  String get oneViewLayoutThreeOverOne => '上が3、下が1';

  @override
  String get oneViewLayoutTwoOverThree => '上が2、下が3';

  @override
  String get oneViewLayoutThreeOverTwo => '上が3、下が2';

  @override
  String get oneViewLayoutThreeOverThree => '上が3、下が3';

  @override
  String get oneViewLayoutThreeRowsOfTwo => '2人ずつの3列';

  @override
  String oneViewRemoveEmptySeat(int number) {
    return '空席 $number を削除';
  }

  @override
  String oneViewRemoveFilledSeat(String name, int number) {
    return '$name を削除（席 $number）';
  }

  @override
  String get oneViewRemoveSeatTitle => 'この席を削除しますか？';

  @override
  String oneViewRemoveSeatBody(String name) {
    return '$name はテーブルから外れます。他のライフはそのままです。';
  }

  @override
  String get oneViewRemoveSeatConfirm => '席を削除';

  @override
  String get oneViewPoisonLabel => '毒';

  @override
  String get oneViewMenuCounters => 'カウンター';

  @override
  String get oneViewMenuSeat => '席';

  @override
  String get oneViewCommanderDamageLabel => '統率者ダメージ';

  @override
  String get oneViewTrackTurns => 'ターンを管理';

  @override
  String get oneViewTrackTurnsHint => '手番のプレイヤーを強調し、ターン操作を表示します。';

  @override
  String get oneViewWatchShare => 'ウォッチと共有';

  @override
  String get oneViewWatchShareHint =>
      'オンにするまでオフです。観戦でない限り、ウォッチはすべての席を変更できます。ターン追跡をオンにすることはありません。';

  @override
  String get oneViewWatchSpectator => 'ウォッチを観戦にする';

  @override
  String get oneViewWatchSpectatorHint => '閲覧のみ。席は取りません。';

  @override
  String oneViewWatchAssignSeat(String name) {
    return 'ウォッチが$nameを操作';
  }

  @override
  String get oneViewWatchAssignSeatHint => 'この席のライフ、毒、統率者ダメージ、カウンター。';

  @override
  String get oneViewAttackSwipe => 'ドラッグしてダメージ';

  @override
  String get oneViewAttackSwipeSubtitle =>
      'ライフを長押ししてリングが出たら、対戦相手の上をドラッグして離します。自分の席に戻すとキャンセルできます。1点につき対象を1回タップします。';

  @override
  String get oneViewAttackDamage => 'ダメージ';

  @override
  String get oneViewAttackTap => 'タップ';

  @override
  String oneViewCommanderDamageCount(int count) {
    return '統率者 $count';
  }

  @override
  String get oneViewSeatTools => '席の操作';

  @override
  String get oneViewCommanderDamageEmpty => 'ダメージを記録できる他の着席プレイヤーがいません。';

  @override
  String oneViewMatchRecorded(int xp) {
    return 'この端末に試合を保存 · +$xp XP';
  }

  @override
  String get oneViewPickWinnerTitle => '勝者は？';

  @override
  String get oneViewPickWinnerBody => '任意です。スキップすると参加のみ記録します。';

  @override
  String get oneViewPickWinnerSkip => '勝者なし';

  @override
  String get oneViewXpClaimTitle => 'XP受け取りを共有';

  @override
  String get oneViewXpClaimBody => '着席コードの席の友達が、自分の端末でこれをスキャンしてXPを受け取ります。';

  @override
  String get oneViewXpClaimNext => '次へ';

  @override
  String get oneViewXpClaimDone => '完了';

  @override
  String oneViewXpClaimFor(String name) {
    return '$name の受け取り';
  }

  @override
  String oneViewXpClaimStep(int current, int total) {
    return '$current / $total';
  }

  @override
  String get oneViewClaimXp => 'One ViewのXPを受け取る';

  @override
  String get oneViewClaimXpSubtitle => 'テーブル端末の受け取りQRをスキャン';

  @override
  String get oneViewClaimXpScanTitle => 'XP受け取りをスキャン';

  @override
  String oneViewClaimXpApplied(int xp) {
    return '+$xp XPを受け取りました';
  }

  @override
  String get oneViewClaimXpAlready => 'その受け取りはこの端末ですでに使われています。';

  @override
  String get oneViewClaimXpWrongProfile => 'この受け取りは別のLife Sparkプロフィール用です。';

  @override
  String get oneViewClaimXpFailed => 'XPを受け取れませんでした。もう一度試してください。';

  @override
  String get oneViewClaimXpInvalid => 'そのQRはOne ViewのXP受け取りではありません。';

  @override
  String get oneViewClaimXpLegacy =>
      'この受け取りは署名のない古いコードなので使えません。テーブル端末に新しい署名付きコードを出してもらってください。';

  @override
  String get oneViewClaimXpNeedsPairing =>
      'XPを受け取る前にテーブル端末とペアリングしてください。先にペアリングコードをスキャンします。';

  @override
  String get oneViewClaimXpTampered => 'この受け取りを確認できませんでした。作成後に書き換えられた可能性があります。';

  @override
  String get oneViewPairTable => 'One Viewテーブルとペアリング';

  @override
  String get oneViewPairTableSubtitle => 'XPを受け取る前にテーブル端末のペアリングコードをスキャン';

  @override
  String get oneViewPairTableScanTitle => 'ペアリングコードをスキャン';

  @override
  String get oneViewPairTableDone => 'この端末はそのテーブルとペアリング済みです。';

  @override
  String get oneViewPairTableInvalid => 'そのQRはOne Viewのペアリングコードではありません。';

  @override
  String get oneViewShowPairing => 'ペアリングコードを表示';

  @override
  String get oneViewShowPairingBody =>
      '友達はXPを受け取る前にこれをスキャンします。ペアリングすると、このテーブルが受け取りを作ったことを確認できます。対局が行われた証明にはなりません。';

  @override
  String get oneViewXpTrustNote =>
      '署名付きの受け取りは、ペアリング済みのテーブル端末から作られ改ざんされていないことを示します。対局が行われた証明にはならず、そのテーブル端末を使える人は受け取りを発行できます。';

  @override
  String get oneViewIdentityTitle => '統率者';

  @override
  String get oneViewSeatColor => '席の色';

  @override
  String oneViewColorNumber(int number) {
    return '色 $number';
  }

  @override
  String get oneViewArtVisibility => '画像の濃さ';

  @override
  String get oneViewIdentityBody =>
      'Scryfallで統率者を検索して選び、必要に応じて共闘できるカードを選びます。保存した選択はオフラインでも使えます。席の画像は別に設定できます。';

  @override
  String get oneViewIdentityIncompatible =>
      'この組み合わせでは共闘できません。共闘できるカードを選んでください。';

  @override
  String get oneViewIdentityPrimary => '統率者';

  @override
  String get oneViewIdentityPartner => '共闘の統率者（任意）';

  @override
  String get oneViewIdentitySave => '統率者を保存';

  @override
  String get oneViewIdentityClear => '統率者を消す';

  @override
  String get oneViewIdentityArtPrimary => '席の画像を選ぶ';

  @override
  String get oneViewIdentityCorrectTitle => '統率者を修正しますか？';

  @override
  String get oneViewIdentityCorrectBody =>
      'プレイ開始後です。統率者を変えても、すでに記録した統率者ダメージは別のプレイヤーへ移りません。';

  @override
  String get oneViewIdentityCorrectConfirm => '統率者を修正';

  @override
  String get oneViewIdentityLocked => 'プレイ開始後は、修正を確認しない限り統率者は固定されます。';

  @override
  String get oneViewIdentityPartnerLocked => 'ダメージが記録されている統率者は変更・削除できません。';

  @override
  String get oneViewLeaveSeat => '対局から抜ける';

  @override
  String oneViewLeaveSeatBody(String name) {
    return '$nameが抜けます。与えた統率者ダメージは残るので、相手は復活しません。';
  }

  @override
  String get oneViewClearSeatMistakeBody =>
      '誤って座ったときだけ席を空けてください。この席からのダメージは消えます。';

  @override
  String get oneViewAbandonTable => '保存せずに退出';

  @override
  String get oneViewAbandonTableBody => '対局を記録せず、XPも付けずにこのテーブルを閉じます。';

  @override
  String get oneViewRematch => '再戦';

  @override
  String get oneViewRematchBody => '席と統率者はそのまま、ライフとカウンターを戻して新しい対局を始めます。';

  @override
  String get oneViewRematchKeepLayout => '座席レイアウトを維持';

  @override
  String get oneViewUndoConfirmTitle => '直前の変更を元に戻しますか？';

  @override
  String get oneViewUndoConfirmBody => 'テーブルをひとつ前の状態に戻します。';

  @override
  String get oneViewSessionCorrupt => '保存されたOne Viewテーブルを読めませんでした。';

  @override
  String get oneViewSessionSaveFailed => 'テーブルを保存できませんでした。失わないよう再試行してください。';

  @override
  String get oneViewSessionRetry => '再試行';

  @override
  String oneViewPickWinnerSuggested(String name) {
    return '提案された勝者: $name';
  }

  @override
  String get oneViewPickWinnerOverrideTitle => '別の勝者を選びますか？';

  @override
  String get oneViewPickWinnerOverrideBody =>
      '残っているプレイヤーは1人です。別の勝者を記録する場合は確認してください。';

  @override
  String get oneViewPickWinnerUnresolved =>
      '残っているプレイヤーは1人ではありません。勝者を選ぶか、勝者なしで記録してください。';

  @override
  String get oneViewPickWinnerManual => '手動の勝者';

  @override
  String oneViewDepartedDamage(String name) {
    return '$name（退出）';
  }

  @override
  String get oneViewMatchRecordedNeutral => 'この端末に、順位なしの対局として保存しました。';

  @override
  String get hostLobbyTitle => 'ホストロビー';

  @override
  String get hostLeaveLobbyTooltip => 'ロビーを退出';

  @override
  String hostPlayersScanQr(int count, int max) {
    return 'プレイヤー: $count / $max  •  QRをスキャンして参加';
  }

  @override
  String get hostNeedWifiRetry => 'この端末をWi‑Fi（ゲストと同じネットワーク）に接続してから、再試行をタップ。';

  @override
  String get hostNeedsMobileApp =>
      'ホストには同じWi‑Fi上のモバイルアプリ（iOSまたはAndroid）が必要です。ブラウザはQRスキャンで参加できますが、ホストはできません。';

  @override
  String get hostNeedsMobileOrDev => 'ホストにはモバイルアプリ、またはローカル開発ビルドが必要です。';

  @override
  String get hostCreateProfileFirst =>
      '先にプロフィールを作成（ホーム → ユーザー名を設定）してから、再試行をタップ。';

  @override
  String get hostCouldNotStartServer => 'この端末でホストサーバーを開始できませんでした。再試行をタップ。';

  @override
  String get hostSessionDidNotStart => 'ホストセッションが開始しませんでした。再試行をタップ。';

  @override
  String get hostCouldNotShowQr => '参加用QRを表示できませんでした。';

  @override
  String get hostRetry => '再試行';

  @override
  String get hostNeedOnePlayer => 'プレイヤーが1人以上必要です';

  @override
  String get hostEveryoneMustBeReady => '全員が準備完了である必要があります';

  @override
  String get hostStartGame => 'ゲーム開始';

  @override
  String hostOpenSlots(int count) {
    return '空きスロット $count — 端末を共有して友達を参加させよう';
  }

  @override
  String get hostMatchLabel => 'ラベル';

  @override
  String get hostMatchLabelHelp => '任意。最近のゲームでこの試合を見つけやすくします。';

  @override
  String get hostMatchLabelHint => '例: 金曜EDH';

  @override
  String get hostGameSettings => 'ゲーム設定';

  @override
  String get hostFormat => 'フォーマット';

  @override
  String get hostStartingLife => '開始ライフ';

  @override
  String get hostCustomStartingLifeTitle => 'カスタム開始ライフ';

  @override
  String get hostCustomStartingLifeHint => 'ライフを入力（1–999）';

  @override
  String get hostCustomEllipsis => 'カスタム…';

  @override
  String get hostGameplay => 'ゲームプレイ';

  @override
  String get hostToggleTeams => 'チーム';

  @override
  String get hostToggleTeamsSubtitle => 'テーブルでチーム色を割り当て';

  @override
  String get hostTogglePlanechaseSubtitle => '次元デッキにはインターネットが必要';

  @override
  String get hostToggleArchenemySubtitle => '策略デッキにはインターネットが必要';

  @override
  String get hostToggleBountySubtitle => 'Bountyデッキにはインターネットが必要';

  @override
  String get hostToggleAutoKo => 'Auto-KO';

  @override
  String get hostToggleAutoKoSubtitle => 'ライフ・毒・統率者ダメージによる';

  @override
  String get hostToggleCommanderDmgLife => '統率者ダメージでライフ減少';

  @override
  String get hostToggleCommanderDmgLifeSubtitle => '統率者ダメージもライフを減らす';

  @override
  String get hostTogglePhaseTracker => 'フェーズトラッカー';

  @override
  String get hostTogglePhaseTrackerSubtitle => '戻る／次へでターンフェーズを表示';

  @override
  String get hostToggleTurnTimer => 'ターンタイマー';

  @override
  String get hostToggleTurnTimerSubtitle => '各ターンの経過時間を表示';

  @override
  String get hostTurnLimit => 'ターン制限';

  @override
  String get hostTurnLimitOff => 'オフ';

  @override
  String hostTurnLimitSeconds(int seconds) {
    return '$seconds 秒';
  }

  @override
  String get hostNoCommanderSelected => '統率者が未選択';

  @override
  String get hostNoDeckSelected => 'デッキが未選択';

  @override
  String hostTrackingDeck(String name) {
    return '追跡中: $name';
  }

  @override
  String get hostDeckListChanged => 'デッキ（保存リストが変更）';

  @override
  String get hostSelectDeck => 'デッキ';

  @override
  String get hostSelectCommander => '統率者';

  @override
  String get hostMarkReady => '準備完了にする';

  @override
  String get hostMarkNotReady => '準備中にする';

  @override
  String get lobbyReady => '準備完了';

  @override
  String get lobbyWaiting => '待機中';

  @override
  String get deckPickerTitle => 'この試合のデッキ';

  @override
  String get deckPickerManualOnly => '手動統率者のみ';

  @override
  String get deckPickerManualOnlySubtitle => '統率者はそのまま。保存デッキには紐づけない';

  @override
  String deckPickerEmptyForFormat(String format) {
    return '$format デッキがまだありません。デッキタブから作成してください。';
  }

  @override
  String get deckPickerOpenDecks => 'デッキを開く';

  @override
  String get joinTitle => 'ゲームに参加';

  @override
  String get joinLeaveTooltip => '退出';

  @override
  String get joinPointCamera => 'ホストのQRコードにカメラを向けてください';

  @override
  String get joinCameraRequiredSnack => 'ホストのQRをスキャンするにはカメラ許可が必要です。';

  @override
  String get joinCameraDeniedBody =>
      'ホストのQRコードを読むにはカメラへのアクセスが必要です。\n設定ですでに許可している場合は、もう一度試すをタップしてください。';

  @override
  String get joinOpenSettings => '設定を開く';

  @override
  String get joinInvalidQr => '有効なLife SparkのQRコードではありません。';

  @override
  String get joinMissingToken => 'このQRには参加トークンがありません。ホストにQRの更新を依頼してください。';

  @override
  String get joinCouldNotStartSession =>
      '参加セッションを開始できませんでした。プロフィール設定を完了して再試行してください。';

  @override
  String get joinConnectTimeout =>
      'ホストへの接続がタイムアウトしました。同じWi‑Fiでホストロビーが開いていることを確認して再試行してください。';

  @override
  String get joinHostRejected => 'ホストが接続を拒否しました（バージョン不一致）。';

  @override
  String get joinDisconnected => 'ホストから切断されました。';

  @override
  String get joinConnectionError => '接続エラー。';

  @override
  String get joinHostEndedSession => 'ホストがセッションを終了しました。';

  @override
  String get joinConnecting => 'ホストに接続中…';

  @override
  String get joinWaitingForHost => 'ホストの開始を待っています…';

  @override
  String get joinSelectDeck => 'デッキを選択';

  @override
  String get joinSelectCommander => '統率者を選択';

  @override
  String get joinReady => '準備完了';

  @override
  String get joinMarkReady => '準備完了にする';

  @override
  String get welcomeTagline => 'あなたのMTGコンパニオン。';

  @override
  String get welcomeReadyToPlay => 'プレイ準備OK';

  @override
  String get welcomeSkip => 'スキップ';

  @override
  String get founderNoteTitle => 'Federick より';

  @override
  String get founderNoteP1 =>
      'Life Spark は個人プロジェクトとして始まりました。Magic: The Gathering のライフカウンターを、もっとダイナミックで直感的に、実際の卓での遊びに近い形へ進めるためです。';

  @override
  String get founderNoteP2 =>
      'プロフィールを共有し、勝ちだけを目指す卓ではなく、対戦を楽しみ、誰もがプレイする余地と勝つチャンスを持てる人たちと座りたい、そう思って作りました。';

  @override
  String get founderNoteP3 =>
      'Life Spark が皆さんの卓に居場所を得られたなら、ストアでの評価と短いコメントは大きな力になります。Magic を楽しみ、共有したい人のために、アプリを良くし続ける手がかりになります。';

  @override
  String get founderNoteSignoff => 'ここにいてくださり、ありがとうございます。\n— Federick';

  @override
  String get onboardingSlide1Title => 'Life Sparkへようこそ';

  @override
  String get onboardingSlide1Body =>
      'Commanderの戦場コンパニオン — ライフ、カウンター、政治、スタックをテーブルで同期。';

  @override
  String get onboardingSlide2Title => 'ホストまたは参加';

  @override
  String get onboardingSlide2Body =>
      '1人がホストになります。ほかの人は同じWi‑FiでそのQRコードを読み取ります。アカウントは不要です。1人から6人まで遊べます。';

  @override
  String get onboardingSlide3Title => 'ライフを追跡';

  @override
  String get onboardingSlide3Body =>
      '+か−をタップするとライフが1変わります。長押しすると5変わり、そのあとゆっくり続きます。左右にドラッグするとすばやく調整できます。ライフをダブルタップすると数字を直接入力できます。やり直しは下のバーにあります。';

  @override
  String get onboardingSlide4Title => 'フェーズバーとターン';

  @override
  String get onboardingSlide4Body =>
      'ターン終了は大きいボタンです。戻ると次へでフェイズを進めます。ロビーでフェイズ表示をオフにもできます。席が止まったらホストはスキップをタップできます。タイムアウトはゲーム全体を止めます。';

  @override
  String get onboardingSlide5Title => '統率者とカウンター';

  @override
  String get onboardingSlide5Body =>
      '統率者ダメージは脅威リストとして開く — 各対戦相手が21に向けて与えた量。毒（10）、エネルギー、経験、放射線を追跡。増殖で一度にすべて+1。';

  @override
  String get onboardingSlide6Title => '同盟と政治';

  @override
  String get onboardingSlide6Body =>
      '他プレイヤーと秘密の同盟を提案。自動で期限切れ、または互いに攻撃すると解消。君主と主導権はワンタップで追跡。';

  @override
  String get onboardingNext => '次へ';

  @override
  String get onboardingReadyToPlay => 'プレイ準備OK';

  @override
  String get onboardingSkip => 'スキップ';

  @override
  String get profileSetupTitle => 'プロフィールを作成';

  @override
  String get profileSetupSubtitle => 'テーブルが認識する名前と画像を選びましょう。';

  @override
  String get profileSetupUsername => 'ユーザー名';

  @override
  String get profileSetupUsernameRequired => 'ユーザー名を入力';

  @override
  String get profileSetupUsernameTooShort => '2文字以上必要です';

  @override
  String get profileSetupChoosePicture => 'プロフィール画像を選択';

  @override
  String get profileSetupChangePicture => '画像を変更';

  @override
  String get profileSetupContinue => '続ける';

  @override
  String get sessionLeaveTitle => '進行中のゲームを退出しますか？';

  @override
  String get sessionLeaveMessage =>
      'ロビーまたはゲームセッションが実行中です。退出するとテーブルの他プレイヤーが切断されます。';

  @override
  String get sessionLeaveConfirm => '退出';

  @override
  String get sessionLeaveStay => '残る';

  @override
  String get gameLeaveTitle => 'ゲームを退出しますか？';

  @override
  String get gameLeaveMessageActive =>
      'ゲームを退出してホームに戻ります。試合統計はテーブルがゲームを終えたときだけ保存されます。';

  @override
  String get gameLeaveMessageAfterConcede =>
      'ライブゲームを退出してホームに戻ります。切断前に降参結果が保存されます。';

  @override
  String get gameTabPlay => 'プレイ';

  @override
  String get gameTabStack => 'スタック';

  @override
  String get gameTabLookupSemantics => 'カードルールを調べる';

  @override
  String get gameBarHome => 'ホーム';

  @override
  String get gameBarUndo => '取り消し';

  @override
  String get gameBarTimeout => '一時停止';

  @override
  String get gameBarEnd => '終了';

  @override
  String get gameBarTable => 'テーブル';

  @override
  String get gameEndTurn => 'ターン終了';

  @override
  String gameWaitingForPlayer(String name) {
    return '$name を待っています…';
  }

  @override
  String gameHoldToSkipPlayer(String name) {
    return '長押しで $name をスキップ…';
  }

  @override
  String get gamePhaseBack => '戻る';

  @override
  String get gamePhaseNext => '次へ';

  @override
  String get gameChoosePhase => 'フェーズを選択';

  @override
  String get gameYourTurn => 'あなたのターン';

  @override
  String get gameYourTurnTapContinue => 'タップして続ける';

  @override
  String get gameYourTurnSemantics => 'あなたのターン。ダブルタップで閉じる。';

  @override
  String get gameNowPlaying => 'プレイ中';

  @override
  String get gameActiveTurn => 'アクティブターン';

  @override
  String gamePlayersTurn(String name) {
    return '$name のターン';
  }

  @override
  String get gameCurrentTurn => '現在のターン';

  @override
  String get timeoutStartTitle => '一時停止を開始';

  @override
  String get timeout15Seconds => '15秒';

  @override
  String get timeout30Seconds => '30秒';

  @override
  String get timeout1Minute => '1分';

  @override
  String get timeoutBanner => '一時停止';

  @override
  String get timeoutPaused => 'ゲーム一時停止 — ライフ変更なし';

  @override
  String get timeoutEnd => '一時停止を終了';

  @override
  String timeoutMinimized(String time) {
    return '一時停止 — $time';
  }

  @override
  String get timeoutMinimizeTooltip => 'タイマーを最小化';

  @override
  String get reconnectToTable => 'テーブルに再接続中…';

  @override
  String get reconnectStillTrying => 'テーブルへの到達を再試行中…';

  @override
  String reconnectPeerOne(String name) {
    return '$name が再接続中…';
  }

  @override
  String reconnectPeerMany(int count) {
    return '$count 人が再接続中…';
  }

  @override
  String get forfeitTitle => '降参しますか？';

  @override
  String get forfeitBodyMulti => 'ゲームを退出します。任意で対戦相手を評価してから退出できます。';

  @override
  String get forfeitBodySolo => '練習ゲームが終了します。任意で結果をメモできます。';

  @override
  String get forfeitRateOpponents => '対戦相手を評価';

  @override
  String get forfeitConfirm => '降参';

  @override
  String get forfeitYouForfeited => '降参しました';

  @override
  String get forfeitStaySpectateBody =>
      '他のプレイヤーは続行できます。テーブルが終わるまでこの端末で観戦できます。今プロフィールに戻ると降参結果を保存し、ライブゲームから切断します。';

  @override
  String get forfeitStaySpectate => '残って観戦';

  @override
  String get forfeitReturnToProfile => 'プロフィールに戻る';

  @override
  String get gamePlayerLeftTitle => 'プレイヤーが退出';

  @override
  String gamePlayerLeftMessage(String username) {
    return '$username がゲームを退出しました。';
  }

  @override
  String get gameSessionEndedTitle => 'セッション終了';

  @override
  String get gameSessionEndedMessage => 'ホストがゲームを終了しました。';

  @override
  String gamePeerOfflineTitle(String username) {
    return '$username はまだオフライン';
  }

  @override
  String get gamePeerOfflineBody => '再接続を待ちますか？それともテーブルから外しますか？';

  @override
  String get gameKeepWaiting => '待ち続ける';

  @override
  String get gameRemoveFromTable => 'テーブルから外す';

  @override
  String get gameSlotLoadFailedTitle => 'プレイヤースロットを読み込めません';

  @override
  String get gameSlotLoadFailedBody => 'ゲームが同期ずれしている可能性があります。ロビーに戻って再参加してください。';

  @override
  String get gameReturnToLobby => 'ロビーに戻る';

  @override
  String get profileSetupPrompt => '続けるにはプロフィールを設定してください。';

  @override
  String get profileCreateCta => 'プロフィール作成';

  @override
  String get profileNewPlayer => '新規プレイヤー';

  @override
  String profilePlayingSince(String date) {
    return '$date からプレイ';
  }

  @override
  String get profileOptions => 'プロフィールオプション';

  @override
  String get profileDoneEditing => '編集完了';

  @override
  String get profileDone => '完了';

  @override
  String get profileEditName => '名前を編集';

  @override
  String get profileEditNameTooltip => '名前を編集';

  @override
  String get profileChangePicture => 'プロフィール画像を変更';

  @override
  String get profileStatRecord => '戦績';

  @override
  String get profileStatSparks => 'Sparks';

  @override
  String get profilePlayedLabel => '参加試合';

  @override
  String get profileStatGames => '試合';

  @override
  String get profileEmptyRecentGames => '最初のゲームをプレイして統計と履歴を解除。';

  @override
  String get profileEmptyDeckPerf => 'デッキを追加して統率者の成績を追跡。';

  @override
  String get profileFilterAllGames => 'すべて';

  @override
  String get profileFilterRecent14 => '最近（14日）';

  @override
  String get profileFilterThisWeek => '今週';

  @override
  String get profileFilterThisMonth => '今月';

  @override
  String get profileNoMatchesFilter => 'このフィルターに一致する試合はありません。';

  @override
  String get profileOpenLobbySemantics => 'ロビーを開いてホストまたは参加';

  @override
  String get profileShowMore => 'もっと見る';

  @override
  String get profileStandings => '順位';

  @override
  String get profileNoPlayerDetails => 'この試合のプレイヤー詳細は保存されていません。';

  @override
  String get profileResultWin => '勝利';

  @override
  String get profileResultConcede => '降参';

  @override
  String get profileResultLoss => '敗北';

  @override
  String get profileResultUnresolved => '勝者なし';

  @override
  String get profileResultHosted => '開催';

  @override
  String get decksEmptyTitle => 'デッキライブラリを作ろう';

  @override
  String get decksEmptyBody =>
      '名前・フォーマット・カバーカード付きでデッキを保存。ホストや参加時にロビーでリストを選べます。';

  @override
  String get decksSearchHint => 'デッキを検索…';

  @override
  String decksNoSearchMatches(String query) {
    return '“$query” に一致するデッキはありません。';
  }

  @override
  String get decksNoFilterMatches => 'これらのフィルターに一致するデッキはありません。';

  @override
  String get decksClearFilters => 'フィルターをクリア';

  @override
  String get decksFilterFormat => 'フォーマット';

  @override
  String get decksFilterStyle => 'スタイル';

  @override
  String get decksFilterBracket => 'ブラケット';

  @override
  String get decksFilterNoBracket => 'ブラケットなし';

  @override
  String get decksStyleNotSet => 'スタイル未設定';

  @override
  String get decksNoCoverCard => 'カバーカードなし';

  @override
  String get lookupTitle => 'カード検索';

  @override
  String get lookupHint => '任意のMTGカードを検索…';

  @override
  String get lookupHelp => 'ScryfallのOracleテキストと公式裁定。';

  @override
  String get lookupEmptyPrompt => 'カード名を入力してルールを調べる。';

  @override
  String get lookupRecentEmpty => 'まだ調べたカードはありません。';

  @override
  String get lookupBack => '戻る';

  @override
  String lookupNoResults(String query) {
    return '“$query” のカードは見つかりませんでした。';
  }

  @override
  String get lookupNetworkError => 'Scryfallに接続できません。接続を確認してください。';

  @override
  String get lookupSearch => '検索';

  @override
  String get lookupOracleText => 'Oracleテキスト';

  @override
  String get lookupNoOracle => 'このカードのOracleテキストはありません。';

  @override
  String get lookupRulings => '裁定';

  @override
  String get lookupNoRulings => 'このカードの公式裁定はありません。';

  @override
  String get endGameSavingResults => '試合結果を保存中…';

  @override
  String get endGameSaveFailedTitle => '試合結果を保存できませんでした。';

  @override
  String get endGameSaveFailedBody => '統計が更新されていない可能性があります。もう一度お試しください。';

  @override
  String get endGameRetry => '再試行';

  @override
  String get endGameContinueWithoutSaving => '保存せずに続ける';

  @override
  String get endGameFinalStandings => '最終順位';

  @override
  String get endGameOverNoWinner => 'ゲーム終了 — 勝者なし';

  @override
  String get endGamePracticeEnded => '練習終了';

  @override
  String get endGameYouWin => '勝利！';

  @override
  String get endGameWinner => '勝者';

  @override
  String get endGameRankUp => 'ランクアップ！';

  @override
  String endGameRankTransition(int oldLevel, int newLevel) {
    return 'ランク $oldLevel → $newLevel';
  }

  @override
  String endGameXpGained(int xp) {
    return '+$xp XP';
  }

  @override
  String get endGameWinBonusIncluded => '勝利ボーナス込み';

  @override
  String get endGameParticipationXp => '参加XP';

  @override
  String endGameRankLevel(int level) {
    return 'ランク $level';
  }

  @override
  String get endGameFeedbackThanks => 'ありがとう！フィードバックを記録しました。';

  @override
  String get endGameRateOpponents => '対戦相手を評価';

  @override
  String get endGameSubmitFeedback => 'フィードバックを送信';

  @override
  String get endGameYouSuffix => '（あなた）';

  @override
  String get endGameElimReasonLife => 'ライフ尽きた';

  @override
  String get endGameElimReasonPoison => '毒10';

  @override
  String get endGameElimReasonCommanderDmg => '統率者ダメージ';

  @override
  String get endGameElimReasonConcede => '投了';

  @override
  String get endGameElimReasonDisconnect => '退席';

  @override
  String get endGameElimReasonDefault => '敗退';

  @override
  String get endGameBackToHome => 'ホームに戻る';

  @override
  String get feedbackTitle => 'フィードバック';

  @override
  String get feedbackHeadline => '改善にご協力ください';

  @override
  String get feedbackBody => 'バグやアイデアはありますか？すべてのメッセージを読んでいます。';

  @override
  String get feedbackMessageLabel => 'メッセージ';

  @override
  String get feedbackMessageHint => 'ご意見をお聞かせください...';

  @override
  String get feedbackSend => 'フィードバックを送信';

  @override
  String get feedbackOrDivider => 'または';

  @override
  String get feedbackRatePlayStore => 'Playストアで評価';

  @override
  String get feedbackMailSubject => 'Life Spark フィードバック';

  @override
  String get feedbackOpeningMail => 'メールアプリを開いています…';

  @override
  String feedbackNoMailAppCopied(String email) {
    return 'メールアプリなし — メッセージをコピーしました。$email 宛てに貼り付けてください';
  }

  @override
  String feedbackClipboardFallback(String email, String message) {
    return '宛先: $email\\n件名: Life Spark フィードバック\\n\\n$message';
  }

  @override
  String get stackSortOrderOnStack => 'スタック上の順序';

  @override
  String get stackSortByPlayer => 'プレイヤー別';

  @override
  String get stackAddSpellOrAbility => '呪文または能力を追加';

  @override
  String get stackHowItWorksTooltip => 'スタックの仕組み';

  @override
  String get stackFilterResolvedCountered => '解決済み / 打ち消し';

  @override
  String get stackApnapHint => '誰が何を追加したか（アクティブプレイヤー優先）';

  @override
  String get stackClearAll => 'すべてクリア';

  @override
  String get stackClearConfirmTitle => 'スタックをクリアしますか？';

  @override
  String get stackClearConfirmBody => 'スタック上の呪文と能力をすべて削除します。元に戻せません。';

  @override
  String stackActivePlayerLabel(String username) {
    return '$username · アクティブプレイヤー';
  }

  @override
  String stackTurnOrderLabel(String username, int position) {
    return '$username · ターン順: $position';
  }

  @override
  String get stackPutOnStack => 'スタックに載せる';

  @override
  String get stackInResponseToEllipsis => 'これに対応して…';

  @override
  String get stackEmptyTitle => 'スタックは空です';

  @override
  String get stackEmptyBullet1 => '解決前の呪文と能力をここに載せます。';

  @override
  String get stackEmptyBullet2 => '最後に載せたものが先に解決します。';

  @override
  String get stackAddSpell => '呪文を追加';

  @override
  String get stackStatusResolved => '解決済み';

  @override
  String get stackStatusCountered => '打ち消し';

  @override
  String get stackStatusFizzled => '不発';

  @override
  String get stackYouSuffix => '（あなた）';

  @override
  String get stackUndoFizzle => '不発を取り消す';

  @override
  String get stackFizzle => '不発';

  @override
  String get stackUndoFizzleSubtitle => 'この呪文をアクティブな状態でスタックに戻す';

  @override
  String get stackFizzleSubtitle => '対象不正、または呪文がスタックを離れた（ルール上の打ち消し）';

  @override
  String get stackMarkCountered => '打ち消し済みにする';

  @override
  String get stackRename => '名前を変更';

  @override
  String get stackOnStack => 'スタック上';

  @override
  String get stackResolvesNext => '次に解決';

  @override
  String get stackResolvesAfterAbove => '上のものより後に解決';

  @override
  String get stackTargetNoLongerOnStack => '対象はもうスタックにありません';

  @override
  String get stackCardRulesTooltip => 'カードのルール';

  @override
  String stackInResponseToNamed(String name) {
    return '$name に対応して';
  }

  @override
  String get stackResolve => '解決';

  @override
  String get stackRespond => '対応';

  @override
  String get stackFizzledButton => '不発';

  @override
  String get stackHelpTitle => 'スタックの仕組み';

  @override
  String get stackHelpBullet1 => '誰かが呪文を唱えるか能力を使うと、スタックに乗ります — 実行前の待ち行列です。';

  @override
  String get stackHelpBullet2 =>
      '最後に載せたものが先に解決します（お皿の山と同じ）。だから一番上は「次に解決」と表示されます。';

  @override
  String get stackHelpBullet3 =>
      '呪文を追加するときは Scryfall で検索し、リストからカードを選んで正しい名前とルールテキストを保存します。';

  @override
  String get stackHelpBullet4 =>
      '対応するには「対応」をタップするか「これに対応して…」を使います — あなたの呪文が上に乗り、下より先に解決します。';

  @override
  String get stackHelpBullet5 =>
      '効果が終わったら「解決」をタップ — カードはスタックに残り緑になります。対応するなら「対応」。打ち消しが成功したら「打ち消し済みにする」（打ち消しフィルターで表示）。対象を失ったら「不発」— 灰色のまま；もう一度「不発」で取り消し。';

  @override
  String get stackHelpBullet6 =>
      '卓では優先権のために声に出して「パス」します。この画面は何がどの順で待っているかを覚える助けになります。';

  @override
  String get stackHelpExample =>
      '例: 自分のクリーチャーにパンプ呪文。相手が対応で Lightning Bolt。Bolt が先に解決し、その後パンプ（対象が合法なら）。';

  @override
  String get stackHelpReadMore => 'Magic.com で詳しく';

  @override
  String get stackHelpCouldNotOpenLink => 'リンクを開けませんでした';

  @override
  String get stackPickerIntro => 'Scryfall で検索して正しいカード名とルールテキストを保存します。';

  @override
  String get stackPickerCardNameLabel => 'カード名';

  @override
  String get stackPickerCardNameHint => '例: Lightning Bolt';

  @override
  String get stackPickerClearSearch => '検索をクリア';

  @override
  String get stackPickerAdd => '追加';

  @override
  String get stackPickerNoCards => 'カードが見つかりません。別の綴りを試してください。';

  @override
  String get stackPickerNetworkError => 'Scryfall に接続できません。インターネットを確認してください。';

  @override
  String get stackPickerNeedSelection =>
      'リストからカードを選ぶか、Scryfall が認識する名前を入力してください。';

  @override
  String get stackPickerTypeToSearch => '入力してカードを検索';

  @override
  String get allianceAPlayer => 'プレイヤー';

  @override
  String get allianceYourAllyFallback => '味方';

  @override
  String get allianceOfferDeclined => '秘密同盟の提案が拒否されました';

  @override
  String get allianceEnded => '秘密同盟が終了しました';

  @override
  String get allianceProposeTitle => '秘密同盟';

  @override
  String allianceProposeSubtitle(String username) {
    return '$username を招待 — 相手だけが知ります。';
  }

  @override
  String get allianceDurationSection => '期間';

  @override
  String get allianceDurationEndOfTurn => 'ターン終了まで';

  @override
  String get allianceDurationEndOfRound => 'ラウンド終了まで';

  @override
  String get allianceDurationUntilBroken => '破られるまで';

  @override
  String get allianceWhenToDeliver => '配達タイミング';

  @override
  String get allianceDeliverNow => '今すぐ配達';

  @override
  String allianceDeliverInSeconds(int seconds) {
    return '$seconds秒後に配達';
  }

  @override
  String get allianceDeliverEndOfYourTurn => '自分のターン終了時に配達';

  @override
  String get allianceDeliverNextRound => '次のラウンドに配達';

  @override
  String allianceSecondsShort(int seconds) {
    return '$seconds秒';
  }

  @override
  String get allianceSend => '送信';

  @override
  String allianceWhisperSent(String username) {
    return '$username にささやきを送信しました';
  }

  @override
  String allianceWhisperScheduled(String username) {
    return '$username へのささやきを予約しました';
  }

  @override
  String get allianceInviteTitle => '秘密の提案';

  @override
  String allianceInviteBody(String username, String duration) {
    return '$username が秘密同盟を提案しています。\\n\\n期間: $duration\\n\\nあなただけが見られます。';
  }

  @override
  String get allianceAccept => '承諾';

  @override
  String get allianceDecline => '拒否';

  @override
  String get allianceFormedTitle => '同盟成立';

  @override
  String allianceFormedBody(String username, String duration) {
    return 'あなたと $username は秘密同盟中です（$duration）。\\n\\n卓は知りません — 公開するか裏切らない限り。';
  }

  @override
  String allianceFormedBodyNoDuration(String username) {
    return 'あなたと $username は秘密同盟中です。\\n\\n卓は知りません — 公開するか裏切らない限り。';
  }

  @override
  String get allianceUnderstood => '了解';

  @override
  String get allianceRevealedTitle => '同盟が公開されました';

  @override
  String allianceRevealedBody(String playerA, String playerB) {
    return '$playerA と $playerB が秘密同盟を卓に公開しました。';
  }

  @override
  String get allianceOk => 'OK';

  @override
  String get allianceBetrayalTitle => '裏切り！';

  @override
  String allianceBetrayalBody(String playerA, String playerB) {
    return '$playerA と $playerB の秘密同盟が裏切りで破れました。';
  }

  @override
  String get allianceBadgeAllied => '同盟中';

  @override
  String get allianceBadgeSecretAlly => '秘密の味方';

  @override
  String allianceWhisperPending(String username) {
    return 'ささやき保留 → $username';
  }

  @override
  String allianceAwaiting(String username) {
    return '$username を待っています';
  }

  @override
  String get cmdDmgSheetTitle => '統率者ダメージ';

  @override
  String get cmdDmgSheetSubtitle => 'あなたへの脅威を先に。与えたダメージは「与えた」で記録。';

  @override
  String cmdDmgBarA11y(String taken, String ko) {
    return '統率者ダメージ $taken / $ko、タップで管理';
  }

  @override
  String get cmdDmgShortLabel => 'CMD';

  @override
  String get cmdDmgHideDealt => '与えたを隠す';

  @override
  String cmdDmgDealtTotal(String total) {
    return '与えた $total';
  }

  @override
  String get cmdDmgDefaultCommander => 'Commander';

  @override
  String get cmdDmgDefaultPartner => 'Partner';

  @override
  String get cmdDmgDefaultPartnerCommander => 'Partner 統率者';

  @override
  String cmdDmgYouDealtTitle(String name) {
    return 'あなた → $name';
  }

  @override
  String get cmdDmgYouDealtSubtitle => 'あなたが与えたダメージ';

  @override
  String get cmdDmgLethalTooltip => '致死の統率者ダメージ！';

  @override
  String get cmdDmgIncreaseA11y => '統率者ダメージを増やす';

  @override
  String get cmdDmgDecreaseA11y => '統率者ダメージを減らす';

  @override
  String get cmdBarCastCommander => '統率者を唱える';

  @override
  String get cmdBarEliminated => '敗退';

  @override
  String get cmdBarNoTaxYet => 'まだ課税なし';

  @override
  String get cmdBarRemoveLastCast => '最後の統率者唱を取り消す';

  @override
  String get cmdBarCommanderTax => '統率者税';

  @override
  String get cmdBarTapToRemoveLastCast => 'タップして最後の唱を取り消し';

  @override
  String cmdBarTaxPlus(int tax) {
    return '税 +$tax';
  }

  @override
  String get counterResetConfirmTitle => '0にリセットしますか？';

  @override
  String get counterResetConfirmBody => 'このカウンターをゼロにします。';

  @override
  String get counterResetConfirmAction => 'リセット';

  @override
  String get counterResetToZero => '0にリセット';

  @override
  String get counterDone => '完了';

  @override
  String get firstPlayerRollTitle => '先攻を決めるダイス';

  @override
  String get firstPlayerRollSubtitle => '高い出目が先攻。ダイスをタップ！';

  @override
  String get firstPlayerRollDieA11y => 'ダイスを振る';

  @override
  String get firstPlayerRollingA11y => '振っています';

  @override
  String firstPlayerRolledA11y(String value) {
    return '$value が出ました';
  }

  @override
  String get firstPlayerNotRolledA11y => '未ロール';

  @override
  String firstPlayerYouRolled(String value) {
    return '$value が出ました！';
  }

  @override
  String firstPlayerYouRolledA11y(String value) {
    return '$value が出ました';
  }

  @override
  String get firstPlayerRolling => '振っています…';

  @override
  String get firstPlayerTapToRoll => 'タップして振る';

  @override
  String firstPlayerHostProgressA11y(String rolled, String total) {
    return '$total 人中 $rolled 人が振りました';
  }

  @override
  String get firstPlayerWaitingOthersA11y => '他のプレイヤーのロール待ち';

  @override
  String get firstPlayerRollToContinueA11y => 'ダイスを振って続ける';

  @override
  String firstPlayerHostProgress(String rolled, String total) {
    return '$rolled / $total 人が振りました';
  }

  @override
  String get firstPlayerWaitingOthers => '他のプレイヤー待ち…';

  @override
  String get firstPlayerTapDieAbove => '上のダイスをタップして振る';

  @override
  String firstPlayerYouSuffix(String username) {
    return '$username（あなた）';
  }

  @override
  String get firstPlayerTurnOrderTitle => 'ターン順';

  @override
  String get firstPlayerTurnOrderSubtitle => '高い出目が先頭 — この順で進行します。';

  @override
  String get firstPlayerStartGame => 'ゲーム開始';

  @override
  String get firstPlayerOrdinal1 => '1位';

  @override
  String get firstPlayerOrdinal2 => '2位';

  @override
  String get firstPlayerOrdinal3 => '3位';

  @override
  String get firstPlayerOrdinal4 => '4位';

  @override
  String get firstPlayerOrdinal5 => '5位';

  @override
  String get firstPlayerOrdinal6 => '6位';

  @override
  String firstPlayerSlotA11y(String place, String name, String rollDetail) {
    return '$place、$name、$rollDetail';
  }

  @override
  String firstPlayerSlotYou(String username) {
    return '$username、あなた';
  }

  @override
  String get firstPlayerRollUnavailable => 'ロール不可';

  @override
  String firstPlayerRolledDetail(String value) {
    return '$value を出した';
  }

  @override
  String get firstPlayerGoesFirst => '先攻';

  @override
  String get historyTitle => '履歴';

  @override
  String get historySubtitle => 'ライフ、カウンター、その他の卓の行動。';

  @override
  String get historyEmptyTitle => 'まだ行動がありません';

  @override
  String get historyEmptyBody => 'ライフ変更、カウンター、その他の行動がゲーム進行とともにここに表示されます。';

  @override
  String historyTurn(String turn) {
    return 'ターン $turn';
  }

  @override
  String get overviewElimReasonLife => 'ライフ喪失';

  @override
  String get overviewElimReasonPoison => '毒';

  @override
  String get overviewElimReasonCommanderDmg => '統率者ダメージ';

  @override
  String get overviewElimReasonConcede => '投了';

  @override
  String get overviewElimReasonDisconnect => '切断';

  @override
  String overviewRound(int round) {
    return 'ラウンド $round';
  }

  @override
  String get overviewClose => '概要を閉じる';

  @override
  String get overviewTools => 'ツール';

  @override
  String get overviewHistory => '履歴';

  @override
  String get overviewPlayers => 'プレイヤー';

  @override
  String get overviewHoldDragReorder => '長押しドラッグでターン順を変更';

  @override
  String get overviewDecreaseLife => 'ライフを減らす';

  @override
  String get overviewIncreaseLife => 'ライフを増やす';

  @override
  String overviewCommanderTaxPlus(int tax) {
    return '統率者税プラス $tax';
  }

  @override
  String overviewTaxPlus(int tax) {
    return '税 +$tax';
  }

  @override
  String get overviewMonarchA11y => 'Monarch';

  @override
  String get overviewInitiativeA11y => 'Initiative';

  @override
  String get overviewNowPlaying => 'プレイ中';

  @override
  String get overviewSendWhisper => 'ささやきを送る';

  @override
  String get overviewAssignTeamColor => 'チーム色を割り当て';

  @override
  String get overviewProposeSecretAlliance => '秘密同盟を提案';

  @override
  String get overviewRevealAlliance => '同盟を卓に公開';

  @override
  String get overviewBreakAlliance => '秘密同盟を破棄';

  @override
  String get overviewAssignTeamTitle => 'チームを割り当て';

  @override
  String get overviewTeamNone => 'なし';

  @override
  String overviewTeamN(String index) {
    return 'チーム $index';
  }

  @override
  String dialsStripLimitSnack(int max) {
    return 'ストリップは最大 $max 個まで。追加するには1つ外してください。';
  }

  @override
  String get dialsLabelPoison => '毒';

  @override
  String get dialsLabelEnergy => 'エネルギー';

  @override
  String get dialsLabelExp => '経験';

  @override
  String get dialsLabelRad => '放射線';

  @override
  String get dialsLabelBlood => '血';

  @override
  String get dialsLabelClue => '手がかり';

  @override
  String get dialsLabelMap => '地図';

  @override
  String get dialsLabelTreasure => '宝物';

  @override
  String get dialsLabelDevotion => '信心';

  @override
  String get dialsLabelCreatures => 'クリーチャー';

  @override
  String get dialsLabelEnchant => 'エンチャント';

  @override
  String get dialsLabelArtifacts => 'アーティファクト';

  @override
  String get dialsLabelGy => '墓地';

  @override
  String get dialsLabelExile => '追放';

  @override
  String get dialsAddCounterTitle => 'カウンターを追加';

  @override
  String dialsAddCounterBody(int max) {
    return 'ストリップ用トラッカーを選ぶ（最大 $max）。カウンターを開いて削除。';
  }

  @override
  String get dialsSectionCommon => 'よく使う';

  @override
  String get dialsSectionTokensZones => 'トークンと領域';

  @override
  String get dialsAllBuiltInsOnStrip =>
      '組み込みカウンターはすべてストリップ上です。枠を空けるには1つ外してください。';

  @override
  String get dialsAddCounterTooltip => 'カウンターを追加';

  @override
  String get dialsAddCounterChip => 'カウンター';

  @override
  String get dialsRemoveFromStrip => 'カウンターを削除';

  @override
  String get hubGuideTitle => 'クイックツアー';

  @override
  String get hubGuideSkip => 'スキップ';

  @override
  String get hubGuideNext => '次へ';

  @override
  String get hubGuideGotIt => '了解';

  @override
  String get hubGuideSlidePlayTitle => 'プレイ';

  @override
  String get hubGuideSlidePlayBody =>
      'ここでライフとカウンターを管理。ターン終了はフェイズバーの下 — ロビーでフェイズ追跡をオフにすると大きなターン終了ボタンになります。';

  @override
  String get hubGuideSlideStackTitle => 'スタック';

  @override
  String get hubGuideSlideStackBody => 'スタックは Hold Priority と効果解決用。';

  @override
  String get hubGuideSlideLookupTitle => '検索';

  @override
  String get hubGuideSlideLookupBody => '検索は席を離れず Scryfall — オラクルテキストと裁定。';

  @override
  String get hubGuideSlideTableTitle => '卓の概要';

  @override
  String get hubGuideSlideTableBody =>
      '卓でポッド全体を表示。ツールは全員が見るダイスとコイン。履歴はヘッダー。ターン終了と投了は横並び。';

  @override
  String get hubGuideSlideCommanderTitle => 'あなたのターンと統率者';

  @override
  String get hubGuideSlideCommanderBody =>
      '席が自分になったら「あなたのターン」をタップして閉じます。ハートは統率者ダメージを21まで追跡します。';

  @override
  String lifeA11yEliminatedAt(String life) {
    return 'ライフ $life で敗退';
  }

  @override
  String lifeA11yLifeTotal(String life) {
    return 'ライフ合計 $life';
  }

  @override
  String get lifeA11yDecrease => 'ライフを減らす';

  @override
  String get lifeA11yIncrease => 'ライフを増やす';

  @override
  String get lifeSetTotalTitle => 'ライフ合計を設定';

  @override
  String get glanceOpenTableA11y => '卓の概要を開く、ターン順';

  @override
  String get glanceYou => 'あなた';

  @override
  String get phasePickerTitle => 'フェイズを選択';

  @override
  String get phasePickerSubtitle => 'スクロールしてフェイズをタップ、または強調されたステップに「フェイズを設定」。';

  @override
  String phasePickerSetPhase(String phase) {
    return '$phase を設定';
  }

  @override
  String get whisperPresetTeamUp => '組もう？';

  @override
  String get whisperPresetDontAttack => '攻撃しないで';

  @override
  String get whisperPresetHaveRemoval => '除去あるよ';

  @override
  String get whisperPresetAllGood => '大丈夫';

  @override
  String whisperSentSnack(String username) {
    return '$username にささやきを送信しました';
  }

  @override
  String get whisperSendFailed => '送信できません — 少し待つか接続を確認してください。';

  @override
  String whisperSheetTitle(String username) {
    return '$username へのささやき';
  }

  @override
  String get whisperSheetSubtitle => '相手だけが見ます — 消えます。試合履歴には残りません。';

  @override
  String get whisperCustomLabel => 'カスタムメッセージ';

  @override
  String get whisperCustomHint => '短いメモ…';

  @override
  String get whisperSend => 'ささやきを送信';

  @override
  String whisperOverlayA11y(String username, String text) {
    return '$username からのささやき: $text';
  }

  @override
  String whisperOverlayHeader(String username) {
    return '$username からのささやき';
  }

  @override
  String get politicsTapToAssignA11y => '卓の政治。タップして割り当て。';

  @override
  String get politicsStatusEmpty => 'Monarchなし · Initiativeなし · —';

  @override
  String get politicsDay => '昼';

  @override
  String get politicsNight => '夜';

  @override
  String get politicsAssignSheetTitle => '卓の政治を割り当て';

  @override
  String get politicsMonarch => 'Monarch';

  @override
  String get politicsInitiative => 'Initiative';

  @override
  String get politicsAssignMonarch => 'Monarch を割り当て';

  @override
  String get politicsAssignInitiative => 'Initiative を割り当て';

  @override
  String get politicsNone => 'なし';

  @override
  String get politicsDayNight => '昼/夜';

  @override
  String get tableToolsTitle => 'ツール';

  @override
  String get tableToolsSubtitle => '卓の全員が結果を見ます。';

  @override
  String get tableToolsD6 => 'd6';

  @override
  String get tableToolsD20 => 'd20';

  @override
  String get tableToolsCoin => 'コイン';

  @override
  String get tableToolsResultHint => '結果が卓全体に表示されます';

  @override
  String get tableToolsRollD6 => 'd6を振る';

  @override
  String get tableToolsRollD20 => 'd20を振る';

  @override
  String get tableToolsFlipCoin => 'コインを投げる';

  @override
  String get tableToolHeads => '表';

  @override
  String get tableToolTails => '裏';

  @override
  String tableToolRolledHeadline(String username, String result) {
    return '$username が $result を出した';
  }

  @override
  String tableToolFlippedHeadline(String username, String result) {
    return '$username が $result';
  }

  @override
  String get tableToolTapToDismiss => 'タップして閉じる';

  @override
  String tableToolDismissA11y(String headline) {
    return '$headline。タップして閉じる。';
  }

  @override
  String get tableToolPlayerFallback => 'プレイヤー';

  @override
  String get variantDeckSingular => 'バリアントデッキ';

  @override
  String get variantDeckPlural => 'バリアントデッキ';

  @override
  String variantDeckA11y(String label) {
    return '$label、タップして表示';
  }

  @override
  String get variantDecksSheetTitle => 'バリアントデッキ';

  @override
  String get variantLoading => 'バリアントデッキを読み込み中…';

  @override
  String get variantLoadFailed => 'デッキを読み込めません（インターネットが必要）';

  @override
  String get variantPlanechase => 'Planechase';

  @override
  String get variantArchenemy => 'Archenemy';

  @override
  String get variantBounty => 'Bounty';

  @override
  String get variantNextCard => '次のカード';

  @override
  String commanderSelectNoCommanders(String query) {
    return '「$query」の統率者が見つかりません';
  }

  @override
  String commanderSelectNoCards(String query) {
    return '「$query」のカードが見つかりません';
  }

  @override
  String get commanderSelectSearchFailed => '検索できません。接続を確認してもう一度。';

  @override
  String get commanderSelectEditCommanders => '統率者を編集';

  @override
  String get commanderSelectEditCover => 'カバーカードを編集';

  @override
  String get commanderSelectStep2Commander => 'ステップ 2/2 — 統率者';

  @override
  String get commanderSelectStep2Cover => 'ステップ 2/2 — カバーカード';

  @override
  String get commanderSelectPartnerTitle => 'Partner を選択';

  @override
  String get commanderSelectCommanderTitle => 'Commander を選択';

  @override
  String get commanderSelectCoverHint => 'デッキアート用に任意のカードを選択 — フルリストではありません。';

  @override
  String get commanderSelectSearchPartnerHint => 'Partner 統率者を検索…';

  @override
  String get commanderSelectSearchCommanderHint => '統率者を検索…';

  @override
  String get commanderSelectSearchCardHint => 'カードを検索…';

  @override
  String get commanderSelectConfirm => '確定';

  @override
  String get commanderSelectInDeck => 'このデッキ内';

  @override
  String get commanderSelectScryfallCommanderHelp => '統率者名を入力して Scryfall を検索。';

  @override
  String get commanderSelectScryfallCardHelp => 'カード名を入力して Scryfall を検索。';

  @override
  String get commanderSelectLabelCommander => 'Commander';

  @override
  String get commanderSelectLabelPartner => 'Partner';

  @override
  String get deckOptionsDeleteTitle => 'デッキを削除しますか？';

  @override
  String deckOptionsDeleteBody(String name) {
    return '「$name」をライブラリから削除しますか？試合履歴は残りますが、ロビーの選択には出なくなります。';
  }

  @override
  String get deckOptionsDeleteConfirm => '削除';

  @override
  String get deckOptionsStyleNotSet => 'スタイル未設定';

  @override
  String get deckOptionsEditCommanders => '統率者を編集';

  @override
  String get deckOptionsEditCover => 'カバーカードを編集';

  @override
  String get deckOptionsChangeFormat => 'フォーマットを変更';

  @override
  String get deckOptionsChangeStyle => 'スタイルを変更';

  @override
  String get deckOptionsStyleRequired => '必須 — 未設定';

  @override
  String get deckOptionsRename => '名前を変更';

  @override
  String get deckOptionsDuplicate => '複製';

  @override
  String get deckOptionsDelete => 'デッキを削除';

  @override
  String get deckOptionsRenameTitle => 'デッキ名を変更';

  @override
  String get deckOptionsNameLabel => 'デッキ名';

  @override
  String get deckOptionsNameHint => '例: Raffine Tempo';

  @override
  String get newDeckChooseStyleError => '続けるにはデッキスタイルを選んでください';

  @override
  String get newDeckTitle => '新しいデッキ';

  @override
  String get newDeckSubtitle => 'ステップ 1/2 — 詳細';

  @override
  String get newDeckIntro => 'デッキに名前を付け、フォーマットとスタイルを選びます。次に統率者またはカバーカードを選びます。';

  @override
  String get newDeckNameLabel => 'デッキ名';

  @override
  String get newDeckNameHint => '例: Raffine Tempo';

  @override
  String get newDeckNext => '次へ';

  @override
  String get formatPickerTitle => 'フォーマット';

  @override
  String get formatPickerSearchHint => 'フォーマットを検索…';

  @override
  String get formatPickerFieldLabel => 'フォーマット';

  @override
  String formatPickerMultiplayerLife(String life) {
    return 'マルチプレイヤー · 初期ライフ $life';
  }

  @override
  String formatPickerConstructedLife(String life) {
    return 'Constructed · 初期ライフ $life';
  }

  @override
  String get stylePickerTitle => 'デッキスタイル';

  @override
  String get stylePickerSearchHint => 'スタイルを検索…';

  @override
  String get stylePickerChoose => 'デッキスタイルを選ぶ';

  @override
  String get stylePickerFieldLabel => 'デッキスタイル';

  @override
  String get deckStyleBattlecruiser => 'バトルクルーザー';

  @override
  String get deckStyleBattlecruiserDesc => '大型クリーチャーと対面ダメージ中心。干渉は少なめの初心者向け卓向き。';

  @override
  String get deckStyleStax => 'スタックス';

  @override
  String get deckStyleStaxDesc => '相手を遅らせたり止めたりし、応答できない間に勝つ。';

  @override
  String get deckStyleSpellslinger => 'スペルズリンガー';

  @override
  String get deckStyleSpellslingerDesc => 'インスタントとソーサリー中心。ストーム系のコピーで一気に勝つ。';

  @override
  String get deckStyleControl => 'コントロール';

  @override
  String get deckStyleControlDesc => '除去と盤面管理でゲームを完全に掌握するまで耐える。';

  @override
  String get deckStylePillowfort => 'ピローフォート';

  @override
  String get deckStylePillowfortDesc => '攻撃コストを上げる税・抑止。別勝利条件も多い。';

  @override
  String get deckStyleVoltron => 'ヴォルトロン';

  @override
  String get deckStyleVoltronDesc => '装備とオーラを1体の守られた統率者に重ねる。';

  @override
  String get deckStyleGroupHug => 'グループハグ';

  @override
  String get deckStyleGroupHugDesc => '卓全体に小さなボーナスを配りつつ隠れた勝ち筋を仕込む。';

  @override
  String get deckStyleGroupSlug => 'グループスラッグ';

  @override
  String get deckStyleGroupSlugDesc => '全員に均等なライフ減少や捨て札を課して卓を削る。';

  @override
  String get deckStyleReanimator => 'リアニメイト';

  @override
  String get deckStyleReanimatorDesc => '墓地を溜めて巨大クリーチャーを安く戦場に出す。';

  @override
  String get deckStyleMill => 'ミル';

  @override
  String get deckStyleMillDesc => 'ライブラリーを追放や墓地に送り、ドロー負けで勝つ。';

  @override
  String get deckStyleStealTheft => '奪取';

  @override
  String get deckStyleStealTheftDesc => '相手のパーマネントを奪い、卓で最も強いものを使う。';

  @override
  String get deckStyleTribal => '部族';

  @override
  String get deckStyleTribalDesc => 'クリーチャータイプの連携とロード系の強化。';

  @override
  String get deckStyleSliver => 'スリヴァー';

  @override
  String get deckStyleSliverDesc => '他のスリヴァーを強化する巣のようなデッキ。';

  @override
  String get deckStyleTokens => 'トークン';

  @override
  String get deckStyleTokensDesc => '大量トークン生成とアンセムで一気に戦闘キル。';

  @override
  String get deckStyleAristocrats => 'アリストクラット';

  @override
  String get deckStyleAristocratsDesc => '生け贄ループと死亡・登場誘発、再帰で勝つ。';

  @override
  String get deckStyleWeenie => 'ウィーニー';

  @override
  String get deckStyleWeenieDesc => '小さなクリーチャーを多数展開し、互いに強化して広域攻撃。';

  @override
  String get deckStyleLands => '土地';

  @override
  String get deckStyleLandsDesc => 'ランドフォールなど土地中心のエンジン。干渉しにくい。';

  @override
  String get deckStyleSuperfriends => 'スーパーフレンズ';

  @override
  String get deckStyleSuperfriendsDesc => 'プレインズウォーカーを連鎖させ、忠誠度と起動を増やす。';

  @override
  String get deckStyleArtifact => 'アーティファクト';

  @override
  String get deckStyleArtifactDesc => 'アーティファクト連携と機械戦。青のサポートが多い。';

  @override
  String get deckStyleInfect => '感染';

  @override
  String get deckStyleInfectDesc => 'ライフの代わりに毒カウンター。少人数卓で強い。';

  @override
  String get deckStyleCounters => 'カウンター';

  @override
  String get deckStyleCountersDesc => '+1/+1カウンターの報酬とカウンター関連能力。';

  @override
  String get deckStyleChaos => 'カオス';

  @override
  String get deckStyleChaosDesc => 'ランダムや妨害効果で通常のプランをねじ曲げる。';

  @override
  String get deckStylePolitical => '政治';

  @override
  String get deckStylePoliticalDesc => '投票・交渉・卓政治で結果を誘導する。';

  @override
  String get profileOptionsTitle => 'プロフィール';

  @override
  String get profileOptionsEdit => 'プロフィールを編集';

  @override
  String get profileOptionsEditSubtitle => '名前またはアバターを変更';

  @override
  String get profileOptionsBackup => 'プロフィールをバックアップ';

  @override
  String get profileOptionsBackupSubtitle => 'プロフィール、デッキ、試合、フィードバックをこの端末に保存';

  @override
  String get profileOptionsRestore => 'バックアップを読み込む';

  @override
  String get profileOptionsRestoreSubtitle =>
      '.lifespark ファイルからこの端末のデータを置き換えます';

  @override
  String get profilePicTitle => 'プロフィール写真';

  @override
  String profilePicNoCards(String query) {
    return '「$query」のカードが見つかりません';
  }

  @override
  String get profilePicSearchFailed => '検索できません。接続を確認してもう一度。';

  @override
  String get profilePicPhotoFailed => 'その写真は使えません。別の画像を試してください。';

  @override
  String get profilePicCommander => 'Commander';

  @override
  String get profilePicDefault => 'デフォルト';

  @override
  String get profilePicRemove => '削除';

  @override
  String get profilePicUpload => '写真をアップロード';

  @override
  String get profilePicTake => '写真を撮る';

  @override
  String get profilePicOrSearch => 'または MTG カードアートを検索';

  @override
  String get profilePicSearchHint => 'プロフィール用に MTG カードを検索…';

  @override
  String get profilePicHelp => '写真をアップ、撮影、またはカード検索—そのアートがプロフィール写真になります。';

  @override
  String get ranksInfoTitle => 'ランクとレベル';

  @override
  String get ranksInfoBody => 'レベルは正確な進行度。ランクは現在のレベル帯の称号。メタルティアはそれらのランクをまとめます。';

  @override
  String ranksInfoLevelRange(int min, int max) {
    return 'Lv $min–$max';
  }

  @override
  String get statsPlayerBehaviour => 'プレイヤーの振る舞い';

  @override
  String get statsMostPlayed => '最多プレイ';

  @override
  String get statsNoDeckStatsYet => 'まだデッキ統計がありません。';

  @override
  String get statsToughRecord => '厳しい成績';

  @override
  String get statsNoLossesOnDeck => '保存デッキでの敗北はまだありません。';

  @override
  String get statsPlayerStats => 'プレイヤースタッツ';

  @override
  String get statsSingularUnit => 'スタッツ';

  @override
  String get statsPluralUnit => 'スタッツ';

  @override
  String get statsLeaningGood => '良い寄り';

  @override
  String get statsLeaningSalty => 'salty寄り';

  @override
  String get statsLeaningNeutral => '中立';

  @override
  String statsBehaviourA11y(String leaning) {
    return '振る舞いスペクトラム、$leaning';
  }

  @override
  String get statsRecord => '戦績';

  @override
  String get statsWinRate => '勝率';

  @override
  String statsRecordFooter(int wins, int losses, int games) {
    return '$wins勝–$losses敗  ·  $games試合';
  }

  @override
  String get statsWinStreak => '連勝';

  @override
  String get statsWinToStartStreak => '勝利して連勝を開始';

  @override
  String get statsPersonalBest => '自己ベスト';

  @override
  String statsBestStreak(int best) {
    return '最高: $best';
  }

  @override
  String get statsNoActiveStreak => '連勝なし';

  @override
  String get statsCurrent => '現在';

  @override
  String statsLevelShort(int level) {
    return 'Lv $level';
  }

  @override
  String get statsLevelProgress => 'レベル進行';

  @override
  String get statsLevelProgressA11y => 'レベル進行。すべてのランクを表示。';

  @override
  String get statsGood => '良い';

  @override
  String get statsNeutral => '中立';

  @override
  String get statsSalty => 'Salty';

  @override
  String get profileBackupSaveFailed => 'バックアップを保存できませんでした。';

  @override
  String get profileUsernameLabel => 'ユーザー名';

  @override
  String get profileUsernameHint => '例: The Archduke';

  @override
  String get profileUsernameRequired => 'ユーザー名を入力してください';

  @override
  String get profileUsernameTooShort => '2文字以上にしてください';

  @override
  String get profileSetupUsernameHint => '例: The Archduke';

  @override
  String carouselFilterTooltip(String label) {
    return 'フィルター: $label';
  }

  @override
  String carouselRecentMatchA11y(String result, String format) {
    return '最近の試合、$result、$format';
  }

  @override
  String get carouselCloseReturnsSummary => '閉じるで概要に戻ります';

  @override
  String get carouselShowMoreDetails => '詳細を表示するかカードをタップ';

  @override
  String get decksClearSearchTooltip => 'クリア';

  @override
  String get settingsDefaultFormatSheetTitle => 'デフォルトフォーマット';

  @override
  String get settingsDefaultStartingLifeSheetTitle => 'デフォルト初期ライフ';

  @override
  String settingsAboutVersionBeta(String version) {
    return 'Life Spark v$version · Beta';
  }

  @override
  String get settingsAboutByAuthor => 'by Federick Vidot';

  @override
  String get settingsAboutCardDataPoweredBy => 'カードデータ提供';

  @override
  String get settingsAboutScryfall => 'Scryfall';

  @override
  String get settingsAboutDisclaimer =>
      'Life Spark は Fan Content Policy に基づく非公式ファンコンテンツです。Wizards の承認・推奨はありません。使用素材の一部は Wizards of the Coast の所有物です。©Wizards of the Coast LLC.';

  @override
  String get feedbackLike => 'いいね';

  @override
  String get feedbackClearLike => 'いいねを解除';

  @override
  String get feedbackDislike => 'よくない';

  @override
  String get feedbackClearDislike => 'よくないを解除';

  @override
  String get feedbackSparkOfTheGame => '試合のスパーク';

  @override
  String get feedbackSparkHint => '任意 — 1人選ぶ';

  @override
  String get feedbackNoneOption => '— なし —';

  @override
  String tierBadgeLabel(String rank, int level) {
    return '$rank · Lv $level';
  }

  @override
  String tierBadgeA11y(String label) {
    return 'ランク $label。すべてのランクを表示。';
  }

  @override
  String get tierBronze => 'ブロンズ';

  @override
  String get tierSilver => 'シルバー';

  @override
  String get tierGold => 'ゴールド';

  @override
  String get tierPlatinum => 'プラチナ';

  @override
  String get tierDiamond => 'ダイヤモンド';

  @override
  String get rankApprentice => '見習い';

  @override
  String get rankNeophyte => '新参';

  @override
  String get rankAdept => '熟練';

  @override
  String get rankEvoker => '喚起術師';

  @override
  String get rankThaumaturge => '奇術師';

  @override
  String get rankEnchanter => '付与術師';

  @override
  String get rankSummoner => '召喚士';

  @override
  String get rankArcanist => '奥術師';

  @override
  String get rankMagus => 'マガス';

  @override
  String get rankWarWizard => '戦術魔導士';

  @override
  String get rankHighMagus => 'ハイマガス';

  @override
  String get rankSpellbinder => '呪文縛り';

  @override
  String get rankArchmage => '大魔導士';

  @override
  String get rankHighArchmage => 'ハイ大魔導士';

  @override
  String get rankPlanewright => 'プレーンライト';

  @override
  String get rankGrandArchmage => 'グランド大魔導士';

  @override
  String get rankVoidcaller => 'ヴォイドコーラー';

  @override
  String get rankArchwizard => 'アークウィザード';

  @override
  String get rankSpireLegend => 'スパイアの伝説';

  @override
  String get rankAscendantArchon => '昇天アルコン';

  @override
  String get deckTileWinRateAbbr => 'WR';

  @override
  String get brandLifeSpark => 'Life Spark';

  @override
  String get hostTogglePlanechase => 'Planechase';

  @override
  String get hostToggleArchenemy => 'Archenemy';

  @override
  String get hostToggleBounty => 'Bounty';

  @override
  String get lookupClearTooltip => 'クリア';

  @override
  String phaseNavCurrentA11y(String phase) {
    return '現在のフェイズ、$phase';
  }

  @override
  String cmdDmgThreatHelp(int ko) {
    return '各統率者が与えたダメージ — $koで敗北。';
  }

  @override
  String get cmdDmgEmptyPod => '他のプレイヤーが参加すると、ここに対戦相手が表示されます。';

  @override
  String get statusOut => '脱落';

  @override
  String infoBarAlly(String name) {
    return '同盟 · $name';
  }

  @override
  String get infoBarAllySecret => '秘密';

  @override
  String get gamePlayerDataUnavailable => 'プレイヤーデータを読み込めません';

  @override
  String get startupErrorTitle => '起動エラー';

  @override
  String get startupStackTrace => 'スタックトレース:';

  @override
  String get paletteViolet => 'バイオレット';

  @override
  String get paletteCrimson => 'クリムゾン';

  @override
  String get paletteSlate => 'ブルー';

  @override
  String networkCannotReachHost(String error) {
    return 'ホストに接続できません: $error';
  }

  @override
  String get backupFileTypeLabel => 'Life Sparkバックアップ';

  @override
  String get backupNotValidFile => 'Life Sparkのバックアップファイルではありません。';

  @override
  String get backupNotValidJson => 'バックアップファイルが有効なJSONではありません。';

  @override
  String get backupCouldNotRead => '選択したバックアップファイルを読み取れませんでした。';

  @override
  String logLifeChange(String name, String delta) {
    return '$name: ライフ $delta';
  }

  @override
  String logCounterChange(
    String name,
    String counter,
    String delta,
    String value,
  ) {
    return '$name: $counter $delta (→ $value)';
  }

  @override
  String logCounterChangeSimple(String name, String counter, String delta) {
    return '$name: $counter $delta';
  }

  @override
  String logLifeChangedYours(String name, String delta) {
    return '$name があなたのライフを変更 $delta';
  }

  @override
  String logCounterChangedYours(String name, String counter, String delta) {
    return '$name があなたの$counterを変更 $delta';
  }

  @override
  String logEndsTurn(String name) {
    return '$name がターン終了';
  }

  @override
  String logCmdDmgDealtYou(String name, String delta) {
    return '$name があなたに統率者ダメージ $delta';
  }

  @override
  String logCmdDmgYouDealt(String name, String delta) {
    return 'あなたが $name に統率者ダメージ $delta';
  }

  @override
  String logCmdDmgOther(String from, String to, String delta) {
    return '$from → $to: 統率者ダメージ $delta';
  }

  @override
  String get logTurnOrderUpdated => 'ホストがターン順を更新';

  @override
  String get logProliferate => '増殖: 全プレイヤー';

  @override
  String logAllianceRevealed(String a, String b) {
    return '同盟を公開: $a と $b';
  }

  @override
  String logAllianceBetrayal(String a, String b) {
    return '同盟決裂 — 裏切り: $a と $b';
  }

  @override
  String get logAllianceBroken => '同盟決裂';

  @override
  String logAllianceFormed(String a, String b, String duration) {
    return '秘密同盟成立: $a と $b（$duration）';
  }

  @override
  String logPlayerLeft(String name) {
    return '$name がゲームを退出';
  }

  @override
  String logRolled(String name, String result) {
    return '$name が $result を出した';
  }

  @override
  String logFlipped(String name, String result) {
    return '$name が $result';
  }

  @override
  String logStackAdded(String name, String item) {
    return '$name が「$item」を追加';
  }

  @override
  String logStackAddedResponse(String name, String item) {
    return '$name が「$item」を追加（対応）';
  }

  @override
  String logStackRenamed(String name, String item) {
    return '$name がスタック項目を「$item」に改名';
  }

  @override
  String logStackStatus(String name, String item, String status) {
    return '$name の「$item」が$status';
  }

  @override
  String get logClearedStack => 'スタックをクリア';

  @override
  String get logCounterPoison => '毒';

  @override
  String get logCounterEnergy => 'エネルギー';

  @override
  String get logCounterExperience => '経験';

  @override
  String get logCounterRad => '放射線';

  @override
  String get logCounterBlood => '血';

  @override
  String get logCounterClue => '手がかり';

  @override
  String get logCounterMap => '地図';

  @override
  String get logCounterTreasure => '宝物';

  @override
  String get logCounterDevotion => '信心';

  @override
  String get logCounterCreatures => 'クリーチャー';

  @override
  String get logCounterEnchantments => 'エンチャント';

  @override
  String get logCounterArtifacts => 'アーティファクト';

  @override
  String get logCounterGyCreatures => '墓地のクリーチャー';

  @override
  String get logCounterExile => '追放';

  @override
  String get logStackStatusFizzled => '不発';

  @override
  String get logStackStatusCountered => '打ち消し';

  @override
  String get logStackStatusResolved => '解決';

  @override
  String get logStackStatusReactivated => '再稼働';

  @override
  String get logDurationEndOfTurn => 'ターン終了まで';

  @override
  String get logDurationEndOfRound => 'ラウンド終了まで';

  @override
  String get logDurationUntilBroken => '破棄まで';

  @override
  String get logHeads => '表';

  @override
  String get logTails => '裏';

  @override
  String get gameBarStopTimeout => '停止';

  @override
  String get gameSkipTurn => 'ターンをスキップ';

  @override
  String gameSkipPlayer(String name) {
    return '$nameをスキップ';
  }

  @override
  String get gameTabLookup => 'ルール';

  @override
  String get lookupRulingsError => 'ルーリングを読み込めませんでした。接続を確認してください。';

  @override
  String lookupFirstMatches(int count) {
    return '最初の$count件を表示しています。';
  }

  @override
  String glanceChipLife(String name, int life) {
    return '$name、ライフ$life';
  }

  @override
  String glanceChipOut(String name) {
    return '$name、脱落';
  }

  @override
  String get deckAlbumShuffling => 'カードをシャッフルしています…';

  @override
  String deckAlbumLastUpdated(String when) {
    return '最終更新 $when';
  }

  @override
  String get deckAlbumTitle => 'デッキ';

  @override
  String get deckAlbumOptions => 'デッキのオプション';

  @override
  String get deckAlbumMissing => 'このデッキはライブラリにありません。';

  @override
  String get deckAlbumEmpty => 'カードを追加してデッキを揃えてください。';

  @override
  String get deckAlbumPaste => 'リストを貼り付け';

  @override
  String get deckAlbumExport => 'エクスポート';

  @override
  String get deckAlbumCopied => 'デッキリストをコピーしました。';

  @override
  String get deckAlbumPasteTitle => 'デッキリストを貼り付け';

  @override
  String get deckAlbumPasteHint =>
      '1行に1枚、例: 1 Sol Ring。構築では Sideboard の行からサイドボードになります。';

  @override
  String get deckAlbumPasteAction => 'リストを保存';

  @override
  String get deckAlbumPasteEmpty => 'そのリストにカードが見つかりません。';

  @override
  String deckAlbumPasteSaved(int count) {
    return '$count 枚を保存しました。';
  }

  @override
  String deckAlbumPasteSkipped(int count) {
    return 'リストを保存しました。$count 行をスキップしました。';
  }

  @override
  String get deckAlbumReplaceTitle => 'このリストを置き換えますか？';

  @override
  String get deckAlbumReplaceBody => 'このデッキのカードは貼り付けたリストに置き換わります。';

  @override
  String get deckAlbumReplaceConfirm => '置き換える';

  @override
  String get deckAlbumSideboard => 'サイドボード';

  @override
  String get deckAlbumOther => 'その他';

  @override
  String get deckAlbumCreatures => 'クリーチャー';

  @override
  String get deckAlbumInstants => 'インスタント';

  @override
  String get deckAlbumSorceries => 'ソーサリー';

  @override
  String get deckAlbumArtifacts => 'アーティファクト';

  @override
  String get deckAlbumEnchantments => 'エンチャント';

  @override
  String get deckAlbumPlaneswalkers => 'プレインズウォーカー';

  @override
  String get deckAlbumLands => '土地';

  @override
  String get deckAlbumTabCards => 'カード';

  @override
  String get deckAlbumTabStats => '統計';

  @override
  String get deckStatsManaValue => 'マナ値';

  @override
  String get deckStatsManaCost => 'マナ・コスト';

  @override
  String get deckStatsManaProduction => 'マナ産出';

  @override
  String get deckStatsCardType => 'カード・タイプ';

  @override
  String get deckStatsSubtype => 'サブタイプ';

  @override
  String get deckStatsToken => 'トークン';

  @override
  String get deckStatsEmpty => 'カードを追加すると、このデッキの統計が表示されます。';

  @override
  String get deckStatsNone => 'なし';

  @override
  String get deckStatsAverageManaValue => '平均マナ値';

  @override
  String get deckStatsLands => '土地';

  @override
  String deckAlbumOffColor(String name) {
    return '$name はこの統率者の色に含まれません。';
  }

  @override
  String deckAlbumPlayedIn(int percent) {
    return 'この統率者のデッキの $percent% で採用。';
  }

  @override
  String get deckStatsShowRest => '残りを表示';

  @override
  String get deckStatsShowLess => '折りたたむ';

  @override
  String get deckStatsManaValuePlus => '7+';

  @override
  String get deckAlbumFits => 'おすすめ';

  @override
  String get deckAlbumCuts => 'カット候補';

  @override
  String get deckAlbumRemoveCard => '取り除く';

  @override
  String get deckAlbumMoveToSideboard => 'サイドボードへ';

  @override
  String get deckAlbumMoveToMain => 'デッキへ';

  @override
  String get deckAlbumSideboardEmpty => 'サイドボードのカードはありません。';

  @override
  String get deckAlbumCannotAdd => 'このデッキには、そのカードをもう入れられません。';

  @override
  String deckAlbumPasteTooBig(String format, int count) {
    return '$format のデッキは $count 枚までです。';
  }

  @override
  String deckAlbumSideboardLimit(int count) {
    return 'サイドボードは $count 枚までです。';
  }

  @override
  String get deckAlbumCopyLimit => 'このリストのカードが、このフォーマットの枚数制限を超えています。';

  @override
  String get deckAlbumCardBracket => 'ブラケット';

  @override
  String get albumCountAdd => '1枚追加';

  @override
  String get albumCountRemove => '1枚減らす';

  @override
  String get albumSearchHint => 'カードを検索…';

  @override
  String get albumFilter => 'フィルター';

  @override
  String get albumFilterAll => 'すべて';

  @override
  String get albumSortBy => '並び替え';

  @override
  String get albumSortName => 'A–Z';

  @override
  String get albumSortNameDesc => 'Z–A';

  @override
  String get albumSortCount => '枚数';

  @override
  String get albumSortType => 'タイプ';

  @override
  String get albumNoMatches => '一致するカードはありません。';

  @override
  String get deckAlbumFaceCover => 'カバー';

  @override
  String get deckAlbumChooseCommander => '統率者を選ぶ';

  @override
  String get deckAlbumChooseCover => 'カバーを選ぶ';

  @override
  String get deckAlbumViewTypes => 'タイプ';

  @override
  String get deckAlbumViewGrid => 'グリッド';

  @override
  String get deckAlbumViewAlpha => 'A–Z';

  @override
  String get deckLibraryViewFormats => 'フォーマット';

  @override
  String get deckLibraryViewCovers => 'カバー';

  @override
  String get deckBracketGameChangers => 'ゲームチェンジャー';

  @override
  String get deckBracketMassLandDenial => '大量土地破壊';

  @override
  String get deckBracketExtraTurns => '追加ターン';

  @override
  String get deckBracketCombos => 'コンボ';

  @override
  String get deckBracketEarlyCombos => '早期コンボ';

  @override
  String deckBracketCombo(String cards) {
    return 'コンボ: $cards';
  }

  @override
  String deckBracketEarlyCombo(String cards) {
    return '早期コンボ: $cards';
  }

  @override
  String get deckBracketCombosUnavailable => '2枚コンボを確認できませんでした。';

  @override
  String get deckBracketChoose => 'ブラケットを選んでください。このデッキの下限より下にはできません。';

  @override
  String get deckBracketAnalyze => '分析';

  @override
  String deckBracketAnalyzed(int n) {
    return 'このリストはブラケット $n です。';
  }

  @override
  String get deckBracketAnalyzedRange => 'このリストはブラケット 1–2 です。';

  @override
  String get collectionAlbumSearchHint => 'アルバムを検索…';

  @override
  String get collectionAlbumNoMatches => '一致するアルバムはありません。';

  @override
  String get collectionAlbumFilterRecent => '最近';

  @override
  String get collectionAlbumFilterFavorite => 'お気に入り';

  @override
  String get collectionAlbumFavorite => 'お気に入り';

  @override
  String get collectionAlbumUnfavorite => 'お気に入りを解除';

  @override
  String get collectionAlbumOptions => 'アルバムのオプション';

  @override
  String get collectionAlbumsEmpty => 'アルバムを作り、持っているカードを追加してください。';

  @override
  String get collectionNewAlbum => '新しいアルバム';

  @override
  String get collectionAlbumNameTitle => 'アルバム名';

  @override
  String get collectionAlbumNameHint => '名前';

  @override
  String collectionAlbumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 枚',
      one: '1 枚',
    );
    return '$_temp0';
  }

  @override
  String get collectionAlbumEmpty => 'このアルバムに持っているカードを追加してください。';

  @override
  String get collectionAlbumReplaceBody => 'このアルバムのカードは貼り付けたリストに置き換わります。';

  @override
  String get collectionRenameAlbum => 'アルバム名を変更';

  @override
  String get collectionDeleteAlbum => 'アルバムを削除';

  @override
  String collectionDeleteAlbumBody(String name) {
    return '$name とその中のカードが削除されます。';
  }

  @override
  String get collectionAddCards => 'カードを追加';

  @override
  String get collectionAddSearch => '検索';

  @override
  String get collectionAddSearchBody => 'カードを探してリストに入れます。';

  @override
  String get deckAddSearchBody => 'カードを探してリストに入れます。';

  @override
  String get deckAddPasteBody => 'デッキリストを貼り付けます。';

  @override
  String get collectionAddPasteBody => '持っているカードのリストを貼り付けます。';

  @override
  String get collectionSearchTitle => '検索';

  @override
  String get collectionSearchHint => 'カード名';

  @override
  String get collectionAddCountTitle => '何枚？';

  @override
  String collectionAddSaved(int count, String name) {
    return '$name を $count 枚追加しました';
  }

  @override
  String collectionCartLabel(int count) {
    return 'リスト · $count';
  }

  @override
  String get collectionCartTitle => 'リスト';

  @override
  String get collectionCartCheckoutAlbum => 'アルバムに追加';

  @override
  String get collectionCartCheckoutDeck => 'デッキに追加';

  @override
  String collectionCartSaved(int count) {
    return '$count 枚を追加しました';
  }

  @override
  String collectionCartPartial(int count) {
    return '$count 枚を追加。一部のカードは追加できませんでした。';
  }

  @override
  String get collectionCartDiscardTitle => '追加せずに戻りますか？';

  @override
  String get collectionCartDiscardBody => 'リストの内容は保存されません。';

  @override
  String get collectionCartLeave => '戻る';

  @override
  String get collectionCartAddOne => '1枚追加';

  @override
  String get collectionCartRemoveOne => '1枚減らす';

  @override
  String get collectionTitle => 'コレクション';

  @override
  String get collectionPasteTitle => 'コレクションを貼り付け';

  @override
  String get collectionPasteHint => '1行に1枚、例: 1 Sol Ring。';

  @override
  String get collectionSuggestions => '持っている統率者';

  @override
  String collectionSuggestionCount(String name, int owned, int total) {
    return '$name、$owned/$total';
  }

  @override
  String get oneViewExtraModes => '追加モード';

  @override
  String oneViewUseProfile(String name) {
    return '$name を使う';
  }

  @override
  String get oneViewDeckStyleMissing => '一部のデッキにはスタイルが必要です。デッキで設定するとここで使えます。';

  @override
  String oneViewResetLifeBody(int life) {
    return 'ライフを $life に戻し、毒と統率者ダメージを消しますか？';
  }

  @override
  String get oneViewAttackHint => 'プレイヤーをタップして、選んだダメージを与えます。';

  @override
  String get oneViewDone => '完了';

  @override
  String get oneViewRollAgain => 'もう一度振る';

  @override
  String get oneViewScanProfileHint => '友達のプロフィールQRを枠内に入れてください。';

  @override
  String get oneViewScanXpHint => 'XP受け取りQRを枠内に入れてください。';

  @override
  String get oneViewInvalidProfileQr =>
      'これはプロフィールQRではありません。友達に着席コードを見せてもらってください。';

  @override
  String get oneViewCurrentArt => '現在のアート';

  @override
  String get oneViewCameraUnavailable =>
      'カメラを使えません。端末の設定でカメラを許可してから、スキャナーを開き直してください。';

  @override
  String oneViewPlayerMenu(String name) {
    return '$name のオプション';
  }

  @override
  String get oneViewAttackNeedsPlayer => '攻撃する前に、その席へプレイヤーを追加してください。';

  @override
  String get oneViewQuickGuests => '全員をゲストとして座らせる';

  @override
  String get oneViewAttackPartner => 'パートナー';

  @override
  String get oneViewPastXpEmpty => 'この端末に保存されたOne ViewのXPコードはありません。';
}
