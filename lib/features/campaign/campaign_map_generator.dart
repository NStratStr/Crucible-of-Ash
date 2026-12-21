import '../../core/combat_math.dart';
import 'campaign_node.dart';

class CampaignMapGenerator {
  /// Generates a curated, connected campaign trail across chapters.
  static List<CampaignNode> generateCuratedCampaign([int chapter = 1]) {
    return generateCampaignForChapter(chapter);
  }

  /// Required Sculptor level to enter a given Campaign Chapter:
  /// Ch.1 = Lv.1, Ch.2 = Lv.10, Ch.3 = Lv.20, Ch.4 = Lv.30, Ch.5 = Lv.40.
  static int requiredSculptorLevelForChapter(int chapter) {
    if (chapter <= 1) return 1;
    return (chapter - 1) * 10;
  }

  /// Generates the DAG expedition map for the specified chapter.
  static List<CampaignNode> generateCampaignForChapter(int chapter) {
    switch (chapter) {
      case 2:
        return _generateChapter2();
      case 3:
        return _generateChapter3();
      case 4:
        return _generateChapter4();
      case 5:
        return _generateChapter5();
      case 1:
      default:
        return _generateChapter1();
    }
  }

  // ===========================================================================
  // CHAPTER 1: THE ASHEN PERIMETER (Depth 0 to 4)
  // ===========================================================================
  static List<CampaignNode> _generateChapter1() {
    return [
      // Depth 0: Incursion
      const CampaignNode(
        id: 'node_0_a',
        depth: 0,
        verticalRatio: 0.35,
        type: CampaignNodeType.skirmish,
        name: 'Ashen Outpost',
        description: 'Vanguard scouts defending the perimeter under scorching ember winds.',
        nextNodeIds: ['node_1_a', 'node_1_b'],
        isReachable: true,
        rewardIchor: 100,
        rewardOre: 20,
        scoutedAffinities: [Archetype.juggernaut, Archetype.marksman],
        hazard: CampaignHazardType.ashenEmberStorm,
        customThumbnailAsset: 'assets/images/ashen_trail_desolation.jpg',
      ),
      const CampaignNode(
        id: 'node_0_b',
        depth: 0,
        verticalRatio: 0.65,
        type: CampaignNodeType.skirmish,
        name: 'Sunken Trench',
        description: 'Blighted beasts prowling through the mud under ember gale gusts.',
        nextNodeIds: ['node_1_b', 'node_1_c'],
        isReachable: true,
        rewardIchor: 100,
        rewardOre: 25,
        scoutedAffinities: [Archetype.skirmisher, Archetype.occultist],
        hazard: CampaignHazardType.ashenEmberStorm,
        customThumbnailAsset: 'assets/images/feral_warhound.jpg',
      ),

      // Depth 1: Scouting & Sacrifice
      const CampaignNode(
        id: 'node_1_a',
        depth: 1,
        verticalRatio: 0.20,
        type: CampaignNodeType.altar,
        name: 'Crucible Siphon Altar',
        description: 'Ancient stone altar dripping with essence, sheltered from the storm.',
        nextNodeIds: ['node_2_a'],
        rewardIchor: 200,
        rewardOre: 15,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/blood_altar_sigil.jpg',
      ),
      const CampaignNode(
        id: 'node_1_b',
        depth: 1,
        verticalRatio: 0.50,
        type: CampaignNodeType.skirmish,
        name: 'Fallen Caravan',
        description: 'Ambushed scavengers guarding cursed relics in an ember vortex.',
        nextNodeIds: ['node_2_a', 'node_2_b'],
        rewardIchor: 150,
        rewardOre: 35,
        scoutedAffinities: [Archetype.assassin, Archetype.support],
        hazard: CampaignHazardType.ashenEmberStorm,
      ),
      const CampaignNode(
        id: 'node_1_c',
        depth: 1,
        verticalRatio: 0.80,
        type: CampaignNodeType.crypt,
        name: 'Chained Sarcophagus',
        description: 'Crypt seal containing lost generational lore.',
        nextNodeIds: ['node_2_b'],
        rewardIchor: 250,
        rewardOre: 40,
        rewardSigils: 1,
        hazard: CampaignHazardType.none,
      ),

      // Depth 2: Divergence
      const CampaignNode(
        id: 'node_2_a',
        depth: 2,
        verticalRatio: 0.35,
        type: CampaignNodeType.elite,
        name: 'Abyssal Juggernaut',
        description: 'Heavily armored titan wielding an iron slab in the storm eye.',
        nextNodeIds: ['node_3_a', 'node_3_teleport', 'node_3_b'],
        rewardIchor: 350,
        rewardOre: 60,
        rewardSigils: 1,
        scoutedAffinities: [Archetype.juggernaut, Archetype.occultist],
        hazard: CampaignHazardType.ashenEmberStorm,
        customThumbnailAsset: 'assets/images/ironclad_dreadnought.jpg',
      ),
      const CampaignNode(
        id: 'node_2_b',
        depth: 2,
        verticalRatio: 0.65,
        type: CampaignNodeType.skirmish,
        name: 'Ravenwood Thicket',
        description: 'Flock of winged skirmishers swooping low amidst burning brush.',
        nextNodeIds: ['node_3_a', 'node_3_teleport', 'node_3_b'],
        rewardIchor: 180,
        rewardOre: 30,
        scoutedAffinities: [Archetype.skirmisher, Archetype.marksman],
        hazard: CampaignHazardType.ashenEmberStorm,
      ),

      // Depth 3: Sanctuary, Teleport Stone, or Scouting Spire
      const CampaignNode(
        id: 'node_3_a',
        depth: 3,
        verticalRatio: 0.22,
        type: CampaignNodeType.restHaven,
        name: 'Smoldering Haven',
        description: 'Rest threshold to bind wounds or refine armaments.',
        nextNodeIds: ['node_4_boss'],
        rewardIchor: 100,
        rewardOre: 20,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/bone_campfire.jpg',
      ),
      const CampaignNode(
        id: 'node_3_teleport',
        depth: 3,
        verticalRatio: 0.50,
        type: CampaignNodeType.teleportStone,
        name: 'Runic Teleport Stone',
        description: 'Safe runic extraction circle. Leave the delve now with 100% of accumulated loot or press on to the Boss.',
        nextNodeIds: ['node_4_boss'],
        rewardIchor: 0,
        rewardOre: 0,
        hazard: CampaignHazardType.none,
      ),
      const CampaignNode(
        id: 'node_3_b',
        depth: 3,
        verticalRatio: 0.78,
        type: CampaignNodeType.watchtower,
        name: 'Obsidian Spire',
        description: 'Scout upcoming Titan weak points or harvest supplies.',
        nextNodeIds: ['node_4_boss'],
        rewardIchor: 150,
        rewardOre: 50,
        hazard: CampaignHazardType.none,
      ),

      // Depth 4: Chapter Gatekeeper Boss
      const CampaignNode(
        id: 'node_4_boss',
        depth: 4,
        verticalRatio: 0.50,
        type: CampaignNodeType.boss,
        name: 'Gorgoroth, Sovereign of the Pyre',
        description: 'The Slag-Armored Chapter Warlord towering over the Ashen Rift in a raging fire vortex.',
        nextNodeIds: [],
        rewardIchor: 800,
        rewardOre: 120,
        rewardSigils: 2,
        scoutedAffinities: [Archetype.juggernaut, Archetype.occultist, Archetype.assassin],
        hazard: CampaignHazardType.ashenEmberStorm,
        customThumbnailAsset: 'assets/images/gorgoroth_the_flayed.png',
      ),
    ];
  }

