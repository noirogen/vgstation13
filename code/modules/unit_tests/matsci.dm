// Procedurally generated materials: generation rules, storage, stack identity, smelting.

/datum/unit_test/matsci/start()

/datum/unit_test/matsci/generation/start()
	var/datum/matsci_settings/S = matsci_settings()
	var/list/stat_names = list("brunt_damage_mod", "sharpness_mod", "quality_mod", "armor_mod")
	for(var/tier in 1 to 4)
		var/low = S.stat_floor_by_tier[tier]
		var/high = S.stat_ceiling_by_tier[tier]
		var/average = (low + high) / 2
		for(var/i in 1 to 25)
			// No primaries or traits, so the stats are the raw roll (traits like Dense modify them afterwards).
			var/datum/material/procgen/M = matsci_generate_material(tier, list(), list())
			if(!M.id || material_list[M.id] != M)
				fail("[M.name] was not registered in material_list")
			if(M.tier != tier)
				fail("[M.name] has tier [M.tier], expected [tier]")
			var/best = 0
			for(var/stat in stat_names)
				var/value = M.vars[stat]
				best = max(best, value)
				if(value < low - 0.001 || value > high + 0.001) // round(x, 0.01) can land a hair under a bound
					fail("[M.name] (T[tier]) [stat] = [value], outside [low]-[high]")
			if(best < average)
				fail("[M.name] (T[tier]) has no stat at or above the tier average [average]")
			if(M.melt_temperature < S.melt_min_by_tier[tier] || M.melt_temperature > S.melt_max_by_tier[tier])
				fail("[M.name] (T[tier]) melts at [M.melt_temperature], outside its tier band")

	// Every rolled material resembles one base material, sometimes two
	for(var/i in 1 to 30)
		var/datum/material/procgen/R = matsci_generate_material(rand(1, 4))
		if(R.primaries.len < 1 || R.primaries.len > 2)
			fail("[R.name] resembles [R.primaries.len] base materials")

	var/list/seen = list()
	for(var/datum/material/procgen/M in matsci_materials)
		var/key = lowertext(M.name)
		if(seen[key])
			fail("Duplicate procgen material name: [M.name]")
		seen[key] = TRUE

/datum/unit_test/matsci/sprites/start()
	var/ore_file = 'icons/obj/matsci/ores.dmi'
	var/sheet_file = 'icons/obj/matsci/sheets.dmi'
	var/overlay_file = 'icons/turf/matsci/mine_overlays.dmi'
	var/wall_file = 'icons/turf/matsci/walls.dmi'
	var/datum/matsci_settings/S = matsci_settings()
	var/list/expected = list()
	for(var/state in S.ore_sprites)
		expected[state] = ore_file
	for(var/state in S.sheet_sprites)
		expected[state] = sheet_file
	for(var/state in S.overlay_sprites + S.embed_fallback)
		expected[state] = overlay_file
	for(var/state in expected)
		if(!has_icon(expected[state], state))
			fail("[expected[state]] has no state [state]")
	// Every sheet sprite has a wall sprite set, and every set has its smoothing and false wall states
	for(var/sheet_state in S.sheet_sprites)
		if(!S.wall_sprites[sheet_state])
			fail("Sheet sprite [sheet_state] has no wall sprite set")
	var/list/wall_sets = list(S.wall_sprite_fallback)
	for(var/sheet_state in S.wall_sprites)
		wall_sets |= S.wall_sprites[sheet_state]
	for(var/wall_set in wall_sets)
		for(var/junction in 0 to 15)
			if(!has_icon(wall_file, "[wall_set][junction]"))
				fail("[wall_file] has no state [wall_set][junction]")
		for(var/suffix in list("fwall_open", "fwall_opening", "fwall_closing"))
			if(!has_icon(wall_file, "[wall_set][suffix]"))
				fail("[wall_file] has no state [wall_set][suffix]")
	for(var/i in 1 to 10)
		var/datum/material/procgen/M = matsci_generate_material(rand(1, 4))
		var/list/picked = list()
		picked[M.ore_state] = ore_file
		picked[M.sheet_state] = sheet_file
		picked[M.overlay_state] = overlay_file
		picked[M.embed_state] = overlay_file
		for(var/state in picked)
			if(!has_icon(picked[state], state))
				fail("[M.name] got sprite state [state], which [picked[state]] doesn't have")
		if(!(M.ore_state in S.ore_sprites) || !(M.sheet_state in S.sheet_sprites) || !(M.overlay_state in S.overlay_sprites))
			fail("[M.name] got sprites from outside the settings lists: [M.ore_state], [M.sheet_state], [M.overlay_state]")
	// Sprites of the material's shape are favoured: with a huge weight, a crystalline material only gets crystal sprites
	var/old_weight = S.sprite_shape_weight
	S.sprite_shape_weight = 1000000
	var/datum/material/procgen/C = matsci_generate_material(2, list(MAT_DIAMOND), list())
	assert_eq(matsci_sprite_shape(C), "crystalline")
	for(var/i in 1 to 5)
		matsci_pick_sprites(C)
		if(S.ore_sprites[C.ore_state] != "crystalline" || S.sheet_sprites[C.sheet_state] != "crystalline" || S.overlay_sprites[C.overlay_state] != "crystalline")
			fail("A crystalline material got non-crystal sprites: [C.ore_state], [C.sheet_state], [C.overlay_state]")
			break
	S.sprite_shape_weight = old_weight

	// The scanner shows procgen deposits from the matsci overlay file, with that file's states
	var/datum/material/procgen/D = matsci_generate_material(1)
	var/mineral/procgen/deposit = new(D, 0)
	assert_eq(deposit.get_scan_icon(), overlay_file)
	assert_eq(deposit.get_scan_state(), D.overlay_state)
	assert_eq(deposit.get_scan_state(TRUE), D.embed_state)

/datum/unit_test/matsci/explosive_tier/start()
	// Round-threatening traits never roll below their minimum material tier.
	for(var/i in 1 to 200)
		var/tier = (i % 2) + 1
		var/list/traits = matsci_roll_traits(tier, null)
		if("explosive" in traits)
			fail("Explosive rolled on a tier [tier] material")
			return

/datum/unit_test/matsci/melt_bands/start()
	var/datum/matsci_settings/S = matsci_settings()
	for(var/tier in 2 to 4)
		if(S.melt_min_by_tier[tier] <= S.melt_min_by_tier[tier - 1])
			fail("Tier [tier] minimum melting point is not above tier [tier - 1]'s")
		if(S.melt_max_by_tier[tier] <= S.melt_max_by_tier[tier - 1])
			fail("Tier [tier] maximum melting point is not above tier [tier - 1]'s")
	for(var/tier in 1 to 4)
		if(S.melt_max_by_tier[tier] * 0.9 > TEMPERATURE_WELDER)
			fail("Tier [tier] materials can melt above what a welder can smith")

/datum/unit_test/matsci/storage/start()
	var/datum/material/procgen/M = matsci_generate_material(1, list(), list())
	var/datum/materials/holder = new
	assert_eq(holder.getAmount(M.id), 0)
	holder.addAmount(M.id, 100)
	assert_eq(holder.getAmount(M.id), 100)
	var/datum/materials/other = new
	other.addFrom(holder, TRUE)
	assert_eq(other.getAmount(M.id), 100)
	assert_eq(holder.getAmount(M.id), 0)
	qdel(holder)
	qdel(other)

