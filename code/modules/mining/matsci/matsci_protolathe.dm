// Material replacements in the protolathe. Any base material in a design (iron, glass, plasma...) can be swapped for a
// researched procgen material that resembles it, sheet for sheet. Each queued design keeps the replacements it was
// queued with (the fabricator's queue options). What comes out is named after, tinted with and scaled by its
// replacements (matsci_apply_fabrication()).
//
// Set up from the R&D console: the protolathe's extra screen, "Material Replacements".

/obj/machinery/r_n_d/fabricator/protolathe
	/// Base material ID -> procgen material ID, used when not asking every time.
	var/list/default_replacements = list()
	/// Ask which materials to use whenever a design is queued.
	var/ask_materials = FALSE
	/// Name what's made after its highest-tier replacement only, not all of them.
	var/best_material_name_only = FALSE

/// The procgen material that replaces base_id in this set of replacements, or null.
/obj/machinery/r_n_d/fabricator/protolathe/proc/replacement_material(var/base_id, var/list/replacements)
	if(!replacements)
		return null
	return matsci_get_material(replacements[base_id])

/// The default replacements that apply to design D.
/obj/machinery/r_n_d/fabricator/protolathe/proc/default_replacements_for(var/datum/design/D)
	. = list()
	for(var/base_id in D.materials)
		var/repl_id = default_replacements[base_id]
		if(repl_id && matsci_valid_replacement(base_id, repl_id))
			.[base_id] = repl_id

/// Label for a replacement option: name, tier and traits.
/proc/matsci_option_label(var/datum/material/procgen/M)
	var/list/traits = M.trait_names()
	return "[M.name] (tier [M.tier][traits.len ? "; [english_list(traits)]" : ""])"

/// Asks user for a replacement for each replaceable material in D. Null if they cancel.
/obj/machinery/r_n_d/fabricator/protolathe/proc/ask_replacements(var/datum/design/D, var/mob/user)
	. = list()
	for(var/base_id in D.materials)
		var/list/options = matsci_replacement_options(base_id)
		if(!options.len)
			continue
		var/datum/material/base = materials.getMaterial(base_id)
		var/keep = "[base.processed_name] (no replacement)"
		var/list/choices = list(keep)
		for(var/datum/material/procgen/M in options)
			choices[matsci_option_label(M)] = M.id
		var/default_choice = keep
		var/datum/material/procgen/default_M = replacement_material(base_id, default_replacements_for(D))
		if(default_M)
			default_choice = matsci_option_label(default_M)
		var/choice = input(user, "Make \the [D.name]'s [lowertext(base.processed_name)] from:", name, default_choice) as null|anything in choices
		if(!choice)
			return null
		if(choice != keep)
			.[base_id] = choices[choice]

/// How much of the material that fills base_id's slot this design takes, after any replacement.
/obj/machinery/r_n_d/fabricator/protolathe/proc/slot_cost(var/datum/design/D, var/base_id, var/list/replacements)
	var/cost = get_resource_cost_w_coeff(D, base_id)
	var/datum/material/procgen/R = replacement_material(base_id, replacements)
	if(!R)
		return cost
	var/datum/material/base = materials.getMaterial(base_id)
	return round(cost * R.cc_per_sheet / max(1, base.cc_per_sheet)) // A sheet replaces a sheet

/// Material ID -> amount this design needs with these replacements. Reagents are left to the base procs.
/obj/machinery/r_n_d/fabricator/protolathe/proc/material_needs(var/datum/design/D, var/list/replacements)
	. = list()
	for(var/M in D.materials)
		if(copytext(M, 1, 2) != "$")
			continue
		var/datum/material/procgen/R = replacement_material(M, replacements)
		var/mat_id = R ? R.id : M
		.[mat_id] += slot_cost(D, M, replacements)

