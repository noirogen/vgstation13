// Trait effects of procgen materials.
//
// Objects made of procgen materials carry a /datum/component/matsci_traits with their traits (trait ID -> strength).
// Items made from several materials (in the protolathe) get the traits of all of them; the strongest of each wins.
// Effects come from:
//  - /datum/material/procgen/on_use(): hits with a weapon, sheet or other item (the material's own hook).
//  - The component: thrown impacts, being picked up, and passive effects while held or worn, processing only then.
//  - Structure hooks (procgen glass, walls): touching, hitting and bumping into them.
//  - /datum/material/procgen/on_heated(): heating a smithing piece past its melting point.
// Hits, bursts and blasts on people go in attack logs; explosions also message admins.

/// Traits that do something once an object is made (not the pure stat modifiers, which are already in the material).
var/list/matsci_effect_traits = list("explosive", "toxic", "radioactive", "searing", "charged", "luminous", "lightweight", "heavy", "phasic")
/// Traits that act every couple of seconds while the object is held or worn.
var/list/matsci_passive_traits = list("toxic", "radioactive")

/// The traits an object or turf made of procgen materials carries, or null.
/proc/matsci_traits_of(var/atom/A)
	if(!A)
		return null
	var/datum/component/matsci_traits/C = A.get_component(/datum/component/matsci_traits)
	if(C)
		return C.traits
	var/datum/material/procgen/M
	if(isobj(A))
		var/obj/O = A
		M = O.material_type
	else if(istype(A, /turf/simulated/wall/mineral/procgen))
		var/turf/simulated/wall/mineral/procgen/W = A
		M = matsci_get_material(W.matsci_mat_id)
	return istype(M) ? M.traits : null

/// Gives an object made of a single procgen material (material_type) that material's trait effects.
/proc/matsci_attach_material_traits(var/obj/O)
	var/datum/material/procgen/M = O.material_type
	if(istype(M))
		matsci_attach_traits(O, M.traits, M.color)

/// Merges trait lists, keeping the strongest of each trait.
/proc/matsci_merge_traits(var/list/into, var/list/from)
	for(var/trait_id in from)
		into[trait_id] = max(into[trait_id], from[trait_id])
	return into

/// Gives A the traits that have effects (merging with any it already has). Returns the component, or null if none apply.
/proc/matsci_attach_traits(var/atom/A, var/list/traits, var/color)
	if(!A || !traits)
		return null
	var/list/effective = list()
	for(var/trait_id in traits)
		if(trait_id in matsci_effect_traits)
			effective[trait_id] = traits[trait_id]
	if(!effective.len)
		return null
	var/datum/component/matsci_traits/C = A.get_component(/datum/component/matsci_traits)
	if(C)
		C.add_traits(effective, color)
		return C
	return A.add_component(/datum/component/matsci_traits, effective, color)

/datum/component/matsci_traits
	var/list/traits = list()
	var/glow_color
	var/list/next_use = list() // Trait ID -> world.time it can act again
	var/processing = FALSE
	var/tick = 0
	var/charge_tick = 0
	var/applied_slowdown = FALSE
	/// Stat multiplier for stock parts made from replacement materials in the protolathe. Nothing reads it yet.
	var/efficiency = 1
	/// What the protolathe's scaling changed: list(label, old value, new value) each. Shown by the material analyser.
	var/list/stat_changes = list()

/datum/component/matsci_traits/initialize(var/list/new_traits, var/new_color)
	if(!isatom(parent))
		return FALSE
	parent.register_event(/event/throw_impact, src, nameof(src::on_throw_impact()))
	if(isitem(parent))
		parent.register_event(/event/equipped, src, nameof(src::on_equipped()))
	add_traits(new_traits, new_color)
	return TRUE

/datum/component/matsci_traits/Destroy()
	stop_processing()
	parent.unregister_event(/event/throw_impact, src, nameof(src::on_throw_impact()))
	if(isitem(parent))
		parent.unregister_event(/event/equipped, src, nameof(src::on_equipped()))
	..()

/datum/component/matsci_traits/proc/add_traits(var/list/new_traits, var/new_color)
	matsci_merge_traits(traits, new_traits)
	if(new_color && !glow_color)
		glow_color = new_color
	apply_static_effects()
	if(self_charging())
		start_processing()

