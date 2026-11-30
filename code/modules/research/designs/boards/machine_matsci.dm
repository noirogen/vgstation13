// Boards for the material science machines (code/modules/mining/matsci).

/datum/design/matsci_analyzer
	name = "Circuit Design(Material Analyzer)"
	desc = "The circuit board for a material analyzer."
	id = "matsci_analyzer"
	req_tech = list(Tc_MATERIALS = 2, Tc_PROGRAMMING = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/matsci_analyzer

/datum/design/matsci_alloy_furnace
	name = "Circuit Design(Alloy Furnace)"
	desc = "The circuit board for an alloy furnace."
	id = "matsci_alloy_furnace"
	req_tech = list(Tc_MATERIALS = 3, Tc_ENGINEERING = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/matsci_alloy_furnace