/datum/unit_test/matsci/stacks/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/A = matsci_generate_material(1, list(), list())
	var/datum/material/procgen/B = matsci_generate_material(1, list(), list())

	var/obj/item/stack/ore/procgen/ore_a = drop_material_stack(/obj/item/stack/ore/procgen, T, 10, A.id)
	var/obj/item/stack/ore/procgen/ore_b = drop_material_stack(/obj/item/stack/ore/procgen, T, 10, B.id)
	if(ore_a == ore_b)
		fail("Ores of two different materials merged")
	assert_eq(ore_a.mat_id, A.id)
	assert_eq(ore_b.mat_id, B.id)
	if(ore_a.can_stack_with(ore_b))
		fail("can_stack_with() allows ores of different materials")

	var/obj/item/stack/ore/procgen/more_a = drop_material_stack(/obj/item/stack/ore/procgen, T, 5, A.id)
	assert_eq(more_a, ore_a)
	assert_eq(ore_a.amount, 15)
	assert_eq(ore_a.materials.getAmount(A.id), 15 * A.cc_per_sheet)

	var/obj/item/stack/ore/procgen/copy = ore_a.create_like(null)
	assert_eq(copy.mat_id, A.id)
	assert_eq(copy.amount, 1)
	qdel(copy)

	var/obj/structure/ore_box/box = new(T)
	box.try_add_ore(ore_a)
	box.try_add_ore(ore_b)
	assert_eq(box.stored_ores[A.id], 15)
	assert_eq(box.stored_ores[B.id], 10)
	qdel(ore_a)
	qdel(ore_b)

	box.dump_everything()
	var/list/totals = list()
	for(var/obj/item/stack/ore/procgen/O in T)
		if(O.gcDestroyed)
			continue
		totals[O.mat_id] += O.amount
	assert_eq(totals[A.id], 15)
	assert_eq(totals[B.id], 10)

/datum/unit_test/matsci/smelting/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/M = matsci_generate_material(2, list(), list())
	var/datum/materials/ore = new
	ore.addAmount(M.id, M.cc_per_sheet * 7 + 5)
	assert_eq(matsci_smelt_procgen(ore, T), 7)
	var/obj/item/stack/sheet/mineral/procgen/sheet = locate(/obj/item/stack/sheet/mineral/procgen) in T
	if(!sheet)
		fail("No procgen sheets were made")
		return
	assert_eq(sheet.mat_id, M.id)
	assert_eq(sheet.amount, 7)
	assert_eq(ore.getAmount(M.id), 5)
	qdel(ore)

/// How many things of exactly this type (summing stack amounts) are on T, optionally only of one procgen material. Ignores deleted things.
/proc/matsci_test_count(var/turf/T, var/thing_type, var/mat_id)
	. = 0
	for(var/atom/movable/A in T)
		if(A.gcDestroyed || A.type != thing_type)
			continue
		if(mat_id && (!("mat_id" in A.vars) || A.vars["mat_id"] != mat_id))
			continue
		if(istype(A, /obj/item/stack))
			var/obj/item/stack/S = A
			. += S.amount
		else
			. += 1

/datum/unit_test/matsci/sheet_recipes/start()
	var/datum/material/procgen/plain = matsci_generate_material(1, list(MAT_IRON), list())
	var/datum/material/procgen/glassy = matsci_generate_material(1, list(MAT_GLASS), list())
	var/obj/item/stack/sheet/mineral/procgen/plain_sheet = new(null, 1, plain.id)
	var/obj/item/stack/sheet/mineral/procgen/glass_sheet = new(null, 1, glassy.id)
	if(!(blacksmithing_recipes in plain_sheet.recipes))
		fail("Procgen sheets can't be used for blacksmithing")
	if(!(blacksmithing_recipes in glass_sheet.recipes))
		fail("Glass-primary procgen sheets can't be used for blacksmithing")
	var/found_window = FALSE
	for(var/datum/stack_recipe/R in glass_sheet.recipes)
		if(R.result_type == /obj/structure/window/procgen/loose)
			found_window = TRUE
	if(!found_window)
		fail("Glass-primary procgen sheets can't make windows")
	for(var/datum/stack_recipe/R in plain_sheet.recipes)
		if(R.result_type == /obj/structure/window/procgen/loose)
			fail("Procgen sheets without the glass primary can make windows")
		// Recipes with these set are hidden on maps without the matching z-level
		if(R.z_up_required || R.z_down_required)
			fail("Procgen recipe [R.title] needs a z-level above or below")
	qdel(plain_sheet)
	qdel(glass_sheet)

/datum/unit_test/matsci/glass_variants/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/M = matsci_generate_material(2, list(MAT_GLASS), list())
	var/datum/material/procgen/not_glass = matsci_generate_material(2, list(MAT_IRON), list())
	var/obj/structure/window/procgen/W = new /obj/structure/window/procgen/loose(T)
	if(W.matsci_set_material(not_glass.id))
		fail("A window was made of a material without the glass primary")
	if(!W.matsci_set_material(M.id))
		fail("A window couldn't be made of a glass-primary material")
		return
	var/expected = max(1, round(initial(W.health) * matsci_glass_health_mult(M), 1))
	assert_eq(W.maxHealth, expected)
	assert_eq(W.health, expected)
	if(!findtext(W.name, lowertext(M.name)))
		fail("Procgen window is called [W.name]")

	W.drop_glass_sheets(T)
	assert_eq(matsci_test_count(T, /obj/item/stack/sheet/mineral/procgen, M.id), W.sheetamount)

	var/glass_shards = matsci_test_count(T, /obj/item/weapon/shard)
	var/obj/item/weapon/shard/procgen/shard = W.spawnBrokenPieces()
	if(!istype(shard))
		fail("Procgen window didn't break into a procgen shard")
	else
		assert_eq(shard.mat_id, M.id)
		assert_eq(shard.glass, M.sheettype)
		assert_eq(shard.materials.getAmount(M.id), M.cc_per_sheet)
		assert_eq(shard.materials.getAmount(MAT_GLASS), 0)
	if(matsci_test_count(T, /obj/item/weapon/shard) != glass_shards)
		fail("Procgen window also dropped a glass shard")
	qdel(W)
	for(var/obj/item/I in T)
		qdel(I)

	// Reinforced procgen windows give back sheets and rods, and break into a shard and rods
	for(var/window_type in list(/obj/structure/window/procgen/reinforced/loose, /obj/structure/window/full/procgen/reinforced/loose))
		var/obj/structure/window/RW = new window_type(T)
		RW.matsci_set_material(M.id)
		assert_eq(RW.maxHealth, max(1, round(40 * matsci_glass_health_mult(M), 1)))
		if(!findtext(RW.name, "reinforced"))
			fail("Reinforced procgen window is called [RW.name]")
		RW.drop_glass_sheets(T)
		assert_eq(matsci_test_count(T, /obj/item/stack/sheet/mineral/procgen, M.id), RW.sheetamount)
		assert_eq(matsci_test_count(T, /obj/item/stack/rods), RW.sheetamount)
		for(var/obj/item/I in T)
			qdel(I)
		RW.spawnBrokenPieces()
		assert_eq(matsci_test_count(T, /obj/item/weapon/shard/procgen, M.id), 1)
		assert_eq(matsci_test_count(T, /obj/item/stack/rods), RW.sheetamount)
		qdel(RW)
		for(var/obj/item/I in T)
			qdel(I)

	// Windoor materials survive the trip between assembly and windoor, secure or not.
	var/obj/structure/windoor_assembly/procgen/WA = new(T)
	WA.matsci_set_material(M.id)
	var/obj/machinery/door/window/procgen/windoor = WA.make_windoor()
	assert_eq(windoor.type, /obj/machinery/door/window/procgen)
	assert_eq(windoor.material_type, M)
	var/obj/structure/windoor_assembly/procgen/WA2 = windoor.make_assembly()
	assert_eq(WA2.material_type, M)
	assert_eq(WA2.glass_type, M.sheettype)
	WA2.secure = TRUE
	var/obj/machinery/door/window/procgen/secure_windoor = WA2.make_windoor()
	assert_eq(secure_windoor.type, /obj/machinery/door/window/procgen/secure)
	assert_eq(secure_windoor.material_type, M)
	qdel(WA)
	qdel(windoor)
	qdel(WA2)
	qdel(secure_windoor)
	for(var/obj/item/I in T)
		qdel(I)

	// Broken procgen table doors leave a shard and the rods they were made with.
	var/obj/machinery/door/table/glass/procgen/TD = new(T)
	TD.matsci_set_material(M.id)
	var/table_rods = TD.sheet_amt
	var/shards_before = matsci_test_count(T, /obj/item/weapon/shard/procgen, M.id)
	var/rods_before = matsci_test_count(T, /obj/item/stack/rods)
	TD.health = 0
	TD.checkhealth()
	assert_eq(matsci_test_count(T, /obj/item/weapon/shard/procgen, M.id), shards_before + 1)
	assert_eq(matsci_test_count(T, /obj/item/stack/rods), rods_before + table_rods)

	// Taking a windoor assembly apart gives back its sheets and rods
	for(var/obj/item/I in T)
		qdel(I)
	var/obj/structure/windoor_assembly/procgen/WA3 = new(T)
	WA3.matsci_set_material(M.id)
	WA3.drop_glass_sheets(5)
	assert_eq(matsci_test_count(T, /obj/item/stack/sheet/mineral/procgen, M.id), 5)
	assert_eq(matsci_test_count(T, /obj/item/stack/rods), 5)
	qdel(WA3)

	var/obj/item/stack/tile/rglass/procgen/tiles = new(null, 5, M.id)
	var/obj/item/stack/tile/rglass/procgen/copy = tiles.create_like(null)
	assert_eq(copy.mat_id, M.id)
	assert_eq(tiles.materials.getAmount(M.id), 5 * M.cc_per_sheet)
	var/datum/material/procgen/other = matsci_generate_material(2, list(MAT_GLASS), list())
	var/obj/item/stack/tile/rglass/procgen/other_tiles = new(null, 1, other.id)
	if(tiles.can_stack_with(other_tiles))
		fail("Glass tiles of different materials can stack")
	qdel(tiles)
	qdel(copy)
	qdel(other_tiles)

