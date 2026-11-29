// Boards for the material science machines (code/modules/mining/matsci).

/datum/design/matsci_analyser
	name = "Circuit Design(Material Analyser)"
	desc = "The circuit board for a material analyser."
	id = "matsci_analyser"
	req_tech = list(Tc_MATERIALS = 2, Tc_PROGRAMMING = 2)
	build_type = IMPRINTER
	materials = list(MAT_GLASS = 2000, SACID = 20)
	category = "Machine Boards"
	build_path = /obj/item/weapon/circuitboard/matsci_analyser
