import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:onset/l10n/l10n.dart';
import 'package:onset/models/onset_release.dart';
import 'package:onset/models/user.dart';
import 'package:onset/screens/onboarding/onboarding_flow.dart';
import 'package:onset/screens/settings/account/account_settings.dart';
import 'package:onset/screens/settings/chat_settings.dart';
import 'package:onset/screens/settings/general_settings.dart';
import 'package:onset/screens/settings/notifications_settings.dart';
import 'package:onset/screens/settings/other_settings.dart';
import 'package:onset/screens/settings/settings.dart';
import 'package:onset/screens/settings/stores/auth_store.dart';
import 'package:onset/screens/settings/stores/settings_store.dart';
import 'package:onset/screens/settings/video_settings.dart';
import 'package:onset/screens/settings/widgets/settings_page.dart';
import 'package:onset/services/onset_updater.dart';
import 'package:onset/theme.dart';
import 'package:onset/widgets/launch/launch_intro.dart';
import 'package:provider/provider.dart';

import '../test/screens/settings/settings_harness.dart';

class _MockUpdater extends Mock implements OnsetUpdater {}

const _ja = Locale('ja');

const _dummyRelease = OnsetRelease(
  build: 72,
  tag: 'build-72',
  notes: '- Japanese localization.',
  apkAssetId: 1,
  shaAssetId: 2,
  apkSize: 38 * 1024 * 1024,
);

var _fontsLoaded = false;

