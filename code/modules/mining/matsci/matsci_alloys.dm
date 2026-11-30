/*
 * MATERIAL SCIENCE: ALLOYS
 *
 * An alloy is a procgen material (a /datum/material/procgen subtype), so it works anywhere procgen materials do. It's
 * made in the alloy furnace (matsci_alloy_furnace.dm) from 2-3 components, procgen or base materials, in a ratio
 * reduced to lowest terms. The same components in the same reduced ratio always give the same alloy.
 *
 * - Stats and melting point: an average of the components' weighted by share x alloyability.
 * - Alloyability: the components' average, weighted by share.
 * - Primary properties: those whose components make up at least alloy_primary_share. A base material counts as its own
 *   primary.
 * - Traits: those whose components make up at least a share rolled per trait when the alloy is first made, at the
 *   strongest component's strength. Some base materials count as having traits (base_material_traits).
 * - Tier: the highest component's. Researched if every component is (base materials always are).
 * - Named by the player when first made (or given a generated name). Sprites are picked like any procgen material's.
 * - Alloys can only be components themselves if realloying is on (allow_realloying).
 */

/// Recipe key -> alloy.
var/list/datum/material/procgen/alloy/matsci_alloys_by_key = list()

/datum/material/procgen/alloy
	name = "unknown alloy"
	/// Component material ID -> parts, reduced to lowest terms.
	var/list/components = list()
	/// Trait ID -> the share its components had to make up for it to carry over, rolled when the alloy was first made.
	var/list/trait_thresholds = list()

/// "2 parts runite, 1 part iron"
/datum/material/procgen/alloy/proc/recipe_text()
	var/list/parts = list()
	for(var/mat_id in components)
		var/datum/material/C = material_list[mat_id]
		var/count = components[mat_id]
		parts += "[count] part[count == 1 ? "" : "s"] [C ? lowertext(C.processed_name) : mat_id]"
	return english_list(parts)

/datum/material/procgen/alloy/examine_text()
	return "<span class='info'>An alloy of [recipe_text()].</span><br>" + ..()

/datum/material/procgen/alloy/report_text()
	return "<b>Alloy of:</b> [recipe_text()]<br>" + ..()

/datum/material/procgen/alloy/serialize()
	. = ..()
	.["alloy"] = TRUE
	.["components"] = components.Copy()
	.["trait_thresholds"] = trait_thresholds.Copy()

/datum/material/procgen/alloy/deserialize(var/list/data)
	..()
	var/list/comp = data["components"]
	components = comp ? comp.Copy() : list()
	var/list/thresholds = data["trait_thresholds"]
	trait_thresholds = thresholds ? thresholds.Copy() : list()

// ---------------- Component helpers (work for base and procgen materials) ----------------

/proc/matsci_is_alloy(var/datum/material/M)
	return istype(M, /datum/material/procgen/alloy)

/// A material's alloyability: 1 for base materials, and for procgen ones unless a trait changed it.
/proc/matsci_alloyability(var/datum/material/M)
	if(istype(M, /datum/material/procgen))
		var/datum/material/procgen/P = M
		return P.alloyability
	return 1

/proc/matsci_material_tier(var/datum/material/M)
	if(istype(M, /datum/material/procgen))
		var/datum/material/procgen/P = M
		return P.tier
	var/datum/matsci_settings/S = matsci_settings()
	var/tier = S.base_material_tiers[M.id]
	return isnum(tier) ? tier : 1

/proc/matsci_material_researched(var/datum/material/M)
	if(istype(M, /datum/material/procgen))
		var/datum/material/procgen/P = M
		return P.researched
	return TRUE

/proc/matsci_material_color(var/datum/material/M)
	if(istype(M, /datum/material/procgen))
		return M.color
	var/datum/matsci_settings/S = matsci_settings()
	var/list/rgb_list = S.primary_colors[M.id]
	if(rgb_list && rgb_list.len >= 3)
		return rgb(rgb_list[1], rgb_list[2], rgb_list[3])
	return M.color || "#808080"

/// Primary properties a component brings: a procgen material's own, or a base material itself.
/proc/matsci_material_primaries(var/datum/material/M)
	if(istype(M, /datum/material/procgen))
		var/datum/material/procgen/P = M
		return P.primaries.Copy()
	var/datum/matsci_settings/S = matsci_settings()
	return (M.id in S.base_material_tiers) ? list(M.id) : list()

/// Traits a component brings: trait ID -> strength.
/proc/matsci_material_traits(var/datum/material/M)
	if(istype(M, /datum/material/procgen))
		var/datum/material/procgen/P = M
		return P.traits.Copy()
	var/datum/matsci_settings/S = matsci_settings()
	var/list/base_traits = S.base_material_traits[M.id]
	return base_traits ? base_traits.Copy() : list()