/datum/unit_test/matsci/self_repair/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/M = matsci_generate_material(4, list(MAT_GLASS), list("self_repairing" = 1))
	var/datum/material/procgen/plain = matsci_generate_material(4, list(MAT_GLASS), list())
	var/obj/structure/window/procgen/W = new /obj/structure/window/procgen/loose(T)
	var/obj/structure/window/procgen/W_plain = new /obj/structure/window/procgen/loose(T)
	W.matsci_set_material(M.id)
	W_plain.matsci_set_material(plain.id)
	if(W in processing_objects)
		fail("An undamaged self-repairing window is processing")
	W.health = max(1, W.maxHealth - 3)
	W.healthcheck(null, FALSE)
	W_plain.health = max(1, W_plain.maxHealth - 3)
	W_plain.healthcheck(null, FALSE)
	if(!(W in processing_objects))
		fail("A damaged self-repairing window isn't processing")
	if(W_plain in processing_objects)
		fail("A damaged window without the self-repairing trait is processing")
	for(var/i in 1 to 10)
		if(!(W in processing_objects))
			break
		W.process()
	assert_eq(W.health, W.maxHealth)
	if(W in processing_objects)
		fail("A fully repaired window is still processing")
	qdel(W)
	qdel(W_plain)

	var/obj/machinery/door/window/procgen/windoor = new(T)
	windoor.matsci_set_material(M.id)
	windoor.take_damage(3)
	if(!(windoor in processing_objects))
		fail("A damaged self-repairing windoor isn't processing")
	for(var/i in 1 to 10)
		if(!(windoor in processing_objects))
			break
		windoor.process()
	assert_eq(windoor.health, windoor.maxHealth)
	if(windoor in processing_objects)
		fail("A fully repaired windoor is still processing")
	qdel(windoor)

	var/obj/machinery/door/table/glass/procgen/TD = new(T)
	TD.matsci_set_material(M.id)
	TD.health -= 3
	TD.checkhealth()
	if(!(TD in processing_objects))
		fail("A damaged self-repairing table door isn't processing")
	for(var/i in 1 to 10)
		if(!(TD in processing_objects))
			break
		TD.process()
	assert_eq(TD.health, TD.maxHealth)
	if(TD in processing_objects)
		fail("A fully repaired table door is still processing")
	qdel(TD)
	for(var/obj/item/I in T)
		qdel(I)

/datum/unit_test/matsci/walls/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/M = matsci_generate_material(2, list(MAT_IRON), list())
	var/obj/item/stack/sheet/mineral/procgen/sheets = new(null, 2, M.id)
	assert_eq(sheets.get_wall_path(), /turf/simulated/wall/mineral/procgen)
	assert_eq(sheets.get_wall_path(TRUE), /obj/structure/falsewall/procgen)
	var/obj/item/stack/sheet/mineral/procgen/blank = new(null, 2)
	if(blank.get_wall_path())
		fail("Procgen sheets with no material can plate a girder")
	var/obj/item/stack/sheet/mineral/diamond/diamonds = new(null, 2)
	assert_eq(diamonds.get_wall_path(), /turf/simulated/wall/mineral/diamond)
	qdel(blank)
	qdel(diamonds)

	var/obj/structure/falsewall/procgen/FW = new(T)
	sheets.apply_material_to(FW)
	qdel(sheets)
	if(!findtext(FW.name, lowertext(M.name)))
		fail("Procgen false wall is called [FW.name]")
	FW.dismantle()
	assert_eq(matsci_test_count(T, /obj/item/stack/sheet/mineral/procgen, M.id), 2)
	for(var/obj/structure/girder/G in T)
		qdel(G)
	for(var/obj/item/stack/sheet/dropped in T)
		qdel(dropped)

	// Walls look like the walls of the mineral the sheets look like
	var/datum/matsci_settings/S = matsci_settings()
	M.sheet_state = "sheet-diamond"
	assert_eq(matsci_wall_sprite(M), "wall-diamond")
	var/datum/material/procgen/other = matsci_generate_material(2, list(MAT_IRON), list())
	other.sheet_state = "not a sheet sprite"
	assert_eq(matsci_wall_sprite(other), S.wall_sprite_fallback)
	other.sheet_state = "sheet-plasma"

	// Walls only smooth with walls and false walls of their own material:
	// [M wall][M wall][other wall] with an M false wall above the first and an other false wall above the second
	var/turf/T1 = T
	var/turf/T2 = get_step(T1, EAST)
	var/turf/T3 = get_step(T2, EAST)
	var/turf/above1 = get_step(T1, NORTH)
	var/turf/above2 = get_step(T2, NORTH)
	var/list/old_types = list(T1.type, T2.type, T3.type, above1.type, above2.type)
	var/list/wall_turfs = list(T1, T2, T3)
	for(var/turf/wall_turf in wall_turfs)
		wall_turf.ChangeTurf(/turf/simulated/wall/mineral/procgen)
	above1.ChangeTurf(/turf/simulated/floor/plating)
	above2.ChangeTurf(/turf/simulated/floor/plating)
	T1 = locate(T1.x, T1.y, T1.z)
	T2 = locate(T2.x, T2.y, T2.z)
	T3 = locate(T3.x, T3.y, T3.z)
	T1.matsci_set_material(M.id)
	T2.matsci_set_material(M.id)
	T3.matsci_set_material(other.id)
	// False walls start open, like base ones built on a girder; close them so they show their smoothing state
	var/obj/structure/falsewall/procgen/same = new(above1)
	same.setDensity(TRUE)
	same.matsci_set_material(M.id)
	var/obj/structure/falsewall/procgen/different = new(above2)
	different.setDensity(TRUE)
	different.matsci_set_material(other.id)
	assert_eq(T1.icon_state, "wall-diamond[EAST|NORTH]")
	assert_eq(T2.icon_state, "wall-diamond[WEST]")
	assert_eq(T3.icon_state, "wall-plasma0")
	assert_eq(same.icon_state, "wall-diamond[SOUTH]")
	assert_eq(different.icon_state, "wall-plasma0")
	assert_eq(T1.get_paint_state(), "diamond[EAST|NORTH]")
	qdel(same)
	qdel(different)
	var/list/restore = list(T1, T2, T3, above1, above2)
	for(var/i in 1 to restore.len)
		var/turf/restored = restore[i]
		restored.ChangeTurf(old_types[i])

