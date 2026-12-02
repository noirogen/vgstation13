/*
 * MATERIAL SCIENCE: SETTINGS
 *
 * Every tunable number for procedurally generated materials lives here, so it can be changed live
 * with View Variables (debug the global matsci_settings_datum) and tested with the admin reroll verb.
 *
 * Lists indexed by tier are plain lists where list[tier] is the value for that tier (1 to 4).
 * Always fetch this through matsci_settings(): asteroid ore is placed during world boot,
 * before anything else gets a chance to create it.
 */

var/datum/matsci_settings/matsci_settings_datum

/proc/matsci_settings()
	if(!matsci_settings_datum)
		matsci_settings_datum = new /datum/matsci_settings
	return matsci_settings_datum

/datum/matsci_settings
	// ---------------- Asteroid round set ----------------
	var/asteroid_count_min = 3
	var/asteroid_count_max = 6
	/// One material of each of these tiers is always generated.
	var/list/asteroid_guaranteed_tiers = list(1, 2, 3)
	/// Weights for the remaining slots, indexed by tier.
	var/list/asteroid_tier_weights = list(50, 30, 15, 3)
	/// mineralSpawnChance pools that get the asteroid's procgen materials added to them. Other pools (snow, clown, mecha...) are left alone.
	var/list/asteroid_pools = list("random", "random_safe", "random_high")

	// ---------------- Planet sets ----------------
	var/planet_new_min = 2
	var/planet_new_max = 4
	/// Materials reused from anything already generated this round (asteroid or earlier planets).
	var/planet_reuse_min = 0
	var/planet_reuse_max = 2
	/// Planets roll better tiers than the asteroid. Indexed by tier.
	var/list/planet_tier_weights = list(35, 35, 20, 10)
	/// Planet veins are this many times the asteroid vein band (rolled per material, per planet).
	var/planet_vein_mult_min = 0.5
	var/planet_vein_mult_max = 1.5
	/// Multiplier on spawn weights for procgen ores on planets.
	var/planet_spawn_weight_mult = 1
	/// Planet type -> weight boosts for compatible primaries and traits. A boost, never a restriction.
	var/list/planet_biases = list(
		/datum/planet_type/lava = list("primaries" = list(MAT_PLASMA = 3), "traits" = list("explosive" = 3, "searing" = 3)),
		/datum/planet_type/snow = list("primaries" = list(MAT_GLASS = 3, MAT_DIAMOND = 2), "traits" = list("crystalline" = 3)),
		/datum/planet_type/desert = list("primaries" = list(MAT_GOLD = 3, MAT_SILVER = 2), "traits" = list("lightweight" = 2, "searing" = 1.5)),
		/datum/planet_type/jungle = list("primaries" = list(), "traits" = list("toxic" = 3, "luminous" = 2, "self_repairing" = 1.5)),
		/datum/planet_type/urban = list("primaries" = list(MAT_URANIUM = 3), "traits" = list("radioactive" = 3, "heavy" = 2, "toxic" = 1.5)),
		/datum/planet_type/xeno = list("primaries" = list(MAT_PHAZON = 3, MAT_PLASMA = 1.5), "traits" = list("phasic" = 3, "luminous" = 2)),
		/datum/planet_type/beach = list("primaries" = list(MAT_GLASS = 3), "traits" = list("luminous" = 1.5)),
		/datum/planet_type/grass = list("primaries" = list(MAT_IRON = 2), "traits" = list("dense" = 1.5)),
	)

	// ---------------- Veins ----------------
	/// Ore spawn weight per procgen material, indexed by tier. Base asteroid pool totals ~107 (iron 50, plasma 25...).
	var/list/spawn_weight_by_tier = list(8, 3, 1, 0.3)
	/// Max spread chance per tier (iron/plasma are 25, gold/silver/uranium/diamond 10). Min is half of this.
	var/list/vein_spread_max_by_tier = list(25, 10, 8, 6)
	/// Hard cap on any procgen spread chance. Spreading is recursive, so high values can flood a z-level.
	var/vein_spread_cap = 30
	/// Ore per mined turf. Same as every base ore.
	var/ore_per_turf = 5
	var/fortune_multiplier = 2

	// ---------------- Stats ----------------
	/// Blunt, sharpness, quality and armor multipliers are rolled between these, indexed by tier.
	var/list/stat_floor_by_tier = list(0.4, 0.6, 0.8, 1.0)
	var/list/stat_ceiling_by_tier = list(1.3, 1.6, 2.0, 2.6)
	/// Rolled stats are rounded to this step.
	var/stat_step = 0.05
	/// Melting point bands in Kelvin, indexed by tier. Each tier's min and max are above the previous tier's.
	/// Keep max below TEMPERATURE_WELDER / 0.9 (3866K) so nothing is unsmithable.
	var/list/melt_min_by_tier = list(1100, 1250, 1400, 1600)
	var/list/melt_max_by_tier = list(2000, 2500, 3200, 3800)

	// ---------------- Primary properties ----------------
	/// Base materials a procgen material can resemble, and the tier each counts as.
	var/list/base_material_tiers = list(
		MAT_IRON = 1,
		MAT_GLASS = 1,
		MAT_PLASMA = 2,
		MAT_URANIUM = 2,
		MAT_GOLD = 2,
		MAT_SILVER = 2,
		MAT_DIAMOND = 3,
		MAT_PHAZON = 4,
	)
	/// Weights for having 1 or 2 primary properties. Every rolled material resembles at least one base material; only
	/// admins can make one that resembles nothing.
	var/list/primary_count_weights = list(95, 5)
	/// Allow two-primary hybrids.
	var/allow_hybrids = TRUE
	/// Weight multiplier by tier distance (list[1] = same tier, list[4] = three tiers apart).
	var/list/primary_tier_affinity = list(4, 1.5, 0.5, 0.15)

	// ---------------- Secondary traits ----------------
	/// Weights for having 0 to 3 traits, per material tier (list[tier][count+1]).
	var/list/trait_count_weights = list(
		list(50, 35, 12, 3),
		list(35, 40, 20, 5),
		list(20, 40, 30, 10),
		list(10, 35, 35, 20),
	)
	/// Weight multiplier by distance between trait tier and material tier. No cap: far tiers are just unlikely.
	var/list/trait_tier_affinity = list(4, 1.5, 0.5, 0.15)
	/// Extra weight multiplier for negative traits, indexed by material tier (drawbacks are common low, rare high).
	var/list/negative_trait_mult_by_tier = list(2, 1.2, 0.6, 0.3)
	/// Trait strength range, indexed by material tier. Negative traits use the mirrored tier (T1 gets T4's range).
	var/list/trait_strength_min_by_tier = list(0.5, 0.7, 0.9, 1.1)
	var/list/trait_strength_max_by_tier = list(1.0, 1.2, 1.5, 1.8)

	// ---------------- Alloying ----------------
	/// Lets alloys go into the alloy furnace as components. Admins toggle it from the Matsci Panel.
	var/allow_realloying = FALSE
	/// An alloy has at least 2 components, and at most this many (0 = no limit).
	var/alloy_max_components = 0
	/// Cap on an alloy's total parts, after reducing the ratio (4:6 is 2:3, 5 parts). 0 = no limit.
	var/alloy_max_parts = 0
	/// Alloyability weights a component's stats in an alloy's average. Every material's is 1 unless a trait changes it.
	/// Crystalline lowers it by this fraction per point of strength, down to alloyability_floor.
	var/crystalline_alloyability_loss = 0.25
	var/alloyability_floor = 0.2
	/// A primary property carries over if the components that have it make up at least this share of the alloy.
	/// Base materials count as their own primary.
	var/alloy_primary_share = 0.3
	/// Each procgen material rolls, for each of its traits, the share of an alloy it has to make up for that trait to carry
	/// over (its threshold), between these. In an alloy, a trait carries over, at its strongest component's strength, if
	/// the components that have it make up at least their thresholds averaged by share.
	var/alloy_trait_share_min = 0.2
	var/alloy_trait_share_max = 0.6
	/// Base materials count as having these traits (trait -> strength) when alloyed...
	var/list/base_material_traits = list(
		MAT_URANIUM = list("radioactive" = 1),
		MAT_PLASMA = list("toxic" = 1),
		MAT_PHAZON = list("phasic" = 1),
	)
	/// ...with these thresholds (trait -> share). Any trait missing from here uses the middle of the range above.
	var/list/base_material_trait_thresholds = list(
		MAT_URANIUM = list("radioactive" = 0.4),
		MAT_PLASMA = list("toxic" = 0.4),
		MAT_PHAZON = list("phasic" = 0.4),
	)
	/// Player-chosen alloy names: length limits.
	var/alloy_name_min_length = 3
	var/alloy_name_max_length = 24
	/// Alloy furnace: time per part made, with tier 1 micro lasers, times the alloy's tier multiplier.
	var/alloy_time_per_part = 1 SECONDS
	var/list/alloy_tier_time_mult = list(1, 1.25, 1.5, 2)
	/// Alloy furnace storage: sheets per matter bin, times the bin's rating.
	var/alloy_storage_per_bin = 50
	/// Crucible (alloying in a forge): sheets it holds.
	var/crucible_capacity = 50
	/// Each forge tick (2 seconds) it closes this much of the gap to the forge's heat, and once out loses this much of
	/// the gap to room temperature (quenching it in water cools it at once).
	var/crucible_heat_rate = 0.15
	var/crucible_cool_rate = 0.1
	/// The alloy can be broken out once the crucible is below this temperature (K).
	var/crucible_cool_temperature = 400
	/// Sheet sprite the alloy furnace previews a new alloy's colour on (its real sprite is picked when it's first made).
	var/alloy_preview_sheet = "sheet-silver"

	// ---------------- Sheet crafting ----------------
	/// Glass-primary variants (windows, windoors, table doors, glass floors) get the glass version's health times
	/// (material armor / glass armor) times (material quality / glass quality). Each ratio is clamped to this range.
	var/glass_stat_ratio_min = 0.5
	var/glass_stat_ratio_max = 2
	/// Health healed per process tick by the self-repairing trait, times the trait's strength.
	var/self_repair_per_tick = 1

	// ---------------- Research ----------------
	/// Material analyzer scan time with tier 1 parts, before the material's tier multiplier.
	var/analyzer_scan_time = 20 SECONDS
	/// Scan time multiplier by material tier.
	var/list/analyzer_tier_time_mult = list(1, 1.5, 2, 3)
	/// Tech levels on the printed report, by material tier: the R&D reward, given by the destructive analyzer.
	var/list/report_materials_level_by_tier = list(2, 3, 5, 6)
	/// Extra tech on the report for each primary property, at (material tier + 1).
	var/list/report_primary_tech = list(
		MAT_IRON = Tc_ENGINEERING,
		MAT_GLASS = Tc_ENGINEERING,
		MAT_PLASMA = Tc_PLASMATECH,
		MAT_URANIUM = Tc_POWERSTORAGE,
		MAT_GOLD = Tc_PROGRAMMING,
		MAT_SILVER = Tc_MAGNETS,
		MAT_DIAMOND = Tc_COMBAT,
		MAT_PHAZON = Tc_BLUESPACE,
	)
	/// Field readings from the mining scanner on unresearched materials. Primary property hints; trait hints are on the traits.
	var/list/primary_hints = list(
		MAT_IRON = "It has a faint metallic sheen.",
		MAT_GLASS = "It's faintly translucent.",
		MAT_PLASMA = "It gives off a faint purple shimmer.",
		MAT_URANIUM = "It's faintly warm.",
		MAT_GOLD = "It has a soft yellow lustre.",
		MAT_SILVER = "It has a bright white lustre.",
		MAT_DIAMOND = "It glitters, and barely scratches.",
		MAT_PHAZON = "Its outline seems to flicker.",
	)
	/// A stat at or above this reads as high in field readings, at or below stat_hint_low as low.
	var/stat_hint_high = 1.4
	var/stat_hint_low = 0.7

	// ---------------- Dynamic protolathe ----------------
	/// Stat multipliers on items made with replacement materials are clamped to this range.
	var/scaling_min = 0.5
	var/scaling_max = 2
	/// Armor values raised by scaling stop here (or at the item's own value if that's higher).
	var/scaled_armor_cap = 90

	// ---------------- Trait effects ----------------
	/// Seconds between effects of the same trait on the same object.
	var/trait_cooldown = 3 SECONDS
	var/explosive_cooldown = 30 SECONDS
	/// Explosive chances, times trait strength.
	var/explosive_hit_chance = 5
	var/explosive_throw_chance = 15
	var/explosive_heat_chance = 20
	/// Explosive blast: light impact radius (plus 1 at strength explosive_big_strength or more) and flash radius. Never heavy or devastating.
	var/explosive_light_range = 1
	var/explosive_big_strength = 1.5
	var/explosive_flash_range = 3
	/// Toxin damage per hit, per barehanded pickup and per passive tick (every 2 seconds held barehanded), times strength.
	var/toxic_hit_damage = 3
	var/toxic_touch_damage = 2
	var/toxic_held_damage = 0.5
	/// Radiation per hit and per passive tick (every 2 seconds held or worn), times strength. Structures burst like uranium walls.
	var/radioactive_hit_rads = 6
	var/radioactive_held_rads = 1
	var/radioactive_burst_rads = 12
	var/radioactive_burst_range = 3
	/// Searing: chance per hit and fire stacks added, times strength.
	var/searing_chance = 25
	var/searing_fire_stacks = 2
	/// Charged: objects with a cell recharge all the time, wherever they are.
	/// Energy guns work like the captain's antique laser: one shot's worth (charge_cost) every (this many 2-second ticks
	/// / strength). The antique laser recharges every 4 ticks.
	var/charged_recharge_ticks = 4
	/// Cells, and other things with a cell, work like the RTG power cell: this much charge every 2-second tick, times
	/// strength. The RTG cell gives 100.
	var/charged_cell_rate = 50
	/// Luminous: light range and power at strength 1.
	var/luminous_range = 2
	var/luminous_power = 1
	/// Heavy adds to worn slowdown (a multiplier, 1 = none), times strength. Lightweight removes this fraction of any
	/// slowdown above 1, times strength.
	var/heavy_slowdown = 0.1
	var/lightweight_slowdown_fraction = 0.3
	/// Phasic: chance per use, times strength (phazon uses 5 x item quality).
	var/phasic_chance = 5

	// ---------------- Coins ----------------
	/// Coin credit value by sheet value, interpolated between these points (taken from the base coins).
	var/list/coin_value_curve = list(
		list(0.2, 0.01),
		list(1, 0.04),
		list(6, 0.35),
		list(50, 1),
	)

	// ---------------- Economy ----------------
	/// Value per sheet before stat quality, indexed by tier. For scale: iron 0.2, plasma 1, gold/silver 6, diamond/phazon 50.
	var/list/value_by_tier = list(0.5, 4, 20, 40)
	/// Added per non-negative trait, indexed by the trait's tier, times its strength.
	var/list/trait_value_by_tier = list(0.5, 1, 3, 6)

	// ---------------- Sprites ----------------
	/// Greyscale mineral sprites (tinted with the material's colour), as state -> shape: ores in icons/obj/matsci/ores.dmi,
	/// sheets in icons/obj/matsci/sheets.dmi, rock overlays and their "embed-" states in icons/turf/matsci/mine_overlays.dmi.
	/// Each material picks its ore, sheet and rock overlay sprites separately, at random; sprites of the material's own
	/// shape are sprite_shape_weight times as likely. Rock overlays use the "embed-" state of the same mineral for the
	/// mining scanner's rockernaut sprite, or embed_fallback if it has none.
	var/list/ore_sprites = list(
		"ore-iron" = "metallic", "ore-uranium" = "metallic", "ore-gold" = "metallic", "ore-silver" = "metallic", "ore-adamantine" = "metallic",
		"ore-plasma" = "crystalline", "ore-diamond" = "crystalline", "ore-phazon" = "crystalline",
	)
	var/list/sheet_sprites = list(
		"sheet-iron" = "metallic", "sheet-uranium" = "metallic", "sheet-gold" = "metallic", "sheet-silver" = "metallic", "sheet-adamantine" = "metallic", "sheet-mythril" = "metallic",
		"sheet-plasma" = "crystalline", "sheet-diamond" = "crystalline", "sheet-phazon" = "crystalline",
	)
	var/list/overlay_sprites = list(
		"overlay-iron" = "metallic", "overlay-uranium" = "metallic", "overlay-gold" = "metallic", "overlay-silver" = "metallic", "overlay-adamantine" = "metallic",
		"overlay-plasma" = "crystalline", "overlay-diamond" = "crystalline", "overlay-phazon" = "crystalline",
	)
	var/embed_fallback = "embed-iron"
	/// Wall sprite set (states "<set>0"-"<set>15" and "<set>fwall_*" in icons/turf/matsci/walls.dmi) for each sheet sprite: a material's
	/// walls look like the walls of the mineral its sheets look like. Adamantine and mythril have no walls of their own.
	var/list/wall_sprites = list(
		"sheet-iron" = "wall-iron",
		"sheet-plasma" = "wall-plasma",
		"sheet-uranium" = "wall-uranium",
		"sheet-gold" = "wall-gold",
		"sheet-silver" = "wall-silver",
		"sheet-diamond" = "wall-diamond",
		"sheet-phazon" = "wall-phazon",
		"sheet-adamantine" = "wall-iron",
		"sheet-mythril" = "wall-silver",
	)
	var/wall_sprite_fallback = "wall-silver"
	/// How much likelier a sprite of the material's own shape is than any other.
	var/sprite_shape_weight = 3
	/// A material's shape: from its traits first, then its primaries, else the default.
	var/default_sprite_shape = "metallic"
	/// Primary property -> shape.
	var/list/primary_sprite_shapes = list(
		MAT_GLASS = "crystalline",
		MAT_DIAMOND = "crystalline",
		MAT_PLASMA = "crystalline",
		MAT_PHAZON = "crystalline",
	)
	/// Trait -> shape. Takes priority over primaries.
	var/list/trait_sprite_shapes = list(
		"crystalline" = "crystalline",
	)

	// ---------------- Colours ----------------
	/// Primary property -> list(r, g, b). Hybrids blend; materials with no primary get a random colour.
	var/list/primary_colors = list(
		MAT_IRON = list(140, 140, 140),
		MAT_GLASS = list(165, 216, 230),
		MAT_PLASMA = list(155, 48, 255),
		MAT_URANIUM = list(76, 175, 80),
		MAT_GOLD = list(255, 215, 0),
		MAT_SILVER = list(192, 192, 192),
		MAT_DIAMOND = list(185, 242, 255),
		MAT_PHAZON = list(94, 42, 132),
	)
	/// Each RGB channel is shifted by up to this much, so materials with the same primary still look different.
	var/color_jitter = 45

	// ---------------- Names ----------------
	/// Suffix -> weight. Names are 1-2 roots plus one of these.
	var/list/name_suffixes = list("ium" = 5, "anium" = 2, "ite" = 4, "ine" = 2, "ide" = 1, "on" = 1)
	/// Chance (percent) of using two roots instead of one.
	var/two_root_chance = 35
	/// Chance (percent) that a root is taken from the generic list even when the material has properties.
	var/generic_root_chance = 20
	/// Shorter names are rerolled.
	var/name_min_length = 5
	/// Real element and mineral names the generator could produce by accident. Never used.
	var/list/name_blocklist = list(
		"argon", "barium", "boron", "carbon", "cerium", "curium", "ferrite", "fluorite", "hematite", "lithium", "magnesium",
		"neon", "osmium", "pyrite", "radium", "radon", "selenium", "siderite", "silicon", "sodium", "thorium", "xenon",
	)
	// Roots should end in a consonant, so they join cleanly with the suffixes.
	var/list/primary_syllables = list(
		MAT_IRON = list("fer", "stahl", "hemat", "mag", "sider"),
		MAT_GLASS = list("vitr", "hyal", "silic", "clar", "spec"),
		MAT_PLASMA = list("plas", "phor", "viol", "flux", "pyr"),
		MAT_URANIUM = list("urn", "rad", "nuc", "thor", "cer"),
		MAT_GOLD = list("aur", "chrys", "sol", "or", "mid"),
		MAT_SILVER = list("arg", "lun", "sel", "ster", "alb"),
		MAT_DIAMOND = list("adam", "carb", "kryst", "diam", "lith"),
		MAT_PHAZON = list("phaz", "zon", "void", "warp", "phen"),
	)
	var/list/trait_syllables = list(
		"explosive" = list("fulm", "bur", "deton"),
		"toxic" = list("tox", "ven", "mias"),
		"radioactive" = list("gam", "becq", "cur"),
		"searing" = list("ign", "scor", "cal"),
		"charged" = list("volt", "elec", "amper"),
		"luminous" = list("lux", "phos", "glim"),
		"lightweight" = list("aer", "lev", "plum"),
		"self_repairing" = list("viv", "reg", "rest"),
		"heavy" = list("grav", "bar", "pond"),
		"soft" = list("mol", "len", "tal"),
		"crystalline" = list("cryst", "quar", "geod"),
		"dense" = list("dens", "comp", "osm"),
		"phasic" = list("phas", "shift", "blink"),
	)
	var/list/generic_syllables = list("bel", "cor", "dra", "kel", "mor", "nex", "ral", "tor", "ves", "zar", "ost", "quel", "rin", "tal", "bor", "sar")
