// Researching procgen materials, two ways. The material analyzer studies one sheet or ore and gives it back; the
// destructive analyzer is quicker but uses it up. Either flags the material as researched for everyone and prints a
// report; the report's origin_tech is the R&D reward, collected with the destructive analyzer.
// The mining scanner gives field readings: vague hints for unresearched materials, full details for researched ones.

/// The report text for a material: stats, primary properties and traits.
/datum/material/procgen/proc/report_text()
	. = "<b>Tier:</b> [tier]<br>"
	. += "<b>Blunt damage:</b> [brunt_damage_mod]<br>"
	. += "<b>Sharpness:</b> [sharpness_mod]<br>"
	. += "<b>Quality:</b> [quality_mod]<br>"
	. += "<b>Armor:</b> [armor_mod]<br>"
	. += "<b>Alloyability:</b> [alloyability]<br>"
	. += "<b>Melting point:</b> [melt_temperature]K<br>"
	var/list/prim = primary_names()
	. += "<b>Resembles:</b> [prim.len ? english_list(prim) : "nothing known"]<br>"
	if(!traits.len)
		. += "<b>Traits:</b> none<br>"
		return
	. += "<b>Traits:</b><ul>"
	var/list/thresholds = matsci_material_trait_thresholds(src)
	for(var/trait_id in traits)
		var/datum/matsci_trait/T = matsci_get_trait(trait_id)
		if(T)
			. += "<li><b>[T.name]</b> (strength [traits[trait_id]], carries into alloys at [round(thresholds[trait_id] * 100)]%): [T.desc]</li>"
	. += "</ul>"

/// The origin_tech string for this material's report.
/datum/material/procgen/proc/report_origin_tech()
	var/datum/matsci_settings/S = matsci_settings()
	var/list/levels = list()
	levels[Tc_MATERIALS] = S.report_materials_level_by_tier[clamp(tier, 1, S.report_materials_level_by_tier.len)]
	for(var/mat_id in primaries)
		var/tech = S.report_primary_tech[mat_id]
		if(tech)
			levels[tech] = max(levels[tech], tier + 1)
	var/list/parts = list()
	for(var/tech in levels)
		parts += "[tech]=[levels[tech]]"
	return jointext(parts, ";")

/// Researches a material for everyone and prints its report at print_at. Returns the report.
/proc/matsci_research_material(var/datum/material/procgen/M, var/atom/print_at)
	M.researched = TRUE
	matsci_update_alloy_research()
	var/obj/item/weapon/paper/matsci_report/report = new(get_turf(print_at), M)
	playsound(print_at, 'sound/machines/twobeep.ogg', 50, 1)
	print_at.visible_message("<span class='notice'>\The [print_at] prints a report on [lowertext(M.name)].</span>")
	return report

/// Breaking down a sample of an unresearched material in the destructive analyzer researches it.
/obj/item/stack/ore/procgen/on_destructive_analysis(var/obj/machinery/r_n_d/destructive_analyzer/DA, var/mob/user)
	var/datum/material/procgen/M = matsci_get_material(mat_id)
	if(M && !M.researched)
		matsci_research_material(M, DA)

/obj/item/stack/sheet/mineral/procgen/on_destructive_analysis(var/obj/machinery/r_n_d/destructive_analyzer/DA, var/mob/user)
	var/datum/material/procgen/M = matsci_get_material(mat_id)
	if(M && !M.researched)
		matsci_research_material(M, DA)

