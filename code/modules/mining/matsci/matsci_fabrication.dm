// Making things from procgen materials in the protolathe (matsci_protolathe.dm): which materials can stand in for which,
// and what that does to the result.

/// Base material IDs a procgen material can replace in a design.
/proc/matsci_replaceable_materials()
	var/datum/matsci_settings/S = matsci_settings()
	return S.base_material_tiers

/// Researched procgen materials that can replace base_id, best tier first.
/proc/matsci_replacement_options(var/base_id)
	. = list()
	if(!(base_id in matsci_replaceable_materials()))
		return
	for(var/tier in 4 to 1 step -1)
		for(var/datum/material/procgen/M in matsci_materials)
			if(M.tier == tier && M.researched && M.has_primary(base_id))
				. += M

/proc/matsci_valid_replacement(var/base_id, var/repl_id)
	var/datum/material/procgen/M = matsci_get_material(repl_id)
	return M && M.researched && M.has_primary(base_id) && (base_id in matsci_replaceable_materials())

/// Which vars scale with which material stat, by family. Subtypes are included. Inverse vars are better when lower.
/// list(type, var name, stat var name, inverse)
var/list/matsci_scaling_table = list(
	list(/obj/item/weapon/cell, "maxcharge", "quality_mod", FALSE),
	list(/obj/item/weapon/gun/energy, "charge_cost", "quality_mod", TRUE),
	list(/obj/item/clothing, "armor", "armor_mod", FALSE),
	list(/obj/item/weapon/reagent_containers/glass, "volume", "quality_mod", FALSE),
)
/// How the scaled vars are named in the material analyzer's item breakdown.
var/list/matsci_scaling_labels = list(
	"maxcharge" = "Max charge",
	"charge_cost" = "Energy per shot",
	"armor" = "Armor",
	"volume" = "Volume",
)

/// Stat var name -> multiplier for something made from design D with these replacements. Each replacement's stat is
/// compared with the base material it replaced, weighted by that material's share of the design's cost.
/proc/matsci_stat_multipliers(var/datum/design/D, var/list/replacements)
	var/list/mults = list("brunt_damage_mod" = 1, "sharpness_mod" = 1, "quality_mod" = 1, "armor_mod" = 1)
	var/total = 0
	for(var/M in D.materials)
		if(copytext(M, 1, 2) == "$")
			total += D.materials[M]
	if(total <= 0)
		return mults
	for(var/base_id in replacements)
		var/datum/material/procgen/R = matsci_get_material(replacements[base_id])
		var/datum/material/base = material_list[base_id]
		if(!R || !base || !D.materials[base_id])
			continue
		var/share = D.materials[base_id] / total
		for(var/stat in mults)
			var/base_stat = base.vars[stat]
			if(base_stat)
				mults[stat] += share * (R.vars[stat] / base_stat - 1)
	var/datum/matsci_settings/S = matsci_settings()
	for(var/stat in mults)
		mults[stat] = clamp(mults[stat], S.scaling_min, S.scaling_max)
	return mults

/// Scales O's family vars (matsci_scaling_table) by the stat multipliers. Returns what changed, for the material
/// analyzer: a list of list(label, old value, new value).
/proc/matsci_scale_item(var/obj/O, var/list/mults)
	var/datum/matsci_settings/S = matsci_settings()
	var/list/changes = list()
	for(var/list/entry in matsci_scaling_table)
		if(!istype(O, entry[1]))
			continue
		var/var_name = entry[2]
		var/mult = mults[entry[3]]
		if(!mult || mult == 1)
			continue
		if(entry[4])
			mult = 1 / mult
		var/value = O.vars[var_name]
		var/label = matsci_scaling_labels[var_name] || var_name
		if(islist(value))
			var/list/L = value
			for(var/key in L)
				if(isnum(L[key]))
					var/old = L[key]
					L[key] = matsci_scaled_value(old, mult, var_name == "armor" ? S.scaled_armor_cap : null)
					if(L[key] != old)
						changes.Add(list(list("[label] ([key])", old, L[key])))
		else if(isnum(value))
			O.vars[var_name] = matsci_scaled_value(value, mult)
			if(O.vars[var_name] != value)
				changes.Add(list(list(label, value, O.vars[var_name])))
	// Keep dependent values in step
	if(istype(O, /obj/item/weapon/cell))
		var/obj/item/weapon/cell/C = O
		C.charge = min(round(C.charge * mults["quality_mod"]), C.maxcharge)
	if(istype(O, /obj/item/weapon/reagent_containers/glass))
		var/obj/item/weapon/reagent_containers/glass/G = O
		if(G.reagents)
			G.reagents.maximum_volume = G.volume
	if(istype(O, /obj/item/weapon/gun/energy) && mults["quality_mod"] != 1)
		matsci_fit_gun_cell(O)
	return changes

