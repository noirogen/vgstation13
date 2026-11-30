// Researching procgen materials, two ways. The material analyser studies one sheet or ore and gives it back; the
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
	for(var/trait_id in traits)
		var/datum/matsci_trait/T = matsci_get_trait(trait_id)
		if(T)
			. += "<li><b>[T.name]</b> (strength [traits[trait_id]]): [T.desc]</li>"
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
		return "<span class='notice'>\The [name] is a known material. [stat_summary()].</span>[examine_text()]"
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
	return "<span class='notice'>Unknown material. [jointext(hints, " ")] A material analyser or destructive analyzer could tell you more.</span>"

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

// The analyser

/obj/machinery/matsci_analyser
	name = "material analyser"
	desc = "Studies a sample of an unfamiliar material to work out its properties, prints a report and gives the sample back."
	icon = 'icons/obj/machines/research.dmi'
	icon_state = "protolathe"
	density = TRUE
	anchored = TRUE
	use_power = MACHINE_POWER_USE_IDLE
	idle_power_usage = 20
	active_power_usage = 2000
	machine_flags = SCREWTOGGLE | CROWDESTROY | WRENCHMOVE | FIXED2WORK
	var/obj/item/stack/loaded // One sheet or ore of a procgen material
	var/scanning = FALSE
	var/scan_speed = 1 // Divides scan time; set from the scanning modules

/obj/machinery/matsci_analyser/New()
	. = ..()
	component_parts = newlist(
		/obj/item/weapon/circuitboard/matsci_analyser,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/scanning_module,
		/obj/item/weapon/stock_parts/micro_laser,
	)
	RefreshParts()

/obj/machinery/matsci_analyser/RefreshParts()
	var/total = 0
	var/count = 0
	for(var/obj/item/weapon/stock_parts/scanning_module/SM in component_parts)
		total += SM.rating
		count++
	scan_speed = count ? max(1, total / count) : 1

/obj/machinery/matsci_analyser/Destroy()
	if(loaded)
		loaded.forceMove(get_turf(src))
		loaded = null
	return ..()

/obj/machinery/matsci_analyser/examine(mob/user)
	..()
	if(loaded)
		to_chat(user, "<span class='info'>It holds a sample of [loaded.name].</span>")

/obj/machinery/matsci_analyser/proc/sample_material()
	return loaded ? matsci_get_material(loaded.get_stack_material_id()) : null

/obj/machinery/matsci_analyser/proc/scan_time()
	var/datum/matsci_settings/S = matsci_settings()
	var/datum/material/procgen/M = sample_material()
	var/tier_mult = M ? S.analyser_tier_time_mult[clamp(M.tier, 1, S.analyser_tier_time_mult.len)] : 1
	return round(S.analyser_scan_time * tier_mult / scan_speed)

/obj/machinery/matsci_analyser/attackby(var/obj/item/I, var/mob/user)
	if(istype(I, /obj/item/stack/sheet/mineral/procgen) || istype(I, /obj/item/stack/ore/procgen))
		var/obj/item/stack/S = I
		if(stat & (NOPOWER|BROKEN|FORCEDISABLE) || panel_open)
			return
		if(loaded)
			to_chat(user, "<span class='warning'>\The [src] already holds a sample.</span>")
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
		to_chat(user, "<span class='notice'>You load a sample of \the [loaded] into \the [src].</span>")
		updateUsrDialog()
		return
	if(istype(I, /obj/item/stack/sheet) || istype(I, /obj/item/stack/ore))
		to_chat(user, "<span class='warning'>\The [src] only analyses unfamiliar materials.</span>")
		return
	return ..()

/obj/machinery/matsci_analyser/attack_hand(mob/user)
	if(..())
		return
	interact(user)

/obj/machinery/matsci_analyser/interact(mob/user)
	if(stat & (NOPOWER|BROKEN|FORCEDISABLE))
		return
	user.set_machine(src)
	var/dat = "<h2>Material Analyser</h2>"
	var/datum/material/procgen/M = sample_material()
	if(!loaded || !M)
		dat += "No sample loaded. Insert one sheet or ore of an unfamiliar material."
	else
		dat += "Sample: [loaded.name][M.researched ? " (already researched)" : ""]<br>"
		dat += "Estimated analysis time: [scan_time() / 10] seconds<br><br>"
		if(scanning)
			dat += "<b>Analysing...</b>"
		else
			dat += "<a href='?src=\ref[src];scan=1'>Analyse sample</a> <a href='?src=\ref[src];eject=1'>Eject sample</a><br>"
			dat += "<i>The sample is returned after analysis.</i>"
	var/datum/browser/popup = new(user, "matsci_analyser", name, 400, 250)
	popup.set_content(dat)
	popup.open()
	onclose(user, "matsci_analyser")

/obj/machinery/matsci_analyser/Topic(href, href_list)
	if(..())
		return 1
	if(href_list["eject"] && loaded && !scanning)
		loaded.forceMove(get_turf(src))
		loaded = null
	else if(href_list["scan"] && loaded && !scanning)
		start_scan(usr)
	updateUsrDialog()
	return 1

/obj/machinery/matsci_analyser/proc/start_scan(var/mob/user)
	var/datum/material/procgen/M = sample_material()
	if(!M)
		return
	scanning = TRUE
	use_power = MACHINE_POWER_USE_ACTIVE
	visible_message("<span class='notice'>\The [src] begins analysing the sample of [loaded.name].</span>")
	spawn(scan_time())
		finish_scan()

/obj/machinery/matsci_analyser/proc/finish_scan()
	scanning = FALSE
	use_power = MACHINE_POWER_USE_IDLE
	if(gcDestroyed)
		return
	var/datum/material/procgen/M = sample_material()
	if(!M || (stat & (NOPOWER|BROKEN|FORCEDISABLE)))
		visible_message("<span class='warning'>\The [src] buzzes: the analysis was interrupted.</span>")
		updateUsrDialog()
		return
	loaded.forceMove(get_turf(src)) // The sample comes back
	loaded = null
	matsci_research_material(M, src)
	updateUsrDialog()

/obj/machinery/matsci_analyser/crowbarDestroy(mob/user, obj/item/tool/crowbar/I)
	if(scanning)
		to_chat(user, "<span class='warning'>Wait for the analysis to finish first.</span>")
		return FALSE
	return ..()

/obj/item/weapon/circuitboard/matsci_analyser
	name = "Circuit board (Material Analyser)"
	desc = "A circuit board used to run a machine that analyses unfamiliar materials."
	build_path = /obj/machinery/matsci_analyser
	board_type = MACHINE
	origin_tech = Tc_MATERIALS + "=3;" + Tc_ENGINEERING + "=2;" + Tc_PROGRAMMING + "=2"
	req_components = list(
		/obj/item/weapon/stock_parts/scanning_module = 2,
		/obj/item/weapon/stock_parts/micro_laser = 1,
	)
