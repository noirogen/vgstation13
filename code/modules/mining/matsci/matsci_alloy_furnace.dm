// The alloy furnace: load sheets of base or procgen materials, choose two or more of them and how many parts of each, and it
// melts them into alloy sheets, one sheet out for each sheet in. Uses power and time (more with tier, less with better
// micro lasers). A recipe that hasn't been made before makes a new alloy, which the player names (or has a name
// generated for). Alloys can't go in unless realloying is on. See matsci_alloys.dm for what the alloy turns out like.
// Base materials in one of the ore processor's ratios make its alloy instead (plasteel...), at its yield.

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
	/// When the current batch started and how long it takes, for the window's progress.
	var/batch_started = 0
	var/batch_duration = 0
	/// Sheets it can hold, from the matter bins.
	var/capacity = 100
	/// Divides alloying time, from the micro lasers.
	var/speed = 1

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
		SStgui.update_uis(src)
		return
	return ..()

/obj/machinery/matsci_alloy_furnace/attack_hand(mob/user)
	if(..())
		return
	tgui_interact(user)

/obj/machinery/matsci_alloy_furnace/interact(mob/user)
	tgui_interact(user)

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

/obj/machinery/matsci_alloy_furnace/tgui_interact(mob/user, datum/tgui/ui)
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "AlloyFurnace", name)
		ui.open()

/obj/machinery/matsci_alloy_furnace/ui_data(mob/user)
	var/datum/matsci_settings/S = matsci_settings()
	var/list/data = list()
	data["working"] = working
	data["batches_left"] = batches_left
	data["batch_progress"] = (working && batch_duration) ? clamp((world.time - batch_started) / batch_duration, 0, 1) : 0
	data["batch_duration"] = batch_duration / 10
	data["stored_total"] = stored_total()
	data["capacity"] = capacity

	var/any_addable = FALSE
	var/list/materials = list()
	for(var/mat_id in stored)
		var/datum/material/M = material_list[mat_id]
		if(!M)
			continue
		var/addable = matsci_alloyable(M)
		if(addable && !(mat_id in mix))
			any_addable = TRUE
		materials.Add(list(list(
			"id" = mat_id,
			"name" = M.processed_name,
			"icon" = matsci_sheet_icon_base64(M),
			"amount" = stored[mat_id],
			"alloy" = matsci_is_alloy(M),
			"in_mix" = (mat_id in mix),
			"can_add" = (!working && addable && matsci_alloy_has_room(mix.len)),
			"details" = matsci_material_details(M),
		)))
	data["materials"] = materials

	// The mix, in the order materials were added, then an empty slot to add the next into (at least two slots in all)
	var/list/slots = list()
	for(var/mat_id in mix)
		var/datum/material/M = material_list[mat_id]
		slots.Add(list(list(
			"id" = mat_id,
			"name" = M ? M.processed_name : mat_id,
			"icon" = matsci_sheet_icon_base64(M),
			"parts" = mix[mat_id],
			"details" = matsci_material_details(M),
		)))
	data["mix"] = slots
	var/empty_slots = 0
	if(!working)
		if(matsci_alloy_has_room(mix.len) && (any_addable || mix.len < 2))
			empty_slots = 1
		empty_slots = max(empty_slots, 2 - mix.len)
	data["empty_slots"] = empty_slots
	data["max_parts"] = S.alloy_max_parts

	var/list/result = null
	if(mix.len)
		result = list("color" = matsci_alloy_color(mix))
		result["icon"] = matsci_icon_base64('icons/obj/matsci/sheets.dmi', S.alloy_preview_sheet, result["color"])
		var/error = matsci_alloy_recipe_error(mix)
		if(error)
			result["error"] = error
		else
			var/list/reduced = matsci_reduce_ratio(mix)
			var/list/ratio = list()
			for(var/mat_id in reduced)
				ratio += "[reduced[mat_id]]"
			result["ratio"] = jointext(ratio, ":")
			var/datum/material/procgen/alloy/A
			var/datum/matsci_standard_alloy/standard = matsci_find_standard_alloy(mix)
			if(standard)
				var/obj/item/stack/sheet/sheet_type = standard.yieldtype
				result["standard"] = TRUE
				result["name"] = standard.name
				result["icon"] = matsci_icon_base64(initial(sheet_type.icon), initial(sheet_type.icon_state))
				result["sheets_per_batch"] = standard.sheets_from(mix)
			else
				result["sheets_per_batch"] = matsci_total_parts(mix)
				A = matsci_find_alloy(mix)
				if(A)
					result["name"] = A.name
					result["icon"] = matsci_sheet_icon_base64(A)
					result["color"] = A.color
					result["details"] = matsci_material_details(A)
				else
					result["details"] = matsci_alloy_preview_details(mix)
			var/possible = max_batches()
			if(!working)
				batches = clamp(batches, 1, max(1, possible))
			result["batches"] = batches
			result["max_batches"] = possible
			result["batch_time"] = batch_time(A) / 10
	data["result"] = result
	return data