/datum/unit_test/matsci/tile_recipe/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/M = matsci_generate_material(2, list(MAT_GLASS), list())
	var/obj/item/stack/sheet/mineral/procgen/sheets = new(null, 10, M.id)
	var/datum/stack_recipe/matsci/R
	for(var/datum/stack_recipe/matsci/candidate in sheets.recipes)
		if(candidate.result_type == /obj/item/stack/tile/rglass/procgen)
			R = candidate
	if(!R)
		fail("Glass-primary procgen sheets have no glass tile recipe")
		return
	var/obj/item/stack/tile/rglass/procgen/first = R.make_stack_result(null, sheets, T, 1)
	var/obj/item/stack/tile/rglass/procgen/second = R.make_stack_result(null, sheets, T, 1)
	assert_eq(first.mat_id, M.id)
	assert_eq(second, first)
	assert_eq(first.amount, 2)
	assert_eq(first.materials.getAmount(M.id), 2 * M.cc_per_sheet)
	assert_eq(first.materials.getAmount(MAT_IRON), 2 * CC_PER_SHEET_METAL / 2)
	qdel(first)
	qdel(sheets)

/datum/unit_test/matsci/rod_recipes/start()
	var/datum/material/procgen/M = matsci_generate_material(2, list(MAT_GLASS), list())
	var/obj/item/stack/sheet/mineral/procgen/sheets = new(null, 10, M.id)
	// Same totals as reinforced glass: a sheet and a rod for each reinforced glass sheet
	var/list/expected = list(
		/obj/structure/window/procgen/loose = list(1, 0),
		/obj/structure/window/full/procgen/loose = list(2, 0),
		/obj/structure/window/procgen/reinforced/loose = list(1, 1),
		/obj/structure/window/full/procgen/reinforced/loose = list(2, 2),
		/obj/structure/windoor_assembly/procgen = list(5, 5),
		/obj/machinery/door/table/glass/procgen = list(2, 2),
		/obj/item/stack/tile/rglass/procgen = list(1, 1),
		)
	for(var/datum/stack_recipe/R in sheets.recipes)
		var/list/costs = expected[R.result_type]
		if(!costs)
			continue
		expected -= R.result_type
		assert_eq(R.req_amount, costs[1])
		var/rods = R.other_reqs[/obj/item/stack/rods] || 0
		assert_eq(rods, costs[2])
		if(rods && !findtext(R.other_reqs_text(), "[rods] metal rod"))
			fail("The [R.title] recipe doesn't show its rods: [R.other_reqs_text()]")
	for(var/missing in expected)
		fail("Glass-primary procgen sheets have no recipe for [missing]")

	// other_reqs: stacks in the other hand or on the floor nearby, only as much as needed, times the multiplier.
	// On the station like the autolathe and smelting tests: a mob put in the map-edge space of the run area gets moved
	// to another z-level. Everything made here is deleted at the end.
	var/turf/centre = locate(101, 101, 1)
	var/mob/living/carbon/human/H = new(centre)
	var/datum/stack_recipe/test_recipe = new("test", /obj/structure/window/procgen/reinforced/loose, 1, other_reqs = list(/obj/item/stack/rods = 2))
	if(test_recipe.find_other_reqs(H, sheets, 1))
		fail("A recipe with other_reqs was buildable without them")
	var/obj/item/stack/rods/held_rods = new(centre, 1)
	H.put_in_inactive_hand(held_rods)
	var/obj/item/stack/rods/floor_rods = new(get_step(centre, NORTH), 4)
	var/list/to_use = test_recipe.find_other_reqs(H, sheets, 1)
	if(!to_use)
		fail("other_reqs didn't find rods in the other hand and on the floor (user at [H.x],[H.y],[H.z]; off hand: [H.get_inactive_hand() || "empty"]; held rods in [held_rods.loc]; floor rods in [floor_rods.loc] at [floor_rods.x],[floor_rods.y],[floor_rods.z])")
	else
		var/total = 0
		for(var/obj/item/stack/rods/R in to_use)
			total += to_use[R]
		assert_eq(total, 2)
	to_use = test_recipe.find_other_reqs(H, sheets, 2)
	if(!to_use)
		fail("other_reqs didn't combine stacks for a multiplied build")
	else
		assert_eq(to_use[held_rods] + to_use[floor_rods], 4)
	if(test_recipe.find_other_reqs(H, sheets, 3))
		fail("other_reqs found 6 rods out of 5")
	// The stack being built from doesn't count towards its own other_reqs
	var/datum/stack_recipe/same_type = new("test", /obj/structure/window/procgen/loose, 1, other_reqs = list(/obj/item/stack/rods = 5))
	if(same_type.find_other_reqs(H, floor_rods, 1))
		fail("A stack counted towards its own other_reqs")
	qdel(held_rods)
	qdel(floor_rods)
	qdel(H)
	qdel(sheets)

/datum/unit_test/matsci/research/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/M = matsci_generate_material(3, list(MAT_PLASMA), list())
	var/obj/machinery/matsci_analyzer/A = new(T)
	A.stat = 0
	var/obj/item/stack/sheet/mineral/procgen/sheets = new(T, 3, M.id)
	A.attackby(sheets, null)
	if(!A.loaded)
		fail("The material analyzer didn't take a sample")
		return
	var/obj/item/stack/sample = A.loaded
	assert_eq(sample.get_stack_material_id(), M.id)
	assert_eq(sample.amount, 1)
	assert_eq(sheets.amount, 2)
	if(findtext(M.field_reading(), "is a known material")) // Not just "known material": "Unknown material" contains it
		fail("An unresearched material gave a full field reading")
	A.finish_scan()
	if(!M.researched)
		fail("Analyzing a sample didn't research its material")
	if(A.loaded)
		fail("The analyzed sample is still in the analyzer")
	assert_eq(matsci_test_count(T, /obj/item/stack/sheet/mineral/procgen, M.id), 3) // The sample came back
	var/obj/item/weapon/paper/matsci_report/report = locate() in T
	if(!report)
		fail("The material analyzer printed no report")
	else
		var/list/tech = params2list(report.origin_tech)
		assert_eq(text2num(tech[Tc_MATERIALS]), 5)
		assert_eq(text2num(tech[Tc_PLASMATECH]), 4)
		qdel(report)
	if(!findtext(M.field_reading(), "is a known material"))
		fail("A researched material gave only hints in its field reading")
	var/datum/material/procgen/toxic = matsci_generate_material(1, list(), list("toxic" = 1))
	var/datum/matsci_trait/toxic_trait = matsci_get_trait("toxic")
	if(!findtext(toxic.field_reading(), toxic_trait.hint))
		fail("Field readings don't hint at traits")
	for(var/obj/item/stack/sheet/mineral/procgen/leftover in T)
		qdel(leftover)
	qdel(A)

	// The destructive analyzer researches unresearched materials and prints a report; known ones get nothing extra
	var/datum/material/procgen/unknown = matsci_generate_material(2, list(MAT_IRON), list())
	var/obj/machinery/r_n_d/destructive_analyzer/DA = new(T)
	var/obj/item/stack/ore/procgen/ore = new(DA, 2, unknown.id)
	ore.on_destructive_analysis(DA, null)
	if(!unknown.researched)
		fail("Destroying a sample in the destructive analyzer didn't research its material")
	var/reports = 0
	for(var/obj/item/weapon/paper/matsci_report/R in T)
		reports++
		if(!findtext(R.name, lowertext(unknown.name)))
			fail("The destructive analyzer printed a report on the wrong material: [R.name]")
	assert_eq(reports, 1)
	ore.on_destructive_analysis(DA, null)
	reports = 0
	for(var/obj/item/weapon/paper/matsci_report/R in T)
		reports++
		qdel(R)
	assert_eq(reports, 1)
	qdel(ore)
	qdel(DA)

	// Items: the analyzer researches what they're made of, prints a breakdown and gives them back
	var/datum/material/procgen/hidden = matsci_generate_material(2, list(MAT_IRON), list())
	var/obj/item/weapon/coin/procgen/coin = hidden.create_coin(T)
	var/obj/machinery/matsci_analyzer/item_analyzer = new(T)
	item_analyzer.stat = 0
	coin.forceMove(item_analyzer)
	item_analyzer.loaded = coin
	if(!item_analyzer.loaded_is_item())
		fail("The analyzer treats a coin as a material sample")
	if(!(hidden in item_analyzer.loaded_materials()))
		fail("The analyzer doesn't see what a coin is made of")
	item_analyzer.finish_scan()
	if(!hidden.researched)
		fail("Analyzing an item didn't research its material")
	if(coin.loc != T || item_analyzer.loaded)
		fail("The analyzed item wasn't given back")
	var/obj/item/weapon/paper/matsci_item_report/item_report = locate() in T
	if(!item_report)
		fail("The analyzer printed no breakdown of the item")
	else if(!findtext(item_report.info, hidden.name))
		fail("The item breakdown doesn't list its material")
	for(var/obj/item/weapon/paper/P in T)
		qdel(P)
	qdel(coin)
	qdel(item_analyzer)