/// Effects that just change the object: glowing and worn slowdown.
/datum/component/matsci_traits/proc/apply_static_effects()
	var/datum/matsci_settings/S = matsci_settings()
	var/atom/A = parent
	if(traits["luminous"])
		var/strength = traits["luminous"]
		A.set_light(max(1, round(S.luminous_range * strength)), S.luminous_power * strength, glow_color)
	if(!applied_slowdown && istype(A, /obj/item/clothing) && (traits["heavy"] || traits["lightweight"]))
		var/obj/item/clothing/C = A
		applied_slowdown = TRUE
		if(traits["heavy"])
			C.slowdown += S.heavy_slowdown * traits["heavy"]
		if(traits["lightweight"] && C.slowdown > NO_SLOWDOWN)
			C.slowdown = NO_SLOWDOWN + (C.slowdown - NO_SLOWDOWN) * max(0, 1 - S.lightweight_slowdown_fraction * traits["lightweight"])

/// TRUE (and starts the cooldown) if trait_id may act now.
/datum/component/matsci_traits/proc/ready(var/trait_id, var/cooldown)
	if(world.time < next_use[trait_id])
		return FALSE
	next_use[trait_id] = world.time + cooldown
	return TRUE

/datum/component/matsci_traits/proc/has_passive_traits()
	for(var/trait_id in matsci_passive_traits)
		if(traits[trait_id])
			return TRUE
	return FALSE

/// The cell a charged object recharges: itself if it's a cell, otherwise its own cell.
/datum/component/matsci_traits/proc/charged_cell()
	var/atom/A = parent
	if(istype(A, /obj/item/weapon/cell))
		return A
	var/obj/item/weapon/cell/C = A.get_cell()
	return istype(C) ? C : null

/// Charged objects with a cell process all the time, like self-charging energy guns.
/datum/component/matsci_traits/proc/self_charging()
	return traits["charged"] && charged_cell()

/datum/component/matsci_traits/proc/start_processing()
	if(processing || !(has_passive_traits() || self_charging()))
		return
	processing = TRUE
	active_components += src

/datum/component/matsci_traits/proc/stop_processing()
	processing = FALSE
	active_components -= src

/datum/component/matsci_traits/proc/on_equipped(var/mob/user)
	if(!user)
		var/atom/A = parent
		user = A.loc
	if(!ismob(user))
		return
	var/datum/matsci_settings/S = matsci_settings()
	if(traits["toxic"] && matsci_barehanded(user, parent) && ready("toxic_touch", S.trait_cooldown))
		matsci_toxin(user, S.toxic_touch_damage * traits["toxic"], parent, "are burned by the toxic residue on")
	start_processing()

/// Every 2 seconds. Toxic and radioactive act while held or worn; charged objects recharge wherever they are.
/// Stops once nobody holds it, unless it's self-charging.
/datum/component/matsci_traits/process()
	tick++
	if(tick % 4)
		return
	var/atom/movable/A = parent
	if(!A || A.gcDestroyed)
		stop_processing()
		return
	var/charging = self_charging()
	if(charging)
		recharge()
	if(!ismob(A.loc))
		if(!charging)
			stop_processing()
		return
	var/mob/living/holder = A.loc
	var/datum/matsci_settings/S = matsci_settings()
	if(traits["toxic"] && matsci_barehanded(holder, A))
		matsci_toxin(holder, S.toxic_held_damage * traits["toxic"], A)
	if(traits["radioactive"] && istype(holder))
		holder.apply_radiation(S.radioactive_held_rads * traits["radioactive"], RAD_EXTERNAL)

/// Every 2 seconds. Energy guns recharge like the captain's antique laser: one shot's worth every few ticks (fewer at
/// higher strength). Everything else recharges its cell like an RTG power cell: a little every tick.
/datum/component/matsci_traits/proc/recharge()
	var/obj/item/weapon/cell/cell = charged_cell()
	if(!cell || cell.charge >= cell.maxcharge)
		return
	var/datum/matsci_settings/S = matsci_settings()
	var/atom/A = parent
	if(istype(A, /obj/item/weapon/gun/energy))
		var/obj/item/weapon/gun/energy/G = A
		charge_tick++
		if(charge_tick < max(1, round(S.charged_recharge_ticks / traits["charged"])))
			return
		charge_tick = 0
		cell.give(G.charge_cost)
		G.update_icon()
		return
	cell.charge = min(cell.maxcharge, cell.charge + S.charged_cell_rate * traits["charged"])
	cell.updateicon()
	if(cell != A)
		A.update_icon()