/// Whether a material can go into the alloy furnace: any procgen material (alloys only with realloying on), or a base
/// material that procgen materials can resemble.
/proc/matsci_alloyable(var/datum/material/M)
	if(!M)
		return FALSE
	if(matsci_is_alloy(M))
		var/datum/matsci_settings/S = matsci_settings()
		return S.allow_realloying
	if(istype(M, /datum/material/procgen))
		return TRUE
	var/datum/matsci_settings/S = matsci_settings()
	return (M.id in S.base_material_tiers)

/// The material a sheet stack is made of, if the alloy furnace takes it: procgen sheets by their material, base sheets
/// by their exact type (so reinforced glass isn't glass).
/proc/matsci_alloy_sheet_material(var/obj/item/stack/sheet/S)
	if(!istype(S))
		return null
	var/mat_id = S.get_stack_material_id()
	if(mat_id)
		return matsci_get_material(mat_id)
	if(!material_list)
		initialize_materials()
	var/datum/matsci_settings/settings = matsci_settings()
	for(var/base_id in settings.base_material_tiers)
		var/datum/material/M = material_list[base_id]
		if(M && M.sheettype == S.type)
			return M
	return null

// ---------------- Recipes ----------------

/// Reduces parts (material ID -> parts) to lowest terms. Returns a new list.
/proc/matsci_reduce_ratio(var/list/parts)
	var/divisor = 0
	for(var/mat_id in parts)
		divisor = divisor ? Gcd(divisor, parts[mat_id]) : parts[mat_id]
	. = list()
	for(var/mat_id in parts)
		.[mat_id] = divisor ? parts[mat_id] / divisor : parts[mat_id]

/proc/matsci_total_parts(var/list/parts)
	. = 0
	for(var/mat_id in parts)
		. += parts[mat_id]

/// Key for a reduced recipe: components sorted by ID, so the order they were added in doesn't matter.
/proc/matsci_alloy_key(var/list/reduced)
	var/list/ids = list()
	for(var/mat_id in reduced)
		ids += mat_id
	ids = sortList(ids)
	var/list/pieces = list()
	for(var/mat_id in ids)
		pieces += "[mat_id]:[reduced[mat_id]]"
	return jointext(pieces, "|")

/// Why a recipe (material ID -> parts) can't be alloyed, or null if it can.
/proc/matsci_alloy_recipe_error(var/list/parts)
	var/datum/matsci_settings/S = matsci_settings()
	if(!material_list)
		initialize_materials()
	if(!parts || parts.len < 2)
		return "An alloy needs at least two materials."
	if(parts.len > S.alloy_max_components)
		return "An alloy can have at most [S.alloy_max_components] materials."
	for(var/mat_id in parts)
		var/count = parts[mat_id]
		if(!isnum(count) || count < 1 || round(count) != count)
			return "Each material needs a whole number of parts."
		var/datum/material/M = material_list[mat_id]
		if(!M)
			return "Unknown material."
		if(!matsci_alloyable(M))
			if(matsci_is_alloy(M))
				return "[M.name] is already an alloy, and can't be alloyed again."
			return "[M.processed_name] can't be alloyed."
	var/total = matsci_total_parts(matsci_reduce_ratio(parts))
	if(total > S.alloy_max_parts)
		return "That ratio has [total] parts once reduced; the most an alloy can have is [S.alloy_max_parts]."
	return null

/// The alloy this recipe makes, if it's been made before.
/proc/matsci_find_alloy(var/list/parts)
	return matsci_alloys_by_key[matsci_alloy_key(matsci_reduce_ratio(parts))]

// ---------------- Names ----------------

/// Tidies a player-entered alloy name: trimmed, single spaces, first letter capitalised.
/proc/matsci_clean_alloy_name(var/text)
	text = trim(strip_html_simple(text))
	while(findtext(text, "  "))
		text = replacetext(text, "  ", " ")
	return capitalize(text)

/// Why a (cleaned) name can't be used for an alloy, or null if it can.
/proc/matsci_alloy_name_error(var/name)
	var/datum/matsci_settings/S = matsci_settings()
	if(!name || length(name) < S.alloy_name_min_length)
		return "The name must be at least [S.alloy_name_min_length] characters long."
	if(length(name) > S.alloy_name_max_length)
		return "The name can be at most [S.alloy_name_max_length] characters long."
	for(var/i in 1 to length(name))
		var/c = text2ascii(name, i)
		var/letter = (c >= 65 && c <= 90) || (c >= 97 && c <= 122)
		if(!letter && c != 32 && c != 45 && c != 39) // Space, hyphen, apostrophe
			return "Names can only have letters, spaces, hyphens and apostrophes."
	if(matsci_name_taken(name))
		return "There's already a material called that."
	return null

// ---------------- Making alloys ----------------

