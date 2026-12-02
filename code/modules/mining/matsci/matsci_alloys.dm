/*
 * MATERIAL SCIENCE: ALLOYS
 *
 * An alloy is a procgen material (a /datum/material/procgen subtype), so it works anywhere procgen materials do. It's
 * made in the alloy furnace (matsci_alloy_furnace.dm) from two or more components, procgen or base materials, in a
 * ratio reduced to lowest terms (alloy_max_components and alloy_max_parts can cap them; 0, the default, is no limit).
 * The same components in the same reduced ratio always give the same alloy.
 *
 * - Stats and melting point: an average of the components' weighted by share x alloyability.
 * - Alloyability: the components' average, weighted by share.
 * - Primary properties: those whose components make up at least alloy_primary_share (or, if none does, the biggest),
 *   so every alloy resembles something. A base material counts as its own primary.
 * - Traits: each procgen material rolls a threshold for each of its traits when it's generated (trait_thresholds): the
 *   share of an alloy it must make up for the trait to carry over. A trait carries over if the components with it make
 *   up at least their thresholds averaged by share, at the strongest component's strength; the alloy keeps that averaged
 *   threshold as its own. Some base materials count as having traits (base_material_traits), with thresholds from
 *   base_material_trait_thresholds.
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

/datum/material/procgen/alloy/deserialize(var/list/data)
	..()
	var/list/comp = data["components"]
	components = comp ? comp.Copy() : list()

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

/// The stats rows of matsci_material_details(), in the order the alloy furnace window shows them.
/proc/matsci_details_stats(var/blunt, var/sharpness, var/quality, var/armor, var/alloyability, var/melt_temperature)
	return list(
		list("label" = "Blunt", "value" = blunt),
		list("label" = "Sharpness", "value" = sharpness),
		list("label" = "Quality", "value" = quality),
		list("label" = "Armor", "value" = armor),
		list("label" = "Alloyability", "value" = alloyability),
		list("label" = "Melts at", "value" = "[round(melt_temperature)]K"),
	)

/// A material's tier, stats, primaries and traits (with strength and the threshold, as a percentage, it needs to carry
/// into an alloy) as they count for alloying, for the alloy furnace window. Null for an unresearched procgen material.
/proc/matsci_material_details(var/datum/material/M)
	if(!M || !matsci_material_researched(M))
		return null
	var/list/stats = matsci_details_stats(M.brunt_damage_mod, M.sharpness_mod, M.quality_mod, M.armor_mod, matsci_alloyability(M), M.melt_temperature)
	var/list/resembles = list()
	for(var/mat_id in matsci_material_primaries(M))
		var/datum/material/base = material_list[mat_id]
		resembles += "[base ? lowertext(base.processed_name) : mat_id]like"
	var/list/traits = list()
	var/list/trait_strengths = matsci_material_traits(M)
	var/list/trait_thresholds = matsci_material_trait_thresholds(M)
	for(var/trait_id in trait_strengths)
		var/datum/matsci_trait/T = matsci_get_trait(trait_id)
		traits.Add(list(list(
			"name" = T ? T.name : trait_id,
			"strength" = trait_strengths[trait_id],
			"threshold" = round(trait_thresholds[trait_id] * 100),
		)))
	return list(
		"tier" = matsci_material_tier(M),
		"stats" = stats,
		"resembles" = english_list(resembles, "nothing"),
		"traits" = traits,
	)

/// A component's trait thresholds (trait ID -> share of an alloy it must make up for the trait to carry over): a procgen
/// material's own (an alloy's are its components' averaged), or a base material's from the settings.
/proc/matsci_material_trait_thresholds(var/datum/material/M)
	var/datum/matsci_settings/S = matsci_settings()
	var/default_threshold = round((S.alloy_trait_share_min + S.alloy_trait_share_max) / 2, 0.01)
	var/list/own
	if(istype(M, /datum/material/procgen))
		var/datum/material/procgen/P = M
		own = P.trait_thresholds
	else
		own = S.base_material_trait_thresholds[M.id]
	. = list()
	for(var/trait_id in matsci_material_traits(M))
		.[trait_id] = (own && isnum(own[trait_id])) ? own[trait_id] : default_threshold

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
	if(S.alloy_max_components > 0 && parts.len > S.alloy_max_components)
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
	if(S.alloy_max_parts > 0 && total > S.alloy_max_parts)
		return "That ratio has [total] parts once reduced; the most an alloy can have is [S.alloy_max_parts]."
	return null

/// Whether a recipe with this many components has room for another (alloy_max_components, 0 = no limit).
/proc/matsci_alloy_has_room(var/component_count)
	var/datum/matsci_settings/S = matsci_settings()
	return S.alloy_max_components <= 0 || component_count < S.alloy_max_components

/// Clamps a component's parts to 1 and alloy_max_parts (0 = no upper limit).
/proc/matsci_clamp_parts(var/parts)
	var/datum/matsci_settings/S = matsci_settings()
	parts = max(1, round(parts))
	return S.alloy_max_parts > 0 ? min(parts, S.alloy_max_parts) : parts

/// The alloy this recipe makes, if it's been made before.
/proc/matsci_find_alloy(var/list/parts)
	return matsci_alloys_by_key[matsci_alloy_key(matsci_reduce_ratio(parts))]

// ---------------- Standard alloys ----------------
// The ore processor's alloys (plasteel, reinforced glass...). A mix of base materials in one of its recipes' ratios makes
// that instead of a procgen alloy, at the ore processor's yield: making them any cheaper would let you duplicate the
// materials by recycling the sheets.

/datum/matsci_standard_alloy
	var/name
	/// The sheet type it makes.
	var/yieldtype
	/// Material ID -> sheets, in lowest terms.
	var/list/parts
	/// Sheets made from one set of parts.
	var/yield

var/list/datum/matsci_standard_alloy/matsci_standard_alloys

/// Every smelting recipe of two or more materials that makes sheets, in sheets rather than cm3.
/proc/matsci_get_standard_alloys()
	if(matsci_standard_alloys)
		return matsci_standard_alloys
	if(!material_list)
		initialize_materials()
	matsci_standard_alloys = list()
	for(var/recipe_type in typesof(/datum/smelting_recipe) - /datum/smelting_recipe)
		var/datum/smelting_recipe/R = new recipe_type
		if(R.ingredients.len < 2 || !ispath(R.yieldtype, /obj/item/stack/sheet))
			continue
		// The recipe makes one sheet; scale it up until every ingredient is a whole number of sheets
		var/list/sheets = list()
		for(var/mat_id in R.ingredients)
			var/datum/material/M = material_list[mat_id]
			if(!M || !M.cc_per_sheet)
				sheets = null
				break
			sheets[mat_id] = R.ingredients[mat_id] / M.cc_per_sheet
		if(!sheets)
			continue
		var/scale = 0
		for(var/k in 1 to 12)
			var/whole = TRUE
			for(var/mat_id in sheets)
				if(abs(sheets[mat_id] * k - round(sheets[mat_id] * k)) > 0.001)
					whole = FALSE
					break
			if(whole)
				scale = k
				break
		if(!scale)
			continue
		var/datum/matsci_standard_alloy/A = new
		A.name = R.name
		A.yieldtype = R.yieldtype
		A.parts = list()
		var/divisor = scale
		for(var/mat_id in sheets)
			A.parts[mat_id] = round(sheets[mat_id] * scale)
			divisor = Gcd(divisor, A.parts[mat_id])
		for(var/mat_id in A.parts)
			A.parts[mat_id] /= divisor
		A.yield = scale / divisor
		matsci_standard_alloys += A
	return matsci_standard_alloys

/// The standard alloy these parts (material ID -> parts) make, or null.
/proc/matsci_find_standard_alloy(var/list/parts)
	var/list/reduced = matsci_reduce_ratio(parts)
	for(var/datum/matsci_standard_alloy/A in matsci_get_standard_alloys())
		if(A.parts.len != reduced.len)
			continue
		var/match = TRUE
		for(var/mat_id in reduced)
			if(A.parts[mat_id] != reduced[mat_id])
				match = FALSE
				break
		if(match)
			return A
	return null

/// Sheets of the standard alloy a mix of its materials (material ID -> parts, in its ratio) makes.
/datum/matsci_standard_alloy/proc/sheets_from(var/list/mix)
	for(var/mat_id in mix)
		return yield * mix[mat_id] / parts[mat_id]
	return 0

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

/// Asks user to name a new alloy. Returns the name, "" to generate one, or null if they cancelled.
/proc/matsci_ask_alloy_name(var/mob/user)
	var/choice = tgui_alert(user, "This is a new alloy.", "New alloy", list("Name it", "Random name", "Cancel"))
	if(choice == "Random name")
		return ""
	if(choice != "Name it")
		return null
	var/datum/matsci_settings/S = matsci_settings()
	var/default_text = ""
	while(TRUE)
		var/text = tgui_input_text(user, "Name ([S.alloy_name_min_length]-[S.alloy_name_max_length] letters):", "New alloy", default_text, S.alloy_name_max_length, FALSE, FALSE)
		if(isnull(text))
			return null
		var/cleaned = matsci_clean_alloy_name(text)
		var/error = matsci_alloy_name_error(cleaned)
		if(!error)
			return cleaned
		to_chat(user, "<span class='warning'>[error]</span>")
		default_text = cleaned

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

/// What an alloy of these parts turns out like: list("stats" = stat var -> value (the four multipliers, melt_temperature
/// and alloyability), "tier", "researched", "primaries" = base material IDs, and for every trait any component has:
/// "trait_shares" = share of the alloy made of components with it, "trait_strengths" = the strongest of them,
/// "trait_thresholds" = their thresholds averaged by share, "traits" = the ones that carry over (share at least the
/// threshold) -> strength). Used to make alloys and to preview new ones, so the two always agree.
/proc/matsci_alloy_properties(var/list/parts)
	var/datum/matsci_settings/S = matsci_settings()
	var/list/reduced = matsci_reduce_ratio(parts)
	var/total = matsci_total_parts(reduced)
	// Stats: weighted by share x alloyability. Alloyability: weighted by share.
	var/list/stat_names = list("brunt_damage_mod", "sharpness_mod", "quality_mod", "armor_mod", "melt_temperature")
	var/list/sums = list()
	var/total_weight = 0
	var/alloyability = 0
	var/list/primary_shares = list()
	var/list/trait_shares = list()
	var/list/trait_strengths = list()
	var/list/threshold_sums = list()
	var/researched = TRUE
	for(var/mat_id in reduced)
		var/datum/material/M = material_list[mat_id]
		if(!M || !total)
			continue
		var/share = reduced[mat_id] / total
		var/weight = share * matsci_alloyability(M)
		total_weight += weight
		alloyability += share * matsci_alloyability(M)
		for(var/stat in stat_names)
			sums[stat] += M.vars[stat] * weight
		for(var/primary in matsci_material_primaries(M))
			primary_shares[primary] += share
		var/list/component_traits = matsci_material_traits(M)
		var/list/component_thresholds = matsci_material_trait_thresholds(M)
		for(var/trait_id in component_traits)
			if(!matsci_get_trait(trait_id))
				continue
			trait_shares[trait_id] += share
			trait_strengths[trait_id] = max(trait_strengths[trait_id], component_traits[trait_id])
			threshold_sums[trait_id] += share * component_thresholds[trait_id]
		if(!matsci_material_researched(M))
			researched = FALSE
	var/list/stats = list()
	for(var/stat in stat_names)
		var/value = total_weight ? sums[stat] / total_weight : 1
		stats[stat] = stat == "melt_temperature" ? round(value) : round(value, 0.01)
	stats["alloyability"] = round(alloyability, 0.01)
	var/list/primaries = list()
	var/top_primary
	for(var/primary in primary_shares)
		if(primary_shares[primary] >= S.alloy_primary_share)
			primaries += primary
		if(!top_primary || primary_shares[primary] > primary_shares[top_primary])
			top_primary = primary
	if(!primaries.len && top_primary) // Every alloy resembles something: the components' biggest primary if none is big enough
		primaries += top_primary
	var/list/trait_thresholds = list()
	var/list/traits = list()
	for(var/trait_id in trait_shares)
		trait_thresholds[trait_id] = round(threshold_sums[trait_id] / trait_shares[trait_id], 0.01)
		if(trait_shares[trait_id] >= trait_thresholds[trait_id])
			traits[trait_id] = trait_strengths[trait_id]
	return list(
		"stats" = stats,
		"tier" = matsci_alloy_tier(reduced),
		"researched" = researched,
		"primaries" = primaries,
		"trait_shares" = trait_shares,
		"trait_strengths" = trait_strengths,
		"trait_thresholds" = trait_thresholds,
		"traits" = traits,
	)

/proc/matsci_make_alloy(var/list/parts, var/name)
	if(matsci_alloy_recipe_error(parts) || matsci_find_standard_alloy(parts))
		return null
	var/datum/material/procgen/alloy/existing = matsci_find_alloy(parts)
	if(existing)
		return existing
	var/list/reduced = matsci_reduce_ratio(parts)
	var/list/properties = matsci_alloy_properties(reduced)

	var/datum/material/procgen/alloy/A = new
	A.components = reduced
	var/list/stats = properties["stats"]
	for(var/stat in stats)
		A.vars[stat] = stats[stat]
	A.tier = properties["tier"]
	A.researched = properties["researched"]
	A.primaries = properties["primaries"]

	// Traits keep their strength; their stat effects are already in the components' stats, so they aren't applied again.
	// The alloy's own thresholds (for re-alloying it) are its components' averaged.
	var/list/traits = properties["traits"]
	var/list/thresholds = properties["trait_thresholds"]
	A.traits = traits.Copy()
	A.trait_thresholds = list()
	for(var/trait_id in A.traits)
		A.trait_thresholds[trait_id] = thresholds[trait_id]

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

/// The alloy furnace's preview of a new alloy, in matsci_material_details() form, with every trait any component has:
/// its share of the mix, the threshold it needs and whether it carries over. Null if any component is unresearched.
/proc/matsci_alloy_preview_details(var/list/parts)
	var/list/properties = matsci_alloy_properties(parts)
	if(!properties["researched"])
		return null
	var/list/stats = properties["stats"]
	var/list/resembles = list()
	for(var/mat_id in properties["primaries"])
		var/datum/material/base = material_list[mat_id]
		resembles += "[base ? lowertext(base.processed_name) : mat_id]like"
	var/list/trait_shares = properties["trait_shares"]
	var/list/trait_strengths = properties["trait_strengths"]
	var/list/trait_thresholds = properties["trait_thresholds"]
	var/list/carried = properties["traits"]
	var/list/rows = list()
	for(var/trait_id in trait_shares)
		var/datum/matsci_trait/T = matsci_get_trait(trait_id)
		rows.Add(list(list(
			"name" = T.name,
			"strength" = trait_strengths[trait_id],
			"threshold" = round(trait_thresholds[trait_id] * 100),
			"share" = round(trait_shares[trait_id] * 100),
			"carries" = (trait_id in carried),
		)))
	return list(
		"tier" = properties["tier"],
		"stats" = matsci_details_stats(stats["brunt_damage_mod"], stats["sharpness_mod"], stats["quality_mod"], stats["armor_mod"], stats["alloyability"], stats["melt_temperature"]),
		"resembles" = english_list(resembles, "nothing"),
		"traits" = rows,
	)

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
