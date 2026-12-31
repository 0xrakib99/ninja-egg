import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'game_logic.dart';
import 'translations.dart';

const kPrimary = Color(0xFF6C3CE9);
const kSecondary = Color(0xFFFFB703);
const kBg = Color(0xFF17152B);
const kAccent = Color(0xFF00D4FF);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  final box = await Hive.openBox('ninja_egg');
  Get.put(SettingsController(box));
  runApp(const NinjaEggApp());
}

class SettingsController extends GetxController {
  final Box box;
  SettingsController(this.box);

  final coins = 0.obs;
  final totalGames = 0.obs;
  final sound = true.obs;
  final music = true.obs;
  final vibration = true.obs;
  final lang = 'bn'.obs;
  final selectedCharacter = 'violet'.obs;
  final unlocked = <String>['violet'].obs;
  final best = <String, int>{}.obs;

  @override
  void onInit() {
    super.onInit();
    coins.value = box.get('coins', defaultValue: 0) as int;
    totalGames.value = box.get('totalGames', defaultValue: 0) as int;
    sound.value = box.get('sound', defaultValue: true) as bool;
    music.value = box.get('music', defaultValue: true) as bool;
    vibration.value = box.get('vibration', defaultValue: true) as bool;
    lang.value = box.get('lang', defaultValue: 'bn') as String;
    selectedCharacter.value =
        box.get('selectedCharacter', defaultValue: 'violet') as String;
    unlocked.value = List<String>.from(
      box.get('unlocked', defaultValue: ['violet']) as List,
    );
    best.value = Map<String, int>.from(
      (box.get('best', defaultValue: {}) as Map).map(
        (k, v) => MapEntry(k.toString(), v as int),
      ),
    );
  }

  NinjaCharacter get character => characters.firstWhere(
    (c) => c.id == selectedCharacter.value,
    orElse: () => characters.first,
  );

  int bestFor(GameMode mode) => best[mode.name] ?? 0;

  void setLang(String code) {
    lang.value = code;
    box.put('lang', code);
    Get.updateLocale(Locale(code));
  }

  void setSound(bool v) {
    sound.value = v;
    box.put('sound', v);
  }

  void setMusic(bool v) {
    music.value = v;
    box.put('music', v);
    if (v) {
      AudioService.startMusic();
    } else {
      AudioService.stopMusic();
    }
  }

  void setVibration(bool v) {
    vibration.value = v;
    box.put('vibration', v);
  }

  bool selectOrUnlock(NinjaCharacter c) {
    if (unlocked.contains(c.id)) {
      selectedCharacter.value = c.id;
      box.put('selectedCharacter', c.id);
      return true;
    }
    if (coins.value < c.cost) return false;
    coins.value -= c.cost;
    unlocked.add(c.id);
    selectedCharacter.value = c.id;
    box.put('coins', coins.value);
    box.put('unlocked', unlocked.toList());
    box.put('selectedCharacter', c.id);
    return true;
  }

  ({int coins, bool newBest}) recordResult(GameMode mode, int score) {
    final earned = coinsForScore(score);
    coins.value += earned;
    totalGames.value += 1;
    final isBest = score > bestFor(mode);
    if (isBest) best[mode.name] = score;
    box.put('coins', coins.value);
    box.put('totalGames', totalGames.value);
    box.put('best', Map<String, int>.from(best));
    return (coins: earned, newBest: isBest);
  }

  void resetProgress() {
    coins.value = 0;
    totalGames.value = 0;
    best.clear();
    unlocked.value = ['violet'];
    selectedCharacter.value = 'violet';
    box.put('coins', 0);
    box.put('totalGames', 0);
    box.put('best', <String, int>{});
    box.put('unlocked', ['violet']);
    box.put('selectedCharacter', 'violet');
  }
}

class AudioService {
  static bool enabled = true;
  static final AudioPlayer _sfx = AudioPlayer();
  static final AudioPlayer _music = AudioPlayer();

  static SettingsController? get _c => Get.isRegistered<SettingsController>()
      ? Get.find<SettingsController>()
      : null;

  static Future<void> play(String name) async {
    if (!enabled || !(_c?.sound.value ?? true)) return;
    try {
      await _sfx.stop();
      await _sfx.play(AssetSource('audio/$name.wav'));
    } catch (_) {}
  }

  static Future<void> startMusic() async {
    if (!enabled || !(_c?.music.value ?? true)) return;
    try {
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.play(AssetSource('audio/music.wav'), volume: 0.35);
    } catch (_) {}
  }

  static Future<void> stopMusic() async {
    try {
      await _music.stop();
    } catch (_) {}
  }
}