/datum/unit_test/matsci/coins/start()
	var/turf/T = run_loc_bottom_left
	assert_eq(matsci_coin_value(6), 0.35)
	assert_eq(matsci_coin_value(50), 1)
	var/last = 0
	for(var/value in list(0.1, 0.5, 2, 10, 30, 80))
		var/credits = matsci_coin_value(value)
		if(credits < last)
			fail("Coin value goes down between sheet values ([value] gives [credits])")
		last = credits
	var/datum/material/procgen/M = matsci_generate_material(2, list(), list())
	var/obj/item/weapon/coin/procgen/coin = M.create_coin(T)
	if(!istype(coin))
		fail("Procgen materials don't make procgen coins")
		return
	assert_eq(coin.material, M.id)
	assert_eq(coin.credits, max(0.01, matsci_coin_value(M.value)))
	if(!findtext(coin.name, lowertext(M.name)))
		fail("Procgen coin is called [coin.name]")
	qdel(coin)

/datum/unit_test/matsci/fabrication/start()
	var/turf/T = run_loc_bottom_left
	var/datum/material/iron = material_list[MAT_IRON]
	var/datum/material/procgen/M = matsci_generate_material(2, list(MAT_IRON), list("luminous" = 1))
	var/datum/material/procgen/unknown = matsci_generate_material(3, list(MAT_IRON), list())
	M.quality_mod = iron.quality_mod * 2
	M.researched = TRUE
	if(!(M in matsci_replacement_options(MAT_IRON)))
		fail("A researched ironlike material can't replace iron")
	if(unknown in matsci_replacement_options(MAT_IRON))
		fail("An unresearched material can replace iron")
	if(matsci_valid_replacement(MAT_GLASS, M.id))
		fail("An ironlike material can replace glass")

	var/datum/design/D = new
	D.name = "test cell"
	D.build_path = /obj/item/weapon/cell
	D.materials = list(MAT_IRON = 700, MAT_GLASS = 50)
	var/list/replacements = list(MAT_IRON = M.id)
	var/list/mults = matsci_stat_multipliers(D, replacements)
	var/expected = 1 + (700 / 750) * (M.quality_mod / iron.quality_mod - 1)
	if(abs(mults["quality_mod"] - expected) > 0.001)
		fail("Quality multiplier is [mults["quality_mod"]], expected [expected]")

	var/obj/machinery/r_n_d/fabricator/protolathe/fab = new(T)
	var/list/needs = fab.material_needs(D, replacements)
	var/iron_cost = fab.get_resource_cost_w_coeff(D, MAT_IRON)
	assert_eq(needs[M.id], round(iron_cost * M.cc_per_sheet / iron.cc_per_sheet))
	assert_eq(needs[MAT_IRON], null)
	fab.materials.addAmount(M.id, needs[M.id])
	fab.materials.addAmount(MAT_GLASS, needs[MAT_GLASS])
	fab.current_options = replacements
	if(!fab.remove_materials(D))
		fail("The protolathe couldn't pay for a design with a replacement")
	assert_eq(fab.materials.getAmount(M.id), 0)
	fab.current_options = null

	// Every queued design keeps its own replacements
	fab.add_to_queue(D, replacements)
	fab.add_to_queue(D, list())
	fab.add_to_queue(D, replacements)
	assert_eq(fab.queue_options.len, 3)
	fab.remove_from_queue(2)
	assert_eq(fab.queue.len, 2)
	assert_eq(fab.queue_options.len, 2)
	var/list/entry_needs = fab.queue_entry_needs(1)
	assert_eq(entry_needs[M.id], needs[M.id])
	if(!findtext(fab.queue_entry_name(1), M.name))
		fail("The queue doesn't show an entry's replacements: [fab.queue_entry_name(1)]")
	fab.queue_pop()
	assert_eq(fab.current_options, replacements)
	fab.queue += D // Something editing the queue directly drops the options instead of mixing them up
	fab.queue_pop()
	assert_eq(fab.current_options, null)
	fab.clear_queue()
	assert_eq(fab.queue.len, 0)
	assert_eq(fab.queue_options.len, 0)

	// Defaults, and what the console asks for when queuing
	fab.default_replacements[MAT_IRON] = M.id
	var/list/options = fab.get_queue_options(D, null)
	assert_eq(options[MAT_IRON], M.id)
	M.researched = FALSE
	options = fab.get_queue_options(D, null)
	assert_eq(options[MAT_IRON], null)
	M.researched = TRUE
	qdel(fab)

	var/obj/item/weapon/cell/C = new(T)
	var/base_max = C.maxcharge
	C.materials = new /datum/materials(C)
	C.materials.addAmount(MAT_IRON, 700)
	matsci_apply_fabrication(C, D, replacements)
	assert_eq(C.maxcharge, round(base_max * mults["quality_mod"]))
	assert_eq(C.charge, C.maxcharge)
	assert_eq(C.material_type, M)
	assert_eq(C.materials.getAmount(MAT_IRON), 0)
	assert_eq(C.materials.getAmount(M.id), round(700 * M.cc_per_sheet / iron.cc_per_sheet))
	if(!findtext(C.name, lowertext(M.name)))
		fail("Fabricated cell is called [C.name]")
	var/list/traits = matsci_traits_of(C)
	if(!traits || !traits["luminous"])
		fail("Fabricated cell didn't get its material's traits")
	assert_eq(lowertext(C.color), lowertext(M.color))
	// What the scaling changed is recorded for the material analyzer, and the cell is all its material
	var/list/changes = matsci_item_stat_changes(C)
	var/list/first_change = changes.len ? changes[1] : null
	if(!first_change || first_change[1] != "Max charge" || first_change[2] != base_max || first_change[3] != C.maxcharge)
		fail("The cell's max charge change wasn't recorded: [json_encode(changes)]")
	var/list/composition = matsci_item_composition(C)
	if(abs(composition[M.id] - 1) > 0.001)
		fail("A cell made only of [M.name] is [composition[M.id]] of it")
	qdel(C)

	// Several materials: named after all of them (best first) or the best only, and tinted with a blend
	var/datum/material/procgen/G = matsci_generate_material(1, list(MAT_GLASS), list())
	G.researched = TRUE
	G.color = "#0000ff"
	M.color = "#ff0000"
	var/list/both = list(MAT_IRON = M.id, MAT_GLASS = G.id)
	var/obj/item/weapon/cell/C2 = new(T)
	matsci_apply_fabrication(C2, D, both)
	if(!findtext(C2.name, "[lowertext(M.name)]-[lowertext(G.name)]"))
		fail("A cell made from two materials is called [C2.name]")
	var/list/tint = ReadRGB(C2.color)
	if(!tint || tint[1] <= tint[3])
		fail("A cell that's mostly [M.name] isn't mostly its colour: [C2.color]")
	qdel(C2)
	var/obj/item/weapon/cell/C3 = new(T)
	matsci_apply_fabrication(C3, D, both, FALSE)
	if(findtext(C3.name, lowertext(G.name)))
		fail("A cell named after its best material only is called [C3.name]")
	qdel(C3)

	// Energy guns: projectiles take the tint, and the cell holds a whole number of shots
	var/datum/design/gun_design = new
	gun_design.name = "test gun"
	gun_design.build_path = /obj/item/weapon/gun/energy/laser
	gun_design.materials = list(MAT_IRON = 1000)
	var/obj/item/weapon/gun/energy/laser/gun = new(T)
	matsci_apply_fabrication(gun, gun_design, list(MAT_IRON = M.id))
	assert_eq(lowertext(gun.projectile_color), lowertext(M.color))
	var/obj/item/weapon/cell/gun_cell = gun.power_supply
	if(gun_cell.maxcharge % gun.charge_cost)
		fail("A scaled gun's cell holds [gun_cell.maxcharge], not a whole number of [gun.charge_cost]-charge shots")
	qdel(gun)

