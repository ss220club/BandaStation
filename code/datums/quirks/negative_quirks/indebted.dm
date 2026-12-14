/datum/quirk/indebted
	name = "Indebted"
	desc = "Неудачные жизненные решения, медицинские счета, студенческие кредиты, подписка на wetskr... - что бы это ни было, вы имеете хвост из долгов. Часть всего, что вы получаете, пойдет на его погашение."
	icon = FA_ICON_DOLLAR
	quirk_flags = QUIRK_HUMAN_ONLY|QUIRK_HIDE_FROM_SCAN
	value = -2
	medical_record_text = "Увы, пациенту с трудом удалось наскрести достаточно денег, чтобы оплатить счет за обследование."
	hardcore_value = 2
	/// Payment can arrive between detaching the quirk and finding a new holder.
	var/pin_pending = FALSE
	/// The pin may already have been delivered when an offline holder changes bodies.
	var/achievement_pending = FALSE

/datum/quirk/indebted/add(client/client_source)
	if(achievement_pending)
		grant_reward()

/datum/quirk/indebted/add_unique(client/client_source)
	var/mob/living/carbon/human/human_holder = quirk_holder
	if(!human_holder.account_id)
		return
	var/datum/bank_account/account = SSeconomy.bank_accounts_by_id["[human_holder.account_id]"]
	var/debt = PAYCHECK_CREW * rand(275, 325)
	account.account_debt += debt
	RegisterSignal(account, COMSIG_BANK_ACCOUNT_DEBT_PAID, PROC_REF(on_debt_paid))
	to_chat(client_source.mob, span_warning("Вы помните, что у вас солидный долг в [debt][MONEY_NAME_SINGULAR], которые нужно выплатить..."))

///Once the debt is extinguished, award an achievement and a pin for actually taking care of it.
/datum/quirk/indebted/proc/on_debt_paid(datum/bank_account/source)
	SIGNAL_HANDLER
	if(source.account_debt)
		return
	UnregisterSignal(source, COMSIG_BANK_ACCOUNT_DEBT_PAID)
	pin_pending = TRUE
	achievement_pending = TRUE
	if(!QDELETED(quirk_holder))
		grant_reward()

/// Deliver the pin once and carry the unclaimed achievement across holder changes.
/datum/quirk/indebted/proc/grant_reward(mob/source)
	SIGNAL_HANDLER
	if(!achievement_pending || QDELETED(quirk_holder) || (source && source != quirk_holder))
		return
	if(pin_pending)
		pin_pending = FALSE
		podspawn(list(
			"target" = get_turf(quirk_holder),
			"path" = /obj/structure/closet/supplypod/teleporter, // BANDASTATION EDIT - Original: "style" = /datum/pod_style/advanced,
			"spawn" = /obj/item/clothing/accessory/debt_payer_pin,
		))

	var/client/recipient = GET_CLIENT(quirk_holder)
	if(!recipient)
		// Payment can precede the quirk's default first-login callback.
		RegisterSignal(quirk_holder, COMSIG_MOB_LOGIN, PROC_REF(grant_reward), override = TRUE)
		return
	achievement_pending = FALSE
	UnregisterSignal(quirk_holder, COMSIG_MOB_LOGIN)
	recipient.give_award(/datum/award/achievement/misc/debt_extinguished, quirk_holder)