/datum/component/matsci_traits/proc/on_throw_impact(var/atom/hit_atom, var/speed, var/mob/user, var/atom/thrown_atom)
	var/datum/matsci_settings/S = matsci_settings()
	if(traits["explosive"] && prob(S.explosive_throw_chance * traits["explosive"]))
		matsci_explode(parent, traits["explosive"], user, "thrown impact")

/// TRUE if user is holding I in a hand with nothing on their hands.
/proc/matsci_barehanded(var/mob/user, var/obj/item/I)
	if(!ishuman(user) || !istype(I) || !user.is_holding_item(I))
		return FALSE
	var/mob/living/carbon/human/H = user
	return !H.gloves

/proc/matsci_toxin(var/mob/living/L, var/amount, var/atom/source, var/message)
	if(!istype(L) || amount <= 0)
		return
	L.adjustToxLoss(amount)
	if(message)
		to_chat(L, "<span class='warning'>You [message] \the [source]!</span>")

/// A small capped blast at A. Never heavy or devastating; admins are told.
/proc/matsci_explode(var/atom/A, var/strength, var/mob/user, var/cause)
	var/datum/matsci_settings/S = matsci_settings()
	var/turf/T = get_turf(A)
	if(!T)
		return
	var/datum/component/matsci_traits/C = A.get_component(/datum/component/matsci_traits)
	if(C && !C.ready("explosive", S.explosive_cooldown))
		return
	var/light = S.explosive_light_range + (strength >= S.explosive_big_strength ? 1 : 0)
	var/who = user ? "[key_name(user)]" : "no one"
	message_admins("Procgen material explosion ([cause]) of \the [A] by [user ? key_name_admin(user) : "no one"] at [formatJumpTo(T)].")
	log_game("Procgen material explosion ([cause]) of [A] by [who] at [T.x],[T.y],[T.z].")
	A.visible_message("<span class='danger'>\The [A] detonates!</span>")
	explosion(T, -1, -1, light, S.explosive_flash_range, adminlog = 0, whodunnit = user)

/// A weapon, sheet or other item made of procgen material hitting target. Called from the material's on_use().
/proc/matsci_trait_hit(var/obj/source, var/atom/target, var/mob/user)
	var/list/traits = matsci_traits_of(source)
	if(!traits || !traits.len || !target || target == user)
		return
	if(!isliving(target)) // Hitting objects (or loading sheets into machines) does nothing
		return
	var/datum/matsci_settings/S = matsci_settings()
	var/datum/component/matsci_traits/C = source.get_component(/datum/component/matsci_traits)
	var/mob/living/L = target
	if(traits["explosive"] && prob(S.explosive_hit_chance * traits["explosive"]))
		matsci_explode(source, traits["explosive"], user, "melee hit")
		if(!source || source.gcDestroyed)
			return
	if(traits["toxic"])
		matsci_toxin(L, rand(1, S.toxic_hit_damage) * traits["toxic"], source)
		if(user)
			add_attacklogs(user, L, "poisoned (toxic material)", object = source, admin_warn = FALSE)
	if(traits["radioactive"])
		L.apply_radiation(rand(1, S.radioactive_hit_rads) * traits["radioactive"], RAD_EXTERNAL)
		if(user)
			add_attacklogs(user, L, "irradiated (radioactive material)", object = source, admin_warn = FALSE)
	if(traits["searing"] && (!C || C.ready("searing", S.trait_cooldown)) && prob(S.searing_chance * traits["searing"]))
		L.adjust_fire_stacks(S.searing_fire_stacks * traits["searing"])
		L.ignite()
		L.visible_message("<span class='danger'>\The [source] sets [L] alight!</span>")
		if(user)
			add_attacklogs(user, L, "set on fire (searing material)", object = source)
	if(traits["phasic"] && (!C || C.ready("phasic", S.trait_cooldown)) && prob(S.phasic_chance * traits["phasic"]))
		matsci_phase(source, L, user, traits["phasic"])

/// Phazon-like: an EMP or a teleport of the target or the wielder, and sometimes the item teleports away.
/proc/matsci_phase(var/obj/source, var/atom/target, var/mob/user, var/strength)
	if(prob(50))
		empulse(get_turf(pick(source, target, user)), round(0.25 * strength), round(0.5 * strength) + 1, 1)
	else
		var/atom/movable/victim = pick(target, user)
		if(victim)
			do_teleport(victim, get_turf(victim), max(1, round(strength * 2)), asoundin = 'sound/effects/phasein.ogg')
	if(prob(20 / max(1, strength)))
		if(user)
			to_chat(user, "<span class='warning'>\The [source] teleports away!</span>")
		do_teleport(source, get_turf(source), max(1, round(strength * 3)), asoundin = 'sound/effects/phasein.ogg')