/datum/unit_test/matsci/traits/start()
	var/turf/T = run_loc_bottom_left
	var/list/merged = matsci_merge_traits(list("toxic" = 1, "luminous" = 2), list("toxic" = 1.5, "heavy" = 1))
	assert_eq(merged["toxic"], 1.5)
	assert_eq(merged["luminous"], 2)
	assert_eq(merged["heavy"], 1)

	var/datum/material/procgen/glowing = matsci_generate_material(1, list(), list("luminous" = 1))
	var/obj/item/stack/sheet/mineral/procgen/sheets = new(T, 2, glowing.id)
	if(!sheets.get_component(/datum/component/matsci_traits))
		fail("Luminous sheets have no trait component")
	var/obj/item/stack/sheet/mineral/procgen/split = sheets.create_like(T)
	if(!split.get_component(/datum/component/matsci_traits))
		fail("Sheets split off a luminous stack lost their traits")
	qdel(split)
	qdel(sheets)

	var/datum/material/procgen/plain = matsci_generate_material(1, list(), list("dense" = 1))
	var/obj/item/stack/sheet/mineral/procgen/plain_sheets = new(T, 1, plain.id)
	if(plain_sheets.get_component(/datum/component/matsci_traits))
		fail("Sheets with only stat traits got a trait component")
	qdel(plain_sheets)

	var/datum/material/procgen/hot = matsci_generate_material(2, list(), list("radioactive" = 1))
	var/obj/structure/falsewall/procgen/FW = new(T)
	FW.matsci_set_material(hot.id)
	if(!matsci_structure_ready(FW))
		fail("A radioactive structure can't burst")
	if(matsci_structure_ready(FW))
		fail("A radioactive structure can burst twice in a row")
	qdel(FW)

	// Charged items recharge on their own, wherever they are, like self-charging energy guns.
	var/obj/item/weapon/gun/energy/laser/gun = new(T)
	var/obj/item/weapon/cell/gun_cell = gun.get_cell()
	gun_cell.charge = 0
	var/datum/component/matsci_traits/charged = matsci_attach_traits(gun, list("charged" = 1))
	if(!charged || !(charged in active_components))
		fail("A charged energy gun isn't processing")
	else
		var/datum/matsci_settings/S = matsci_settings()
		for(var/i in 1 to 4 * S.charged_recharge_ticks)
			charged.process()
		assert_eq(gun_cell.charge, gun.charge_cost)
	qdel(gun)

	// Charged cells recharge every tick, like RTG cells.
	var/obj/item/weapon/cell/charged_cell = new(T)
	charged_cell.charge = 0
	var/datum/component/matsci_traits/cell_traits = matsci_attach_traits(charged_cell, list("charged" = 1))
	if(!cell_traits || !(cell_traits in active_components))
		fail("A charged cell isn't processing")
	else
		var/datum/matsci_settings/S = matsci_settings()
		for(var/i in 1 to 4)
			cell_traits.process()
		assert_eq(charged_cell.charge, S.charged_cell_rate)
	qdel(charged_cell)

