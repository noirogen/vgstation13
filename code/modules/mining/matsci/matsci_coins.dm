// Coins of procgen materials, from the coin press. Tinted, named and valued from the material's cargo value
// on the same curve as the base coins.

/datum/material/procgen
	cointype = /obj/item/weapon/coin/procgen

/datum/material/procgen/create_coin(var/atom/loc)
	return new /obj/item/weapon/coin/procgen(loc, id)

/// Coin credits for a material worth sheet_value per sheet: interpolated (in log space) between the points of
/// matsci_settings().coin_value_curve, and extended past either end at the end segments' slopes.
/proc/matsci_coin_value(var/sheet_value)
	var/datum/matsci_settings/S = matsci_settings()
	var/list/curve = S.coin_value_curve
	sheet_value = max(sheet_value, 0.01)
	var/index = 1
	while(index < curve.len - 1)
		var/list/next_point = curve[index + 1]
		if(sheet_value <= next_point[1])
			break
		index++
	var/list/low = curve[index]
	var/list/high = curve[index + 1]
	var/fraction = (log(sheet_value) - log(low[1])) / (log(high[1]) - log(low[1]))
	return round(low[2] * ((high[2] / low[2]) ** fraction), 0.01)

/obj/item/weapon/coin/procgen
	name = "strange coin"
	desc = "A coin of an unusual material."
	icon_state = "coin_silver"
	credits = 0.05

/obj/item/weapon/coin/procgen/New(var/loc, var/new_mat_id)
	var/datum/material/procgen/M = matsci_get_material(new_mat_id)
	if(M)
		material = new_mat_id
		material_type = M
		name = "[lowertext(M.name)] coin"
		desc = "A coin of [lowertext(M.name)]."
		color = M.color
		credits = max(0.01, matsci_coin_value(M.value))
		melt_temperature = M.melt_temperature
	..(loc)
	matsci_attach_material_traits(src)

/obj/item/weapon/coin/procgen/examine(mob/user)
	..()
	matsci_examine_material(user, material_type)