Future<void> _loadJapaneseAndIconFonts() async {
  if (_fontsLoaded) return;

  final jpPaths = [
    Platform.environment['JA_FONT_REGULAR'] ?? '/tmp/ja_fonts/NotoSansJP-Regular.otf',
    Platform.environment['JA_FONT_BOLD'] ?? '/tmp/ja_fonts/NotoSansJP-Bold.otf',
  ];

  // Register Japanese font as both Inter (OnsetTokens.bodyFamily) and Roboto
  // so every Latin + Japanese glyph renders crisply without missing boxes.
  final jpBytes = <Uint8List>[];
  for (final path in jpPaths) {
    final file = File(path);
    if (file.existsSync()) {
      jpBytes.add(file.readAsBytesSync());
    }
  }
  if (jpBytes.isEmpty) {
    const fallbacks = [
      '/usr/share/fonts/opentype/ipafont-gothic/ipagp.ttf',
      '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
    ];
    for (final path in fallbacks) {
      final file = File(path);
      if (file.existsSync()) {
        jpBytes.add(file.readAsBytesSync());
        break;
      }
    }
  }

  for (final family in [OnsetTokens.bodyFamily, 'Roboto']) {
    final loader = FontLoader(family);
    for (final bytes in jpBytes) {
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  final iconPath = Platform.environment['MATERIAL_ICONS_FONT'];
  if (iconPath != null && File(iconPath).existsSync()) {
    final iconBytes = File(iconPath).readAsBytesSync();
    final iconLoader = FontLoader('MaterialIcons');
    iconLoader.addFont(Future.value(ByteData.sublistView(iconBytes)));
    await iconLoader.load();
  }

  _fontsLoaded = true;
}

void main() {
  late SettingsStore settings;
  late _MockUpdater updater;

  setUpAll(() => registerFallbackValue(_dummyRelease));

  setUp(() {
    mockSettingsPlatform();
    settings = SettingsStore.fromJson({
      'appLanguage': 'ja',
      'languagePromptVersion': 1,
      'backgroundAudio': true,
      'showCelebrations': true,
      'mutedWords': ['ネタバレ'],
    });
    updater = _MockUpdater();
    when(() => updater.enabled).thenReturn(true);
    when(() => updater.currentBuild()).thenAnswer((_) async => 68);
    when(() => updater.canInstall()).thenAnswer((_) async => true);
    when(() => updater.postpone(any())).thenAnswer((_) async {});
  });

  FakeAuthStore loggedIn() {
    final auth = FakeAuthStore(loggedIn: true);
    auth.blocked.add(const UserBlockedTwitch('9', 'spam', 'Spam'));
    return auth;
  }

  Future<void> pumpJa(
    WidgetTester tester,
    Widget child, {
    required AuthStore auth,
    Size logicalSize = const Size(390, 844),
  }) async {
    await tester.runAsync(_loadJapaneseAndIconFonts);
    await tester.runAsync(() => initializeDateFormatting('ja'));
    L10n.use(_ja);
    Intl.defaultLocale = 'ja';

    tester.view
      ..physicalSize = logicalSize * 2
      ..devicePixelRatio = 2.0
      ..padding = const FakeViewPadding(top: 48, bottom: 32);
    addTearDown(tester.view.reset);

    final themes = OnsetThemes(colorSchemeSeed: OnsetTokens.accent);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthStore>.value(value: auth),
          Provider<SettingsStore>.value(value: settings),
          Provider<OnsetUpdater?>.value(value: updater),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: _ja,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: themes.light,
          darkTheme: themes.dark,
          themeMode: ThemeMode.dark,
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget pushed(Widget body) => Builder(
    builder: (context) => SettingsScaffold(
      title: context.l10n.settingsTitle,
      body: body,
    ),
  );

  testWidgets('01 onboarding language selection (ja)', (tester) async {
    await tester.runAsync(_loadJapaneseAndIconFonts);
    await tester.runAsync(() => initializeDateFormatting('ja'));
    L10n.use(_ja);
    Intl.defaultLocale = 'ja';

    tester.view
      ..physicalSize = const Size(390 * 2, 844 * 2)
      ..devicePixelRatio = 2.0
      ..padding = const FakeViewPadding(top: 48, bottom: 32);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('ja', 'JP')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final onboardingSettings = SettingsStore.fromJson({});
    final themes = OnsetThemes(colorSchemeSeed: OnsetTokens.accent);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthStore>.value(value: FakeAuthStore()),
          Provider<SettingsStore>.value(value: onboardingSettings),
        ],
        child: Observer(
          builder: (_) => MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: onboardingSettings.appLanguage.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            localeListResolutionCallback: (device, _) =>
                resolveAppLocale(AppLanguage.system, device ?? const []),
            theme: themes.light,
            darkTheme: themes.dark,
            themeMode: ThemeMode.dark,
            navigatorObservers: [LaunchIntro.navigatorObserver],
            builder: (context, child) => LaunchIntro(child: child!),
            home: OnboardingFlow(
              loadLiveStreams: () async => const [],
              loginPanelBuilder: (_, _, _) => const SizedBox(),
              homeBuilder: (_) => const Scaffold(body: Text('home')),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/01_onboarding_language.png'),
    );
  });

  testWidgets('02 settings top (ja)', (tester) async {
    await pumpJa(tester, Settings(settingsStore: settings), auth: loggedIn());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/02_settings_top.png'),
    );
  });

  testWidgets('03 settings general (ja)', (tester) async {
    await pumpJa(
      tester,
      pushed(GeneralSettings(settingsStore: settings)),
      auth: loggedIn(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/03_settings_general.png'),
    );
  });

  testWidgets('04 settings video (ja)', (tester) async {
    await pumpJa(
      tester,
      pushed(
        VideoSettings(
          settingsStore: settings,
          isAndroid: true,
          isIOS: false,
        ),
      ),
      auth: loggedIn(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/04_settings_video.png'),
    );
  });

  testWidgets('05 settings chat (ja)', (tester) async {
    await pumpJa(
      tester,
      pushed(ChatSettings(settingsStore: settings)),
      auth: loggedIn(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/05_settings_chat.png'),
    );
  });

  testWidgets('06 settings notifications (ja)', (tester) async {
    final auth = loggedIn();
    await pumpJa(
      tester,
      pushed(NotificationsSettings(settingsStore: settings, authStore: auth)),
      auth: auth,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/06_settings_notifications.png'),
    );
  });

  testWidgets('07 settings account (ja)', (tester) async {
    final auth = loggedIn();
    await pumpJa(
      tester,
      pushed(AccountSettings(authStore: auth)),
      auth: auth,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/07_settings_account.png'),
    );
  });

  testWidgets('08 settings other (ja)', (tester) async {
    await pumpJa(
      tester,
      pushed(OtherSettings(settingsStore: settings)),
      auth: loggedIn(),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/08_settings_other.png'),
    );
  });
}
