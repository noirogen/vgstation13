// The alloy furnace: load sheets of base or procgen materials, choose two or more of them and how many parts of each, and it
// melts them into alloy sheets, one sheet out for each sheet in. Uses power and time (more with tier, less with better
// micro lasers). A recipe that hasn't been made before makes a new alloy, which the player names (or has a name
// generated for). Alloys can't go in unless realloying is on. See matsci_alloys.dm for what the alloy turns out like.

/obj/machinery/matsci_alloy_furnace
	name = "alloy furnace"
	desc = "Melts sheets of two or more materials together into an alloy, in whatever ratio you set."
	icon = 'icons/obj/machines/mining_machines.dmi'
	icon_state = "furnace" // The ore processor's, lit; unlit while unpowered or broken
	density = TRUE
	anchored = TRUE
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 20
	active_power_usage = 5000
	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | FIXED2WORK
	/// Material ID -> sheets stored.
	var/list/stored = list()
	/// The recipe being set up: material ID -> parts per batch, in the order they were added.
	var/list/mix = list()
	var/batches = 1
	var/working = FALSE
	/// Batches left in the current run.
	var/batches_left = 0
	/// Sheets it can hold, from the matter bins.
	var/capacity = 100
	/// Divides alloying time, from the micro lasers.
	var/speed = 1
	/// ckeys of users who've ticked "Show details" for the stored materials.
	var/list/details_shown = list()

/obj/machinery/matsci_alloy_furnace/New()
	. = ..()
	component_parts = newlist(
		/obj/item/weapon/circuitboard/matsci_alloy_furnace,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/matter_bin,
		/obj/item/weapon/stock_parts/micro_laser,
		/obj/item/weapon/stock_parts/micro_laser,
	)
	RefreshParts()

/obj/machinery/matsci_alloy_furnace/update_icon()
	icon_state = (stat & (NOPOWER|BROKEN|FORCEDISABLE)) ? "furnace_o" : "furnace"

/obj/machinery/matsci_alloy_furnace/power_change()
	. = ..()
	update_icon()

/obj/machinery/matsci_alloy_furnace/RefreshParts()
	var/datum/matsci_settings/S = matsci_settings()
	var/bin_total = 0
	var/laser_total = 0
	var/laser_count = 0
	for(var/obj/item/weapon/stock_parts/matter_bin/MB in component_parts)
		bin_total += MB.rating
	for(var/obj/item/weapon/stock_parts/micro_laser/ML in component_parts)
		laser_total += ML.rating
		laser_count++
	capacity = max(1, bin_total) * S.alloy_storage_per_bin
	speed = laser_count ? max(1, laser_total / laser_count) : 1

/obj/machinery/matsci_alloy_furnace/Destroy()
	for(var/mat_id in stored.Copy())
		eject(mat_id, stored[mat_id])
	return ..()

/obj/machinery/matsci_alloy_furnace/examine(mob/user)
	..()
	var/total = stored_total()
	if(total)
		to_chat(user, "<span class='info'>It holds [total] sheet\s of material.</span>")
	if(working)
		to_chat(user, "<span class='info'>It's glowing hot.</span>")

/obj/machinery/matsci_alloy_furnace/proc/stored_total()
	. = 0
	for(var/mat_id in stored)
		. += stored[mat_id]

/obj/machinery/matsci_alloy_furnace/proc/eject(var/mat_id, var/amount)
	var/datum/material/M = material_list[mat_id]
	amount = min(amount, stored[mat_id])
	if(!M || amount <= 0)
		return
	stored[mat_id] -= amount
	if(stored[mat_id] <= 0)
		stored -= mat_id
	M.spawn_sheets(get_turf(src), amount)

/obj/machinery/matsci_alloy_furnace/attackby(var/obj/item/I, var/mob/user)
	if(istype(I, /obj/item/stack/sheet))
		if(stat & (NOPOWER|BROKEN|FORCEDISABLE) || panel_open)
			return
		var/obj/item/stack/sheet/S = I
		var/datum/material/M = matsci_alloy_sheet_material(S)
		if(!M)
			to_chat(user, "<span class='warning'>\The [src] can't alloy \the [S].</span>")
			return
		if(!matsci_alloyable(M))
			to_chat(user, "<span class='warning'>[M.name] is already an alloy; \the [src] won't alloy it again.</span>")
			return
		var/amount = min(S.amount, capacity - stored_total())
		if(amount <= 0)
			to_chat(user, "<span class='warning'>\The [src] is full.</span>")
			return
		S.use(amount)
		stored[M.id] += amount
		to_chat(user, "<span class='notice'>You load [amount] sheet\s of [lowertext(M.processed_name)] into \the [src].</span>")
		nanomanager.update_uis(src)
		return
	return ..()

