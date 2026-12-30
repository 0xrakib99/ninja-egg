enum EggType { normal, golden, diamond, rotten, bomb }

extension EggTypeX on EggType {
  int get points => switch (this) {
        EggType.normal => 10,
        EggType.golden => 50,
        EggType.diamond => 100,
        EggType.rotten => -10,
        EggType.bomb => 0,
      };
  bool get isGood =>
      this == EggType.normal ||
      this == EggType.golden ||
      this == EggType.diamond;
}

enum GameMode { classic, timeAttack, challenge }

class ModeConfig {
  final int lives;
  final int? seconds;
  final int? targetScore;
  final double speedMultiplier;
  final double spawnMultiplier;
  const ModeConfig({
    required this.lives,
    this.seconds,
    this.targetScore,
    required this.speedMultiplier,
    required this.spawnMultiplier,
  });
}

ModeConfig configFor(GameMode mode) => switch (mode) {
      GameMode.classic => const ModeConfig(
          lives: 3, speedMultiplier: 1.0, spawnMultiplier: 1.0),
      GameMode.timeAttack => const ModeConfig(
          lives: 99,
          seconds: 60,
          speedMultiplier: 1.15,
          spawnMultiplier: 0.85),
      GameMode.challenge => const ModeConfig(
          lives: 3,
          seconds: 90,
          targetScore: 300,
          speedMultiplier: 1.35,
          spawnMultiplier: 0.75),
    };

/// Deterministic type selection from a roll in [0, 1).
EggType eggTypeForRoll(double roll, GameMode mode) {
  final bombChance = mode == GameMode.challenge ? 0.16 : 0.12;
  if (roll < bombChance) return EggType.bomb;
  if (roll < bombChance + 0.10) return EggType.rotten;
  if (roll < bombChance + 0.15) return EggType.diamond;
  if (roll < bombChance + 0.27) return EggType.golden;
  return EggType.normal;
}

int coinsForScore(int score) => score <= 0 ? 0 : score ~/ 10;

double spawnInterval(double elapsedSeconds, GameMode mode) {
  final base = 0.95 - elapsedSeconds * 0.008;
  final clamped = base < 0.42 ? 0.42 : base;
  return clamped * configFor(mode).spawnMultiplier;
}

double fallSpeed(double elapsedSeconds, GameMode mode, double randomFactor) {
  final base = 200 + elapsedSeconds * 4.5;
  final capped = base > 540 ? 540.0 : base;
  return capped * configFor(mode).speedMultiplier * randomFactor;
}

class NinjaCharacter {
  final String id;
  final String nameEn;
  final String nameBn;
  final int cost;
  final int colorValue;
  const NinjaCharacter(
      this.id, this.nameEn, this.nameBn, this.cost, this.colorValue);
}

const characters = <NinjaCharacter>[
  NinjaCharacter('violet', 'Violet Ninja', 'বেগুনি নিনজা', 0, 0xFF6C3CE9),
  NinjaCharacter('amber', 'Amber Ninja', 'সোনালি নিনজা', 100, 0xFFFFB703),
  NinjaCharacter('cyan', 'Cyan Ninja', 'আকাশি নিনজা', 250, 0xFF00D4FF),
  NinjaCharacter('crimson', 'Crimson Ninja', 'লাল নিনজা', 500, 0xFFE63946),
];
