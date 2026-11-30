/*
 * MATERIAL SCIENCE: ADMIN TOOLS
 *
 * The Matsci Panel (Admin tab) has everything in one place: the round's materials with their sprites, and buttons to
 * inspect, spawn, generate, reroll and toggle research and re-alloying. The same actions are also Debug verbs.
 * Tuning values are on the global matsci_settings_datum (the panel links to it).
 */

/proc/matsci_choose_material(var/mob/user, var/prompt = "Choose a material")
	if(!matsci_materials.len)
		to_chat(user, "<span class='warning'>No procgen materials have been generated yet.</span>")
		return null
	var/list/choices = list()
	for(var/datum/material/procgen/M in matsci_materials)
		choices["[M.name] (T[M.tier], [M.id])"] = M
	var/choice = input(user, prompt, "Material science") as null|anything in choices
	if(!choice)
		return null
	return choices[choice]

// ---------------- Sprites for the material table ----------------

/// Base64 PNG of an icon state tinted with a colour, cached (the panel redraws often).
var/list/matsci_admin_icon_cache = list()

/proc/matsci_admin_icon(var/state, var/color)
	var/key = "[state]|[color]"
	if(!matsci_admin_icon_cache[key])
		var/icon/I = icon('icons/obj/matsci/minerals.dmi', state, SOUTH, 1)
		if(color)
			I.Blend(color, ICON_MULTIPLY)
		matsci_admin_icon_cache[key] = icon2base64(I)
	return "<img src='data:image/png;base64,[matsci_admin_icon_cache[key]]' title='[state]' style='width:32px;height:32px;-ms-interpolation-mode:nearest-neighbor;image-rendering:pixelated'>"

/// The material's rock overlay, ore and sheet, tinted.
/proc/matsci_admin_sprites(var/datum/material/procgen/M)
	return "[matsci_admin_icon(M.overlay_state, M.color)][matsci_admin_icon(M.ore_state, M.color)][matsci_admin_icon(M.sheet_state, M.color)]"

/// The table of the round's materials. With panel, adds a column of action links.
/proc/matsci_materials_table(var/datum/matsci_panel/panel)
	var/list/dat = list("<table border='1' cellpadding='3' style='border-collapse:collapse'><tr><th>Overlay, ore, sheet</th><th>Name</th><th>ID</th><th>Tier</th><th>Resembles</th><th>Traits</th><th>Blunt</th><th>Sharp</th><th>Quality</th><th>Armor</th><th>Alloy.</th><th>Melt (K)</th><th>Value</th><th>Found on</th><th>Researched</th>[panel ? "<th>Actions</th>" : ""]</tr>")
	for(var/datum/material/procgen/M in matsci_materials)
		dat += "<tr>"
		dat += "<td style='background-color:#3a3a3a;white-space:nowrap'>[matsci_admin_sprites(M)]</td>"
		dat += "<td><span style='color:[M.color]'>&#9632;</span> [M.name]</td><td>[M.id]</td><td>[M.tier]</td>"
		dat += "<td>[english_list(M.primary_names(), "none")]</td>"
		dat += "<td>[english_list(M.trait_names(TRUE), "none")]</td>"
		dat += "<td>[M.brunt_damage_mod]</td><td>[M.sharpness_mod]</td><td>[M.quality_mod]</td><td>[M.armor_mod]</td><td>[M.alloyability]</td>"
		dat += "<td>[M.melt_temperature]</td><td>[M.value]</td>"
		var/datum/material/procgen/alloy/A = M
		dat += "<td>[matsci_is_alloy(M) ? "Alloy of [A.recipe_text()]" : english_list(M.found_on, "nowhere")]</td>"
		dat += "<td>[M.researched ? "Yes" : "No"]</td>"
		if(panel)
			dat += "<td style='white-space:nowrap'>[panel.panel_link("Spawn", "spawn=\ref[M]")] [panel.panel_link("Toggle research", "research=\ref[M]")] <a href='?_src_=vars;Vars=\ref[M]'>VV</a></td>"
		dat += "</tr>"
	dat += "</table>"
	return jointext(dat, "")

// ---------------- Actions (shared by the panel and the verbs) ----------------

/proc/matsci_admin_spawn(var/mob/user, var/datum/material/procgen/M)
	if(!M)
		return
	var/form = input(user, "Spawn ore or sheets of [M.name]?", "Material science") as null|anything in list("Ore", "Sheets")
	if(!form)
		return
	var/amount = input(user, "How many?", "Material science", 50) as null|num
	if(!amount || amount < 1)
		return
	amount = min(round(amount), 500)
	var/turf/T = get_turf(user)
	if(form == "Ore")
		M.spawn_ore(T, amount)
	else
		M.spawn_sheets(T, amount)
	log_admin("[key_name(user)] spawned [amount] [M.name] ([M.id]) [lowertext(form)] at [T.x],[T.y],[T.z].")
	feedback_add_details("admin_verb", "MSSP")

