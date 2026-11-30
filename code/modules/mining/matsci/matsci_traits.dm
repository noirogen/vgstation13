/*
 * MATERIAL SCIENCE: SECONDARY TRAITS
 *
 * One singleton datum per trait, stored in matsci_traits (id -> datum).
 * Traits are rolled when a material is generated and stored on it as trait ID -> strength.
 * Stat-modifier traits (soft, dense, crystalline) change the material's stats at that point.
 */

#define MATSCI_TRAIT_HAZARD "hazard"
#define MATSCI_TRAIT_POSITIVE "positive"
#define MATSCI_TRAIT_NEGATIVE "negative"
#define MATSCI_TRAIT_MIXED "mixed"

var/list/datum/matsci_trait/matsci_traits

/proc/matsci_get_traits()
	if(!matsci_traits)
		matsci_traits = list()
		for(var/path in subtypesof(/datum/matsci_trait))
			var/datum/matsci_trait/T = new path
			if(!T.id)
				continue
			matsci_traits[T.id] = T
	return matsci_traits

/proc/matsci_get_trait(var/id)
	var/list/traits = matsci_get_traits()
	return traits[id]

/datum/matsci_trait
	var/id
	var/name
	var/desc
	var/category = MATSCI_TRAIT_POSITIVE
	/// Usual material tier for this trait. Ignored for rolling weights if any_tier is set.
	var/tier = 1
	var/any_tier = FALSE
	/// Never rolled on materials below this tier (round-threatening traits are T3+ only).
	var/min_material_tier = 1
	/// Base rolling weight.
	var/weight = 10
	/// Trait IDs that can't appear on the same material.
	var/list/exclusive_with
	/// What the mining scanner says about an unresearched material with this trait.
	var/hint

/// Called once when a material is generated, after its stats are rolled. Only stat-modifier traits do anything here.
/datum/matsci_trait/proc/apply_stats(var/datum/material/procgen/M, var/strength)
	return

/datum/matsci_trait/proc/is_negative()
	return category == MATSCI_TRAIT_NEGATIVE

// ---------------- Hazard ----------------

/datum/matsci_trait/explosive
	id = "explosive"
	hint = "The scanner warns of unstable compounds."
	name = "Explosive"
	desc = "Small, capped blasts on hit, on thrown impact and when heated past its melting point."
	category = MATSCI_TRAIT_HAZARD
	tier = 3
	min_material_tier = 3

/datum/matsci_trait/toxic
	id = "toxic"
	hint = "The scanner flags trace toxins."
	name = "Toxic"
	desc = "Harmful to handle barehanded; weapons deal extra toxin damage."
	category = MATSCI_TRAIT_HAZARD
	tier = 1

/datum/matsci_trait/radioactive
	id = "radioactive"
	hint = "The scanner's radiation counter ticks."
	name = "Radioactive"
	desc = "Irradiates on hit and while held or worn; structures give off bursts like uranium walls."
	category = MATSCI_TRAIT_HAZARD
	tier = 2

/datum/matsci_trait/searing
	id = "searing"
	hint = "It's hot to the touch."
	name = "Searing"
	desc = "Weapons can set targets alight."
	category = MATSCI_TRAIT_HAZARD
	tier = 3

// ---------------- Positive ----------------

/datum/matsci_trait/charged
	id = "charged"
	hint = "It crackles with static."
	name = "Charged"
	desc = "Items with power cells recharge on their own, like self-charging energy guns."
	tier = 3

/datum/matsci_trait/luminous
	id = "luminous"
	hint = "It glows faintly."
	name = "Luminous"
	desc = "Glows in the material's colour."
	tier = 1

/datum/matsci_trait/lightweight
	id = "lightweight"
	hint = "It's lighter than it looks."
	name = "Lightweight"
	desc = "Clothing and armor made of it slow you less."
	tier = 2
	exclusive_with = list("heavy")

/datum/matsci_trait/self_repairing
	id = "self_repairing"
	hint = "Scratches on it seem to close up."
	name = "Self-repairing"
	desc = "Glass made of it slowly repairs itself while damaged."
	tier = 4

// ---------------- Negative ----------------

/datum/matsci_trait/heavy
	id = "heavy"
	hint = "It's heavier than it looks."
	name = "Heavy"
	desc = "Clothing and armor made of it slow the wearer."
	category = MATSCI_TRAIT_NEGATIVE
	tier = 1
	exclusive_with = list("lightweight")

/datum/matsci_trait/soft
	id = "soft"
	hint = "It dents under the scanner's probe."
	name = "Soft"
	desc = "Lower sharpness and armor."
	category = MATSCI_TRAIT_NEGATIVE
	tier = 1
	exclusive_with = list("dense")

/datum/matsci_trait/soft/apply_stats(var/datum/material/procgen/M, var/strength)
	M.sharpness_mod *= max(0.1, 1 - 0.2 * strength)
	M.armor_mod *= max(0.1, 1 - 0.2 * strength)

// ---------------- Mixed ----------------

/datum/matsci_trait/crystalline
	id = "crystalline"
	hint = "It has a crystalline structure."
	name = "Crystalline"
	desc = "Better base stats, but alloys poorly."
	category = MATSCI_TRAIT_MIXED
	tier = 2
	any_tier = TRUE

/datum/matsci_trait/crystalline/apply_stats(var/datum/material/procgen/M, var/strength)
	var/bonus = 1 + 0.1 * strength
	M.brunt_damage_mod *= bonus
	M.sharpness_mod *= bonus
	M.quality_mod *= bonus
	M.armor_mod *= bonus
	var/datum/matsci_settings/S = matsci_settings()
	M.alloyability = max(S.alloyability_floor, M.alloyability * (1 - S.crystalline_alloyability_loss * strength))

/datum/matsci_trait/dense
	id = "dense"
	hint = "It's very compact."
	name = "Dense"
	desc = "More blunt damage and armor, less sharpness."
	category = MATSCI_TRAIT_MIXED
	tier = 2
	any_tier = TRUE
	exclusive_with = list("soft")

/datum/matsci_trait/dense/apply_stats(var/datum/material/procgen/M, var/strength)
	M.brunt_damage_mod *= 1 + 0.15 * strength
	M.armor_mod *= 1 + 0.15 * strength
	M.sharpness_mod *= max(0.1, 1 - 0.15 * strength)

/datum/matsci_trait/phasic
	id = "phasic"
	hint = "It seems to blur at the edges."
	name = "Phasic"
	desc = "Behaves like phazon: on use, may cause an EMP or teleport the target or wielder, and may teleport itself away."
	category = MATSCI_TRAIT_MIXED
	tier = 4