  // ===========================================================================
  // CHAPTER 2: THE SUNKEN NECROPOLIS (Depth 0 to 5)
  // ===========================================================================
  static List<CampaignNode> _generateChapter2() {
    return [
      // Depth 0: Sunken Perimeter
      const CampaignNode(
        id: 'ch2_0_a',
        depth: 0,
        verticalRatio: 0.35,
        type: CampaignNodeType.skirmish,
        name: 'Gate of Sunken Bones',
        description: 'Barrow guards patrol the submerged causeway shrouded in necrotic miasma.',
        nextNodeIds: ['ch2_1_a', 'ch2_1_b'],
        isReachable: true,
        rewardIchor: 140,
        rewardOre: 30,
        scoutedAffinities: [Archetype.occultist, Archetype.skirmisher],
        hazard: CampaignHazardType.miasmaMire,
        customThumbnailAsset: 'assets/images/gothic_arch_battlefield.jpg',
      ),
      const CampaignNode(
        id: 'ch2_0_b',
        depth: 0,
        verticalRatio: 0.65,
        type: CampaignNodeType.skirmish,
        name: 'Poison Mire',
        description: 'Venomous prowlers stalking the brackish wetlands.',
        nextNodeIds: ['ch2_1_b', 'ch2_1_c'],
        isReachable: true,
        rewardIchor: 140,
        rewardOre: 35,
        scoutedAffinities: [Archetype.assassin, Archetype.support],
        hazard: CampaignHazardType.miasmaMire,
        customThumbnailAsset: 'assets/images/plague_occultist.jpg',
      ),

      // Depth 1: Ancient Altars
      const CampaignNode(
        id: 'ch2_1_a',
        depth: 1,
        verticalRatio: 0.20,
        type: CampaignNodeType.altar,
        name: 'Blood Sigil Monolith',
        description: 'Pulsing monolith radiating sanguine energies.',
        nextNodeIds: ['ch2_2_a'],
        rewardIchor: 250,
        rewardOre: 25,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/blood_altar_sigil.jpg',
      ),
      const CampaignNode(
        id: 'ch2_1_b',
        depth: 1,
        verticalRatio: 0.50,
        type: CampaignNodeType.skirmish,
        name: 'Catacomb Ambush',
        description: 'Reanimated duelists guarding flooded crypt passages.',
        nextNodeIds: ['ch2_2_a', 'ch2_2_b'],
        rewardIchor: 180,
        rewardOre: 40,
        scoutedAffinities: [Archetype.juggernaut, Archetype.assassin],
        hazard: CampaignHazardType.miasmaMire,
      ),
      const CampaignNode(
        id: 'ch2_1_c',
        depth: 1,
        verticalRatio: 0.80,
        type: CampaignNodeType.crypt,
        name: 'Defiled Vault',
        description: 'Sealed reliquary holding preserved progenitor remains.',
        nextNodeIds: ['ch2_2_b'],
        rewardIchor: 300,
        rewardOre: 50,
        rewardSigils: 1,
        hazard: CampaignHazardType.none,
      ),

      // Depth 2: Elite Clash
      const CampaignNode(
        id: 'ch2_2_a',
        depth: 2,
        verticalRatio: 0.35,
        type: CampaignNodeType.elite,
        name: 'Ironclad Dreadnought',
        description: 'Unstoppable armored juggernaut forged in cursed iron.',
        nextNodeIds: ['ch2_3_a', 'ch2_3_b'],
        rewardIchor: 450,
        rewardOre: 80,
        rewardSigils: 1,
        scoutedAffinities: [Archetype.juggernaut, Archetype.marksman],
        hazard: CampaignHazardType.miasmaMire,
        customThumbnailAsset: 'assets/images/ironclad_dreadnought.jpg',
      ),
      const CampaignNode(
        id: 'ch2_2_b',
        depth: 2,
        verticalRatio: 0.65,
        type: CampaignNodeType.skirmish,
        name: 'Ghoul Warrens',
        description: 'Ravenous ghouls swarming from crumbling tombs.',
        nextNodeIds: ['ch2_3_b', 'ch2_3_c'],
        rewardIchor: 220,
        rewardOre: 45,
        scoutedAffinities: [Archetype.skirmisher, Archetype.occultist],
        hazard: CampaignHazardType.miasmaMire,
      ),

      // Depth 3: Repose & Omen
      const CampaignNode(
        id: 'ch2_3_a',
        depth: 3,
        verticalRatio: 0.25,
        type: CampaignNodeType.restHaven,
        name: 'Sanctuary of Embers',
        description: 'A secluded fire sanctum shielded from necrotic blight.',
        nextNodeIds: ['ch2_4_a'],
        rewardIchor: 150,
        rewardOre: 30,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/bone_campfire.jpg',
      ),
      const CampaignNode(
        id: 'ch2_3_b',
        depth: 3,
        verticalRatio: 0.50,
        type: CampaignNodeType.watchtower,
        name: "Seer's Sconce",
        description: 'Unveils the upcoming witch coven and chapter apex.',
        nextNodeIds: ['ch2_4_a', 'ch2_4_b'],
        rewardIchor: 200,
        rewardOre: 60,
        hazard: CampaignHazardType.none,
      ),
      const CampaignNode(
        id: 'ch2_3_c',
        depth: 3,
        verticalRatio: 0.75,
        type: CampaignNodeType.crypt,
        name: 'Forgotten Mausoleum',
        description: 'A massive sarcophagus vibrating with dark focus.',
        nextNodeIds: ['ch2_4_b'],
        rewardIchor: 350,
        rewardOre: 50,
        rewardSigils: 1,
        hazard: CampaignHazardType.none,
      ),

      // Depth 4: Pre-Boss Gauntlet
      const CampaignNode(
        id: 'ch2_4_a',
        depth: 4,
        verticalRatio: 0.35,
        type: CampaignNodeType.elite,
        name: 'Abyssal Witch Coven',
        description: 'Master sorceresses channeling corrosive rot miasma.',
        nextNodeIds: ['ch2_5_boss'],
        rewardIchor: 550,
        rewardOre: 90,
        rewardSigils: 1,
        scoutedAffinities: [Archetype.occultist, Archetype.support],
        hazard: CampaignHazardType.miasmaMire,
        customThumbnailAsset: 'assets/images/plague_occultist.jpg',
      ),
      const CampaignNode(
        id: 'ch2_4_b',
        depth: 4,
        verticalRatio: 0.65,
        type: CampaignNodeType.skirmish,
        name: 'Plague Cistern',
        description: 'Elite archers guarding the inner necrotic reservoir.',
        nextNodeIds: ['ch2_5_boss'],
        rewardIchor: 260,
        rewardOre: 50,
        scoutedAffinities: [Archetype.marksman, Archetype.assassin],
        hazard: CampaignHazardType.miasmaMire,
      ),

      // Depth 5: Chapter 2 Boss
      const CampaignNode(
        id: 'ch2_5_boss',
        depth: 5,
        verticalRatio: 0.50,
        type: CampaignNodeType.boss,
        name: 'The Sunken Lich King',
        description: 'Master of the drowned catacombs with dark soul-siphoning incantations.',
        nextNodeIds: [],
        rewardIchor: 1200,
        rewardOre: 180,
        rewardSigils: 3,
        scoutedAffinities: [Archetype.juggernaut, Archetype.occultist, Archetype.assassin],
        hazard: CampaignHazardType.miasmaMire,
        customThumbnailAsset: 'assets/images/plague_occultist.jpg',
      ),
    ];
  }