/obj/machinery/r_n_d/fabricator/protolathe/proc/has_materials_for(var/datum/design/D, var/list/replacements)
	var/list/needs = material_needs(D, replacements)
	for(var/mat_id in needs)
		if(materials.getAmount(mat_id) < needs[mat_id])
			return FALSE
	for(var/M in D.materials)
		if(copytext(M, 1, 2) != "$" && !(research_flags & IGNORE_CHEMS) && check_mat(D, M) < 1)
			return FALSE
	return TRUE

// Queueing and building with replacements

/obj/machinery/r_n_d/fabricator/protolathe/get_queue_options(var/datum/design/part, var/mob/user)
	if(ask_materials && user)
		return ask_replacements(part, user)
	return default_replacements_for(part)

/obj/machinery/r_n_d/fabricator/protolathe/queue_entry_name(var/index)
	. = ..()
	check_queue_options()
	var/list/replacements = queue_options[index]
	if(!length(replacements))
		return
	var/list/swaps = list()
	for(var/base_id in replacements)
		var/datum/material/procgen/R = replacement_material(base_id, replacements)
		var/datum/material/base = materials.getMaterial(base_id)
		if(R && base)
			swaps += "[R.name] for [lowertext(base.processed_name)]"
	if(swaps.len)
		. += " ([jointext(swaps, ", ")])"

/obj/machinery/r_n_d/fabricator/protolathe/queue_entry_needs(var/index)
	check_queue_options()
	var/list/replacements = queue_options[index]
	if(!length(replacements))
		return ..()
	var/datum/design/D = queue[index]
	. = material_needs(D, replacements)
	for(var/M in D.materials)
		if(copytext(M, 1, 2) != "$")
			.[M] = D.materials[M] * resource_coeff

/obj/machinery/r_n_d/fabricator/protolathe/output_part_cost(var/datum/design/part)
	if(ask_materials || (research_flags & IGNORE_MATS))
		return ..()
	var/list/replacements = default_replacements_for(part)
	if(!replacements.len)
		return ..()
	var/list/costs = list()
	for(var/M in part.materials)
		if(copytext(M, 1, 2) == "$")
			var/datum/material/procgen/R = replacement_material(M, replacements)
			var/datum/material/base = materials.getMaterial(M)
			costs += "[slot_cost(part, M, replacements)] [R ? R.name : base.processed_name]"
		else if(!(research_flags & IGNORE_CHEMS))
			costs += "[get_resource_cost_w_coeff(part, M)] [chemical_reagents_list[M]]"
	return jointext(costs, " | ")

/obj/machinery/r_n_d/fabricator/protolathe/remove_materials(var/datum/design/part)
	var/list/replacements = current_options
	if(!length(replacements) || (research_flags & IGNORE_MATS))
		return ..()
	if(!has_materials_for(part, replacements))
		return 0
	var/list/needs = material_needs(part, replacements)
	for(var/mat_id in needs)
		materials.removeAmount(mat_id, needs[mat_id])
	for(var/M in part.materials)
		if(copytext(M, 1, 2) == "$" || (research_flags & IGNORE_CHEMS))
			continue
		var/left_to_remove = get_resource_cost_w_coeff(part, M)
		for(var/obj/item/weapon/reagent_containers/RC in component_parts)
			var/remove_amount = min(RC.reagents.get_reagent_amount(M), left_to_remove)
			RC.reagents.remove_reagent(M, remove_amount)
			left_to_remove -= remove_amount
			if(left_to_remove <= 0)
				break
		update_buffer_size()
	return 1

/obj/machinery/r_n_d/fabricator/protolathe/bluespace_materials(var/datum/design/part)
	var/list/replacements = current_options
	if(!length(replacements) || (research_flags & IGNORE_MATS))
		return ..()
	if(!has_bluespace_bin())
		return 0
	var/list/needs = material_needs(part, replacements)
	for(var/mat_id in needs)
		var/missing = needs[mat_id] - materials.getAmount(mat_id)
		if(missing <= 0)
			continue
		for(var/obj/machinery/r_n_d/fabricator/other in machines)
			if(other == src || !other.has_bluespace_bin())
				continue
			var/taken = min(missing, other.materials.getAmount(mat_id))
			if(taken <= 0)
				continue
			other.materials.removeAmount(mat_id, taken)
			materials.addAmount(mat_id, taken)
			missing -= taken
			if(missing <= 0)
				break
	return remove_materials(part)