/// Field reading for the mining scanner: full details if researched, otherwise hints.
/datum/material/procgen/proc/field_reading()
	if(researched)
		return "<span class='notice'>\The [name] is a known material.</span><br>[examine_text()]"
	var/datum/matsci_settings/S = matsci_settings()
	var/list/hints = list()
	for(var/mat_id in primaries)
		if(S.primary_hints[mat_id])
			hints += S.primary_hints[mat_id]
	if(brunt_damage_mod >= S.stat_hint_high)
		hints += "It's unusually heavy for its size."
	else if(brunt_damage_mod <= S.stat_hint_low)
		hints += "It feels light, almost hollow."
	if(sharpness_mod >= S.stat_hint_high)
		hints += "Its broken edges are wickedly sharp."
	else if(sharpness_mod <= S.stat_hint_low)
		hints += "Its edges crumble rather than cut."
	if(quality_mod >= S.stat_hint_high)
		hints += "Its structure looks remarkably uniform."
	else if(quality_mod <= S.stat_hint_low)
		hints += "It's riddled with flaws and inclusions."
	if(armor_mod >= S.stat_hint_high)
		hints += "The scanner's probe barely marks it."
	else if(armor_mod <= S.stat_hint_low)
		hints += "The scanner's probe gouges it easily."
	for(var/trait_id in traits)
		var/datum/matsci_trait/T = matsci_get_trait(trait_id)
		if(T && T.hint)
			hints += T.hint
	if(!hints.len)
		hints += "Nothing about it stands out."
	return "<span class='notice'>Unknown material. [jointext(hints, " ")] A material analyzer or destructive analyzer could tell you more.</span>"

/// Called on whatever a mining scanner is used on. Returns TRUE if it gave a reading.
/atom/proc/on_mining_scan(var/mob/user)
	return FALSE

/obj/item/stack/ore/procgen/on_mining_scan(var/mob/user)
	var/datum/material/procgen/M = matsci_get_material(mat_id)
	if(!M)
		return FALSE
	to_chat(user, M.field_reading())
	return TRUE

/obj/item/stack/sheet/mineral/procgen/on_mining_scan(var/mob/user)
	var/datum/material/procgen/M = matsci_get_material(mat_id)
	if(!M)
		return FALSE
	to_chat(user, M.field_reading())
	return TRUE

// The report

/obj/item/weapon/paper/matsci_report
	name = "material report"

/obj/item/weapon/paper/matsci_report/New(var/loc, var/datum/material/procgen/M)
	..(loc)
	if(!istype(M))
		return
	name = "material report ([lowertext(M.name)])"
	origin_tech = M.report_origin_tech()
	var/icon/sample = icon('icons/obj/matsci/minerals.dmi', M.sheet_state)
	if(M.color)
		sample.Blend(M.color, ICON_MULTIPLY)
	info = "<center><b>MATERIAL ANALYSIS: [uppertext(M.name)]</b><br>[bicon(sample)]</center><hr>[M.report_text()]<hr>"
	info += "<i>Feed this report to a destructive analyzer to add its findings to R&D.</i>"

// Items made of procgen materials

/// What an item is made of: material ID -> share of it (0 to 1), from its material record. Things that only record a
/// procgen material_type (smithed and crafted ones) are all that material.
/proc/matsci_item_composition(var/obj/O)
	. = list()
	if(!O)
		return
	var/datum/material/procgen/main = O.material_type
	var/total = 0
	if(O.materials)
		for(var/mat_id in O.materials.storage)
			var/amount = O.materials.storage[mat_id]
			if(amount > 0)
				.[mat_id] = amount
				total += amount
	if(istype(main) && !(main.id in .))
		. = list()
		.[main.id] = 1
		return
	for(var/mat_id in .)
		.[mat_id] = .[mat_id] / total

/// The procgen materials an item is made of, largest share first.
/proc/matsci_item_procgen_materials(var/obj/O)
	var/list/composition = matsci_item_composition(O)
	var/list/remaining = list()
	for(var/mat_id in composition)
		var/datum/material/procgen/M = matsci_get_material(mat_id)
		if(M)
			remaining[M] = composition[mat_id]
	. = list()
	while(remaining.len)
		var/datum/material/procgen/best
		for(var/datum/material/procgen/M in remaining)
			if(!best || remaining[M] > remaining[best])
				best = M
		. += best
		remaining -= best

/// The traits acting on an item (trait ID -> strength), and what the protolathe's scaling changed on it.
/proc/matsci_item_active_traits(var/obj/O)
	var/datum/component/matsci_traits/C = O?.get_component(/datum/component/matsci_traits)
	return C ? C.traits : list()

/proc/matsci_item_stat_changes(var/obj/O)
	var/datum/component/matsci_traits/C = O?.get_component(/datum/component/matsci_traits)
	return C ? C.stat_changes : list()

