import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ninja_egg/game_logic.dart';
import 'package:ninja_egg/main.dart';
import 'package:ninja_egg/translations.dart';

Future<void> frames(WidgetTester tester, [int ms = 700]) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('logic', () {
    test('egg points match agenda', () {
      expect(EggType.normal.points, 10);
      expect(EggType.golden.points, 50);
      expect(EggType.diamond.points, 100);
      expect(EggType.rotten.points, -10);
      expect(EggType.bomb.isGood, isFalse);
    });

    test('mode configs', () {
      expect(configFor(GameMode.classic).lives, 3);
      expect(configFor(GameMode.timeAttack).seconds, 60);
      expect(configFor(GameMode.challenge).targetScore, 300);
      expect(configFor(GameMode.challenge).seconds, 90);
    });

    test('spawn rolls cover every type', () {
      expect(eggTypeForRoll(0.01, GameMode.classic), EggType.bomb);
      expect(eggTypeForRoll(0.17, GameMode.classic), EggType.rotten);
      expect(eggTypeForRoll(0.24, GameMode.classic), EggType.diamond);
      expect(eggTypeForRoll(0.32, GameMode.classic), EggType.golden);
      expect(eggTypeForRoll(0.9, GameMode.classic), EggType.normal);
    });

    test('difficulty increases and coins convert', () {
      expect(
        spawnInterval(60, GameMode.classic),
        lessThan(spawnInterval(0, GameMode.classic)),
      );
      expect(
        fallSpeed(60, GameMode.classic, 1),
        greaterThan(fallSpeed(0, GameMode.classic, 1)),
      );
      expect(coinsForScore(255), 25);
      expect(coinsForScore(0), 0);
    });
  });

  group('tap-through', () {
    late Directory dir;
    late Box box;
    late SettingsController c;
    setUpAll(() async {
      AudioService.enabled = false;
      dir = await Directory.systemTemp.createTemp('ninja_egg_test');
      Hive.init(dir.path);
      box = await Hive.openBox('ninja_egg');
      c = Get.put(SettingsController(box));
      // Seed v1-style saved data: home must preserve and display it.
      c.coins.value = 150;
      c.best.value = {'classic': 120, 'timeAttack': 80, 'challenge': 300};
      c.unlocked.value = ['violet'];
      c.selectedCharacter.value = 'violet';
      await box.put('coins', 150);
      await box.put('best', Map<String, int>.from(c.best));
      await box.put('unlocked', ['violet']);
      await box.put('selectedCharacter', 'violet');
    });
    tearDownAll(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    test('recordResult preserves coins, best and unlocks', () {
      final r1 = c.recordResult(GameMode.classic, 50);
      expect(r1.newBest, isFalse);
      expect(c.bestFor(GameMode.classic), 120);
      expect(c.coins.value, 155);
      final r2 = c.recordResult(GameMode.timeAttack, 90);
      expect(r2.newBest, isTrue);
      expect(c.bestFor(GameMode.timeAttack), 90);
      expect(c.coins.value, 164);
      expect(box.get('coins'), 164);
      // Restore seed for the widget test.
      c.coins.value = 150;
      c.best.value = {'classic': 120, 'timeAttack': 80, 'challenge': 300};
    });

    testWidgets(
      'home redesign, entries once, character sheet, game pause home',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const NinjaEggApp());
        await frames(tester, 1300);
        await frames(tester, 500);

        // Hero, version marker, stats from saved data.
        expect(find.byKey(const Key('home_hero')), findsOneWidget);
        expect(find.byKey(const Key('home_version')), findsOneWidget);
        expect(find.text('v1.0.0+5'), findsOneWidget);
        // Artwork carries the NINJA EGG title inside the image: no
        // duplicate title text on home.
        expect(find.byKey(const Key('home_artwork')), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('NINJA EGG'), findsNothing);
        // Settings gear lives once, at the appbar right.
        expect(find.byIcon(Icons.settings), findsOneWidget);
        final gear = tester.getCenter(find.byKey(const Key('nav_settings')));
        expect(gear.dx, greaterThan(412 - 60));
        expect(gear.dy, lessThan(80));
        expect(find.text('দ্রুত ধরো, নিনজা হও!'), findsOneWidget);
        expect(find.byKey(const Key('home_coins')), findsOneWidget);
        expect(find.text('150'), findsOneWidget);
        expect(find.byKey(const Key('home_best')), findsOneWidget);
        expect(find.text('300'), findsOneWidget);
        expect(find.text('সর্বোচ্চ স্কোর'), findsOneWidget);

        // Mode cards moved off home into Settings: none on home.
        for (final k in ['mode_classic', 'mode_timeAttack', 'mode_challenge']) {
          expect(find.byKey(Key(k)), findsNothing, reason: k);
        }
        expect(find.text('ক্লাসিক'), findsNothing);
        expect(find.text('টাইম অ্যাটাক'), findsNothing);
        expect(find.text('চ্যালেঞ্জ'), findsNothing);
        // Remaining home entries exactly once.
        for (final k in [
          'selected_ninja_entry',
          'nav_high_scores',
          'nav_how_to_play',
          'nav_settings',
        ]) {
          expect(find.byKey(Key(k)), findsOneWidget, reason: k);
        }
        expect(find.text('তোমার নিনজা'), findsOneWidget);
        expect(find.text('বেগুনি নিনজা'), findsOneWidget);

        // How to play and back.
        await tester.ensureVisible(find.byKey(const Key('nav_how_to_play')));
        await frames(tester, 300);
        await tester.tap(find.text('কীভাবে খেলবে'));
        await frames(tester, 600);
        expect(find.text('সোনার ডিম'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await frames(tester, 600);

        // High scores and back.
        await tester.ensureVisible(find.byKey(const Key('nav_high_scores')));
        await frames(tester, 300);
        await tester.tap(find.text('সেরা স্কোর'));
        await frames(tester, 600);
        expect(find.text('মোট খেলা'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await frames(tester, 600);

        // Settings: English home labels, then back to Bangla.
        await tester.ensureVisible(find.byKey(const Key('nav_settings')));
        await frames(tester, 300);
        await tester.tap(find.byKey(const Key('nav_settings')));
        await frames(tester, 600);
        // Settings holds the 3 mode cards once, with best badges,
        // above the unchanged settings options.
        expect(find.byKey(const Key('settings_game_modes')), findsOneWidget);
        expect(find.text('গেম মোড'), findsOneWidget);
        for (final k in ['mode_classic', 'mode_timeAttack', 'mode_challenge']) {
          expect(find.byKey(Key(k)), findsOneWidget, reason: k);
        }
        expect(find.text('ক্লাসিক'), findsOneWidget);
        expect(find.text('টাইম অ্যাটাক'), findsOneWidget);
        expect(find.text('চ্যালেঞ্জ'), findsOneWidget);
        expect(find.text('সেরা: 120'), findsOneWidget);
        expect(find.text('সেরা: 80'), findsOneWidget);
        expect(find.text('সেরা: 300'), findsOneWidget);
        expect(find.text('শব্দ'), findsOneWidget);
        expect(find.text('পেছনের গান'), findsOneWidget);
        expect(find.text('কম্পন'), findsOneWidget);
        await tester.ensureVisible(find.text('ভার্সন 1.0.0+5'));
        await frames(tester, 300);
        expect(find.text('ভার্সন 1.0.0+5'), findsOneWidget);
        await tester.ensureVisible(find.text('English'));
        await frames(tester, 300);
        await tester.tap(find.text('English'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await frames(tester, 300);
        expect(find.text('Game Modes'), findsOneWidget);
        expect(find.text('Classic'), findsOneWidget);
        expect(find.text('Time Attack'), findsOneWidget);
        expect(find.text('Challenge'), findsOneWidget);
        await tester.ensureVisible(find.text('Sound Effects'));
        await frames(tester, 300);
        expect(find.text('Sound Effects'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await frames(tester, 600);
        expect(find.text('Your Ninja'), findsOneWidget);
        expect(find.text('Best Score'), findsOneWidget);
        expect(find.text('High Scores'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('nav_settings')));
        await frames(tester, 300);
        await tester.tap(find.byKey(const Key('nav_settings')));
        await frames(tester, 600);
        await tester.ensureVisible(find.text('বাংলা'));
        await frames(tester, 300);
        await tester.tap(find.text('বাংলা'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await frames(tester, 300);
        await tester.tap(find.byType(BackButton));
        await frames(tester, 600);
        expect(find.text('তোমার নিনজা'), findsOneWidget);

        // Character sheet: unlock Amber with coins, Crimson stays locked.
        await tester.ensureVisible(
          find.byKey(const Key('selected_ninja_entry')),
        );
        await frames(tester, 300);
        await tester.tap(find.byKey(const Key('selected_ninja_entry')));
        await frames(tester, 700);
        expect(find.text('তোমার নিনজা বেছে নাও'), findsOneWidget);
        await tester.tap(find.byKey(const Key('character_amber')));
        await frames(tester, 500);
        expect(c.selectedCharacter.value, 'amber');
        expect(c.coins.value, 50);
        expect(box.get('coins'), 50);
        expect(box.get('selectedCharacter'), 'amber');
        expect((box.get('unlocked') as List), contains('amber'));
        if (Get.isSnackbarOpen) Get.closeCurrentSnackbar();
        await frames(tester, 400);
        await tester.ensureVisible(find.byKey(const Key('character_crimson')));
        await frames(tester, 300);
        await tester.tap(find.byKey(const Key('character_crimson')));
        await frames(tester, 500);
        expect(c.selectedCharacter.value, 'amber');
        expect(c.coins.value, 50);
        if (Get.isSnackbarOpen) Get.closeCurrentSnackbar();
        await frames(tester, 400);
        await tester.tapAt(const Offset(206, 80));
        await frames(tester, 1400);
        expect(find.text('সোনালি নিনজা'), findsOneWidget);
        expect(find.text('50'), findsOneWidget);

        // Play classic from Settings, pause, resume, pause, restart, home.
        await tester.tap(find.byKey(const Key('nav_settings')));
        await frames(tester, 600);
        await tester.ensureVisible(find.byKey(const Key('mode_classic')));
        await frames(tester, 300);
        await tester.tap(find.byKey(const Key('mode_classic')));
        await tester.pump();
        await frames(tester, 400);
        expect(find.byKey(const Key('pause_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('pause_button')));
        await frames(tester, 200);
        expect(find.byKey(const Key('resume_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('resume_button')));
        await frames(tester, 200);
        await tester.tap(find.byKey(const Key('pause_button')));
        await frames(tester, 200);
        await tester.tap(find.byKey(const Key('restart_button')));
        await frames(tester, 200);
        await tester.tap(find.byKey(const Key('pause_button')));
        await frames(tester, 200);
        await tester.tap(find.byKey(const Key('home_button')));
        await frames(tester, 700);
        expect(find.byKey(const Key('home_hero')), findsOneWidget);

        // Narrow + short size: no overflow.
        tester.view.physicalSize = const Size(320, 568);
        await frames(tester, 400);
        expect(find.byKey(const Key('home_hero')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('nav_settings')));
        await frames(tester, 300);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('game over real flow: play again, restart, home buttons', (
      tester,
    ) async {
      // Huge saved best: this run cannot be a new best, badge must be absent.
      c.best.value = {'classic': 999999, 'timeAttack': 80, 'challenge': 300};
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const NinjaEggApp());
      await frames(tester, 1800);
      await tester.tap(find.byKey(const Key('nav_settings')));
      await frames(tester, 600);
      await tester.ensureVisible(find.byKey(const Key('mode_classic')));
      await frames(tester, 300);
      await tester.tap(find.byKey(const Key('mode_classic')));
      await tester.pump();
      await frames(tester, 300);
      expect(find.byKey(const Key('pause_button')), findsOneWidget);

      Future<void> finishClassic() async {
        // Park the basket in the corner so good eggs are missed and
        // the 3 lives run out, reaching the real game-over overlay.
        await tester.tapAt(const Offset(24, 320));
        await tester.pump();
        for (var i = 0; i < 80; i++) {
          await frames(tester, 500);
          if (find.byKey(const Key('game_over_card')).evaluate().isNotEmpty) {
            return;
          }
        }
        fail('game over overlay did not appear');
      }

      await finishClassic();
      expect(find.text('খেলা শেষ'), findsOneWidget);
      final scoreText = tester
          .widget<Text>(find.byKey(const Key('game_over_score')))
          .data!;
      final score = int.parse(scoreText);
      expect(find.text('স্কোর'), findsOneWidget);
      expect(find.text('কয়েন পেয়েছ: ${score ~/ 10}'), findsOneWidget);
      expect(find.byKey(const Key('coins_earned_pill')), findsOneWidget);
      expect(find.byKey(const Key('new_best_badge')), findsNothing);
      expect(find.text('নতুন সেরা স্কোর!'), findsNothing);
      expect(find.text('ক্লাসিক • সেরা: 999999'), findsOneWidget);
      for (final k in ['play_again_button', 'restart_button', 'home_button']) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      expect(find.text('আবার খেলুন'), findsOneWidget);
      expect(find.text('নতুন করে'), findsOneWidget);
      expect(find.text('হোম'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // আবার খেলুন: same mode starts again, overlay gone.
      await tester.tap(find.byKey(const Key('play_again_button')));
      await frames(tester, 300);
      expect(find.byKey(const Key('game_over_card')), findsNothing);
      expect(find.byKey(const Key('pause_button')), findsOneWidget);

      // নতুন করে: also resets the same mode (existing behaviour preserved).
      await finishClassic();
      await tester.tap(find.byKey(const Key('restart_button')));
      await frames(tester, 300);
      expect(find.byKey(const Key('game_over_card')), findsNothing);
      expect(find.byKey(const Key('pause_button')), findsOneWidget);

      // হোম: back to the v2 home with the v3 marker.
      await finishClassic();
      await tester.tap(find.byKey(const Key('home_button')));
      await frames(tester, 700);
      expect(find.byKey(const Key('home_hero')), findsOneWidget);
      expect(find.text('v1.0.0+5'), findsOneWidget);
      c.best.value = {'classic': 120, 'timeAttack': 80, 'challenge': 300};
    });

    testWidgets('time attack and challenge start from settings', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const NinjaEggApp());
      await frames(tester, 1800);
      expect(find.byKey(const Key('mode_timeAttack')), findsNothing);
      expect(find.byKey(const Key('mode_challenge')), findsNothing);

      Future<void> startFromSettings(String key, String chip) async {
        await tester.tap(find.byKey(const Key('nav_settings')));
        await frames(tester, 600);
        await tester.ensureVisible(find.byKey(Key(key)));
        await frames(tester, 300);
        await tester.tap(find.byKey(Key(key)));
        await tester.pump();
        await frames(tester, 400);
        expect(find.byKey(const Key('pause_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('pause_button')));
        await frames(tester, 300);
        expect(find.text(chip), findsOneWidget);
        await tester.tap(find.byKey(const Key('home_button')));
        await frames(tester, 700);
        expect(find.byKey(const Key('home_hero')), findsOneWidget);
      }

      await startFromSettings('mode_timeAttack', 'টাইম অ্যাটাক • সেরা: 80');
      await startFromSettings('mode_challenge', 'চ্যালেঞ্জ • সেরা: 300');
      expect(tester.takeException(), isNull);
    });

    testWidgets('overlay badge, win variant, english, small screen', (
      tester,
    ) async {
      var primary = 0, restart = 0, home = 0;
      Widget overlay({required bool won, required bool newBest}) =>
          GetMaterialApp(
            translations: AppTranslations(),
            locale: const Locale('bn'),
            fallbackLocale: const Locale('en'),
            home: Scaffold(
              body: Stack(
                children: [
                  GameOverlay(
                    pause: false,
                    won: won,
                    score: 1260,
                    coinsEarned: 126,
                    newBest: newBest,
                    mode: GameMode.classic,
                    best: 1260,
                    characterColor: kPrimary,
                    onPrimary: () => primary++,
                    onRestart: () => restart++,
                    onHome: () => home++,
                  ),
                ],
              ),
            ),
          );
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // New best: badge + celebration values, Bangla labels, small screen.
      await tester.pumpWidget(overlay(won: false, newBest: true));
      await frames(tester, 600);
      expect(find.text('খেলা শেষ'), findsOneWidget);
      expect(find.text('1260'), findsOneWidget);
      expect(find.text('কয়েন পেয়েছ: 126'), findsOneWidget);
      expect(find.byKey(const Key('new_best_badge')), findsOneWidget);
      expect(find.text('নতুন সেরা স্কোর!'), findsOneWidget);
      expect(find.text('ক্লাসিক • সেরা: 1260'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('play_again_button')));
      await frames(tester, 300);
      await tester.tap(find.byKey(const Key('play_again_button')));
      await tester.ensureVisible(find.byKey(const Key('restart_button')));
      await frames(tester, 300);
      await tester.tap(find.byKey(const Key('restart_button')));
      await tester.ensureVisible(find.byKey(const Key('home_button')));
      await frames(tester, 300);
      await tester.tap(find.byKey(const Key('home_button')));
      await frames(tester, 300);
      expect(primary, 1);
      expect(restart, 1);
      expect(home, 1);
      expect(tester.takeException(), isNull);

      // Win variant without new best: no badge.
      await tester.pumpWidget(overlay(won: true, newBest: false));
      await frames(tester, 600);
      expect(find.text('তুমি জিতেছ!'), findsOneWidget);
      expect(find.byKey(const Key('new_best_badge')), findsNothing);
      expect(tester.takeException(), isNull);

      // English labels.
      c.setLang('en');
      await frames(tester, 400);
      expect(find.text('You Win!'), findsOneWidget);
      expect(find.text('Score'), findsOneWidget);
      expect(find.text('Coins earned: 126'), findsOneWidget);
      expect(find.text('Classic • Best: 1260'), findsOneWidget);
      expect(find.text('Play Again'), findsOneWidget);
      expect(find.text('Restart'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      c.setLang('bn');
      await frames(tester, 400);
      expect(tester.takeException(), isNull);
    });
  });
}