/obj/machinery/matsci_alloy_furnace/attack_hand(mob/user)
	if(..())
		return
	ui_interact(user)

/obj/machinery/matsci_alloy_furnace/interact(mob/user)
	ui_interact(user)

/// How many batches the stored materials can make.
/obj/machinery/matsci_alloy_furnace/proc/max_batches()
	if(!mix.len)
		return 0
	. = INFINITY
	for(var/mat_id in mix)
		. = min(., round(stored[mat_id] / mix[mat_id]))

/obj/machinery/matsci_alloy_furnace/proc/batch_time(var/datum/material/procgen/alloy/A)
	var/datum/matsci_settings/S = matsci_settings()
	var/tier = A ? A.tier : matsci_alloy_tier(mix)
	var/tier_mult = S.alloy_tier_time_mult[clamp(tier, 1, S.alloy_tier_time_mult.len)]
	return round(S.alloy_time_per_part * matsci_total_parts(mix) * tier_mult / speed)

/obj/machinery/matsci_alloy_furnace/ui_interact(mob/user, ui_key = "main", var/datum/nanoui/ui = null, var/force_open = NANOUI_FOCUS)
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return
	var/datum/matsci_settings/S = matsci_settings()
	var/list/data = list()
	data["working"] = working
	data["batches_left"] = batches_left
	data["stored_total"] = stored_total()
	data["capacity"] = capacity
	var/show_details = user && (user.ckey in details_shown)
	data["show_details"] = show_details

	// Stored materials, one row each
	var/list/materials = list()
	for(var/mat_id in stored)
		var/datum/material/M = material_list[mat_id]
		if(!M)
			continue
		materials.Add(list(list(
			"id" = mat_id,
			"name" = M.processed_name,
			"icon" = matsci_sheet_icon_base64(M),
			"amount" = stored[mat_id],
			"alloy" = matsci_is_alloy(M),
			"in_mix" = (mat_id in mix),
			"can_add" = (!working && matsci_alloy_has_room(mix.len) && matsci_alloyable(M)),
			"details" = show_details ? matsci_material_details(M) : null,
		)))
	data["materials"] = materials

	// The mix: a slot per component, in the order they were added, then an empty one to add the next into (at least two
	// slots in all). Up to alloy_furnace_card_slots show as cards side by side; more, as a list.
	var/list/slots = list()
	for(var/mat_id in mix)
		var/datum/material/M = material_list[mat_id]
		slots.Add(list(list(
			"filled" = TRUE,
			"id" = mat_id,
			"name" = M ? M.processed_name : mat_id,
			"icon" = matsci_sheet_icon_base64(M),
			"parts" = mix[mat_id],
			"can_less" = (!working && mix[mat_id] > 1),
			"can_more" = (!working && matsci_clamp_parts(mix[mat_id] + 1) > mix[mat_id]),
			"details" = matsci_material_details(M),
		)))
	var/empty_slots = 0
	if(!working)
		var/any_addable = FALSE
		for(var/mat_id in stored)
			if(!(mat_id in mix) && matsci_alloyable(material_list[mat_id]))
				any_addable = TRUE
				break
		if(matsci_alloy_has_room(mix.len) && (any_addable || mix.len < 2))
			empty_slots = 1
		empty_slots = max(empty_slots, 2 - mix.len)
	for(var/i in 1 to empty_slots)
		slots.Add(list(list("filled" = FALSE)))
	data["slots"] = slots
	data["list_mode"] = slots.len > S.alloy_furnace_card_slots
	data["slot_width"] = round(100 / max(1, slots.len), 0.01)
	// The line joining the slots runs from the first slot's centre to the last filled one's, and always past the middle,
	// where it turns down to the result
	var/slot_centre = 50 / max(1, slots.len)
	data["join_left"] = round(min(slot_centre, 50), 0.01)
	data["join_right"] = round(100 - max(slot_centre * (2 * mix.len - 1), 50), 0.01)

	// What comes out
	var/list/result = list("state" = "empty")
	if(mix.len)
		var/color = matsci_alloy_color(mix)
		result["color"] = color
		result["icon"] = matsci_icon_base64('icons/obj/matsci/minerals.dmi', S.alloy_preview_sheet, color)
		var/error = matsci_alloy_recipe_error(mix)
		if(error)
			result["state"] = "error"
			result["error"] = error
		else
			var/list/reduced = matsci_reduce_ratio(mix)
			var/list/ratio = list()
			for(var/mat_id in reduced)
				ratio += "[reduced[mat_id]]"
			result["ratio"] = jointext(ratio, ":")
			result["sheets_per_batch"] = matsci_total_parts(mix)
			var/datum/material/procgen/alloy/A = matsci_find_alloy(mix)
			if(A)
				result["state"] = "known"
				result["name"] = A.name
				result["icon"] = matsci_sheet_icon_base64(A)
				result["color"] = A.color
				result["researched"] = A.researched
				result["details"] = matsci_material_details(A)
			else
				result["state"] = "new"
				result["details"] = matsci_alloy_preview_details(mix)
			var/possible = max_batches()
			if(!working)
				batches = clamp(batches, 1, max(1, possible))
			result["batches"] = batches
			result["max_batches"] = possible
			result["batch_time"] = batch_time(A) / 10
			result["total_time"] = batch_time(A) * batches / 10
	data["result"] = result

	ui = nanomanager.try_update_ui(user, src, ui_key, ui, data, force_open)
	if(!ui)
		ui = new(user, src, ui_key, "matsci_alloy_furnace.tmpl", name, 540, 760)
		ui.set_initial_data(data)
		ui.open()