/**
 * Makes and registers the alloy for a recipe (material ID -> parts). Returns the existing alloy if the recipe has been
 * made before, or null if the recipe is invalid. name must already be checked with matsci_alloy_name_error(); with no
 * name, one is generated.
 */
/// The colour an alloy of these parts gets: its components' colours blended by share.
/proc/matsci_alloy_color(var/list/parts)
	var/total = matsci_total_parts(parts)
	var/list/colours = list()
	for(var/mat_id in parts)
		var/datum/material/M = material_list[mat_id]
		if(M && total)
			colours[matsci_material_color(M)] += parts[mat_id] / total
	return matsci_blend_colors(colours) || "#808080"

/// The tier an alloy of these parts gets: its highest component's.
/proc/matsci_alloy_tier(var/list/parts)
	. = 1
	for(var/mat_id in parts)
		var/datum/material/M = material_list[mat_id]
		if(M)
			. = max(., matsci_material_tier(M))
	. = clamp(., 1, 4)

/proc/matsci_make_alloy(var/list/parts, var/name)
	if(matsci_alloy_recipe_error(parts))
		return null
	var/datum/material/procgen/alloy/existing = matsci_find_alloy(parts)
	if(existing)
		return existing
	var/datum/matsci_settings/S = matsci_settings()
	var/list/reduced = matsci_reduce_ratio(parts)
	var/total = matsci_total_parts(reduced)

	var/datum/material/procgen/alloy/A = new
	A.components = reduced

	// Stats: weighted by share x alloyability. Alloyability: weighted by share.
	var/list/stat_names = list("brunt_damage_mod", "sharpness_mod", "quality_mod", "armor_mod", "melt_temperature")
	var/list/sums = list()
	var/total_weight = 0
	var/alloyability = 0
	var/list/shares = list()
	var/list/primary_shares = list()
	var/list/trait_shares = list()
	var/list/trait_strengths = list()
	A.tier = matsci_alloy_tier(reduced)
	A.researched = TRUE
	for(var/mat_id in reduced)
		var/datum/material/M = material_list[mat_id]
		var/share = reduced[mat_id] / total
		shares[mat_id] = share
		var/weight = share * matsci_alloyability(M)
		total_weight += weight
		alloyability += share * matsci_alloyability(M)
		for(var/stat in stat_names)
			sums[stat] += M.vars[stat] * weight
		for(var/primary in matsci_material_primaries(M))
			primary_shares[primary] += share
		var/list/component_traits = matsci_material_traits(M)
		for(var/trait_id in component_traits)
			trait_shares[trait_id] += share
			trait_strengths[trait_id] = max(trait_strengths[trait_id], component_traits[trait_id])
		if(!matsci_material_researched(M))
			A.researched = FALSE
	for(var/stat in stat_names)
		A.vars[stat] = total_weight ? sums[stat] / total_weight : 1
	A.brunt_damage_mod = round(A.brunt_damage_mod, 0.01)
	A.sharpness_mod = round(A.sharpness_mod, 0.01)
	A.quality_mod = round(A.quality_mod, 0.01)
	A.armor_mod = round(A.armor_mod, 0.01)
	A.melt_temperature = round(A.melt_temperature)
	A.alloyability = round(alloyability, 0.01)

	A.primaries = list()
	for(var/primary in primary_shares)
		if(primary_shares[primary] >= S.alloy_primary_share)
			A.primaries += primary

	// Traits keep their strength; their stat effects are already in the components' stats, so they aren't applied again.
	A.traits = list()
	for(var/trait_id in trait_shares)
		if(!matsci_get_trait(trait_id))
			continue
		var/threshold = round(matsci_rand_between(S.alloy_trait_share_min, S.alloy_trait_share_max), 0.01)
		A.trait_thresholds[trait_id] = threshold
		if(trait_shares[trait_id] >= threshold)
			A.traits[trait_id] = trait_strengths[trait_id]

	A.value = matsci_calculate_value(A)
	A.color = matsci_alloy_color(reduced)
	matsci_pick_sprites(A)
	if(name)
		matsci_claim_name(name)
		A.name = name
	else
		A.name = matsci_generate_name(A)
	A.processed_name = A.name

	matsci_register_material(A)
	matsci_alloys_by_key[matsci_alloy_key(reduced)] = A
	return A

/// Marks alloys researched once all their components are. Call after researching a material.
/proc/matsci_update_alloy_research()
	for(var/key in matsci_alloys_by_key)
		var/datum/material/procgen/alloy/A = matsci_alloys_by_key[key]
		if(A.researched)
			continue
		var/all_known = TRUE
		for(var/mat_id in A.components)
			if(!matsci_material_researched(material_list[mat_id]))
				all_known = FALSE
				break
		if(all_known)
			A.researched = TRUE