/datum/unit_test/matsci/alloys/start()
	var/datum/matsci_settings/S = matsci_settings()
	var/datum/material/iron = material_list[MAT_IRON]
	var/datum/material/procgen/P1 = matsci_generate_material(2, list(MAT_IRON), list("toxic" = 1.2))
	var/datum/material/procgen/P2 = matsci_generate_material(3, list(MAT_PLASMA), list("luminous" = 1))

	// Alloyability: 1 for everything, unless a trait (crystalline) changes it
	for(var/i in 1 to 10)
		var/datum/material/procgen/R = matsci_generate_material(rand(1, 4), null, list())
		assert_eq(R.alloyability, 1)
	assert_eq(matsci_alloyability(iron), 1)
	var/datum/material/procgen/crystal = matsci_generate_material(2, null, list("crystalline" = 1))
	assert_eq(crystal.alloyability, round(1 - S.crystalline_alloyability_loss, 0.01))

	// Recipes
	if(!matsci_alloy_recipe_error(matsci_test_recipe(P1.id, 1)))
		fail("A one-material alloy was allowed")
	// No caps by default (0 = no limit): any number of materials and parts
	var/list/big_recipe = matsci_test_recipe(P1.id, 7, MAT_IRON, 5, MAT_GOLD, 1, MAT_SILVER, 1, MAT_GLASS, 3)
	if(matsci_alloy_recipe_error(big_recipe))
		fail("A five-material, 17-part alloy was refused with no caps: [matsci_alloy_recipe_error(big_recipe)]")
	assert_eq(matsci_clamp_parts(500), 500)
	if(!matsci_alloy_has_room(20))
		fail("A 20-material mix has no room for more with no cap")
	// Caps still work when set
	var/old_components = S.alloy_max_components
	var/old_parts = S.alloy_max_parts
	S.alloy_max_components = 3
	S.alloy_max_parts = 10
	if(!matsci_alloy_recipe_error(matsci_test_recipe(P1.id, 7, MAT_IRON, 5)))
		fail("A 12-part alloy was allowed with a 10-part cap")
	if(matsci_alloy_recipe_error(matsci_test_recipe(P1.id, 6, MAT_IRON, 4))) // Reduces to 3:2
		fail("6:4 was refused, though it reduces to 3:2")
	if(!matsci_alloy_recipe_error(matsci_test_recipe(P1.id, 1, MAT_IRON, 1, MAT_GOLD, 1, MAT_SILVER, 1)))
		fail("A four-material alloy was allowed with a 3-material cap")
	assert_eq(matsci_clamp_parts(500), 10)
	if(matsci_alloy_has_room(3))
		fail("A 3-material mix has room for more with a 3-material cap")
	S.alloy_max_components = old_components
	S.alloy_max_parts = old_parts
	if(matsci_alloy_recipe_error(list(MAT_GOLD = 1, MAT_SILVER = 1)))
		fail("A base-only alloy was refused")
	var/list/reduced = matsci_reduce_ratio(matsci_test_recipe(P1.id, 4, MAT_IRON, 6))
	assert_eq(reduced[P1.id], 2)
	assert_eq(reduced[MAT_IRON], 3)
	assert_eq(matsci_alloy_key(matsci_test_recipe(MAT_IRON, 3, P1.id, 2)), matsci_alloy_key(reduced))

	// Names
	if(!matsci_alloy_name_error("Ab"))
		fail("A two-letter alloy name was allowed")
	if(!matsci_alloy_name_error("Bad<b>name"))
		fail("An alloy name with markup was allowed")
	if(!matsci_alloy_name_error(matsci_clean_alloy_name("iron")))
		fail("An alloy was allowed to take a base material's name")
	assert_eq(matsci_clean_alloy_name("  testing   steel "), "Testing steel")
	var/alloy_name = "Unit test alloy [rand(1000, 9999)]"
	alloy_name = replacetext(alloy_name, "0", "a") // Digits aren't allowed
	for(var/digit in list("1", "2", "3", "4", "5", "6", "7", "8", "9"))
		alloy_name = replacetext(alloy_name, digit, "b")
	if(matsci_alloy_name_error(alloy_name))
		fail("A good alloy name was refused: [matsci_alloy_name_error(alloy_name)]")

	// Making one: stats weighted by share x alloyability, highest tier, primaries and traits over their shares
	var/datum/material/procgen/alloy/A = matsci_make_alloy(matsci_test_recipe(P1.id, 2, MAT_IRON, 1), alloy_name)
	if(!A)
		fail("Couldn't make an alloy of [P1.name] and iron")
		return
	assert_eq(A.name, alloy_name)
	if(!matsci_name_taken(alloy_name))
		fail("The alloy's name wasn't claimed")
	assert_eq(matsci_get_material(A.id), A)
	assert_eq(A.tier, 2)
	var/w1 = (2 / 3) * P1.alloyability
	var/w2 = (1 / 3) * matsci_alloyability(iron)
	var/expected_quality = round((P1.quality_mod * w1 + iron.quality_mod * w2) / (w1 + w2), 0.01)
	if(abs(A.quality_mod - expected_quality) > 0.011)
		fail("Alloy quality is [A.quality_mod], expected [expected_quality]")
	var/expected_alloyability = round((2 / 3) * P1.alloyability + (1 / 3) * matsci_alloyability(iron), 0.01)
	if(abs(A.alloyability - expected_alloyability) > 0.011)
		fail("Alloy alloyability is [A.alloyability], expected [expected_alloyability]")
	if(!(MAT_IRON in A.primaries))
		fail("An alloy of an ironlike material and iron isn't ironlike")
	// Toxic is 2/3 of it, over the highest threshold, and keeps its strength; with one toxic component, the alloy's own
	// threshold is that component's
	assert_eq(A.traits["toxic"], 1.2)
	assert_eq(A.trait_thresholds["toxic"], P1.trait_thresholds["toxic"])

	// Thresholds: rolled per trait when a material is generated, and averaged by share in an alloy
	var/toxic_threshold = P1.trait_thresholds["toxic"]
	if(!isnum(toxic_threshold) || toxic_threshold < S.alloy_trait_share_min || toxic_threshold > S.alloy_trait_share_max)
		fail("[P1.name]'s toxic threshold is [toxic_threshold], outside [S.alloy_trait_share_min]-[S.alloy_trait_share_max]")
	var/datum/material/procgen/low = matsci_generate_material(1, list(MAT_IRON), list("toxic" = 1))
	var/datum/material/procgen/high = matsci_generate_material(1, list(MAT_IRON), list("toxic" = 2))
	low.trait_thresholds["toxic"] = 0.2
	high.trait_thresholds["toxic"] = 0.5
	var/list/both_toxic = matsci_alloy_properties(matsci_test_recipe(low.id, 1, high.id, 1, MAT_GOLD, 2))
	if(abs(both_toxic["trait_thresholds"]["toxic"] - 0.35) > 0.001) // Half each: (0.2 + 0.5) / 2
		fail("Two toxic components with thresholds 0.2 and 0.5 in equal shares averaged to [both_toxic["trait_thresholds"]["toxic"]]")
	assert_eq(both_toxic["traits"]["toxic"], 2) // 50% of the alloy has it, over 35%; strongest strength
	var/list/low_only = matsci_alloy_properties(matsci_test_recipe(low.id, 1, MAT_GOLD, 3)) // 25%, needs 20%
	assert_eq(low_only["traits"]["toxic"], 1)
	var/list/high_only = matsci_alloy_properties(matsci_test_recipe(high.id, 1, MAT_GOLD, 3)) // 25%, needs 50%
	if(high_only["traits"]["toxic"])
		fail("A trait carried over at 25% though its threshold is 50%")
	var/datum/material/procgen/alloy/averaged = matsci_make_alloy(matsci_test_recipe(low.id, 1, high.id, 1, MAT_GOLD, 2))
	if(abs(averaged.trait_thresholds["toxic"] - 0.35) > 0.001)
		fail("The alloy kept a toxic threshold of [averaged.trait_thresholds["toxic"]], not the averaged 0.35")
	assert_eq(averaged.traits["toxic"], 2)

	// The same recipe in any order or multiple gives the same alloy; another ratio gives another
	assert_eq(matsci_make_alloy(matsci_test_recipe(MAT_IRON, 2, P1.id, 4)), A)
	assert_eq(matsci_find_alloy(matsci_test_recipe(MAT_IRON, 3, P1.id, 6)), A)
	var/datum/material/procgen/alloy/other = matsci_make_alloy(matsci_test_recipe(P1.id, 1, MAT_IRON, 1))
	if(!other || other == A)
		fail("A different ratio didn't make a different alloy")

	// Small shares: no primary under alloy_primary_share, no trait under the lowest threshold
	var/datum/material/procgen/alloy/thin = matsci_make_alloy(matsci_test_recipe(P2.id, 1, MAT_IRON, 9))
	if(MAT_PLASMA in thin.primaries)
		fail("A 10% plasmalike share made a plasmalike alloy")
	if(thin.traits["luminous"])
		fail("A 10% luminous share made a luminous alloy")
	assert_eq(thin.tier, 3)

	// Every alloy resembles something: with no primary over alloy_primary_share, the biggest one
	var/datum/material/procgen/plain = matsci_generate_material(1, list(), list())
	var/datum/material/procgen/alloy/faint = matsci_make_alloy(matsci_test_recipe(plain.id, 9, MAT_GOLD, 1))
	if(!faint || !(MAT_GOLD in faint.primaries))
		fail("An alloy whose only primary is a 10% share of gold doesn't resemble gold")

	// Base materials bring their traits
	var/datum/material/procgen/alloy/hot = matsci_make_alloy(matsci_test_recipe(MAT_URANIUM, 3, P1.id, 1))
	assert_eq(hot.traits["radioactive"], S.base_material_traits[MAT_URANIUM]["radioactive"])

	// Research: known once every component is
	P1.researched = FALSE
	var/datum/material/procgen/alloy/unknown = matsci_make_alloy(matsci_test_recipe(P1.id, 1, MAT_GOLD, 2))
	if(unknown.researched)
		fail("An alloy with an unresearched component was researched")
	P1.researched = TRUE
	matsci_update_alloy_research()
	if(!unknown.researched)
		fail("An alloy wasn't researched once all its components were")
	var/datum/material/procgen/alloy/base_only = matsci_make_alloy(list(MAT_GOLD = 1, MAT_SILVER = 1))
	if(!base_only || !base_only.researched)
		fail("A base-only alloy should be researched from the start")

	// Realloying is off by default; the admin toggle allows it
	var/old_realloying = S.allow_realloying
	S.allow_realloying = FALSE
	if(!matsci_alloy_recipe_error(matsci_test_recipe(A.id, 1, MAT_IRON, 1)))
		fail("An alloy was allowed as a component with realloying off")
	if(matsci_alloyable(A))
		fail("An alloy counts as alloyable with realloying off")
	S.allow_realloying = TRUE
	if(matsci_alloy_recipe_error(matsci_test_recipe(A.id, 1, MAT_IRON, 1)))
		fail("An alloy was refused as a component with realloying on")
	S.allow_realloying = old_realloying

	// Alloy sheets are procgen sheets; the furnace knows base sheets by exact type
	var/turf/T = run_loc_bottom_left
	var/obj/item/stack/sheet/mineral/procgen/alloy_sheets = A.spawn_sheets(T, 5)
	assert_eq(alloy_sheets.get_stack_material_id(), A.id)
	assert_eq(matsci_alloy_sheet_material(alloy_sheets), A)
	var/obj/item/stack/sheet/metal/metal = new(T, 5)
	assert_eq(matsci_alloy_sheet_material(metal), iron)
	var/obj/item/stack/sheet/glass/rglass/reinforced = new(T, 5)
	if(matsci_alloy_sheet_material(reinforced))
		fail("The alloy furnace takes reinforced glass as a material")
	qdel(alloy_sheets)
	qdel(metal)
	qdel(reinforced)

	// The furnace: batches from what's stored, ejecting
	var/obj/machinery/matsci_alloy_furnace/F = new(T)
	F.stored = matsci_test_recipe(P1.id, 5, MAT_IRON, 2)
	F.mix = matsci_test_recipe(P1.id, 2, MAT_IRON, 1)
	assert_eq(F.max_batches(), 2)
	F.eject(MAT_IRON, 2)
	assert_eq(F.max_batches(), 0)
	if(F.stored[MAT_IRON])
		fail("Ejecting all the iron left some stored")
	qdel(F)
	for(var/obj/item/I in T)
		qdel(I)

	// Saved and restored with its recipe
	var/datum/material/procgen/alloy/copy = new
	copy.deserialize(A.serialize())
	assert_eq(copy.components[P1.id], A.components[P1.id])
	assert_eq(copy.alloyability, A.alloyability)
	assert_eq(copy.trait_thresholds["toxic"], A.trait_thresholds["toxic"])

