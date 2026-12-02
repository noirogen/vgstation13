// The crucible: alloying without the alloy furnace. Fill it with sheets of two or more materials (the sheet counts are the
// ratio) and put it in a lit forge. Once it's hotter than the highest melting point in it, the sheets melt together. Take
// it out, let it cool (or quench it in water), then use it in hand to break out the alloy: one sheet out for each sheet in.
// Base materials in one of the ore processor's ratios make its alloy instead (plasteel...), at its yield.
// The only limit is the forge's heat: wood, logs and plasma each reach a different temperature.

/obj/item/weapon/matsci_crucible
	name = "crucible"
	desc = "A heavy sandstone pot for melting sheets of different materials together in a forge."
	icon = 'icons/obj/matsci/utility.dmi'
	icon_state = "crucible"
	w_class = W_CLASS_MEDIUM
	force = 5
	light_color = LIGHT_COLOR_ORANGE
	/// Material ID -> sheets in it, in the order they went in.
	var/list/parts = list()
	/// Whether the sheets have melted together. Nothing can go in or come out but the alloy after that.
	var/melted = FALSE
	var/temperature = T20C

/obj/item/weapon/matsci_crucible/Destroy()
	processing_objects.Remove(src)
	if(!melted)
		pour_out()
	return ..()

/obj/item/weapon/matsci_crucible/proc/total_sheets()
	return matsci_total_parts(parts)

/// The material in it with the highest melting point: what the forge has to be hotter than.
/obj/item/weapon/matsci_crucible/proc/hardest_material()
	var/datum/material/hardest
	for(var/mat_id in parts)
		var/datum/material/M = material_list[mat_id]
		if(M && (!hardest || M.melt_temperature > hardest.melt_temperature))
			hardest = M
	return hardest

/obj/item/weapon/matsci_crucible/proc/material_names()
	. = list()
	for(var/mat_id in parts)
		var/datum/material/M = material_list[mat_id]
		. += M ? lowertext(M.processed_name) : mat_id

/obj/item/weapon/matsci_crucible/proc/cool_enough()
	var/datum/matsci_settings/S = matsci_settings()
	return temperature < S.crucible_cool_temperature

/obj/item/weapon/matsci_crucible/update_icon()
	overlays.len = 0
	set_light(0)
	if(!parts.len)
		return
	var/image/fill = image(icon, src, melted ? "crucible_melt" : "crucible_lumps")
	if(melted && !cool_enough())
		fill.color = LIGHT_COLOR_ORANGE
		set_light(1, 2)
	else
		fill.color = matsci_alloy_color(parts)
	overlays += fill

/obj/item/weapon/matsci_crucible/examine(mob/user)
	..()
	if(!parts.len)
		to_chat(user, "<span class='info'>It's empty.</span>")
		return
	var/list/amounts = list()
	for(var/mat_id in parts)
		var/datum/material/M = material_list[mat_id]
		amounts += "[parts[mat_id]] [M ? lowertext(M.processed_name) : mat_id]"
	if(melted)
		to_chat(user, "<span class='info'>[capitalize(english_list(material_names()))], melted together ([english_list(amounts)]).</span>")
		if(cool_enough())
			to_chat(user, "<span class='info'>It's cooled. Use it in hand to break the alloy out.</span>")
		else
			to_chat(user, "<span class='warning'>It's glowing hot. Let it cool or quench it in water first.</span>")
		return
	to_chat(user, "<span class='info'>It holds [english_list(amounts)].</span>")
	var/error = matsci_alloy_recipe_error(parts)
	if(error)
		to_chat(user, "<span class='warning'>[error]</span>")
		return
	var/datum/matsci_standard_alloy/standard = matsci_find_standard_alloy(parts)
	if(standard)
		to_chat(user, "<span class='info'>It'll make [standard.sheets_from(parts)] sheet\s of [lowertext(standard.name)].</span>")
	var/datum/material/hardest = hardest_material()
	if(hardest)
		to_chat(user, "<span class='info'>It needs to get hotter than [round(hardest.melt_temperature)]K to melt the [lowertext(hardest.processed_name)].</span>")
	if(istype(loc, /obj/structure/forge))
		var/obj/structure/forge/F = loc
		if(F.is_hot() && hardest && F.is_hot() <= hardest.melt_temperature)
			to_chat(user, "<span class='warning'>\The [F] isn't hot enough.</span>")

/obj/item/weapon/matsci_crucible/attackby(var/obj/item/I, var/mob/user)
	if(istype(I, /obj/item/stack/sheet))
		add_sheets(I, user)
		return 1
	return ..()

/obj/item/weapon/matsci_crucible/proc/add_sheets(var/obj/item/stack/sheet/S, var/mob/user)
	if(melted)
		to_chat(user, "<span class='warning'>What's in \the [src] has already melted together.</span>")
		return FALSE
	var/datum/material/M = matsci_alloy_sheet_material(S)
	if(!M)
		to_chat(user, "<span class='warning'>\The [S] won't alloy.</span>")
		return FALSE
	if(!matsci_alloyable(M))
		to_chat(user, "<span class='warning'>[M.name] is already an alloy, and won't alloy again.</span>")
		return FALSE
	if(!parts[M.id] && !matsci_alloy_has_room(parts.len))
		to_chat(user, "<span class='warning'>\The [src] can't take another material.</span>")
		return FALSE
	var/datum/matsci_settings/settings = matsci_settings()
	var/amount = min(S.amount, settings.crucible_capacity - total_sheets())
	if(amount <= 0)
		to_chat(user, "<span class='warning'>\The [src] is full.</span>")
		return FALSE
	S.use(amount)
	parts[M.id] += amount
	to_chat(user, "<span class='notice'>You put [amount] sheet\s of [lowertext(M.processed_name)] in \the [src].</span>")
	update_icon()
	return TRUE