/proc/matsci_admin_generate(var/mob/user)
	var/datum/matsci_settings/S = matsci_settings()

	var/tier_choice = input(user, "Tier?", "Material science", "Random") as null|anything in list("Random", "1", "2", "3", "4")
	if(!tier_choice)
		return
	var/tier = tier_choice == "Random" ? matsci_pick_index_weighted(S.asteroid_tier_weights) : text2num(tier_choice)

	var/list/force_primaries = null
	if(alert(user, "Primary properties: roll them, or choose?", "Material science", "Roll", "Choose") == "Choose")
		force_primaries = list()
		for(var/i in 1 to 2)
			var/list/options = list("Done")
			for(var/mat_id in S.base_material_tiers)
				if(!(mat_id in force_primaries))
					options += mat_id
			var/picked = input(user, "Add a primary property (chosen: [english_list(force_primaries, "none")])", "Material science", "Done") as null|anything in options
			if(!picked || picked == "Done")
				break
			force_primaries += picked

	var/list/force_traits = null
	if(alert(user, "Secondary traits: roll them, or choose?", "Material science", "Roll", "Choose") == "Choose")
		force_traits = list()
		for(var/i in 1 to 3)
			var/list/options = list("Done")
			for(var/trait_id in matsci_get_traits())
				if(!(trait_id in force_traits))
					options += trait_id
			var/picked = input(user, "Add a trait (chosen: [english_list(force_traits, "none")])", "Material science", "Done") as null|anything in options
			if(!picked || picked == "Done")
				break
			force_traits += picked

	var/datum/material/procgen/M = matsci_generate_material(tier, force_primaries, force_traits)
	var/add_to_asteroid = alert(user, "Add [M.name] to the asteroid's ore spawns? (Only affects rock generated from now on.)", "Material science", "No", "Yes") == "Yes"
	if(add_to_asteroid)
		matsci_add_asteroid_material(M)

	to_chat(user, "<span class='notice'>Generated [M.name] ([M.id]), tier [M.tier]: [M.stat_summary()]. Resembles [english_list(M.primary_names(), "nothing")]; traits: [english_list(M.trait_names(TRUE), "none")].</span>")
	log_admin("[key_name(user)] generated procgen material [M.name] ([M.id])[add_to_asteroid ? " and added it to asteroid spawns" : ""].")
	message_admins("[key_name_admin(user)] generated procgen material [M.name] ([M.id])[add_to_asteroid ? " and added it to asteroid spawns" : ""].")
	feedback_add_details("admin_verb", "MSGN")

/proc/matsci_admin_reroll(var/mob/user)
	if(alert(user, "Replace the asteroid's procgen materials with a new set? Ore already on the map keeps its material; only rock generated from now on uses the new set.", "Material science", "Cancel", "Reroll") != "Reroll")
		return
	matsci_generate_round_set()
	var/list/names = list()
	for(var/mineral_name in matsci_asteroid_minerals)
		var/mineral/procgen/MIN = matsci_asteroid_minerals[mineral_name]
		names += "[mineral_name] (T[MIN.tier])"
	log_admin("[key_name(user)] rerolled the asteroid's procgen materials: [english_list(names)].")
	message_admins("[key_name_admin(user)] rerolled the asteroid's procgen materials: [english_list(names)].")
	feedback_add_details("admin_verb", "MSRR")

/proc/matsci_admin_toggle_researched(var/mob/user, var/datum/material/procgen/M)
	if(!M)
		return
	M.researched = !M.researched
	matsci_update_alloy_research()
	to_chat(user, "<span class='notice'>[M.name] is now [M.researched ? "researched" : "unresearched"].</span>")
	log_admin("[key_name(user)] set procgen material [M.name] ([M.id]) to [M.researched ? "researched" : "unresearched"].")

/proc/matsci_admin_toggle_realloying(var/mob/user)
	var/datum/matsci_settings/S = matsci_settings()
	S.allow_realloying = !S.allow_realloying
	to_chat(user, "<span class='notice'>Alloys can [S.allow_realloying ? "now" : "no longer"] be alloyed again.</span>")
	log_admin("[key_name(user)] [S.allow_realloying ? "enabled" : "disabled"] re-alloying.")
	message_admins("[key_name_admin(user)] [S.allow_realloying ? "enabled" : "disabled"] re-alloying.")
	feedback_add_details("admin_verb", "MSRA")

