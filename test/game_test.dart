import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ninja_egg/game_logic.dart';
import 'package:ninja_egg/main.dart';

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
      expect(spawnInterval(60, GameMode.classic),
          lessThan(spawnInterval(0, GameMode.classic)));
      expect(fallSpeed(60, GameMode.classic, 1),
          greaterThan(fallSpeed(0, GameMode.classic, 1)));
      expect(coinsForScore(255), 25);
      expect(coinsForScore(0), 0);
    });
  });

  group('tap-through', () {
    late Directory dir;
    setUpAll(() async {
      AudioService.enabled = false;
      dir = await Directory.systemTemp.createTemp('ninja_egg_test');
      Hive.init(dir.path);
      final box = await Hive.openBox('ninja_egg');
      Get.put(SettingsController(box));
    });
    tearDownAll(() async {
      // Hive.close() can hang in the test harness; temp dir is disposable.
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });

    testWidgets('splash home screens and game pause resume home',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const NinjaEggApp());
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pumpAndSettle();
      expect(find.text('NINJA EGG'), findsOneWidget);
      expect(find.byKey(const Key('mode_classic')), findsOneWidget);
      expect(find.byKey(const Key('mode_timeAttack')), findsOneWidget);
      expect(find.byKey(const Key('mode_challenge')), findsOneWidget);

      // How to play and back
      await tester.ensureVisible(find.text('কীভাবে খেলবে'));
      await tester.tap(find.text('কীভাবে খেলবে'));
      await tester.pumpAndSettle();
      expect(find.text('সোনার ডিম'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // High scores and back
      await tester.ensureVisible(find.text('সেরা স্কোর'));
      await tester.tap(find.text('সেরা স্কোর'));
      await tester.pumpAndSettle();
      expect(find.text('মোট খেলা'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Settings: language to English and back to Bangla
      await tester.ensureVisible(find.text('সেটিংস'));
      await tester.tap(find.text('সেটিংস'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English'));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump();
      expect(find.text('Sound Effects'), findsOneWidget);
      await tester.tap(find.text('বাংলা'));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // Locked character without coins shows message, no crash
      await tester.ensureVisible(find.byKey(const Key('character_crimson')));
      await tester.tap(find.byKey(const Key('character_crimson')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(Get.find<SettingsController>().selectedCharacter.value,
          'violet');
      if (Get.isSnackbarOpen) Get.closeCurrentSnackbar();
      await tester.pumpAndSettle();

      // Play classic, pause, resume, pause, restart, pause, home
      await tester.ensureVisible(find.byKey(const Key('mode_classic')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mode_classic')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byKey(const Key('pause_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('pause_button')));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(const Key('resume_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('resume_button')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(const Key('pause_button')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(const Key('restart_button')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(const Key('pause_button')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(const Key('home_button')));
      await tester.pumpAndSettle();
      expect(find.text('NINJA EGG'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