/obj/item/weapon/matsci_crucible/proc/pour_out()
	var/turf/T = get_turf(src)
	for(var/mat_id in parts)
		var/datum/material/M = material_list[mat_id]
		if(M && T)
			M.spawn_sheets(T, parts[mat_id])
	parts = list()
	update_icon()

/obj/item/weapon/matsci_crucible/attack_self(mob/user)
	if(!parts.len)
		to_chat(user, "<span class='warning'>\The [src] is empty.</span>")
		return
	if(!melted)
		to_chat(user, "<span class='notice'>You tip the sheets out of \the [src].</span>")
		pour_out()
		return
	if(!cool_enough())
		to_chat(user, "<span class='warning'>\The [src] is still glowing hot. Let it cool or quench it in water first.</span>")
		return
	break_out(user)

/// Knocks the alloy out of a melted, cooled crucible, naming it first if it's a new one.
/obj/item/weapon/matsci_crucible/proc/break_out(mob/user)
	var/list/recipe = parts.Copy()
	var/datum/matsci_standard_alloy/standard = matsci_find_standard_alloy(recipe)
	if(standard)
		var/made = standard.sheets_from(recipe)
		knock_out(user, drop_stack(standard.yieldtype, get_turf(src), made), made, lowertext(standard.name))
		return
	var/datum/material/procgen/alloy/A = matsci_find_alloy(recipe)
	if(!A)
		var/new_name = matsci_ask_alloy_name(user)
		if(isnull(new_name))
			return
		// It may have gone somewhere while they were typing
		if(gcDestroyed || !melted || !user.Adjacent(src) || user.incapacitated())
			return
		A = matsci_find_alloy(recipe) // Someone may have made it meanwhile
		if(!A)
			if(new_name && matsci_alloy_name_error(new_name))
				to_chat(user, "<span class='warning'>[matsci_alloy_name_error(new_name)]</span>")
				return
			A = matsci_make_alloy(recipe, new_name || null)
			if(!A)
				to_chat(user, "<span class='warning'>[matsci_alloy_recipe_error(recipe) || "It won't come out."]</span>")
				return
			log_game("[key_name(user)] made a new alloy in a crucible, [A.name] ([A.id]): [A.recipe_text()].")
			to_chat(user, "<span class='notice'>You've made a new alloy: [A.name].</span>")
	knock_out(user, A.spawn_sheets(get_turf(src), total_sheets()), total_sheets(), lowertext(A.name))

/// Empties it after the alloy's come out, handing the user the sheets.
/obj/item/weapon/matsci_crucible/proc/knock_out(mob/user, var/obj/item/stack/sheet/sheets, var/amount, var/alloy_name)
	parts = list()
	melted = FALSE
	update_icon()
	playsound(src, 'sound/items/hammer_strike.ogg', 50, 1)
	to_chat(user, "<span class='notice'>You knock [amount] sheet\s of [alloy_name] out of \the [src].</span>")
	if(sheets && user)
		user.put_in_hands(sheets)

/obj/item/weapon/matsci_crucible/attempt_heating(atom/A, mob/user)
	var/heat = A.is_hot()
	if(!heat)
		return
	var/datum/matsci_settings/S = matsci_settings()
	var/was_cool = cool_enough()
	if(heat > temperature)
		temperature += (heat - temperature) * S.crucible_heat_rate
		processing_objects |= src
	if(!melted && parts.len && !matsci_alloy_recipe_error(parts))
		var/datum/material/hardest = hardest_material()
		if(hardest && temperature > hardest.melt_temperature)
			melted = TRUE
			visible_message("<span class='notice'>The [english_list(material_names())] in \the [src] melt together.</span>")
			update_icon()
			return
	if(cool_enough() != was_cool)
		update_icon()

/// Cooling, whenever it's not in a lit forge.
/obj/item/weapon/matsci_crucible/process()
	var/obj/structure/forge/F = loc
	if(istype(F) && F.status)
		return
	var/datum/matsci_settings/S = matsci_settings()
	var/was_cool = cool_enough()
	temperature += (T20C - temperature) * S.crucible_cool_rate
	if(temperature < T20C + 2)
		temperature = T20C
		processing_objects.Remove(src)
	if(cool_enough() != was_cool)
		update_icon()

/obj/item/weapon/matsci_crucible/afterattack(atom/target, mob/user, proximity_flag, click_parameters)
	if(proximity_flag && isobj(target) && !cool_enough())
		var/obj/O = target
		if(O.is_open_container() && O.reagents && O.reagents.has_reagent(WATER, 60))
			quench(O, user)
			return
	return ..()

/// Dunks it in water, cooling it at once.
/obj/item/weapon/matsci_crucible/proc/quench(var/obj/O, var/mob/user)
	if(!do_after(user, O, 1 SECONDS))
		return
	if(!O.reagents || !O.reagents.has_reagent(WATER, 60) || cool_enough())
		return
	playsound(src, 'sound/machines/hiss.ogg', 50, 1)
	O.reagents.remove_reagent(WATER, 20)
	temperature = T20C
	processing_objects.Remove(src)
	to_chat(user, "<span class='notice'>You quench \the [src] in \the [O].</span>")
	update_icon()