/obj/machinery/r_n_d/fabricator/protolathe/on_part_built(var/obj/O, var/datum/design/part)
	..()
	if(length(current_options))
		matsci_apply_fabrication(O, part, current_options, !best_material_name_only)

// The R&D console screen

/obj/machinery/r_n_d/fabricator/protolathe/console_extra_screen_name()
	return "Material Replacements"

/obj/machinery/r_n_d/fabricator/protolathe/console_extra_screen(var/obj/machinery/computer/rdconsole/console)
	var/list/dat = list()
	dat += "Designs can use a researched material that resembles a base material in its place, sheet for sheet. "
	dat += "What's made is named after, tinted with and scaled by the materials it's made from.<br><br>"
	dat += "[matsci_console_link(console, "Ask materials every time: [ask_materials ? "ON" : "OFF"]", "toggle_ask=1", ask_materials ? "linkOn" : null)] "
	dat += "[matsci_console_link(console, "Names: [best_material_name_only ? "best material only" : "all materials"]", "toggle_names=1")] "
	dat += matsci_console_link(console, "Clear all replacements", "clear_replacements=1")
	if(ask_materials)
		dat += "<br><i>You'll be asked which materials to use when you queue a design. These defaults are what you're offered first.</i>"
	dat += "<ul>"
	for(var/base_id in matsci_replaceable_materials())
		var/datum/material/base = materials.getMaterial(base_id)
		if(!base)
			continue
		var/list/options = matsci_replacement_options(base_id)
		var/datum/material/procgen/R = matsci_valid_replacement(base_id, default_replacements[base_id]) ? matsci_get_material(default_replacements[base_id]) : null
		dat += "<li><b>[base.processed_name]:</b> [R ? "[R.name] (tier [R.tier])" : "no replacement"]"
		if(options.len)
			dat += " [matsci_console_link(console, "(Change)", "set_default=[base_id]")]"
		else
			dat += " <i>(no researched material resembles it)</i>"
		if(R)
			dat += "<br>[R.stat_summary()]"
			var/list/trait_lines = list()
			for(var/trait_id in R.traits)
				var/datum/matsci_trait/T = matsci_get_trait(trait_id)
				if(T)
					trait_lines += "<span title='[replacetext(T.desc, "'", "&#39;")]'>[T.name] ([R.traits[trait_id]])</span>"
			dat += "<br>Traits: [trait_lines.len ? jointext(trait_lines, ", ") : "none"]"
		dat += "</li>"
	dat += "</ul>"
	return jointext(dat, "")

/obj/machinery/r_n_d/fabricator/protolathe/proc/matsci_console_link(var/obj/machinery/computer/rdconsole/console, var/text, var/params, var/css_class)
	return "<A href='?src=\ref[console];lathe_extra=1;[params]'[css_class ? " class='[css_class]'" : ""]>[text]</A>"

/obj/machinery/r_n_d/fabricator/protolathe/console_extra_topic(var/list/href_list, var/mob/user)
	if(href_list["toggle_ask"])
		ask_materials = !ask_materials
	else if(href_list["toggle_names"])
		best_material_name_only = !best_material_name_only
	else if(href_list["clear_replacements"])
		default_replacements = list()
	else if(href_list["set_default"])
		var/base_id = href_list["set_default"]
		if(!(base_id in matsci_replaceable_materials()))
			return
		var/list/choices = list("No replacement" = null)
		for(var/datum/material/procgen/M in matsci_replacement_options(base_id))
			choices[matsci_option_label(M)] = M.id
		var/choice = input(user, "Default replacement:", name) as null|anything in choices
		if(!choice || !linked_console)
			return
		if(choices[choice])
			default_replacements[base_id] = choices[choice]
		else
			default_replacements -= base_id