/datum/material/procgen/on_use(obj/source, atom/target, mob/user)
	if(!..())
		return
	// Only hits with an item count. A bare hand clicking the object also calls this (with no user), as do chairs being
	// buckled into; touching is left to the pickup and structure hooks.
	if(!user || !istype(source, /obj/item))
		return
	matsci_trait_hit(source, target, user)

/// Called when a smithing piece made of this material is heated. Base materials don't care.
/datum/material/proc/on_heated(var/obj/source, var/temperature, var/mob/user)
	return

/datum/material/procgen/on_heated(var/obj/source, var/temperature, var/mob/user)
	var/strength = traits["explosive"]
	if(!strength || temperature <= melt_temperature)
		return
	var/datum/matsci_settings/S = matsci_settings()
	if(prob(S.explosive_heat_chance * strength))
		matsci_explode(source, strength, user, "heated past its melting point")

/datum/material/procgen/apply_material_appearance(var/obj/O)
	if(color && !istype(O, /obj/item/stack)) // Stacks can merge with stacks of other materials, so leave them untinted
		O.color = color
	matsci_attach_traits(O, traits, color)

// Structures: radioactive ones burst like uranium walls when touched, hit or bumped; toxic ones hurt bare hands.

/// Someone touched (user, barehanded), hit or bumped into structure S. Returns nothing.
/proc/matsci_structure_contact(var/atom/S, var/mob/user, var/touched = FALSE)
	var/list/traits = matsci_traits_of(S)
	if(!traits)
		return
	var/datum/matsci_settings/S_settings = matsci_settings()
	if(traits["radioactive"])
		matsci_structure_burst(S, user)
	if(touched && traits["toxic"] && ishuman(user))
		var/mob/living/carbon/human/H = user
		if(!H.gloves)
			matsci_toxin(H, S_settings.toxic_touch_damage * traits["toxic"], S, "are burned by the toxic residue on")

/// A burst of radiation around S, which sets off nearby radioactive procgen structures. Cooldown like uranium walls.
/proc/matsci_structure_burst(var/atom/S, var/mob/user)
	if(!matsci_structure_ready(S))
		return
	var/list/traits = matsci_traits_of(S)
	var/strength = traits ? traits["radioactive"] : 0
	if(!strength)
		return
	var/datum/matsci_settings/settings = matsci_settings()
	emitted_harvestable_radiation(get_turf(S), 3 * strength, range = settings.radioactive_burst_range + 2)
	for(var/mob/living/L in range(settings.radioactive_burst_range, S))
		L.apply_radiation(settings.radioactive_burst_rads * strength, RAD_EXTERNAL)
	log_game("Radioactive procgen structure [S] burst at [S.x],[S.y],[S.z][user ? ", set off by [key_name(user)]" : ""].")
	for(var/turf/simulated/wall/mineral/procgen/W in range(settings.radioactive_burst_range, S))
		if(W != S)
			matsci_structure_burst(W)
	for(var/obj/O in range(settings.radioactive_burst_range, S))
		if(O != S && O.anchored && istype(O.material_type, /datum/material/procgen))
			matsci_structure_burst(O)

/// 1.5 second cooldown between bursts of the same structure, as for uranium walls.
/proc/matsci_structure_ready(var/atom/S)
	if(istype(S, /turf/simulated/wall/mineral/procgen))
		var/turf/simulated/wall/mineral/procgen/W = S
		if(world.time <= W.matsci_last_burst + 15)
			return FALSE
		W.matsci_last_burst = world.time
		return TRUE
	var/datum/component/matsci_traits/C = S.get_component(/datum/component/matsci_traits)
	return C ? C.ready("burst", 15) : FALSE

/// Gives a structure made of procgen material M its trait effects (glow, burst cooldowns).
/proc/matsci_structure_traits(var/atom/S, var/datum/material/procgen/M)
	if(!istype(M))
		return
	if(isturf(S))
		var/strength = M.traits["luminous"]
		if(strength)
			var/datum/matsci_settings/settings = matsci_settings()
			S.set_light(max(1, round(settings.luminous_range * strength)), settings.luminous_power * strength, M.color)
		return
	matsci_attach_traits(S, M.traits, M.color)