class NinjaEggApp extends StatelessWidget {
  const NinjaEggApp({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<SettingsController>();
    return GetMaterialApp(
      title: 'Ninja Egg',
      debugShowCheckedModeBanner: false,
      translations: AppTranslations(),
      locale: Locale(c.lang.value),
      fallbackLocale: const Locale('en'),
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
        colorScheme: const ColorScheme.dark(
          primary: kPrimary,
          secondary: kSecondary,
          surface: Color(0xFF241F45),
        ),
        fontFamily: 'Roboto',
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 1100), () {
      if (mounted) Get.off(() => const HomeScreen());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: BgPainter())),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const EggIcon(type: EggType.golden, size: 110),
                const SizedBox(height: 16),
                const Text(
                  'NINJA EGG',
                  style: TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  'tagline'.tr,
                  style: const TextStyle(color: kSecondary, fontSize: 17),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    AudioService.startMusic();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<SettingsController>();
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: BgPainter())),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(c),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: _statCard(c, coins: true)),
                      const SizedBox(width: 12),
                      Expanded(child: _statCard(c, coins: false)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _selectedNinjaCard(c),
                  const SizedBox(height: 18),
                  _modeCard(GameMode.classic, Icons.favorite, kPrimary),
                  _modeCard(GameMode.timeAttack, Icons.timer, kAccent),
                  _modeCard(GameMode.challenge, Icons.emoji_events, kSecondary),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _navButton(
                        const Key('nav_high_scores'),
                        Icons.leaderboard,
                        'high_scores'.tr,
                        () => Get.to(() => const HighScoreScreen()),
                      ),
                      const SizedBox(width: 10),
                      _navButton(
                        const Key('nav_how_to_play'),
                        Icons.help_outline,
                        'how_to_play'.tr,
                        () => Get.to(() => const HowToPlayScreen()),
                      ),
                      const SizedBox(width: 10),
                      _navButton(
                        const Key('nav_settings'),
                        Icons.settings,
                        'settings'.tr,
                        () => Get.to(() => const SettingsScreen()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(SettingsController c) {
    return Container(
      key: const Key('home_hero'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kPrimary, Color(0xFF3B2380), Color(0xFF241F45)],
        ),
        border: Border.all(
          color: kSecondary.withValues(alpha: .55),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: kPrimary.withValues(alpha: .45),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            final bob = math.sin(t * math.pi * 2) * 7;
            final sway = math.sin(t * math.pi * 2 + 1.2) * 10;
            return SizedBox(
              height: 238,
              child: Stack(
                children: [
                  Positioned(
                    left: 14,
                    top: 22 + bob,
                    child: const EggIcon(type: EggType.diamond, size: 44),
                  ),
                  Positioned(
                    right: 16,
                    top: 16 - bob,
                    child: const EggIcon(type: EggType.normal, size: 40),
                  ),
                  Positioned(
                    right: 54,
                    top: 74 + bob * .7,
                    child: const EggIcon(type: EggType.rotten, size: 30),
                  ),
                  Positioned(
                    left: 52,
                    top: 86 - bob * .7,
                    child: const EggIcon(type: EggType.golden, size: 34),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .28),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'v1.0.0+3',
                          key: Key('home_version'),
                          style: TextStyle(
                            color: kSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 26),
                        Transform.translate(
                          offset: Offset(sway * .35, bob),
                          child: const EggIcon(type: EggType.golden, size: 74),
                        ),
                        Transform.translate(
                          offset: Offset(sway, 0),
                          child: Obx(
                            () => CustomPaint(
                              size: const Size(118, 86),
                              painter: BasketPainter(
                                Color(c.character.colorValue),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'NINJA EGG',
                              style: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2.5,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Text(
                            'tagline'.tr,
                            style: const TextStyle(
                              color: kSecondary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _statCard(SettingsController c, {required bool coins}) {
    return Container(
      key: Key(coins ? 'home_coins' : 'home_best'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF241F45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (coins ? kSecondary : kAccent).withValues(alpha: .5),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: coins ? kSecondary : kAccent,
            child: Icon(
              coins ? Icons.monetization_on : Icons.emoji_events,
              color: const Color(0xFF17152B),
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  coins ? 'coins'.tr : 'best_score'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Obx(
                  () => Text(
                    coins
                        ? '${c.coins.value}'
                        : '${c.best.values.fold<int>(0, (a, b) => b > a ? b : a)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectedNinjaCard(SettingsController c) {
    return Material(
      color: const Color(0xFF241F45),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: const Key('selected_ninja_entry'),
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          AudioService.play('click');
          _showCharacterSheet(c);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Obx(
                () => CustomPaint(
                  size: const Size(64, 52),
                  painter: BasketPainter(Color(c.character.colorValue)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'your_ninja'.tr,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    Obx(
                      () => Text(
                        c.lang.value == 'bn'
                            ? c.character.nameBn
                            : c.character.nameEn,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      'tap_to_change'.tr,
                      style: const TextStyle(color: kAccent, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.swap_horiz, color: kSecondary, size: 28),
            ],
          ),
        ),
      ),
    );
  }

  void _showCharacterSheet(SettingsController c) {
    Get.bottomSheet(
      Container(
        decoration: const BoxDecoration(
          color: Color(0xFF241F45),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.white38,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'choose_ninja'.tr,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            Obx(() {
              // Read observables synchronously so Obx tracks them.
              final selected = c.selectedCharacter.value;
              final unlockedIds = c.unlocked.toList();
              final lang = c.lang.value;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final ch in characters) ...[
                      _characterCard(
                        c,
                        ch,
                        isSelected: selected == ch.id,
                        isUnlocked: unlockedIds.contains(ch.id),
                        lang: lang,
                      ),
                      const SizedBox(width: 10),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _modeCard(GameMode mode, IconData icon, Color color) {
    final c = Get.find<SettingsController>();
    final title = switch (mode) {
      GameMode.classic => 'classic'.tr,
      GameMode.timeAttack => 'time_attack'.tr,
      GameMode.challenge => 'challenge'.tr,
    };
    final desc = switch (mode) {
      GameMode.classic => 'classic_desc'.tr,
      GameMode.timeAttack => 'time_desc'.tr,
      GameMode.challenge => 'challenge_desc'.tr,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              colors: [color.withValues(alpha: .34), const Color(0xFF241F45)],
            ),
            border: Border.all(color: color.withValues(alpha: .65), width: 1.3),
          ),
          child: InkWell(
            key: Key('mode_${mode.name}'),
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              AudioService.play('click');
              Get.to(() => GameScreen(mode: mode));
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 27,
                    backgroundColor: color,
                    child: Icon(
                      icon,
                      color: mode == GameMode.challenge
                          ? const Color(0xFF17152B)
                          : Colors.white,
                      size: 29,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          desc,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 6),
                        Obx(
                          () => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .3),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${'best'.tr}: ${c.bestFor(mode)}',
                              style: const TextStyle(
                                color: kSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                      color: kSecondary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow,
                      color: Color(0xFF17152B),
                      size: 30,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _characterCard(
    SettingsController c,
    NinjaCharacter ch, {
    required bool isSelected,
    required bool isUnlocked,
    required String lang,
  }) {
    return Material(
      color: const Color(0xFF17152B),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('character_${ch.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          AudioService.play('click');
          final wasLocked = !c.unlocked.contains(ch.id);
          if (c.selectOrUnlock(ch)) {
            if (wasLocked) {
              Get.snackbar(
                'Ninja Egg',
                'unlocked'.tr,
                snackPosition: SnackPosition.BOTTOM,
              );
            }
          } else {
            Get.snackbar(
              'Ninja Egg',
              'not_enough_coins'.tr,
              snackPosition: SnackPosition.BOTTOM,
            );
          }
        },
        child: Container(
          width: 104,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? kSecondary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              CustomPaint(
                size: const Size(52, 44),
                painter: BasketPainter(Color(ch.colorValue)),
              ),
              const SizedBox(height: 4),
              Text(
                lang == 'bn' ? ch.nameBn : ch.nameEn,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                isSelected
                    ? 'selected'.tr
                    : isUnlocked
                    ? 'play'.tr
                    : '${ch.cost} ${'coins'.tr}',
                style: TextStyle(
                  fontSize: 11,
                  color: isSelected ? kSecondary : Colors.white60,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navButton(Key key, IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: OutlinedButton.icon(
        key: key,
        onPressed: () {
          AudioService.play('click');
          onTap();
        },
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: const Color(0xFF241F45),
          side: const BorderSide(color: kPrimary),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}

class _Falling {
  double x, y, speed, angle;
  final EggType type;
  _Falling(this.x, this.y, this.speed, this.type, this.angle);
}

class _Popup {
  double x, y, age = 0;
  final String text;
  final Color color;
  _Popup(this.x, this.y, this.text, this.color);
}

class GameScreen extends StatefulWidget {
  final GameMode mode;
  const GameScreen({super.key, required this.mode});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  final _rand = math.Random();
  late final Ticker _ticker;
  Duration? _last;
  final _items = <_Falling>[];
  final _popups = <_Popup>[];
  double _w = 360, _h = 640;
  double _basketX = 180;
  double _elapsed = 0, _spawnIn = 0.3;
  int _score = 0, _lives = 3;
  bool _paused = false, _over = false, _won = false;
  int _coinsEarned = 0;
  bool _newBest = false;

  ModeConfig get _cfg => configFor(widget.mode);
  double get _timeLeft =>
      _cfg.seconds == null ? 0 : math.max(0, _cfg.seconds! - _elapsed);

  @override
  void initState() {
    super.initState();
    _lives = _cfg.lives;
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _items.clear();
      _popups.clear();
      _score = 0;
      _lives = _cfg.lives;
      _elapsed = 0;
      _spawnIn = 0.3;
      _paused = false;
      _over = false;
      _won = false;
      _coinsEarned = 0;
      _newBest = false;
      _last = null;
    });
  }

  void _tick(Duration now) {
    if (_paused || _over) {
      _last = now;
      return;
    }
    final last = _last;
    _last = now;
    if (last == null) return;
    var dt = (now - last).inMicroseconds / 1e6;
    if (dt <= 0) return;
    if (dt > 0.05) dt = 0.05;
    setState(() {
      _elapsed += dt;
      _spawnIn -= dt;
      if (_spawnIn <= 0) {
        _spawnIn = spawnInterval(_elapsed, widget.mode);
        _items.add(
          _Falling(
            30 + _rand.nextDouble() * math.max(1, _w - 60),
            -50,
            fallSpeed(_elapsed, widget.mode, 0.85 + _rand.nextDouble() * 0.4),
            eggTypeForRoll(_rand.nextDouble(), widget.mode),
            (_rand.nextDouble() - 0.5) * 0.6,
          ),
        );
      }
      final basketTop = _h - 118;
      final caught = <_Falling>[];
      final missed = <_Falling>[];
      for (final it in _items) {
        it.y += it.speed * dt;
        it.angle += dt * 0.6;
        if (it.y + 44 >= basketTop + 16 &&
            it.y < basketTop + 62 &&
            (it.x - _basketX).abs() < 62) {
          caught.add(it);
        } else if (it.y > _h + 10) {
          missed.add(it);
        }
      }
      for (final it in caught) {
        _items.remove(it);
        _onCatch(it);
      }
      for (final it in missed) {
        _items.remove(it);
        if (it.type.isGood && widget.mode != GameMode.timeAttack) {
          _loseLife(it.x, _h - 160);
        }
      }
      for (final p in _popups) {
        p.age += dt;
        p.y -= 46 * dt;
      }
      _popups.removeWhere((p) => p.age > 0.9);
      if (!_over) {
        if (_cfg.targetScore != null && _score >= _cfg.targetScore!) {
          _finish(won: true);
        } else if (_cfg.seconds != null && _timeLeft <= 0) {
          _finish(won: false);
        } else if (_lives <= 0) {
          _finish(won: false);
        }
      }
    });
  }

  void _onCatch(_Falling it) {
    final c = Get.find<SettingsController>();
    switch (it.type) {
      case EggType.bomb:
        AudioService.play('bomb');
        if (c.vibration.value) HapticFeedback.heavyImpact();
        _popups.add(_Popup(it.x, it.y, '-1', Colors.redAccent));
        if (widget.mode == GameMode.timeAttack) {
          _elapsed += 5;
        } else {
          _lives -= 1;
        }
      case EggType.rotten:
        AudioService.play('rotten');
        _score = math.max(0, _score - 10);
        _popups.add(_Popup(it.x, it.y, '-10', Colors.lightGreenAccent));
      case EggType.golden:
      case EggType.diamond:
        AudioService.play('golden');
        _score += it.type.points;
        _popups.add(_Popup(it.x, it.y, '+${it.type.points}', kSecondary));
      case EggType.normal:
        AudioService.play('catch');
        _score += 10;
        _popups.add(_Popup(it.x, it.y, '+10', Colors.white));
    }
  }

  void _loseLife(double x, double y) {
    _lives -= 1;
    _popups.add(_Popup(x, y, '-1', Colors.redAccent));
    final c = Get.find<SettingsController>();
    if (c.vibration.value) HapticFeedback.mediumImpact();
  }

  void _finish({required bool won}) {
    if (_over) return;
    _over = true;
    _won = won;
    final r = Get.find<SettingsController>().recordResult(widget.mode, _score);
    _coinsEarned = r.coins;
    _newBest = r.newBest;
    AudioService.play(won ? 'golden' : 'gameover');
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<SettingsController>();
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, cons) {
          _w = cons.maxWidth;
          _h = cons.maxHeight;
          if (_basketX > _w) _basketX = _w / 2;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) {
              if (_paused || _over) return;
              setState(
                () => _basketX = (_basketX + d.delta.dx).clamp(48.0, _w - 48),
              );
            },
            onTapDown: (d) {
              if (_paused || _over) return;
              setState(
                () => _basketX = d.localPosition.dx.clamp(48.0, _w - 48),
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                const Positioned.fill(child: CustomPaint(painter: BgPainter())),
                for (final it in _items)
                  Positioned(
                    left: it.x - 22,
                    top: it.y,
                    child: Transform.rotate(
                      angle: it.angle,
                      child: EggIcon(type: it.type, size: 44),
                    ),
                  ),
                for (final p in _popups)
                  Positioned(
                    left: p.x - 24,
                    top: p.y,
                    child: Opacity(
                      opacity: (1 - p.age / 0.9).clamp(0.0, 1.0),
                      child: Text(
                        p.text,
                        style: TextStyle(
                          color: p.color,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: _basketX - 48,
                  top: _h - 118,
                  child: CustomPaint(
                    size: const Size(96, 84),
                    painter: BasketPainter(Color(c.character.colorValue)),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        _hudChip(Icons.star, '$_score'),
                        const SizedBox(width: 8),
                        if (widget.mode != GameMode.timeAttack)
                          Row(
                            children: [
                              for (var i = 0; i < 3; i++)
                                Icon(
                                  i < _lives
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: Colors.redAccent,
                                  size: 22,
                                ),
                            ],
                          ),
                        const Spacer(),
                        if (_cfg.seconds != null)
                          _hudChip(Icons.timer, '${_timeLeft.ceil()}'),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          key: const Key('pause_button'),
                          onPressed: _over
                              ? null
                              : () {
                                  AudioService.play('click');
                                  setState(() => _paused = true);
                                },
                          icon: const Icon(Icons.pause),
                          style: IconButton.styleFrom(
                            backgroundColor: kPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_cfg.targetScore != null)
                  Positioned(
                    top: 64,
                    left: 20,
                    right: 20,
                    child: LinearProgressIndicator(
                      value: (_score / _cfg.targetScore!).clamp(0.0, 1.0),
                      color: kSecondary,
                      backgroundColor: Colors.white24,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                if (_paused && !_over) _overlay(pause: true),
                if (_over) _overlay(pause: false),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _hudChip(IconData icon, String text) => Chip(
    avatar: Icon(icon, color: kSecondary, size: 18),
    label: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
    ),
    backgroundColor: const Color(0xFF241F45),
  );

  Widget _overlay({required bool pause}) {
    final c = Get.find<SettingsController>();
    return GameOverlay(
      pause: pause,
      won: _won,
      score: _score,
      coinsEarned: _coinsEarned,
      newBest: _newBest,
      mode: widget.mode,
      best: c.bestFor(widget.mode),
      characterColor: Color(c.character.colorValue),
      onPrimary: () {
        AudioService.play('click');
        if (pause) {
          setState(() => _paused = false);
        } else {
          _reset();
        }
      },
      onRestart: () {
        AudioService.play('click');
        _reset();
      },
      onHome: () {
        AudioService.play('click');
        Get.offAll(() => const HomeScreen());
      },
    );
  }
}

/// Premium cartoon end-of-game overlay, shared by pause, game over and win.
class GameOverlay extends StatefulWidget {
  final bool pause;
  final bool won;
  final int score;
  final int coinsEarned;
  final bool newBest;
  final GameMode mode;
  final int best;
  final Color characterColor;
  final VoidCallback onPrimary;
  final VoidCallback onRestart;
  final VoidCallback onHome;
  const GameOverlay({
    super.key,
    required this.pause,
    required this.won,
    required this.score,
    required this.coinsEarned,
    required this.newBest,
    required this.mode,
    required this.best,
    required this.characterColor,
    required this.onPrimary,
    required this.onRestart,
    required this.onHome,
  });
  @override
  State<GameOverlay> createState() => _GameOverlayState();
}

class _GameOverlayState extends State<GameOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  String get _modeName => switch (widget.mode) {
    GameMode.classic => 'classic'.tr,
    GameMode.timeAttack => 'time_attack'.tr,
    GameMode.challenge => 'challenge'.tr,
  };

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              kBg.withValues(alpha: .86),
              Colors.black.withValues(alpha: .68),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutBack,
                  builder: (context, t, child) => Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.86 + 0.14 * t,
                      child: child,
                    ),
                  ),
                  child: _card(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card() {
    return Container(
      key: const Key('game_over_card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [kPrimary, Color(0xFF3B2380), Color(0xFF241F45)],
        ),
        border: Border.all(
          color: kSecondary.withValues(alpha: .55),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: kPrimary.withValues(alpha: .5),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final t = _anim.value;
            final bob = math.sin(t * math.pi * 2) * 6;
            final sway = math.sin(t * math.pi * 2 + 1.2) * 8;
            return Stack(
              children: [
                Positioned(
                  left: 16,
                  top: 20 + bob,
                  child: const EggIcon(type: EggType.diamond, size: 40),
                ),
                Positioned(
                  right: 18,
                  top: 14 - bob,
                  child: const EggIcon(type: EggType.normal, size: 36),
                ),
                Positioned(
                  right: 58,
                  top: 78 + bob * .7,
                  child: const EggIcon(type: EggType.golden, size: 28),
                ),
                Positioned(
                  left: 56,
                  top: 88 - bob * .7,
                  child: const EggIcon(type: EggType.rotten, size: 26),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _hero(bob, sway),
                      const SizedBox(height: 6),
                      Text(
                        widget.pause
                            ? 'paused'.tr
                            : widget.won
                            ? 'you_win'.tr
                            : 'game_over'.tr,
                        key: const Key('overlay_title'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(child: _modeChip()),
                      if (!widget.pause) ...[
                        const SizedBox(height: 16),
                        _scorePanel(),
                        const SizedBox(height: 12),
                        Center(child: _coinsPill()),
                        if (widget.newBest) ...[
                          const SizedBox(height: 12),
                          Center(child: _newBestBadge(t)),
                        ],
                      ],
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          key: Key(
                            widget.pause
                                ? 'resume_button'
                                : 'play_again_button',
                          ),
                          onPressed: widget.onPrimary,
                          icon: Icon(
                            widget.pause ? Icons.play_arrow : Icons.replay,
                          ),
                          label: Text(
                            widget.pause ? 'resume'.tr : 'play_again'.tr,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: kSecondary,
                            foregroundColor: const Color(0xFF17152B),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          key: const Key('restart_button'),
                          onPressed: widget.onRestart,
                          icon: const Icon(Icons.restart_alt),
                          label: Text(
                            'restart'.tr,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.black.withValues(
                              alpha: .22,
                            ),
                            side: BorderSide(
                              color: kAccent.withValues(alpha: .75),
                              width: 1.3,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 48,
                        child: TextButton.icon(
                          key: const Key('home_button'),
                          onPressed: widget.onHome,
                          icon: const Icon(Icons.home),
                          label: Text(
                            'home'.tr,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: TextButton.styleFrom(foregroundColor: kAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _hero(double bob, double sway) {
    return SizedBox(
      height: 108,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(sway * .35, bob),
                child: const EggIcon(type: EggType.golden, size: 44),
              ),
              Transform.translate(
                offset: Offset(sway, 0),
                child: CustomPaint(
                  size: const Size(84, 56),
                  painter: BasketPainter(widget.characterColor),
                ),
              ),
            ],
          ),
          if (widget.pause || widget.won)
            Positioned(
              right: 52,
              top: 2,
              child: CircleAvatar(
                radius: 21,
                backgroundColor: kSecondary,
                child: Icon(
                  widget.pause ? Icons.pause : Icons.emoji_events,
                  color: const Color(0xFF17152B),
                  size: 24,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _modeChip() {
    return Container(
      key: const Key('mode_best_chip'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .3),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kAccent.withValues(alpha: .5)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$_modeName • ${'best'.tr}: ${widget.best}',
          maxLines: 1,
          style: const TextStyle(
            color: kAccent,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _scorePanel() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        children: [
          Text(
            'score'.tr,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${widget.score}',
              key: const Key('game_over_score'),
              style: const TextStyle(
                fontSize: 56,
                height: 1.05,
                fontWeight: FontWeight.w900,
                color: kSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _coinsPill() {
    return Container(
      key: const Key('coins_earned_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: kSecondary.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: kSecondary.withValues(alpha: .65)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.monetization_on, color: kSecondary, size: 20),
            const SizedBox(width: 7),
            Text(
              '${'coins_earned'.tr}: ${widget.coinsEarned}',
              maxLines: 1,
              style: const TextStyle(
                color: kSecondary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _newBestBadge(double t) {
    final pulse = 1 + 0.045 * math.sin(t * math.pi * 2);
    return Transform.scale(
      scale: pulse,
      child: Container(
        key: const Key('new_best_badge'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [kSecondary, Color(0xFFFF8A00)],
          ),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: kSecondary.withValues(alpha: .55),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.emoji_events,
                color: Color(0xFF17152B),
                size: 20,
              ),
              const SizedBox(width: 7),
              Text(
                'new_best'.tr,
                maxLines: 1,
                style: const TextStyle(
                  color: Color(0xFF17152B),
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HighScoreScreen extends StatelessWidget {
  const HighScoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Get.find<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: Text('high_scores'.tr), backgroundColor: kBg),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final mode in GameMode.values)
              Card(
                color: const Color(0xFF241F45),
                child: ListTile(
                  leading: const Icon(Icons.emoji_events, color: kSecondary),
                  title: Text(switch (mode) {
                    GameMode.classic => 'classic'.tr,
                    GameMode.timeAttack => 'time_attack'.tr,
                    GameMode.challenge => 'challenge'.tr,
                  }),
                  trailing: Text(
                    '${c.bestFor(mode)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.monetization_on, color: kSecondary),
              title: Text('coins'.tr),
              trailing: Text('${c.coins.value}'),
            ),
            ListTile(
              leading: const Icon(Icons.sports_esports, color: kAccent),
              title: Text('total_games'.tr),
              trailing: Text('${c.totalGames.value}'),
            ),
          ],
        ),
      ),
    );
  }
}

class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final rows = <(EggType, String, String)>[
      (EggType.normal, 'normal_egg'.tr, '+10'),
      (EggType.golden, 'golden_egg'.tr, '+50'),
      (EggType.diamond, 'diamond_egg'.tr, '+100'),
      (EggType.rotten, 'rotten_egg'.tr, '-10'),
      (EggType.bomb, 'bomb'.tr, 'lose_life'.tr),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('how_to_play'.tr), backgroundColor: kBg),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('drag_help'.tr, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 16),
          for (final r in rows)
            Card(
              color: const Color(0xFF241F45),
              child: ListTile(
                leading: EggIcon(type: r.$1, size: 40),
                title: Text(r.$2),
                trailing: Text(
                  r.$3,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: kSecondary,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text('miss_help'.tr, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Get.find<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: Text('settings'.tr), backgroundColor: kBg),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SwitchListTile(
              title: Text('sound'.tr),
              value: c.sound.value,
              onChanged: c.setSound,
            ),
            SwitchListTile(
              title: Text('music'.tr),
              value: c.music.value,
              onChanged: c.setMusic,
            ),
            SwitchListTile(
              title: Text('vibration'.tr),
              value: c.vibration.value,
              onChanged: c.setVibration,
            ),
            const Divider(),
            ListTile(
              title: Text('language'.tr),
              trailing: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'bn', label: Text('বাংলা')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {c.lang.value},
                onSelectionChanged: (s) => c.setLang(s.first),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(
                Icons.delete_forever,
                color: Colors.redAccent,
              ),
              title: Text('reset_progress'.tr),
              onTap: () => Get.defaultDialog(
                title: 'reset_progress'.tr,
                middleText: 'reset_confirm'.tr,
                textCancel: 'cancel'.tr,
                textConfirm: 'reset'.tr,
                confirmTextColor: Colors.white,
                onConfirm: () {
                  c.resetProgress();
                  Get.back();
                },
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                'version'.tr,
                style: const TextStyle(color: Colors.white54),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EggIcon extends StatelessWidget {
  final EggType type;
  final double size;
  const EggIcon({super.key, required this.type, this.size = 44});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: EggPainter(type));
}

class EggPainter extends CustomPainter {
  final EggType type;
  EggPainter(this.type);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (type == EggType.bomb) {
      final body = Paint()..color = const Color(0xFF22223A);
      canvas.drawCircle(Offset(w * .5, h * .58), w * .36, body);
      final shine = Paint()..color = Colors.white38;
      canvas.drawCircle(Offset(w * .38, h * .45), w * .09, shine);
      final cap = Paint()..color = const Color(0xFF8D6E63);
      canvas.drawRect(Rect.fromLTWH(w * .42, h * .14, w * .16, h * .12), cap);
      final fuse = Paint()
        ..color = kSecondary
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(w * .5, h * .14)
        ..quadraticBezierTo(w * .72, h * .02, w * .8, h * .16);
      canvas.drawPath(path, fuse);
      canvas.drawCircle(
        Offset(w * .8, h * .16),
        4,
        Paint()..color = Colors.orangeAccent,
      );
      return;
    }
    final color = switch (type) {
      EggType.normal => const Color(0xFFFFF3E0),
      EggType.golden => kSecondary,
      EggType.diamond => kAccent,
      EggType.rotten => const Color(0xFF9CCC65),
      EggType.bomb => Colors.black,
    };
    final rect = Rect.fromLTWH(w * .18, h * .06, w * .64, h * .88);
    final path = Path()
      ..moveTo(w * .5, h * .04)
      ..cubicTo(w * .78, h * .3, w * .84, h * .55, w * .8, h * .74)
      ..cubicTo(w * .74, h * .94, w * .26, h * .94, w * .2, h * .74)
      ..cubicTo(w * .16, h * .55, w * .22, h * .3, w * .5, h * .04)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawOval(
      Rect.fromLTWH(rect.left + w * .1, h * .2, w * .16, h * .3),
      Paint()..color = Colors.white54,
    );
    if (type == EggType.rotten) {
      final spot = Paint()..color = const Color(0xFF558B2F);
      canvas.drawCircle(Offset(w * .62, h * .55), w * .08, spot);
      canvas.drawCircle(Offset(w * .4, h * .72), w * .06, spot);
    }
    if (type == EggType.diamond || type == EggType.golden) {
      final sparkle = Paint()
        ..color = Colors.white
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      final cx = w * .68, cy = h * .3;
      canvas.drawLine(Offset(cx - 6, cy), Offset(cx + 6, cy), sparkle);
      canvas.drawLine(Offset(cx, cy - 6), Offset(cx, cy + 6), sparkle);
    }
  }

  @override
  bool shouldRepaint(EggPainter old) => old.type != type;
}

class BasketPainter extends CustomPainter {
  final Color bandana;
  BasketPainter(this.bandana);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Ninja head
    canvas.drawCircle(
      Offset(w * .5, h * .3),
      w * .2,
      Paint()..color = const Color(0xFF2B2B45),
    );
    // Bandana
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * .5, h * .3), radius: w * .2),
      math.pi,
      math.pi,
      true,
      Paint()..color = bandana,
    );
    final tail = Path()
      ..moveTo(w * .68, h * .2)
      ..lineTo(w * .92, h * .08)
      ..lineTo(w * .86, h * .3)
      ..close();
    canvas.drawPath(tail, Paint()..color = bandana);
    // Eyes
    final eye = Paint()..color = Colors.white;
    canvas.drawOval(Rect.fromLTWH(w * .4, h * .3, w * .07, h * .06), eye);
    canvas.drawOval(Rect.fromLTWH(w * .54, h * .3, w * .07, h * .06), eye);
    // Basket
    final basket = Path()
      ..moveTo(w * .08, h * .58)
      ..lineTo(w * .92, h * .58)
      ..lineTo(w * .8, h * .96)
      ..lineTo(w * .2, h * .96)
      ..close();
    canvas.drawPath(basket, Paint()..color = const Color(0xFFB07D4F));
    final weave = Paint()
      ..color = const Color(0xFF8D5A2B)
      ..strokeWidth = 3;
    for (var i = 1; i <= 3; i++) {
      final y = h * (.58 + i * .1);
      canvas.drawLine(Offset(w * .12, y), Offset(w * .88, y), weave);
    }
    canvas.drawRect(
      Rect.fromLTWH(w * .04, h * .54, w * .92, h * .07),
      Paint()..color = const Color(0xFF8D5A2B),
    );
  }

  @override
  bool shouldRepaint(BasketPainter old) => old.bandana != bandana;
}

class BgPainter extends CustomPainter {
  const BgPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF241F45), kBg],
        ).createShader(rect),
    );
    // Moon
    canvas.drawCircle(
      Offset(size.width * .82, size.height * .12),
      34,
      Paint()..color = const Color(0xFFFFF8E1),
    );
    canvas.drawCircle(
      Offset(size.width * .82 - 14, size.height * .12 - 8),
      30,
      Paint()..color = const Color(0xFF241F45),
    );
    // Stars (deterministic)
    final star = Paint()..color = Colors.white54;
    for (var i = 0; i < 40; i++) {
      final x = (i * 97 % 100) / 100 * size.width;
      final y = (i * 53 % 55) / 100 * size.height;
      canvas.drawCircle(Offset(x, y), i % 3 == 0 ? 2 : 1.2, star);
    }
    // Rooftops
    final roof = Paint()..color = const Color(0xFF100E22);
    final path = Path()..moveTo(0, size.height);
    var x = 0.0;
    var i = 0;
    while (x < size.width) {
      final bw = 60.0 + (i * 37 % 50);
      final bh = 46.0 + (i * 29 % 44);
      path.lineTo(x, size.height - bh);
      path.lineTo(x + bw / 2, size.height - bh - 22);
      path.lineTo(x + bw, size.height - bh);
      x += bw;
      i++;
    }
    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, roof);
  }

  @override
  bool shouldRepaint(BgPainter old) => false;
}