/obj/machinery/matsci_alloy_furnace/Topic(href, href_list)
	if(..())
		return 1
	var/datum/matsci_settings/S = matsci_settings()
	if(href_list["stop"])
		batches_left = 0
		return 1
	if(href_list["details"])
		if(usr.ckey in details_shown)
			details_shown -= usr.ckey
		else
			details_shown += usr.ckey
		return 1
	if(working)
		return 1
	if(href_list["eject"])
		var/mat_id = href_list["eject"]
		if(!stored[mat_id])
			return 1
		var/datum/material/M = material_list[mat_id]
		var/amount = input(usr, "Eject how many sheets of [M ? lowertext(M.processed_name) : mat_id]? (1-[stored[mat_id]])", name, stored[mat_id]) as null|num
		if(isnull(amount) || working)
			return 1
		eject(mat_id, clamp(round(amount), 0, stored[mat_id])) // Whatever's left now, in case it changed while they typed
		if(!stored[mat_id])
			mix -= mat_id
	else if(href_list["add"])
		var/mat_id = href_list["add"]
		if(stored[mat_id] && !(mat_id in mix) && matsci_alloy_has_room(mix.len) && matsci_alloyable(material_list[mat_id]))
			mix[mat_id] = 1
	else if(href_list["remove"])
		mix -= href_list["remove"]
	else if(href_list["clear"])
		mix = list()
	else if(href_list["empty_storage"])
		for(var/mat_id in stored.Copy())
			eject(mat_id, stored[mat_id])
		mix = list()
	else if(href_list["parts"])
		var/mat_id = href_list["parts"]
		if(mat_id in mix)
			var/new_parts = mix[mat_id]
			if(href_list["change"] == "set")
				var/datum/material/M = material_list[mat_id]
				var/range_text = S.alloy_max_parts > 0 ? "1-[S.alloy_max_parts]" : "at least 1"
				new_parts = input(usr, "Parts of [M ? lowertext(M.processed_name) : mat_id] per batch ([range_text]):", name, mix[mat_id]) as null|num
				if(isnull(new_parts) || !(mat_id in mix) || working)
					return 1
			else
				new_parts += text2num(href_list["change"])
			mix[mat_id] = matsci_clamp_parts(new_parts)
	else if(href_list["batches"])
		var/possible = max(1, max_batches())
		switch(href_list["batches"])
			if("set")
				var/new_batches = input(usr, "How many batches? (Enough material for [max_batches()].)", name, batches) as null|num
				if(!isnull(new_batches) && !working)
					batches = clamp(round(new_batches), 1, possible)
			if("max")
				batches = possible
			else
				batches = clamp(batches + text2num(href_list["batches"]), 1, possible)
	else if(href_list["print"])
		var/datum/material/procgen/alloy/A = matsci_find_alloy(mix)
		if(A && A.researched)
			print_report(A)
	else if(href_list["start"])
		start_alloying(usr)
	return 1

/obj/machinery/matsci_alloy_furnace/proc/print_report(var/datum/material/procgen/alloy/A)
	new /obj/item/weapon/paper/matsci_report(get_turf(src), A)
	playsound(src, 'sound/machines/twobeep.ogg', 50, 1)
	visible_message("<span class='notice'>\The [src] prints a report on [lowertext(A.name)].</span>")