  // ===========================================================================
  // CHAPTER 3: THE ABYSSAL RIFT (Depth 0 to 6)
  // ===========================================================================
  static List<CampaignNode> _generateChapter3() {
    return [
      // Depth 0: The Brimstone Threshold
      const CampaignNode(
        id: 'ch3_0_a',
        depth: 0,
        verticalRatio: 0.35,
        type: CampaignNodeType.skirmish,
        name: 'Brimstone Causeway',
        description: 'Molten earth fractured by colossal footsteps amidst void tears.',
        nextNodeIds: ['ch3_1_a', 'ch3_1_b'],
        isReachable: true,
        rewardIchor: 180,
        rewardOre: 40,
        scoutedAffinities: [Archetype.juggernaut, Archetype.support],
        hazard: CampaignHazardType.voidDistortion,
        customThumbnailAsset: 'assets/images/volcanic_chasm_battlefield.jpg',
      ),
      const CampaignNode(
        id: 'ch3_0_b',
        depth: 0,
        verticalRatio: 0.65,
        type: CampaignNodeType.skirmish,
        name: 'Void Rift Chasm',
        description: 'Stalkers slipping through planar tears.',
        nextNodeIds: ['ch3_1_b', 'ch3_1_c'],
        isReachable: true,
        rewardIchor: 180,
        rewardOre: 45,
        scoutedAffinities: [Archetype.occultist, Archetype.marksman],
        hazard: CampaignHazardType.voidDistortion,
        customThumbnailAsset: 'assets/images/realm_overworld_map.jpg',
      ),

      // Depth 1: Blood Altars & Crypts
      const CampaignNode(
        id: 'ch3_1_a',
        depth: 1,
        verticalRatio: 0.20,
        type: CampaignNodeType.altar,
        name: 'Altar of Soul Tithe',
        description: 'A monument demanding vital essence for dark boons.',
        nextNodeIds: ['ch3_2_a'],
        rewardIchor: 300,
        rewardOre: 35,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/blood_altar_sigil.jpg',
      ),
      const CampaignNode(
        id: 'ch3_1_b',
        depth: 1,
        verticalRatio: 0.50,
        type: CampaignNodeType.skirmish,
        name: 'Wraith Marsh',
        description: 'Incorporeal specters haunting the dark mist.',
        nextNodeIds: ['ch3_2_a', 'ch3_2_b'],
        rewardIchor: 220,
        rewardOre: 50,
        scoutedAffinities: [Archetype.assassin, Archetype.skirmisher],
        hazard: CampaignHazardType.voidDistortion,
      ),
      const CampaignNode(
        id: 'ch3_1_c',
        depth: 1,
        verticalRatio: 0.80,
        type: CampaignNodeType.crypt,
        name: 'Tomb of the Ancient Pureblood',
        description: 'Chamber enclosing a pristine generational seed.',
        nextNodeIds: ['ch3_2_b'],
        rewardIchor: 400,
        rewardOre: 60,
        rewardSigils: 2,
        hazard: CampaignHazardType.none,
      ),

      // Depth 2: High Threat Clashes
      const CampaignNode(
        id: 'ch3_2_a',
        depth: 2,
        verticalRatio: 0.35,
        type: CampaignNodeType.elite,
        name: 'Harbinger of Ruin',
        description: 'Fierce winged beast with devastating aerial dives.',
        nextNodeIds: ['ch3_3_a', 'ch3_3_b'],
        rewardIchor: 600,
        rewardOre: 100,
        rewardSigils: 2,
        scoutedAffinities: [Archetype.skirmisher, Archetype.marksman],
        hazard: CampaignHazardType.voidDistortion,
        customThumbnailAsset: 'assets/images/feral_warhound.jpg',
      ),
      const CampaignNode(
        id: 'ch3_2_b',
        depth: 2,
        verticalRatio: 0.65,
        type: CampaignNodeType.skirmish,
        name: 'Void Stalker Den',
        description: 'Pack of shadow beasts hungry for pureblood flesh.',
        nextNodeIds: ['ch3_3_b', 'ch3_3_c'],
        rewardIchor: 260,
        rewardOre: 60,
        scoutedAffinities: [Archetype.assassin, Archetype.occultist],
        hazard: CampaignHazardType.voidDistortion,
      ),

      // Depth 3: Rest & Revelation
      const CampaignNode(
        id: 'ch3_3_a',
        depth: 3,
        verticalRatio: 0.25,
        type: CampaignNodeType.restHaven,
        name: 'Hallowed Bone Pyre',
        description: 'Sanctuary of burning bone ash to forge or mend vessels.',
        nextNodeIds: ['ch3_4_a'],
        rewardIchor: 200,
        rewardOre: 40,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/bone_campfire.jpg',
      ),
      const CampaignNode(
        id: 'ch3_3_b',
        depth: 3,
        verticalRatio: 0.50,
        type: CampaignNodeType.watchtower,
        name: 'Astral Spire',
        description: 'Peers into the core of the Chapter 3 World Titan.',
        nextNodeIds: ['ch3_4_a', 'ch3_4_b'],
        rewardIchor: 250,
        rewardOre: 80,
        hazard: CampaignHazardType.none,
      ),
      const CampaignNode(
        id: 'ch3_3_c',
        depth: 3,
        verticalRatio: 0.75,
        type: CampaignNodeType.crypt,
        name: 'Crypt of Forgotten Kings',
        description: 'Royal tomb guarded by eternal deathless champions.',
        nextNodeIds: ['ch3_4_b'],
        rewardIchor: 450,
        rewardOre: 70,
        rewardSigils: 2,
        hazard: CampaignHazardType.none,
      ),

      // Depth 4: Eclipse Citadel
      const CampaignNode(
        id: 'ch3_4_a',
        depth: 4,
        verticalRatio: 0.35,
        type: CampaignNodeType.elite,
        name: 'Archon of the Eclipse',
        description: 'Master of void and necrotic sorcery.',
        nextNodeIds: ['ch3_5_a', 'ch3_5_b'],
        rewardIchor: 700,
        rewardOre: 120,
        rewardSigils: 2,
        scoutedAffinities: [Archetype.occultist, Archetype.support],
        hazard: CampaignHazardType.voidDistortion,
        customThumbnailAsset: 'assets/images/ironclad_dreadnought.jpg',
      ),
      const CampaignNode(
        id: 'ch3_4_b',
        depth: 4,
        verticalRatio: 0.65,
        type: CampaignNodeType.altar,
        name: 'Chamber of Sacrifice',
        description: 'The final altar demanding the ultimate blood covenant.',
        nextNodeIds: ['ch3_5_b'],
        rewardIchor: 350,
        rewardOre: 50,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/blood_altar_sigil.jpg',
      ),

      // Depth 5: Final Haven & Threshold
      const CampaignNode(
        id: 'ch3_5_a',
        depth: 5,
        verticalRatio: 0.35,
        type: CampaignNodeType.restHaven,
        name: 'The Last Haven',
        description: 'Final respite before the World Titan Sovereign.',
        nextNodeIds: ['ch3_6_boss'],
        rewardIchor: 200,
        rewardOre: 40,
        hazard: CampaignHazardType.none,
        customThumbnailAsset: 'assets/images/bone_campfire.jpg',
      ),
      const CampaignNode(
        id: 'ch3_5_b',
        depth: 5,
        verticalRatio: 0.65,
        type: CampaignNodeType.watchtower,
        name: 'Titan Watchpoint',
        description: 'Scout the Titan Sovereign and harvest battle provisions.',
        nextNodeIds: ['ch3_6_boss'],
        rewardIchor: 300,
        rewardOre: 90,
        hazard: CampaignHazardType.none,
      ),

      // Depth 6: Pinnacle Boss
      const CampaignNode(
        id: 'ch3_6_boss',
        depth: 6,
        verticalRatio: 0.50,
        type: CampaignNodeType.boss,
        name: 'The Ashen World Titan Sovereign',
        description: 'The Primordial World Titan awakened at maximum cataclysmic fury.',
        nextNodeIds: [],
        rewardIchor: 2000,
        rewardOre: 250,
        rewardSigils: 4,
        scoutedAffinities: [Archetype.juggernaut, Archetype.skirmisher, Archetype.occultist],
        hazard: CampaignHazardType.voidDistortion,
        customThumbnailAsset: 'assets/images/ironclad_dreadnought.jpg',
      ),
    ];
  }

