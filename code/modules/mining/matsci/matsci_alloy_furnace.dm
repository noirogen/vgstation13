// The alloy furnace: load sheets of base or procgen materials, choose 2-3 of them and how many parts of each, and it
// melts them into alloy sheets, one sheet out for each sheet in. Uses power and time (more with tier, less with better
// micro lasers). A recipe that hasn't been made before makes a new alloy, which the player names (or has a name
// generated for). Alloys can't go in unless realloying is on. See matsci_alloys.dm for what the alloy turns out like.

/obj/machinery/matsci_alloy_furnace
	name = "alloy furnace"
	desc = "Melts sheets of two or three materials together into an alloy, in whatever ratio you set."
	icon = 'icons/obj/machines/research.dmi'
	icon_state = "protolathe"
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
		updateUsrDialog()
		return
	return ..()

/obj/machinery/matsci_alloy_furnace/attack_hand(mob/user)
	if(..())
		return
	interact(user)

/// How many batches the stored materials can make.
/obj/machinery/matsci_alloy_furnace/proc/max_batches()
	if(!mix.len)
		return 0
	. = INFINITY
	for(var/mat_id in mix)
		. = min(., round(stored[mat_id] / mix[mat_id]))

/obj/machinery/matsci_alloy_furnace/proc/batch_time(var/datum/material/procgen/alloy/A)
	var/datum/matsci_settings/S = matsci_settings()
	var/tier = A ? A.tier : 1
	var/tier_mult = S.alloy_tier_time_mult[clamp(tier, 1, S.alloy_tier_time_mult.len)]
	return round(S.alloy_time_per_part * matsci_total_parts(mix) * tier_mult / speed)

/obj/machinery/matsci_alloy_furnace/proc/furnace_link(var/text, var/params)
	return "<a href='?src=\ref[src];[params]'>[text]</a>"

/obj/machinery/matsci_alloy_furnace/interact(mob/user)
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return
	user.set_machine(src)
	var/datum/matsci_settings/S = matsci_settings()
	var/list/dat = list("<h2>Alloy Furnace</h2>")

	dat += "<h3>Stored materials ([stored_total()]/[capacity] sheets)</h3>"
	if(!stored.len)
		dat += "Empty. Load sheets of the materials you want to alloy.<br>"
	else
		dat += "<table>"
		for(var/mat_id in stored)
			var/datum/material/M = material_list[mat_id]
			if(!M)
				continue
			dat += "<tr><td>[M.processed_name]</td><td>[stored[mat_id]]</td><td>"
			if(!working)
				if(!(mat_id in mix) && mix.len < S.alloy_max_components && matsci_alloyable(M))
					dat += furnace_link("Add to mix", "add=[mat_id]") + " "
				dat += furnace_link("Eject 1", "eject=[mat_id];amount=1") + " " + furnace_link("Eject all", "eject=[mat_id];amount=all")
			dat += "</td></tr>"
		dat += "</table>"

	dat += "<h3>Mix</h3>"
	if(!mix.len)
		dat += "Add two or three stored materials to the mix.<br>"
	else
		dat += "<table>"
		for(var/mat_id in mix)
			var/datum/material/M = material_list[mat_id]
			dat += "<tr><td>[M ? M.processed_name : mat_id]</td><td>[mix[mat_id]] part\s</td><td>"
			if(!working)
				dat += furnace_link("-", "parts=[mat_id];change=-1") + " " + furnace_link("+", "parts=[mat_id];change=1") + " "
				dat += furnace_link("Set", "parts=[mat_id];change=set") + " " + furnace_link("Remove", "remove=[mat_id]")
			dat += "</td></tr>"
		dat += "</table>"
		if(!working)
			dat += furnace_link("Clear mix", "clear=1") + "<br>"

		var/error = matsci_alloy_recipe_error(mix)
		if(error)
			dat += "<br><span class='bad'>[error]</span><br>"
		else
			var/list/reduced = matsci_reduce_ratio(mix)
			var/list/ratio = list()
			for(var/mat_id in reduced)
				ratio += "[reduced[mat_id]]"
			dat += "<br>Ratio [jointext(ratio, ":")]. Each batch uses the parts above and makes [matsci_total_parts(mix)] sheet\s.<br>"
			var/datum/material/procgen/alloy/A = matsci_find_alloy(mix)
			if(A)
				dat += "Makes <b>[A.name]</b> (tier [A.tier])"
				if(A.researched)
					dat += ": [A.stat_summary()]. Traits: [english_list(A.trait_names(TRUE), "none")]. " + furnace_link("Print details", "print=1")
				else
					dat += ". Some of its components are unresearched, so its properties are unknown."
				dat += "<br>"
			else
				dat += "<b>A new alloy.</b> You'll name it when it's first made.<br>"
			var/possible = max_batches()
			batches = clamp(batches, 1, max(1, possible))
			if(working)
				dat += "<br><b>Alloying...</b> [batches_left] batch[batches_left == 1 ? "" : "es"] left. " + furnace_link("Stop", "stop=1")
			else
				dat += "<br>Batches: [batches] " + furnace_link("Set", "batches=1") + " (enough material for [possible])<br>"
				dat += possible ? furnace_link("Start alloying", "start=1") : "<i>Not enough material for a batch.</i>"

	var/datum/browser/popup = new(user, "matsci_alloy_furnace", name, 500, 500)
	popup.set_content(jointext(dat, ""))
	popup.open()
	onclose(user, "matsci_alloy_furnace")