/// An item's breakdown for its report: composition, active traits and stat changes.
/proc/matsci_item_report_text(var/obj/O)
	var/list/composition = matsci_item_composition(O)
	. = "<b>Composition:</b><ul>"
	for(var/mat_id in composition)
		var/datum/material/M = material_list[mat_id]
		var/share = round(composition[mat_id] * 100)
		if(istype(M, /datum/material/procgen))
			var/datum/material/procgen/P = M
			. += "<li>[share]% <b>[P.name]</b> (tier [P.tier]): [P.stat_summary()]. Traits: [english_list(P.trait_names(TRUE), "none")].</li>"
		else
			. += "<li>[share]% [M ? lowertext(M.processed_name) : mat_id]</li>"
	. += "</ul>"
	var/list/active = matsci_item_active_traits(O)
	if(active.len)
		. += "<b>Active traits:</b><ul>"
		for(var/trait_id in active)
			var/datum/matsci_trait/T = matsci_get_trait(trait_id)
			if(T)
				. += "<li><b>[T.name]</b> (strength [active[trait_id]]): [T.desc]</li>"
		. += "</ul>"
	else
		. += "<b>Active traits:</b> none<br>"
	var/list/changes = matsci_item_stat_changes(O)
	if(changes.len)
		. += "<b>Changed by its materials:</b><ul>"
		for(var/list/change in changes)
			. += "<li>[change[1]]: [change[2]] &rarr; [change[3]]</li>"
		. += "</ul>"

/obj/item/weapon/paper/matsci_item_report
	name = "item analysis"

/obj/item/weapon/paper/matsci_item_report/New(var/loc, var/obj/O)
	..(loc)
	if(!O)
		return
	name = "item analysis ([O.name])"
	info = "<center><b>ITEM ANALYSIS: [uppertext(O.name)]</b><br>[bicon(O)]</center><hr>[matsci_item_report_text(O)]<hr>"

// The analyzer

/obj/machinery/matsci_analyzer
	name = "material analyzer"
	desc = "Studies a sample of an unfamiliar material, or something made from procgen materials, prints a report and gives it back."
	icon = 'icons/obj/machines/research.dmi'
	icon_state = "d_analyzer" // The destructive analyzer's, tinted
	icon_state_open = "d_analyzer_t"
	color = "#00FFFF"
	density = TRUE
	anchored = TRUE
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 20
	active_power_usage = 2000
	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | FIXED2WORK
	var/obj/item/loaded // One sheet or ore of a procgen material, or an item made with procgen materials
	var/scanning = FALSE
	var/scan_speed = 1 // Divides scan time; set from the scanning modules
	var/scan_started = 0 // world.time the current analysis started
	var/scan_duration = 0 // How long the current analysis takes

/obj/machinery/matsci_analyzer/New()
	. = ..()
	component_parts = newlist(
		/obj/item/weapon/circuitboard/matsci_analyzer,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/micro_laser,
	)
	RefreshParts()

/obj/machinery/matsci_analyzer/RefreshParts()
	var/total = 0
	var/count = 0
	for(var/obj/item/weapon/stock_parts/scanning_module/SM in component_parts)
		total += SM.rating
		count++
	scan_speed = count ? max(1, total / count) : 1

/obj/machinery/matsci_analyzer/Destroy()
	eject()
	return ..()

/obj/machinery/matsci_analyzer/update_icon()
	if(panel_open)
		icon_state = icon_state_open
	else if(loaded)
		icon_state = "d_analyzer_l"
	else
		icon_state = "d_analyzer"

/obj/machinery/matsci_analyzer/examine(mob/user)
	..()
	if(loaded)
		to_chat(user, "<span class='info'>It holds [loaded_is_item() ? "\a [loaded]" : "a sample of [loaded.name]"].</span>")

/obj/machinery/matsci_analyzer/proc/eject()
	if(loaded)
		loaded.forceMove(get_turf(src))
		loaded = null
		update_icon()

/// TRUE if what's loaded is an item rather than a sample of a material.
/obj/machinery/matsci_analyzer/proc/loaded_is_item()
	return loaded && !istype(loaded, /obj/item/stack/sheet/mineral/procgen) && !istype(loaded, /obj/item/stack/ore/procgen)

/// The material of a loaded sample (null for items).
/obj/machinery/matsci_analyzer/proc/sample_material()
	if(!loaded || loaded_is_item())
		return null
	var/obj/item/stack/S = loaded
	return matsci_get_material(S.get_stack_material_id())