// ---------------- The panel ----------------

var/datum/matsci_panel/matsci_panel_datum

/datum/admins/proc/matsci_panel()
	set category = "Admin"
	set name = "Matsci Panel"
	set desc = "Procgen materials: list them with their sprites, spawn, generate, reroll, research and alloying settings"
	if(!check_rights(R_DEBUG))
		return
	if(!matsci_panel_datum)
		matsci_panel_datum = new
	matsci_panel_datum.show(usr)

/datum/matsci_panel/proc/panel_link(var/text, var/params)
	return "<a href='?src=\ref[src];[params]'>[text]</a>"

/datum/matsci_panel/proc/show(var/mob/user)
	var/datum/matsci_settings/S = matsci_settings()
	var/list/dat = list()
	dat += "<p>"
	dat += "[panel_link("Generate material", "generate=1")] "
	dat += "[panel_link("Reroll asteroid materials", "reroll=1")] "
	dat += "Re-alloying: [panel_link(S.allow_realloying ? "ON" : "OFF", "realloying=1")] "
	dat += "<a href='?_src_=vars;Vars=\ref[S]'>Settings (VV)</a> "
	dat += "[panel_link("Refresh", "refresh=1")]"
	dat += "</p>"
	var/alloy_count = 0
	for(var/datum/material/procgen/M in matsci_materials)
		if(matsci_is_alloy(M))
			alloy_count++
	dat += "<h2>Materials ([matsci_materials.len], [alloy_count] alloy[alloy_count == 1 ? "" : "s"])</h2>"
	if(!matsci_materials.len)
		dat += "<p>No procgen materials have been generated yet.</p>"
	else
		dat += matsci_materials_table(src)
	var/datum/browser/popup = new(user, "matsci_panel", "Matsci Panel", 1300, 650)
	popup.set_content(jointext(dat, ""))
	popup.open()

/datum/matsci_panel/Topic(href, href_list)
	if(!usr || !usr.client || !check_rights(R_DEBUG))
		return
	if(href_list["generate"])
		matsci_admin_generate(usr)
	else if(href_list["reroll"])
		matsci_admin_reroll(usr)
	else if(href_list["realloying"])
		matsci_admin_toggle_realloying(usr)
	else if(href_list["spawn"])
		var/datum/material/procgen/M = locate(href_list["spawn"]) in matsci_materials
		matsci_admin_spawn(usr, M)
	else if(href_list["research"])
		var/datum/material/procgen/M = locate(href_list["research"]) in matsci_materials
		matsci_admin_toggle_researched(usr, M)
	show(usr)

// ---------------- Debug verbs ----------------

/client/proc/matsci_list_materials()
	set category = "Debug"
	set name = "Matsci: List Materials"
	if(!check_rights(R_DEBUG))
		return
	var/dat = "<h2>Procgen materials ([matsci_materials.len])</h2>"
	dat += "<p>Settings: View Variables on <i>matsci_settings_datum</i>. The Matsci Panel (Admin tab) has buttons for everything.</p>"
	dat += matsci_materials_table()
	usr << browse(HTML_SKELETON(dat), "window=matsci_materials;size=1200x500")

/client/proc/matsci_inspect_material()
	set category = "Debug"
	set name = "Matsci: Inspect Material"
	if(!check_rights(R_DEBUG))
		return
	var/datum/material/procgen/M = matsci_choose_material(usr, "Which material do you want to inspect?")
	if(M)
		debug_variables(M)

/client/proc/matsci_spawn_material()
	set category = "Debug"
	set name = "Matsci: Spawn Material"
	if(!check_rights(R_DEBUG))
		return
	matsci_admin_spawn(usr, matsci_choose_material(usr, "Which material do you want to spawn?"))

/client/proc/matsci_generate_material_verb()
	set category = "Debug"
	set name = "Matsci: Generate Material"
	if(!check_rights(R_DEBUG))
		return
	matsci_admin_generate(usr)

/client/proc/matsci_reroll_round_set()
	set category = "Debug"
	set name = "Matsci: Reroll Asteroid Materials"
	if(!check_rights(R_DEBUG))
		return
	matsci_admin_reroll(usr)

/client/proc/matsci_toggle_researched()
	set category = "Debug"
	set name = "Matsci: Toggle Researched"
	if(!check_rights(R_DEBUG))
		return
	matsci_admin_toggle_researched(usr, matsci_choose_material(usr, "Which material's research flag do you want to toggle?"))

/client/proc/matsci_toggle_realloying()
	set category = "Debug"
	set name = "Matsci: Toggle Re-alloying"
	if(!check_rights(R_DEBUG))
		return
	matsci_admin_toggle_realloying(usr)