/obj/machinery/matsci_alloy_furnace/Topic(href, href_list)
	if(..())
		return 1
	var/datum/matsci_settings/S = matsci_settings()
	if(href_list["stop"])
		batches_left = 0
	else if(working)
		updateUsrDialog()
		return 1
	else if(href_list["eject"])
		var/mat_id = href_list["eject"]
		eject(mat_id, href_list["amount"] == "all" ? stored[mat_id] : 1)
		if(!stored[mat_id])
			mix -= mat_id
	else if(href_list["add"])
		var/mat_id = href_list["add"]
		if(stored[mat_id] && !(mat_id in mix) && mix.len < S.alloy_max_components && matsci_alloyable(material_list[mat_id]))
			mix[mat_id] = 1
	else if(href_list["remove"])
		mix -= href_list["remove"]
	else if(href_list["clear"])
		mix = list()
	else if(href_list["parts"])
		var/mat_id = href_list["parts"]
		if(mat_id in mix)
			var/new_parts = mix[mat_id]
			if(href_list["change"] == "set")
				var/datum/material/M = material_list[mat_id]
				new_parts = input(usr, "Parts of [M ? lowertext(M.processed_name) : mat_id] per batch:", name, mix[mat_id]) as null|num
				if(isnull(new_parts) || !(mat_id in mix))
					return 1
			else
				new_parts += text2num(href_list["change"])
			mix[mat_id] = clamp(round(new_parts), 1, S.alloy_max_parts)
	else if(href_list["batches"])
		var/new_batches = input(usr, "How many batches? (Enough material for [max_batches()].)", name, batches) as null|num
		if(!isnull(new_batches))
			batches = clamp(round(new_batches), 1, max(1, max_batches()))
	else if(href_list["print"])
		var/datum/material/procgen/alloy/A = matsci_find_alloy(mix)
		if(A && A.researched)
			print_report(A)
	else if(href_list["start"])
		start_alloying(usr)
	updateUsrDialog()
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
		updateUsrDialog()
	working = FALSE
	batches_left = 0
	use_power = MACHINE_POWER_USE_IDLE
	if(!gcDestroyed)
		playsound(src, 'sound/machines/ding.ogg', 50, 1)
		updateUsrDialog()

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