/obj/machinery/matsci_alloy_furnace/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(action == "stop")
		batches_left = 0
		return TRUE
	if(working)
		return TRUE
	var/mat_id = params["id"]
	switch(action)
		if("add")
			if(stored[mat_id] && !(mat_id in mix) && matsci_alloy_has_room(mix.len) && matsci_alloyable(material_list[mat_id]))
				mix[mat_id] = 1
		if("remove")
			mix -= mat_id
		if("clear")
			mix = list()
		if("eject")
			if(!stored[mat_id])
				return TRUE
			var/datum/material/M = material_list[mat_id]
			var/amount = tgui_input_number(usr, "How many sheets?", "Eject [M ? lowertext(M.processed_name) : mat_id]", stored[mat_id], stored[mat_id], 1)
			if(isnull(amount) || working)
				return TRUE
			eject(mat_id, clamp(round(amount), 0, stored[mat_id])) // Whatever's left now, in case it changed meanwhile
			if(!stored[mat_id])
				mix -= mat_id
		if("empty_storage")
			for(var/stored_id in stored.Copy())
				eject(stored_id, stored[stored_id])
			mix = list()
		if("set_parts")
			if(mat_id in mix)
				mix[mat_id] = matsci_clamp_parts(text2num(params["parts"]))
		if("set_batches")
			batches = clamp(round(text2num(params["batches"])), 1, max(1, max_batches()))
		if("max_batches")
			batches = max(1, max_batches())
		if("print")
			var/datum/material/procgen/alloy/A = matsci_find_standard_alloy(mix) ? null : matsci_find_alloy(mix)
			if(A && A.researched)
				print_report(A)
		if("start")
			start_alloying(usr)
	return TRUE

/obj/machinery/matsci_alloy_furnace/proc/print_report(var/datum/material/procgen/alloy/A)
	new /obj/item/weapon/paper/matsci_report(get_turf(src), A)
	playsound(src, 'sound/machines/twobeep.ogg', 50, 1)
	visible_message("<span class='notice'>\The [src] prints a report on [lowertext(A.name)].</span>")

/obj/machinery/matsci_alloy_furnace/proc/start_alloying(var/mob/user)
	if(working || matsci_alloy_recipe_error(mix) || !max_batches())
		return
	var/list/recipe = mix.Copy()
	var/datum/matsci_standard_alloy/standard = matsci_find_standard_alloy(recipe)
	var/datum/material/procgen/alloy/A = standard ? null : matsci_find_alloy(recipe)
	if(!A && !standard)
		var/new_name = matsci_ask_alloy_name(user)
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
		run_batches(A, standard)

/obj/machinery/matsci_alloy_furnace/proc/mix_names()
	. = list()
	for(var/mat_id in mix)
		var/datum/material/M = material_list[mat_id]
		. += M ? lowertext(M.processed_name) : mat_id

/// Makes batches of A, or of standard if it's a standard alloy.
/obj/machinery/matsci_alloy_furnace/proc/run_batches(var/datum/material/procgen/alloy/A, var/datum/matsci_standard_alloy/standard)
	while(batches_left > 0 && !gcDestroyed)
		batch_started = world.time
		batch_duration = batch_time(A)
		SStgui.update_uis(src)
		sleep(batch_duration)
		if(gcDestroyed)
			return
		if(stat & (NOPOWER|BROKEN|FORCEDISABLE) || max_batches() < 1)
			visible_message("<span class='warning'>\The [src] buzzes and shuts down.</span>")
			break
		for(var/mat_id in mix)
			stored[mat_id] -= mix[mat_id]
			if(stored[mat_id] <= 0)
				stored -= mat_id
		if(standard)
			drop_stack(standard.yieldtype, get_turf(src), standard.sheets_from(mix))
		else
			A.spawn_sheets(get_turf(src), matsci_total_parts(mix))
		batches_left--
		SStgui.update_uis(src)
	working = FALSE
	batches_left = 0
	batch_duration = 0
	use_power = MACHINE_POWER_USE_IDLE
	if(!gcDestroyed)
		playsound(src, 'sound/machines/ding.ogg', 50, 1)
		SStgui.update_uis(src)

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