/// Asks user to name a new alloy. Returns the name, "" to generate one, or null if they cancelled.
/obj/machinery/matsci_alloy_furnace/proc/ask_alloy_name(var/mob/user)
	var/choice = alert(user, "This makes a new alloy. What should it be called?", name, "Name it", "Generate a name", "Cancel")
	if(choice == "Generate a name")
		return ""
	if(choice != "Name it")
		return null
	var/datum/matsci_settings/S = matsci_settings()
	var/default_text = ""
	while(TRUE)
		var/text = input(user, "Name the new alloy ([S.alloy_name_min_length]-[S.alloy_name_max_length] letters; spaces, hyphens and apostrophes allowed):", name, default_text) as null|text
		if(isnull(text))
			return null
		var/cleaned = matsci_clean_alloy_name(text)
		var/error = matsci_alloy_name_error(cleaned)
		if(!error)
			return cleaned
		to_chat(user, "<span class='warning'>[error]</span>")
		default_text = cleaned

/obj/machinery/matsci_alloy_furnace/proc/start_alloying(var/mob/user)
	if(working || matsci_alloy_recipe_error(mix) || !max_batches())
		return
	var/list/recipe = mix.Copy()
	var/datum/material/procgen/alloy/A = matsci_find_alloy(recipe)
	if(!A)
		var/new_name = ask_alloy_name(user)
		if(isnull(new_name))
			return
		// Things may have changed while they were typing
		if(working || gcDestroyed || (stat & (NOPOWER|BROKEN|FORCEDISABLE)) || (!Adjacent(user) && !issilicon(user)))
			return
		if(matsci_alloy_recipe_error(recipe) || !max_batches())
			return
		A = matsci_find_alloy(recipe) // Someone else may have made it meanwhile
		if(!A)
			if(new_name && matsci_alloy_name_error(new_name))
				to_chat(user, "<span class='warning'>[matsci_alloy_name_error(new_name)]</span>")
				return
			A = matsci_make_alloy(recipe, new_name || null)
			if(!A)
				return
			log_game("[key_name(user)] made a new alloy, [A.name] ([A.id]): [A.recipe_text()].")
			to_chat(user, "<span class='notice'>You've made a new alloy: [A.name].</span>")
			if(A.researched)
				print_report(A)
	mix = recipe
	working = TRUE
	batches_left = clamp(batches, 1, max_batches())
	use_power = MACHINE_POWER_USE_ACTIVE
	visible_message("<span class='notice'>\The [src] starts melting down [english_list(mix_names())].</span>")
	spawn()
		run_batches(A)

/obj/machinery/matsci_alloy_furnace/proc/mix_names()
	. = list()
	for(var/mat_id in mix)
		var/datum/material/M = material_list[mat_id]
		. += M ? lowertext(M.processed_name) : mat_id

/obj/machinery/matsci_alloy_furnace/proc/run_batches(var/datum/material/procgen/alloy/A)
	while(batches_left > 0 && !gcDestroyed)
		sleep(batch_time(A))
		if(gcDestroyed)
			return
		if(stat & (NOPOWER|BROKEN|FORCEDISABLE) || max_batches() < 1)
			visible_message("<span class='warning'>\The [src] buzzes and shuts down.</span>")
			break
		for(var/mat_id in mix)
			stored[mat_id] -= mix[mat_id]
			if(stored[mat_id] <= 0)
				stored -= mat_id
		A.spawn_sheets(get_turf(src), matsci_total_parts(mix))
		batches_left--
		nanomanager.update_uis(src)
	working = FALSE
	batches_left = 0
	use_power = MACHINE_POWER_USE_IDLE
	if(!gcDestroyed)
		playsound(src, 'sound/machines/ding.ogg', 50, 1)
		nanomanager.update_uis(src)

/obj/machinery/matsci_alloy_furnace/crowbarDestroy(mob/user, obj/item/tool/crowbar/I)
	if(working)
		to_chat(user, "<span class='warning'>Wait for \the [src] to finish first.</span>")
		return FALSE
	return ..()

/obj/item/weapon/circuitboard/matsci_alloy_furnace
	name = "Circuit board (Alloy Furnace)"
	desc = "A circuit board used to run a furnace that melts materials together into alloys."
	build_path = /obj/machinery/matsci_alloy_furnace
	board_type = MACHINE
	origin_tech = Tc_MATERIALS + "=4;" + Tc_ENGINEERING + "=3;" + Tc_PLASMATECH + "=2"
	req_components = list(
		/obj/item/weapon/stock_parts/matter_bin = 2,
		/obj/item/weapon/stock_parts/micro_laser = 2,
	)
