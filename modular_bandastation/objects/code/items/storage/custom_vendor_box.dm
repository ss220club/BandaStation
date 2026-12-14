/obj/item/storage/box/custom_vendor
	name = "custom vendor building kit"
	desc = "Коробка с набором для строительства настраиваемого торгового автомата."
	illustration = "circuit"

/obj/item/storage/box/custom_vendor/PopulateContents()
	new /obj/item/stack/sheet/iron/five(src)
	new /obj/item/stack/cable_coil/five(src)
	new /obj/item/screwdriver(src)
	new /obj/item/wrench(src)
	new /obj/item/dest_tagger(src)
	new /obj/item/circuitboard/machine/vendor(src)
	new /obj/item/vending_refill/custom(src)