/datum/unit_test/matsci/crucible/start()
	var/datum/matsci_settings/S = matsci_settings()
	var/turf/T = run_loc_bottom_left
	var/datum/material/procgen/P1 = matsci_generate_material(1, list(MAT_IRON), list())
	var/datum/material/procgen/P2 = matsci_generate_material(1, list(MAT_GOLD), list())
	var/hardest = max(P1.melt_temperature, P2.melt_temperature)
	var/obj/item/weapon/matsci_crucible/C = new(T)

	// Sheets go in by material, up to its capacity; tipping it out gives them back
	C.add_sheets(new /obj/item/stack/sheet/mineral/procgen(null, 4, P1.id), null)
	C.add_sheets(new /obj/item/stack/sheet/mineral/procgen(null, 6, P2.id), null)
	assert_eq(C.parts[P1.id], 4)
	assert_eq(C.parts[P2.id], 6)
	var/obj/item/stack/sheet/mineral/procgen/lots = new(null, S.crucible_capacity, P1.id)
	C.add_sheets(lots, null)
	assert_eq(C.total_sheets(), S.crucible_capacity)
	assert_eq(lots.amount, 10)
	qdel(lots)
	C.pour_out()
	assert_eq(C.total_sheets(), 0)
	var/poured = 0
	for(var/obj/item/stack/sheet/mineral/procgen/sheet in T)
		poured += sheet.amount
		qdel(sheet)
	assert_eq(poured, S.crucible_capacity)

	// It melts only once it's hotter than its hardest material
	C.add_sheets(new /obj/item/stack/sheet/mineral/procgen(null, 4, P1.id), null)
	C.add_sheets(new /obj/item/stack/sheet/mineral/procgen(null, 6, P2.id), null)
	var/obj/structure/forge/F = new(T)
	F.status = TRUE
	F.current_temp = hardest - 50
	for(var/i in 1 to 60)
		C.attempt_heating(F, null)
	if(C.melted)
		fail("The crucible melted in a forge colder than its hardest material")
	F.current_temp = TEMPERATURE_PLASMA
	for(var/i in 1 to 60)
		C.attempt_heating(F, null)
	if(!C.melted)
		fail("The crucible didn't melt in a plasma-fired forge")
	var/obj/item/stack/sheet/mineral/procgen/extra = new(null, 1, P1.id)
	if(C.add_sheets(extra, null))
		fail("Sheets went into a crucible that had already melted")
	qdel(extra)
	qdel(F)

	// It cools once out of the forge, then breaks out one sheet of alloy per sheet in
	if(C.cool_enough())
		fail("The crucible was cool straight out of the forge")
	for(var/i in 1 to 200)
		C.process()
	if(!C.cool_enough())
		fail("The crucible didn't cool down")
	var/datum/material/procgen/alloy/A = matsci_make_alloy(matsci_test_recipe(P1.id, 2, P2.id, 3)) // Known, so no naming
	C.break_out(null)
	if(C.parts.len || C.melted)
		fail("The crucible wasn't emptied by breaking the alloy out")
	var/made = 0
	for(var/obj/item/stack/sheet/mineral/procgen/sheet in T)
		if(sheet.get_stack_material_id() == A.id)
			made += sheet.amount
		qdel(sheet)
	assert_eq(made, 10)
	qdel(C)

/datum/unit_test/matsci/standard_alloys/start()
	// The ore processor's alloys, in sheets, at its yield
	var/datum/matsci_standard_alloy/plasteel = matsci_find_standard_alloy(matsci_test_recipe(MAT_IRON, 2, MAT_PLASMA, 2))
	if(!plasteel || plasteel.yieldtype != /obj/item/stack/sheet/plasteel)
		fail("Iron and plasma 1:1 isn't plasteel")
	else
		assert_eq(plasteel.sheets_from(matsci_test_recipe(MAT_IRON, 2, MAT_PLASMA, 2)), 2)
	var/datum/matsci_standard_alloy/rglass = matsci_find_standard_alloy(matsci_test_recipe(MAT_GLASS, 4, MAT_IRON, 2))
	if(!rglass || rglass.yieldtype != /obj/item/stack/sheet/glass/rglass)
		fail("Glass and iron 2:1 isn't reinforced glass")
	else
		assert_eq(rglass.sheets_from(matsci_test_recipe(MAT_GLASS, 4, MAT_IRON, 2)), 4)

	// Other ratios still make procgen alloys, and none can take a standard alloy's ratio
	if(matsci_find_standard_alloy(matsci_test_recipe(MAT_IRON, 2, MAT_PLASMA, 1)))
		fail("Iron and plasma 2:1 matched a standard alloy")
	if(matsci_make_alloy(matsci_test_recipe(MAT_IRON, 1, MAT_PLASMA, 1)))
		fail("A procgen alloy was made in plasteel's ratio")

	// Recycling the sheets never gives back more than went in
	for(var/datum/matsci_standard_alloy/A in matsci_get_standard_alloys())
		var/obj/item/stack/sheet/sheet = new A.yieldtype(null)
		for(var/mat_id in A.parts)
			var/datum/material/M = material_list[mat_id]
			if(sheet.materials && sheet.materials.getAmount(mat_id) * A.yield > A.parts[mat_id] * M.cc_per_sheet)
				fail("[A.name] gives back more [mat_id] than goes into it")
		qdel(sheet)

	// The crucible makes them too
	var/turf/T = run_loc_bottom_left
	var/obj/item/weapon/matsci_crucible/C = new(T)
	C.add_sheets(new /obj/item/stack/sheet/metal(null, 3), null)
	C.add_sheets(new /obj/item/stack/sheet/mineral/plasma(null, 3), null)
	var/obj/structure/forge/F = new(T)
	F.status = TRUE
	F.current_temp = TEMPERATURE_PLASMA
	for(var/i in 1 to 60)
		C.attempt_heating(F, null)
	qdel(F)
	if(!C.melted)
		fail("Iron and plasma didn't melt in a plasma-fired forge")
	for(var/i in 1 to 200)
		C.process()
	C.break_out(null)
	var/made = 0
	for(var/obj/item/stack/sheet/plasteel/sheet in T)
		made += sheet.amount
		qdel(sheet)
	assert_eq(made, 3)
	qdel(C)

/// Builds a recipe (material ID -> parts) from ID, parts pairs. list() can't take variable keys.
/proc/matsci_test_recipe(...)
	. = list()
	for(var/i = 1; i < args.len; i += 2)
		.[args[i]] = args[i + 1]
