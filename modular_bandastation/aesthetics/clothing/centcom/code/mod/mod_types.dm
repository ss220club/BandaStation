//MARK: ModSuit Type
//CentCom
/obj/item/mod/control/pre_equipped/corporate
	applied_modules = list(
		/obj/item/mod/module/storage/bluespace,
		/obj/item/mod/module/hat_stabilizer,
		/obj/item/mod/module/magnetic_harness,
		/obj/item/mod/module/emp_shield/advanced,
		/obj/item/mod/module/jetpack/advanced,
		/obj/item/mod/module/magboot/advanced,
		/obj/item/mod/module/jump_jet,
		/obj/item/mod/module/dna_lock,
	)
	default_pins = list(
		/obj/item/mod/module/magboot/advanced,
		/obj/item/mod/module/jetpack/advanced,
		/obj/item/mod/module/jump_jet,
	)

/// Keep the officer's dress uniform on at spawn while using the ERT commander's full kit.
/obj/item/mod/control/pre_equipped/responsory/commander/junior_officer
	activate_on_outfit_equip = FALSE

