// Walls and false walls plated with procgen materials. They use the greyscale wall sprites of the mineral their sheets
// look like (wall_sprites in the settings), tinted with the material colour, and only smooth with procgen walls and false
// walls of the same material.

/// A material's wall sprite set: a prefix of states in icons/turf/matsci/walls.dmi.
/proc/matsci_wall_sprite(var/datum/material/procgen/M)
	var/datum/matsci_settings/S = matsci_settings()
	return (M && S.wall_sprites[M.sheet_state]) || S.wall_sprite_fallback

/// The material of a procgen wall or false wall, or null for anything else.
/proc/matsci_wall_material_id(var/atom/A)
	if(istype(A, /turf/simulated/wall/mineral/procgen))
		var/turf/simulated/wall/mineral/procgen/W = A
		return W.matsci_mat_id
	if(istype(A, /obj/structure/falsewall/procgen))
		var/obj/structure/falsewall/procgen/F = A
		return F.material_type?.id
	return null

/obj/item/stack/sheet/mineral/procgen/get_wall_path(var/false_wall = FALSE)
	if(!mat_id)
		return null
	return false_wall ? /obj/structure/falsewall/procgen : /turf/simulated/wall/mineral/procgen

/turf/simulated/wall/mineral/procgen
	name = "strange wall"
	desc = "A wall with plating of an unusual material."
	icon = 'icons/turf/matsci/walls.dmi'
	icon_state = "wall-silver0"
	walltype = "wall-silver" // Sprite set; behaviour keyed on walltype ("diamond") doesn't apply
	mineral = "procgen"
	var/matsci_mat_id
	var/matsci_last_burst = 0

/turf/simulated/wall/mineral/procgen/matsci_set_material(var/mat_id)
	var/datum/material/procgen/M = matsci_get_material(mat_id)
	if(!M)
		return FALSE
	matsci_mat_id = mat_id
	name = "[lowertext(M.name)] wall"
	desc = "A wall with [lowertext(M.name)] plating."
	color = M.color
	walltype = matsci_wall_sprite(M)
	matsci_structure_traits(src, M)
	relativewall()
	relativewall_neighbours()
	return TRUE

/turf/simulated/wall/mineral/procgen/isSmoothableNeighbor(atom/A)
	var/neighbour_id = matsci_wall_material_id(A)
	return neighbour_id && neighbour_id == matsci_mat_id

/turf/simulated/wall/mineral/procgen/get_paint_state()
	// "wall-gold5" -> "silver5": the paint overlay of the base wall the sprite set came from
	var/static/list/paint_sets = list("wall-iron" = "diamond", "wall-gold" = "silver", "wall-phazon" = "diamond")
	var/paint_set = paint_sets[walltype] || copytext(walltype, 6)
	return replacetext(icon_state, walltype, paint_set)

/turf/simulated/wall/mineral/procgen/attack_hand(mob/living/user)
	matsci_structure_contact(src, user, TRUE)
	return ..()

/turf/simulated/wall/mineral/procgen/attackby(obj/item/weapon/W, mob/user)
	matsci_structure_contact(src, user)
	return ..()

/turf/simulated/wall/mineral/procgen/Bumped(atom/movable/AM)
	matsci_structure_contact(src, ismob(AM) ? AM : null)
	return ..()

/turf/simulated/wall/mineral/procgen/examine(mob/user)
	..()
	matsci_examine_material(user, matsci_get_material(matsci_mat_id))

/turf/simulated/wall/mineral/procgen/get_sheet_type()
	return null // Sheets need the material, so dismantle_wall drops them itself

/turf/simulated/wall/mineral/procgen/dismantle_wall(devastated = 0, explode = 0)
	if(matsci_mat_id)
		drop_material_stack(/obj/item/stack/sheet/mineral/procgen, src, 2, matsci_mat_id)
	return ..()

/obj/structure/falsewall/procgen
	name = "strange wall"
	desc = "A wall with plating of an unusual material."
	icon = 'icons/turf/matsci/walls.dmi'
	icon_state = "wall-silver0"
	mineral = "wall-silver" // Sprite set; the material is material_type

/obj/structure/falsewall/procgen/matsci_set_material(var/mat_id)
	var/datum/material/procgen/M = matsci_get_material(mat_id)
	if(!M)
		return FALSE
	material_type = M
	sheet_type = M.sheettype
	name = "[lowertext(M.name)] wall"
	desc = "A wall with [lowertext(M.name)] plating."
	color = M.color
	mineral = matsci_wall_sprite(M)
	matsci_structure_traits(src, M)
	relativewall()
	relativewall_neighbours()
	return TRUE

/obj/structure/falsewall/procgen/isSmoothableNeighbor(atom/A, bordercheck = TRUE)
	var/neighbour_id = matsci_wall_material_id(A)
	return neighbour_id && neighbour_id == material_type?.id

/obj/structure/falsewall/procgen/attack_hand(mob/user)
	matsci_structure_contact(src, user, TRUE)
	return ..()

/obj/structure/falsewall/procgen/attackby(obj/item/weapon/W, mob/user)
	matsci_structure_contact(src, user)
	return ..()

/obj/structure/falsewall/procgen/Bumped(atom/movable/AM)
	matsci_structure_contact(src, ismob(AM) ? AM : null)
	return ..()

/obj/structure/falsewall/procgen/examine(mob/user)
	..()
	matsci_examine_material(user, material_type)

/obj/structure/falsewall/procgen/make_wall(var/turf/T)
	T.ChangeTurf(/turf/simulated/wall/mineral/procgen)
	var/datum/material/procgen/M = material_type
	if(istype(M))
		var/turf/new_wall = locate(T.x, T.y, T.z)
		new_wall.matsci_set_material(M.id)

/obj/structure/falsewall/procgen/dismantle()
	var/turf/T = get_turf(src)
	if(!T)
		return
	var/datum/material/procgen/M = material_type
	if(istype(M))
		drop_material_stack(M.sheettype, T, 2, M.id)
	new /obj/structure/girder/displaced(T)
	qdel(src)
