import 'package:rhythmo/app/app_preferences.dart';
import 'package:rhythmo/features/settings/presentation/appearance_settings_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rhythmo/app/app_theme.dart';
import 'package:rhythmo/features/settings/application/cache_controller.dart';
import 'package:rhythmo/features/settings/presentation/settings_group.dart';
import 'package:rhythmo/features/settings/presentation/settings_screen.dart';

import 'cache_controller_test.dart' show FakeAudioCache;

void main() {
  for (final width in [320.0, 1440.0]) {
    testWidgets('settings use aligned groups and readable gutters at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: RhythmoTheme.dark(),
        home: SettingsScreen(
          cache: CacheController(cache: FakeAudioCache(), playing: () => null),
          email: 'a@example.com',
          onLogout: () {},
          onDeleteAccount: (_) async {},
          onFeedback: () {},
          siteUri: (_) => null,
          openLink: (_) async => true,
        ),
      ));
      await tester.pumpAndSettle();

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      // Who you are, then this device, then help, then the ways out.
      expect(top('a@example.com'), lessThan(top('کش موسیقی')));
      expect(top('کش موسیقی'), lessThan(top('دسترسی‌ها')));
      expect(top('دسترسی‌ها'), lessThan(top('ارتباط با مدیر')));
      expect(top('حریم خصوصی'), lessThan(top('حذف حساب کاربری')));
      // «خروج از حساب» is a card of its own, last (#449).
      expect(top('حذف حساب کاربری'), lessThan(top('خروج از حساب')));
      final signOut = find.ancestor(
          of: find.byKey(const ValueKey('sign-out')),
          matching: find.byType(SettingsGroup));
      expect(find.descendant(of: signOut, matching: find.byType(ListTile)),
          findsOne);
      // The account row says how it signs in.
      expect(find.text('ورود با ایمیل'), findsOneWidget);

      expect(find.byType(SettingsGroup), findsNWidgets(5));
      for (final label in ['این دستگاه', 'پشتیبانی', 'امنیت حساب']) {
        expect(find.text(label), findsOneWidget);
      }
      // Flat cards on `surface` (#449).
      final card = tester
          .widget<Card>(find.byKey(const ValueKey('settings-card')).first);
      expect(card.color, RhythmoTheme.dark().colorScheme.surfaceContainerLow);
      // Space, not lines, between rows.
      expect(find.byType(Divider), findsNothing);
      final cards = find.byKey(const ValueKey('settings-card'));
      final bounds = tester.getRect(cards.first);
      expect(bounds.left, greaterThanOrEqualTo(16));
      expect(bounds.width, lessThanOrEqualTo(720));
      expect(bounds.center.dx, width / 2);
      for (final card in cards.evaluate()) {
        final rect = tester.getRect(find.byWidget(card.widget));
        expect(rect.left, bounds.left);
        expect(rect.right, bounds.right);
      }
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('tab management keeps the same centered content cap',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final preferences = AppPreferencesController(
      store: MemoryAppPreferencesStore(),
    );
    addTearDown(preferences.dispose);
    await tester.pumpWidget(MaterialApp(
      home: ManageTabsScreen(preferences: preferences),
    ));
    final list = tester.getRect(find.byType(ReorderableListView));
    expect(list.width, 720);
    expect(list.center.dx, 720);
    expect(tester.takeException(), isNull);
  });
}