  // ===========================================================================
  // CHAPTER 4: THE OBSIDIAN VAULTS (Requires Lv. 30)
  // ===========================================================================
  static List<CampaignNode> _generateChapter4() {
    return _generateChapter3()
        .map(
          (n) => CampaignNode(
            id: n.id.replaceFirst('ch3_', 'ch4_'),
            depth: n.depth,
            verticalRatio: n.verticalRatio,
            type: n.type,
            name: n.type == CampaignNodeType.boss
                ? 'Obsidian Vault Archon'
                : '${n.name} (Ch.4)',
            description: n.description,
            nextNodeIds: n.nextNodeIds.map((id) => id.replaceFirst('ch3_', 'ch4_')).toList(),
            rewardIchor: (n.rewardIchor * 1.4).round(),
            rewardOre: (n.rewardOre * 1.4).round(),
            rewardSigils: n.rewardSigils,
            scoutedAffinities: n.scoutedAffinities,
            hazard: n.hazard,
            customThumbnailAsset: n.customThumbnailAsset,
          ),
        )
        .toList();
  }

  // ===========================================================================
  // CHAPTER 5: THE ASHEN THRONE (Requires Lv. 40)
  // ===========================================================================
  static List<CampaignNode> _generateChapter5() {
    return _generateChapter3()
        .map(
          (n) => CampaignNode(
            id: n.id.replaceFirst('ch3_', 'ch5_'),
            depth: n.depth,
            verticalRatio: n.verticalRatio,
            type: n.type,
            name: n.type == CampaignNodeType.boss
                ? 'Sovereign of the Ashen Throne'
                : '${n.name} (Ch.5)',
            description: n.description,
            nextNodeIds: n.nextNodeIds.map((id) => id.replaceFirst('ch3_', 'ch5_')).toList(),
            rewardIchor: (n.rewardIchor * 1.8).round(),
            rewardOre: (n.rewardOre * 1.8).round(),
            rewardSigils: n.rewardSigils + (n.type == CampaignNodeType.boss ? 2 : 0),
            scoutedAffinities: n.scoutedAffinities,
            hazard: n.hazard,
            customThumbnailAsset: n.customThumbnailAsset,
          ),
        )
        .toList();
  }
}