/// Makes an energy gun's cell hold a whole number of shots at its (scaled) charge cost, so its charge icon reads empty
/// when it can't fire. Rounds to the nearest whole shot.
/proc/matsci_fit_gun_cell(var/obj/item/weapon/gun/energy/G)
	var/obj/item/weapon/cell/cell = G.power_supply
	if(!cell || G.charge_cost <= 0)
		return
	var/shots = max(1, round(cell.maxcharge / G.charge_cost, 1))
	cell.maxcharge = G.charge_cost * shots
	cell.charge = clamp(G.charge_cost * round(cell.charge / G.charge_cost, 1), 0, cell.maxcharge)
	G.update_icon()

/// Blends colours by weight: colours is colour -> weight.
/proc/matsci_blend_colors(var/list/colours)
	var/total = 0
	var/r = 0
	var/g = 0
	var/b = 0
	for(var/colour in colours)
		var/list/rgb = ReadRGB(colour)
		var/weight = colours[colour]
		if(!rgb || weight <= 0)
			continue
		r += rgb[1] * weight
		g += rgb[2] * weight
		b += rgb[3] * weight
		total += weight
	if(total <= 0)
		return null
	return rgb(round(r / total), round(g / total), round(b / total))

/proc/matsci_scaled_value(var/value, var/mult, var/cap)
	var/scaled = round(value * mult, 1)
	if(value > 0)
		scaled = max(1, scaled)
	if(cap && scaled > value)
		scaled = min(scaled, max(value, cap))
	return scaled

/// Applies replacement materials to something the protolathe just made from design D: material record, name, tint
/// (and projectile colour for guns), material, traits and scaled stats. Does nothing if nothing was replaced.
/// Named after every replacement material (best first), or the best only if name_all is FALSE.
/proc/matsci_apply_fabrication(var/obj/O, var/datum/design/D, var/list/replacements, var/name_all = TRUE)
	if(!O || !replacements || !replacements.len)
		return
	// Material record: what was made of a base material is now made of its replacement, sheet for sheet
	if(O.materials)
		for(var/base_id in replacements)
			var/datum/material/procgen/R = matsci_get_material(replacements[base_id])
			var/datum/material/base = material_list[base_id]
			var/amount = O.materials.getAmount(base_id)
			if(!R || !base || amount <= 0)
				continue
			O.materials.removeAmount(base_id, amount)
			O.materials.addAmount(R.id, round(amount * R.cc_per_sheet / max(1, base.cc_per_sheet)))
	// Each replacement material's share of the design's cost (one material can replace several base materials)
	var/list/shares = list()
	var/list/traits = list()
	for(var/base_id in replacements)
		var/datum/material/procgen/R = matsci_get_material(replacements[base_id])
		if(!R)
			continue
		matsci_merge_traits(traits, R.traits)
		shares[R] += D.materials[base_id]
	if(!shares.len)
		return
	// Best first: highest tier, then the larger share of the cost
	var/list/ordered = list()
	for(var/datum/material/procgen/R in shares)
		var/position = ordered.len + 1
		for(var/i in 1 to ordered.len)
			var/datum/material/procgen/other = ordered[i]
			if(R.tier > other.tier || (R.tier == other.tier && shares[R] > shares[other]))
				position = i
				break
		ordered.Insert(position, R)
	var/datum/material/procgen/best = ordered[1]
	if(name_all)
		var/list/names = list()
		for(var/datum/material/procgen/R in ordered)
			names += lowertext(R.name)
		O.name = "[jointext(names, "-")] [O.name]"
	else
		O.name = "[lowertext(best.name)] [O.name]"
	// Tinted with the materials' colours, blended by share; guns shoot that colour too
	var/list/colours = list()
	for(var/datum/material/procgen/R in shares)
		if(R.color)
			colours[R.color] += shares[R]
	var/tint = matsci_blend_colors(colours)
	if(tint)
		O.color = tint
		if(istype(O, /obj/item/weapon/gun))
			var/obj/item/weapon/gun/G = O
			G.projectile_color = tint
	O.material_type = best
	var/list/mults = matsci_stat_multipliers(D, replacements)
	var/list/changes = matsci_scale_item(O, mults)
	var/datum/component/matsci_traits/C = matsci_attach_traits(O, traits, tint || best.color)
	if(!C && (changes.len || istype(O, /obj/item/weapon/stock_parts)))
		C = O.add_component(/datum/component/matsci_traits, list(), tint || best.color)
	if(C)
		C.stat_changes = changes
		if(istype(O, /obj/item/weapon/stock_parts))
			C.efficiency = mults["quality_mod"]
