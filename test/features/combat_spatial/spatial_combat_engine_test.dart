import 'package:flutter_test/flutter_test.dart';
import 'package:ashen_crucible/features/combat_spatial/models/crucible_skill_tree_models.dart';
import 'package:ashen_crucible/features/combat_spatial/models/spatial_combat_models.dart';
import 'package:ashen_crucible/features/combat_spatial/spatial_combat_engine.dart';
import 'package:ashen_crucible/shared/models/unit_entity.dart';
import 'package:ashen_crucible/shared/data/starter_brigades.dart';
import 'package:ashen_crucible/core/combat_math.dart';

void main() {
  group('SpatialCombatEngine — Ash Sculptor & Boss Combat Tests', () {
    late SpatialCombatEngine engine;

    setUp(() {
      engine = SpatialCombatEngine();
      engine.isAutoBattleMode = true;
    });

    test('Initializes default Gorgoroth encounter with Ash Sculptor protagonist and 2x2 Colossus boss', () {
      expect(engine.playerUnits, isNotEmpty);
      expect(engine.enemyUnits, isNotEmpty);

      final protagonist = engine.playerUnits.firstWhere((u) => u.isAshSculptor || u.id == 'ash_sculptor');
      expect(protagonist.isPlayer, isTrue);
      expect(protagonist.hp, greaterThan(0));

      final gorgoroth = engine.enemyUnits.firstWhere((u) => u.id == 'gorgoroth_boss');
      expect(gorgoroth.footprint, equals(UnitFootprint.quadColossus2x2));
      expect(gorgoroth.isDisplacementImmune, isTrue);
      expect(gorgoroth.occupiedNodes.length, equals(4));
      expect(gorgoroth.isSlagCarapaceActive, isTrue);
    });

    test('Pre-battle deployment phase allows free repositioning with 0 AP cost', () {
      expect(engine.isPreBattlePhase, isTrue);
      final hero = engine.playerUnits.first;
      hero.currentAp = 0;

      final moved = engine.movePlayerUnit(hero.id, 1, 1);
      expect(moved, isTrue);
      expect(hero.occupiedNodes.first.column, equals(1));
      expect(hero.occupiedNodes.first.row, equals(1));
      expect(hero.currentAp, equals(0));

      final projected = engine.resolveProjectedTarget(hero);
      expect(projected, isNotNull);
      expect(projected!.isPlayer, isFalse);
    });

    test('Live combat tick progression deals damage and updates boss HP / stagger', () {
      engine.isPreBattlePhase = false;
      final gorgoroth = engine.enemyUnits.firstWhere((u) => u.id == 'gorgoroth_boss');
      final initialHp = gorgoroth.hp;

      for (int i = 0; i < 200; i++) {
        engine.stepTick();
      }

      expect(engine.currentTick, greaterThanOrEqualTo(200));
      expect(gorgoroth.hp, lessThan(initialHp));
    });

    test('applyDamageToTarget reduces Boss Stagger Break Bar and triggers Staggered state at 0', () {
      engine.isPreBattlePhase = false;
      final hero = engine.playerUnits.first;
      final gorgoroth = engine.enemyUnits.firstWhere((u) => u.id == 'gorgoroth_boss');
      gorgoroth.maxStagger = 100;
      gorgoroth.stagger = 20;
      gorgoroth.isStaggered = false;

      engine.applyDamageToTarget(gorgoroth, 250, attacker: hero);

      expect(gorgoroth.stagger, equals(0));
      expect(gorgoroth.isStaggered, isTrue);
    });

    test('Live movement consumes 25% AP and repositions unit on the 2D grid', () {
      engine.isPreBattlePhase = false;
      final hero = engine.playerUnits.first;
      hero.currentAp = 6000;

      final moved = engine.movePlayerUnit(hero.id, 0, 1);
      expect(moved, isTrue);
      expect(hero.occupiedNodes.first.column, equals(0));
      expect(hero.occupiedNodes.first.row, equals(1));
      expect(hero.currentAp, equals(3500));
    });

    test('Burn Pit cycling exhausts Stoke the Embers for +1 Focus and draws Smite the Calcified', () {
      final initialFocus = engine.focus;
      expect(engine.hand.any((c) => c.id == 'stoke_the_embers'), isTrue);

      final burned = engine.burnCard('stoke_the_embers');
      expect(burned, isTrue);
      expect(engine.focus, equals(initialFocus + 1));
      expect(engine.hand.any((c) => c.id == 'smite_the_calcified'), isTrue);
    });

    test('Casting Smite the Calcified on Gorgoroth shatters Slag Carapace and reduces armor', () {
      engine.isPreBattlePhase = false;
      engine.burnCard('stoke_the_embers');
      expect(engine.focus, greaterThanOrEqualTo(4));

      final gorgoroth = engine.enemyUnits.firstWhere((u) => u.id == 'gorgoroth_boss');
      expect(gorgoroth.isSlagCarapaceActive, isTrue);
      final initialArmor = gorgoroth.armor;

      final cast = engine.castCard('smite_the_calcified');
      expect(cast, isTrue);
      expect(gorgoroth.isSlagCarapaceActive, isFalse);
      expect(gorgoroth.armor, lessThan(initialArmor));
    });

    test('claimVictoryRewards is idempotent and awards +1 Skill Point once', () {
      for (final e in engine.enemyUnits) {
        e.hp = 0;
      }
      expect(engine.isVictory, isTrue);
      final beforePoints = engine.skillTreeState.availableSkillPoints;

      engine.claimVictoryRewards();
      engine.claimVictoryRewards(); // Second call must be a no-op

      expect(engine.hasClaimedEncounterVictoryLoot, isTrue);
      expect(engine.skillTreeState.availableSkillPoints, equals(beforePoints + 1));
    });

    test('Custom campaign encounter preserves Ash Sculptor + companion and enemy wave', () {
      const protagonist = UnitEntity(
        id: 'ash_sculptor',
        name: 'The Ash Sculptor',
        speciesId: 'ash_sculptor',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 5,
        maxLevel: 20,
        currentHp: 900,
        maxHp: 900,
        attack: 85,
        defense: 45,
        speed: 55,
        nativeTraitId: 'ash_sculptor_core',
        lineageAncestors: [],
      );
      const companion = UnitEntity(
        id: 'iron_footman_1',
        name: 'Iron Footman',
        speciesId: 'iron_footman',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front2,
        level: 4,
        maxLevel: 20,
        currentHp: 650,
        maxHp: 650,
        attack: 60,
        defense: 40,
        speed: 50,
        nativeTraitId: 'iron_bastion',
        lineageAncestors: [],
      );
      const enemy = UnitEntity(
        id: 'enemy_1',
        name: 'Ash Raider',
        speciesId: 'ash_raider',
        generation: 1,
        archetype: Archetype.skirmisher,
        slot: FormationSlot.front1,
        level: 3,
        maxLevel: 20,
        currentHp: 450,
        maxHp: 450,
        attack: 45,
        defense: 20,
        speed: 48,
        nativeTraitId: 'none',
        lineageAncestors: [],
      );

      final customEngine = SpatialCombatEngine(
        initialPlayerEntities: const [protagonist, companion],
        initialEnemyEntities: const [enemy],
      );

      expect(customEngine.playerUnits.length, equals(2));
      expect(customEngine.playerUnits.any((u) => u.id == 'iron_footman_1'), isTrue);
      expect(customEngine.enemyUnits.length, equals(1));
      expect(customEngine.enemyUnits.first.name, equals('Ash Raider'));
    });

    test('Companion Retinue Passives, Signature Skills, and row-independent kits work across rows', () {
      const protagonist = UnitEntity(
        id: 'ash_sculptor',
        name: 'The Ash Sculptor',
        speciesId: 'ash_sculptor',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.front1,
        level: 5,
        maxLevel: 20,
        currentHp: 900,
        maxHp: 900,
        attack: 85,
        defense: 45,
        speed: 55,
        nativeTraitId: 'ash_sculptor_core',
        lineageAncestors: [],
      );
      const footman = UnitEntity(
        id: 'iron_footman_1',
        name: 'Iron Footman',
        speciesId: 'iron_footman',
        generation: 1,
        archetype: Archetype.juggernaut,
        slot: FormationSlot.back1,
        level: 5,
        maxLevel: 20,
        currentHp: 680,
        maxHp: 680,
        attack: 65,
        defense: 40,
        speed: 50,
        nativeTraitId: 'iron_bastion',
        lineageAncestors: [],
      );
      const cleric = UnitEntity(
        id: 'cleric_1',
        name: 'Sun-Scorched Cleric',
        speciesId: 'sun_scorched_cleric',
        generation: 1,
        archetype: Archetype.support,
        slot: FormationSlot.front2,
        level: 5,
        maxLevel: 20,
        currentHp: 520,
        maxHp: 520,
        attack: 55,
        defense: 25,
        speed: 52,
        nativeTraitId: 'sanctified_censer',
        lineageAncestors: [],
      );
      const enemy = UnitEntity(
        id: 'enemy_1',
        name: 'Ash Raider',
        speciesId: 'ash_raider',
        generation: 1,
        archetype: Archetype.skirmisher,
        slot: FormationSlot.front1,
        level: 5,
        maxLevel: 20,
        currentHp: 1200,
        maxHp: 1200,
        attack: 50,
        defense: 30,
        speed: 45,
        nativeTraitId: 'none',
        lineageAncestors: [],
      );

      final customEngine = SpatialCombatEngine(
        initialPlayerEntities: const [protagonist, footman, cleric],
        initialEnemyEntities: const [enemy],
      );
      customEngine.isPreBattlePhase = false;

      expect(customEngine.isBulwarkOathActive, isTrue);
      expect(customEngine.isAuraOfVitalityActive, isTrue);
      expect(customEngine.activeRetinuePassiveLabels, containsAll(['BULWARK OATH', 'SANCTIFIED CENSER']));

      final footmanState = customEngine.playerUnits.firstWhere((u) => u.id == 'iron_footman_1');
      final raiderState = customEngine.enemyUnits.first;
      expect(footmanState.retinuePassiveName, equals('Bulwark Oath'));
      expect(footmanState.signatureSkillName, equals('Concussive Shield Bash'));

      // Place Footman in Backline (row 2): should still execute full Signature & basic damage (no 0-DMG Braced Bulwark)
      footmanState.occupiedNodes = [const GridNode(column: 0, row: 2, occupantUnitId: 'iron_footman_1')];
      expect(footmanState.isSignatureReady, isTrue);

      final hpBeforeSig = raiderState.hp;
      customEngine.executeCompanionSignature('iron_footman_1');
      expect(raiderState.hp, lessThan(hpBeforeSig));
      expect(raiderState.stunDuration, greaterThan(0));
      expect(footmanState.signatureCooldown, equals(3));

      // Ordering again while on cooldown is a safe no-op
      final hpDuringCd = raiderState.hp;
      customEngine.executeCompanionSignature('iron_footman_1');
      expect(raiderState.hp, equals(hpDuringCd));

      // Basic attack from Backline deals real damage and ticks down signatureCooldown
      customEngine.executeUnitAction(footmanState, actionType: 'basic');
      expect(raiderState.hp, lessThan(hpDuringCd));
      expect(footmanState.signatureCooldown, equals(2));
    });

    test('Stage 1-1 spawns varied new-style enemy patrol and Chapter 1 Boss uses dedicated Gorgoroth sprite', () {
      final stage1Enemies = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 1);
      expect(stage1Enemies.length, equals(2));
      expect(
        stage1Enemies.map((e) => e.customAvatarAsset),
        containsAll([
          'assets/images/ashen_huskarl.png',
          'assets/images/pyre_sentry_arbalest.png',
        ]),
      );

      final ch1BossSquad = StarterBrigades.createChapterBossEnemies(1);
      expect(ch1BossSquad.first.customAvatarAsset, equals('assets/images/gorgoroth_the_flayed.png'));
      expect(
        engine.enemyUnits.firstWhere((u) => u.id == 'gorgoroth_boss').assetPath,
        equals('assets/images/gorgoroth_the_flayed.png'),
      );
    });

    test('Blood Alchemist exposes both Sanguine (Resonance) and Miasma (AoE) paths and executes AoE Plague Nova', () {
      final enemies = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 1);
      final alchEngine = SpatialCombatEngine(
        initialEnemyEntities: enemies,
      );
      alchEngine.isPreBattlePhase = false;
      alchEngine.skillTreeState.configureStartingDiscipline(CrucibleSkillBranch.resonance);

      expect(alchEngine.skillTreeState.activeClass, equals(SculptorClassArchetype.bloodAlchemist));
      expect(
        alchEngine.skillTreeState.visibleBranchesForActiveClass,
        equals([CrucibleSkillBranch.resonance, CrucibleSkillBranch.miasma, CrucibleSkillBranch.apex]),
      );

      alchEngine.skillTreeState.sculptorLevel = 2;
      alchEngine.skillTreeState.availableSkillPoints = 4;
      expect(alchEngine.skillTreeState.canUpgradeSkill('miasma_plague_nova'), isTrue);
      expect(alchEngine.skillTreeState.upgradeSkill('miasma_plague_nova'), isTrue);

      final sculptor = alchEngine.playerUnits.firstWhere((u) => u.isAshSculptor);
      sculptor.crucibleCinders = 60;
      final beforeHps = alchEngine.enemyUnits.map((e) => e.hp).toList();

      alchEngine.executeUnitAction(sculptor, actionType: 'miasma_plague_nova');
      for (int i = 0; i < alchEngine.enemyUnits.length; i++) {
        expect(alchEngine.enemyUnits[i].hp, lessThan(beforeHps[i]));
        expect(alchEngine.enemyUnits[i].bleedStacks, greaterThanOrEqualTo(2));
        expect(alchEngine.enemyUnits[i].poisonStacks, greaterThanOrEqualTo(2));
      }
    });

    test('Unified skill and unit upgrades consume SP + Gold + Ore and refund on respec', () {
      int syncedGoldDelta = 0;
      int syncedOreDelta = 0;
      int upgradedHpBonus = 0;

      final testEngine = SpatialCombatEngine(
        initialGold: 500,
        initialOre: 60,
        onSpendCurrencies: (g, o) {
          syncedGoldDelta += g;
          syncedOreDelta += o;
        },
        onUnitStatUpgraded: (id, {required hpBonus, required atkBonus, required defBonus, required levelBonus}) {
          upgradedHpBonus += hpBonus;
        },
      );
      testEngine.skillTreeState.sculptorLevel = 2;
      testEngine.skillTreeState.availableSkillPoints = 2;

      // Unlock first tutorial skill (1 SP + 25 Gold)
      expect(testEngine.canAffordSkillWithResources('ash_whirlwind'), isTrue);
      expect(testEngine.upgradeSkillWithResources('ash_whirlwind'), isTrue);
      expect(testEngine.unboundAshWallet, equals(475));
      expect(testEngine.skillTreeState.availableSkillPoints, equals(1));

      // Rank 2 requires SP + 65 Gold + 10 Ore
      expect(testEngine.upgradeSkillWithResources('ash_whirlwind'), isTrue);
      expect(testEngine.unboundAshWallet, equals(410));
      expect(testEngine.distilledVitaeWallet, equals(50));

      // Respec refunds both SP and invested Gold/Ore
      testEngine.respecSkillsWithRefund();
      expect(testEngine.skillTreeState.availableSkillPoints, equals(2));
      expect(testEngine.unboundAshWallet, equals(500));
      expect(testEngine.distilledVitaeWallet, equals(60));
      expect(syncedGoldDelta, equals(0));
      expect(syncedOreDelta, equals(0));

      // Companion & Commander stat upgrades consume Gold + Ore and fire persistence callback
      final companion = testEngine.playerUnits.firstWhere((u) => !u.isAshSculptor);
      expect(testEngine.upgradeMinion(companion.id), isTrue);
      expect(testEngine.unboundAshWallet, equals(380));
      expect(testEngine.distilledVitaeWallet, equals(52));
      expect(upgradedHpBonus, equals(150));

      expect(testEngine.upgradeSculptorFurnace(), isTrue);
      expect(testEngine.unboundAshWallet, equals(180));
      expect(testEngine.distilledVitaeWallet, equals(32));
      expect(upgradedHpBonus, equals(350));
    });

    test('Convex Sculptor XP curve lands around Lv. 4 across Chapter 1 and caps at Lv. 30', () {
      final tree = CrucibleSkillTreeState();
      expect(tree.sculptorLevel, equals(1));
      expect(tree.xpToNextLevel, equals(250));

      // Stage 1-1 first clear (250 XP) -> instant Lv. 2 (+1 SP)
      expect(tree.addSculptorXp(250), equals(1));
      expect(tree.sculptorLevel, equals(2));
      expect(tree.availableSkillPoints, equals(1));

      // Remaining 9 stages of Chapter 1 (~2,900 XP) -> lands cleanly at Lv. 4 (nowhere near max Lv. 30!)
      tree.addSculptorXp(2900);
      expect(tree.sculptorLevel, equals(4));
      expect(tree.sculptorLevel, lessThan(CrucibleSkillTreeState.maxSculptorLevel));
    });

    test('Stunning an enemy during a telegraphed windup shatters cast, grants +12 Cinders, and applies Vulnerable', () {
      final enemies = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 1);
      final intEngine = SpatialCombatEngine(
        initialEnemyEntities: enemies,
        awardStandaloneSkillPoint: false,
      );
      intEngine.isPreBattlePhase = false;
      intEngine.isRunning = true;

      final sculptor = intEngine.playerUnits.firstWhere((u) => u.isAshSculptor);
      sculptor.crucibleCinders = 10;
      final sentry = intEngine.enemyUnits.first;
      sentry.pendingIntent = const SpatialTelegraphIntent(
        id: 'test_windup',
        skillName: 'Deadeye Volley',
        pattern: TargetPattern.piercingColumnSkewer,
        originCol: 0,
        originRow: 2,
        targetNodes: [GridNode(column: 0, row: 0)],
        triggerTick: 200,
        totalWindupTicks: 60,
        rawDamage: 150,
      );
      sentry.stunDuration = 45;

      intEngine.stepTick();
      expect(sentry.pendingIntent, isNull);
      expect(sentry.vulnerableDuration, greaterThanOrEqualTo(120));
      expect(sculptor.crucibleCinders, equals(22));
      expect(intEngine.interruptsCount, equals(1));
    });

    test('All 6 Male/Female Sculptor protagonists resolve distinct animation sets, refund SP on class switch, and serialize cleanly', () {
      final tree = CrucibleSkillTreeState();
      tree.availableSkillPoints = 3;
      expect(tree.upgradeSkill('ash_cleave'), isTrue); // Rank 2 (1 SP spent)
      expect(tree.availableSkillPoints, equals(2));
      expect(tree.activePortraitAsset, equals('assets/images/sculptors/forge_berserker_male.png'));
      expect(tree.activeIdleSheet, equals('assets/animations/sculptors/forge_berserker_male_idle_sheet.png'));

      tree.activeGender = SculptorGender.female;
      tree.switchSculptorClass(SculptorClassArchetype.bloodAlchemist);
      expect(tree.availableSkillPoints, equals(3)); // Refunded 100% of SP!
      expect(tree.equippedSkillIds[0], equals('sanguine_rend'));
      expect(tree.activePortraitAsset, equals('assets/images/sculptors/blood_alchemist_female.png'));
      expect(tree.activeSkillSheet, equals('assets/animations/sculptors/blood_alchemist_female_skill_sheet.png'));

      final json = tree.toJson();
      final restored = CrucibleSkillTreeState()..loadFromJson(json);
      expect(restored.activeClass, equals(SculptorClassArchetype.bloodAlchemist));
      expect(restored.activeGender, equals(SculptorGender.female));
      expect(restored.activeAttackSheet, equals('assets/animations/sculptors/blood_alchemist_female_attack_sheet.png'));
    });

    test('Act I Stage 1-4 through 1-10 enemy difficulty ramp boosts HP, ATK, DEF, and Speed over Stage 1-1', () {
      final rawStage8 = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 8);
      final rampedWaves8 = StarterBrigades.createWavesForStage(chapter: 1, stageNumber: 8);
      expect(rampedWaves8.length, equals(2));
      final rampedMain8 = rampedWaves8.last;
      expect(rampedMain8.first.maxHp, greaterThan(rawStage8.first.maxHp));
      expect(rampedMain8.first.attack, greaterThan(rawStage8.first.attack));
      expect(rampedMain8.first.speed, greaterThan(rawStage8.first.speed));

      // Stage 1-2 has a modest early ramp (+12% HP, +15% ATK) over raw baseline
      final rawStage2 = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 2);
      final waves2 = StarterBrigades.createWavesForStage(chapter: 1, stageNumber: 2);
      expect(waves2.single.first.maxHp, greaterThan(rawStage2.first.maxHp));
      expect(waves2.single.first.attack, greaterThan(rawStage2.first.attack));
    });

    test('Skill Gold and Ore costs scale progressively across Tier and Rank', () {
      final engine = SpatialCombatEngine();
      // Unlock a second skill so we move past the 1st-skill 25G tutorial discount
      engine.skillTreeState.allSkills['ash_whirlwind']!.rank = 1;

      final t1Node = engine.skillTreeState.allSkills['calamity_nova']!;
      final t2Node = engine.skillTreeState.allSkills['ash_brand']!;
      final t3Node = engine.skillTreeState.allSkills['iron_retribution']!;
      final apexNode = engine.skillTreeState.allSkills['ash_pyre']!;

      // Unlock costs increase strictly: T1 < T2 < T3 < Apex
      expect(engine.getSkillGoldCost(t1Node), equals(45));
      expect(engine.getSkillGoldCost(t2Node), equals(95));
      expect(engine.getSkillGoldCost(t3Node), equals(175));
      expect(engine.getSkillGoldCost(apexNode), equals(280));

      expect(engine.getSkillOreCost(t1Node), equals(6));
      expect(engine.getSkillOreCost(t2Node), equals(14));
      expect(engine.getSkillOreCost(t3Node), equals(28));
      expect(engine.getSkillOreCost(apexNode), equals(45));

      // Rank-up costs on a 5-rank passive increase strictly across Ranks 2..5
      final passiveT1 = engine.skillTreeState.allSkills['passive_wrath_atk']!;
      final goldByRank = <int>[];
      final oreByRank = <int>[];
      for (int r = 1; r <= 4; r++) {
        passiveT1.rank = r;
        goldByRank.add(engine.getSkillGoldCost(passiveT1));
        oreByRank.add(engine.getSkillOreCost(passiveT1));
      }
      expect(goldByRank, equals([65, 120, 185, 260]));
      expect(oreByRank, equals([10, 18, 28, 40]));
    });

    test('Boss triggers Enrage once below 50% HP (+15% ATK, +10% Speed)', () {
      final engine = SpatialCombatEngine();
      final bossEntities = StarterBrigades.createGorgorothBossEnemies();
      engine.setupCampaignEncounter(
        playerEntities: StarterBrigades.createSculptorStarterSquad(),
        enemyEntities: bossEntities,
        isBoss: true,
      );
      final boss = engine.enemyUnits.first;
      final baseAtk = boss.attack;
      final baseSpd = boss.speed;

      // Drop boss below 50% HP (accounting for 50% Slag Carapace damage reduction)
      final dropDmg = (boss.maxHp * 1.25).round();
      engine.applyDamageToTarget(boss, dropDmg, ignoreArmor: true);

      expect(boss.hp, lessThan((boss.maxHp * 0.50).round()));
      expect(boss.attack, equals((baseAtk * 1.15).round()));
      expect(boss.speed, equals((baseSpd * 1.10).round()));

      // Second hit below 50% HP does NOT stack Enrage again
      engine.applyDamageToTarget(boss, 25, ignoreArmor: true);
      expect(boss.attack, equals((baseAtk * 1.15).round()));
      expect(boss.speed, equals((baseSpd * 1.10).round()));
    });

    test('New Act I enemy archetypes spawn with dedicated sprites across stages 1-3, 1-4, and 1-6', () {
      final s3 = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 3);
      final witch = s3.firstWhere((u) => u.speciesId == 'cinder_witch');
      expect(witch.effectiveAvatarAsset, equals('assets/images/cinder_witch.png'));

      final s4 = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 4);
      final bomber = s4.firstWhere((u) => u.speciesId == 'slag_bomber');
      expect(bomber.effectiveAvatarAsset, equals('assets/images/slag_bomber.png'));

      final s6 = StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 6);
      final colossus = s6.firstWhere((u) => u.speciesId == 'ash_colossus');
      final reaper = s6.firstWhere((u) => u.speciesId == 'bone_reaper');
      expect(colossus.effectiveAvatarAsset, equals('assets/images/ash_colossus.png'));
      expect(reaper.effectiveAvatarAsset, equals('assets/images/bone_reaper.png'));

      // Verify CombatUnitState fallback sprite lookup matches even when customAssetPath is omitted
      final engine = SpatialCombatEngine();
      engine.setupCampaignEncounter(
        playerEntities: StarterBrigades.createSculptorStarterSquad(),
        enemyEntities: [
          witch.copyWith(customAvatarAsset: ''),
          bomber.copyWith(customAvatarAsset: ''),
          colossus.copyWith(customAvatarAsset: ''),
          reaper.copyWith(customAvatarAsset: ''),
        ],
      );
      final paths = engine.enemyUnits.map((u) => u.assetPath).toList();
      expect(
        paths,
        containsAll([
          'assets/images/cinder_witch.png',
          'assets/images/slag_bomber.png',
          'assets/images/ash_colossus.png',
          'assets/images/bone_reaper.png',
        ]),
      );
    });

    test('startBattle strips undeployed bench units above maxDeployableUnits so they cannot act or cast skills', () {
      final engine = SpatialCombatEngine(maxDeployableUnits: 2);
      final squad = StarterBrigades.createSculptorStarterSquad();
      final arbalestEntity = StarterBrigades.createAshLegionPlayerSquad().firstWhere(
        (u) => u.speciesId == 'iron_arbalest',
      );
      engine.setupCampaignEncounter(
        playerEntities: [...squad, arbalestEntity],
        enemyEntities: StarterBrigades.createEnemiesForStage(chapter: 1, stageNumber: 1),
      );
      // Pre-battle bench holds all 3 entities (2 placed + 1 unplaced reserve)
      expect(engine.playerUnits.length, equals(3));
      expect(engine.playerUnits.where((u) => u.occupiedNodes.isNotEmpty).length, equals(2));

      engine.startBattle();

      // Once battle begins, the undeployed 3rd unit must be stripped from active combat
      expect(engine.playerUnits.length, equals(2));
      expect(engine.playerUnits.every((u) => u.occupiedNodes.isNotEmpty), isTrue);
      expect(engine.playerUnits.any((u) => u.templateId == 'iron_arbalest'), isFalse);
    });

    test('Hybrid skill Blood Vortex requires 2+ pts in both Blood (resonance) and Plague (miasma)', () {
      final tree = CrucibleSkillTreeState()
        ..switchSculptorClass(SculptorClassArchetype.bloodAlchemist)
        ..sculptorLevel = 15
        ..castleCrucibleTier = 3
        ..availableSkillPoints = 10;

      // Locked initially with 0 pts in both branches
      expect(tree.isSkillPrerequisiteMet('sanguine_vortex'), isFalse);
      expect(tree.canUpgradeSkill('sanguine_vortex'), isFalse);

      // Invest 2 pts in Miasma (Plague) only -> still locked!
      expect(tree.upgradeSkill('miasma_plague_nova'), isTrue);
      expect(tree.upgradeSkill('passive_miasma_potency'), isTrue);
      expect(tree.miasmaPointsSpent, equals(2));
      expect(tree.resonancePointsSpent, equals(0));
      expect(tree.isSkillPrerequisiteMet('sanguine_vortex'), isFalse);

      // Invest 2 pts in Resonance (Blood) -> now both thresholds (2+ Blood & 2+ Plague) are met!
      expect(tree.upgradeSkill('passive_res_leech'), isTrue);
      expect(tree.upgradeSkill('passive_res_leech'), isTrue);
      expect(tree.resonancePointsSpent, equals(2));
      expect(tree.isSkillPrerequisiteMet('sanguine_vortex'), isTrue);
      expect(tree.canUpgradeSkill('sanguine_vortex'), isTrue);
      expect(tree.upgradeSkill('sanguine_vortex'), isTrue);
    });

    test('cycleCombatSpeed cycles 1.0 -> 1.5 -> 2.0 -> 3.0 -> 1.0 and toggleAutoCastCommanderSkills flips flag', () {
      final speedEngine = SpatialCombatEngine();
      expect(speedEngine.combatPacingSpeed, equals(1.0));
      speedEngine.cycleCombatSpeed();
      expect(speedEngine.combatPacingSpeed, equals(1.5));
      speedEngine.cycleCombatSpeed();
      expect(speedEngine.combatPacingSpeed, equals(2.0));
      speedEngine.cycleCombatSpeed();
      expect(speedEngine.combatPacingSpeed, equals(3.0));
      speedEngine.cycleCombatSpeed();
      expect(speedEngine.combatPacingSpeed, equals(1.0));

      expect(speedEngine.autoCastCommanderSkills, isFalse);
      speedEngine.toggleAutoCastCommanderSkills();
      expect(speedEngine.autoCastCommanderSkills, isTrue);
      speedEngine.toggleAutoCastCommanderSkills();
      expect(speedEngine.autoCastCommanderSkills, isFalse);
    });
  });
}