/// Every procgen material in what's loaded.
/obj/machinery/matsci_analyzer/proc/loaded_materials()
	if(loaded_is_item())
		return matsci_item_procgen_materials(loaded)
	var/datum/material/procgen/M = sample_material()
	return M ? list(M) : list()

/obj/machinery/matsci_analyzer/proc/scan_time()
	var/datum/matsci_settings/S = matsci_settings()
	var/tier = 1
	for(var/datum/material/procgen/M in loaded_materials())
		tier = max(tier, M.tier)
	return round(S.analyzer_scan_time * S.analyzer_tier_time_mult[clamp(tier, 1, S.analyzer_tier_time_mult.len)] / scan_speed)

/obj/machinery/matsci_analyzer/attackby(var/obj/item/I, var/mob/user)
	if(istype(I, /obj/item/stack/sheet/mineral/procgen) || istype(I, /obj/item/stack/ore/procgen))
		var/obj/item/stack/S = I
		if(!can_load(user))
			return
		if(!matsci_get_material(S.get_stack_material_id()))
			to_chat(user, "<span class='warning'>\The [src] can't make sense of \the [S].</span>")
			return
		if(S.amount > 1)
			loaded = S.create_like(src)
			S.use(1)
		else if(user.drop_item(S, src))
			loaded = S
		else
			return
		update_icon()
		to_chat(user, "<span class='notice'>You load a sample of \the [loaded] into \the [src].</span>")
		nanomanager.update_uis(src)
		return
	if(istype(I, /obj/item/stack/sheet) || istype(I, /obj/item/stack/ore))
		to_chat(user, "<span class='warning'>\The [src] only analyzes unfamiliar materials.</span>")
		return
	if(length(matsci_item_procgen_materials(I)))
		if(!can_load(user))
			return
		if(!user.drop_item(I, src))
			return
		loaded = I
		update_icon()
		to_chat(user, "<span class='notice'>You load \the [I] into \the [src].</span>")
		nanomanager.update_uis(src)
		return
	return ..()

/obj/machinery/matsci_analyzer/proc/can_load(var/mob/user)
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE) || panel_open)
		return FALSE
	if(loaded)
		to_chat(user, "<span class='warning'>\The [src] already holds [loaded_is_item() ? "\a [loaded]" : "a sample"].</span>")
		return FALSE
	return TRUE

/obj/machinery/matsci_analyzer/attack_hand(mob/user)
	if(..())
		return
	ui_interact(user)

/obj/machinery/matsci_analyzer/interact(mob/user)
	ui_interact(user)

/obj/machinery/matsci_analyzer/ui_interact(mob/user, ui_key = "main", var/datum/nanoui/ui = null, var/force_open = NANOUI_FOCUS)
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return
	var/list/data = list()
	var/list/materials = loaded_materials()
	data["has_sample"] = !!(loaded && materials.len)
	data["is_item"] = loaded_is_item()
	data["scanning"] = scanning
	if(loaded && materials.len)
		data["icon"] = matsci_icon_base64(loaded.icon, loaded.icon_state, loaded.color)
		data["scan_time"] = scan_time() / 10
		if(loaded_is_item())
			data["name"] = capitalize(loaded.name)
			var/all_known = TRUE
			var/list/composition = matsci_item_composition(loaded)
			var/list/rows = list()
			for(var/mat_id in composition)
				var/datum/material/M = material_list[mat_id]
				var/list/row = list(
					"name" = M ? (istype(M, /datum/material/procgen) ? M.name : M.processed_name) : mat_id,
					"share" = round(composition[mat_id] * 100),
					"icon" = matsci_sheet_icon_base64(M),
					"procgen" = istype(M, /datum/material/procgen),
					"researched" = TRUE,
				)
				if(istype(M, /datum/material/procgen))
					var/datum/material/procgen/P = M
					row["researched"] = P.researched
					row["tier"] = P.tier
					if(P.researched)
						row["stats"] = P.stat_summary()
						row["traits"] = english_list(P.trait_names(TRUE), "none")
					else
						all_known = FALSE
				rows.Add(list(row))
			data["composition"] = rows
			data["all_known"] = all_known
			// What its materials do to it shows once every material in it is known
			if(all_known)
				var/list/active = list()
				var/list/active_traits = matsci_item_active_traits(loaded)
				for(var/trait_id in active_traits)
					var/datum/matsci_trait/T = matsci_get_trait(trait_id)
					if(T)
						active.Add(list(list("name" = T.name, "strength" = active_traits[trait_id], "desc" = T.desc)))
				data["active_traits"] = active
				var/list/changes = list()
				for(var/list/change in matsci_item_stat_changes(loaded))
					changes.Add(list(list("label" = change[1], "old" = change[2], "new" = change[3])))
				data["stat_changes"] = changes
		else
			var/datum/material/procgen/M = materials[1]
			data["name"] = M.name
			data["researched"] = M.researched
			data["tier"] = M.tier
			if(M.researched)
				data["stats"] = M.stat_summary()
				data["resembles"] = english_list(M.primary_names(), "nothing")
				data["traits"] = english_list(M.trait_names(TRUE), "none")
	if(scanning)
		data["progress"] = scan_duration ? clamp(round((world.time - scan_started) / scan_duration * 100), 0, 100) : 0
		data["time_left"] = max(0, round((scan_started + scan_duration - world.time) / 10))

	ui = nanomanager.try_update_ui(user, src, ui_key, ui, data, force_open)
	if(!ui)
		ui = new(user, src, ui_key, "matsci_analyzer.tmpl", name, 480, 600)
		ui.set_initial_data(data)
		ui.open()
	ui.set_auto_update(scanning) // Only the progress bar needs ticking

/obj/machinery/matsci_analyzer/Topic(href, href_list)
	if(..())
		return 1
	if(href_list["eject"] && !scanning)
		eject()
	else if(href_list["scan"] && loaded && !scanning)
		start_scan(usr)
	return 1

/obj/machinery/matsci_analyzer/proc/start_scan(var/mob/user)
	if(!length(loaded_materials()))
		return
	scanning = TRUE
	scan_started = world.time
	scan_duration = scan_time()
	use_power = MACHINE_POWER_USE_ACTIVE
	flick("d_analyzer_process", src)
	visible_message("<span class='notice'>\The [src] begins analyzing [loaded_is_item() ? "\the [loaded]" : "the sample of [loaded.name]"].</span>")
	spawn(scan_duration)
		finish_scan()

/// Researches every unresearched material in what's loaded (printing their reports), prints an item's own report, and
/// gives it back.
/obj/machinery/matsci_analyzer/proc/finish_scan()
	scanning = FALSE
	use_power = MACHINE_POWER_USE_IDLE
	if(gcDestroyed)
		return
	var/list/materials = loaded_materials()
	if(!materials.len || (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		visible_message("<span class='warning'>\The [src] buzzes: the analysis was interrupted.</span>")
		nanomanager.update_uis(src)
		return
	var/obj/item/analyzed = loaded
	var/is_item = loaded_is_item()
	eject() // It comes back
	for(var/datum/material/procgen/M in materials)
		if(!is_item || !M.researched) // A sample always prints its material's report; an item only for new findings
			matsci_research_material(M, src)
	if(is_item)
		new /obj/item/weapon/paper/matsci_item_report(get_turf(src), analyzed)
		visible_message("<span class='notice'>\The [src] prints an analysis of \the [analyzed].</span>")
	nanomanager.update_uis(src)

/obj/machinery/matsci_analyzer/crowbarDestroy(mob/user, obj/item/tool/crowbar/I)
	if(scanning)
		to_chat(user, "<span class='warning'>Wait for the analysis to finish first.</span>")
		return FALSE
	return ..()

/obj/item/weapon/circuitboard/matsci_analyzer
	name = "Circuit board (Material Analyzer)"
	desc = "A circuit board used to run a machine that analyzes unfamiliar materials."
	build_path = /obj/machinery/matsci_analyzer
	board_type = MACHINE
	origin_tech = Tc_MATERIALS + "=3;" + Tc_ENGINEERING + "=2;" + Tc_PROGRAMMING + "=2"
	req_components = list(
		/obj/item/weapon/stock_parts/scanning_module = 2,
		/obj/item/weapon/stock_parts/micro_laser = 1,
	)
