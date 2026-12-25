/datum/unit_test/wild_west_wish_granter

/datum/unit_test/wild_west_wish_granter/Run()
	var/obj/structure/wish_granter/granter = allocate(/obj/structure/wish_granter)
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent)

	// Icon state transitions: base -> pulse -> base (on cancel)
	if(granter.icon_state != "wish_granter")
		return TEST_FAIL("Initial wish granter icon_state mismatch: got [granter.icon_state]")
	granter.insisting = TRUE
	granter.update_icon(UPDATE_ICON_STATE)
	if(granter.icon_state != "wish_granter_pulse")
		return TEST_FAIL("Insisting wish granter should pulse: got [granter.icon_state]")
	granter.insisting = FALSE
	granter.update_icon(UPDATE_ICON_STATE)
	if(granter.icon_state != "wish_granter")
		return TEST_FAIL("Cancelling wish granter should restore base icon_state: got [granter.icon_state]")

	// "Покой" should kill only wild_west faithless and not turn user into shadow
	var/mob/living/basic/faithless/wild_west/ww_mob = allocate(/mob/living/basic/faithless/wild_west)
	var/mob/living/basic/faithless/other_mob = allocate(/mob/living/basic/faithless)
	if(!granter.grant_wish(user, "Покой"))
		return TEST_FAIL("Granting Peace wish should succeed")
	if(ww_mob.stat != DEAD)
		return TEST_FAIL("Wild West faithless should die on Peace wish")
	if(other_mob.stat == DEAD)
		return TEST_FAIL("Non-Wild West faithless should not die on Peace wish")
	if(isshadow(user))
		return TEST_FAIL("Peace wish should not turn user into shadow")
	if(granter.charges != 0)
		return TEST_FAIL("Wish granter should spend its charge: got [granter.charges]")
	if(granter.icon_state != "wish_granter_dormant")
		return TEST_FAIL("Spent wish granter should be dormant: got [granter.icon_state]")
	if(granter.grant_wish(user, "Силу"))
		return TEST_FAIL("Spent wish granter should reject further wishes")

	// "Бессмертие" should turn user into shadow, grant revive action, and safely handle null owner
	var/obj/structure/wish_granter/granter_immortal = allocate(/obj/structure/wish_granter)
	if(!granter_immortal.grant_wish(user, "Бессмертие"))
		return TEST_FAIL("Granting Immortality wish should succeed")
	if(!isshadow(user))
		return TEST_FAIL("Immortality wish should turn user into shadow")
	var/datum/action/cooldown/wish_granter_revive/ability = locate() in user.actions
	if(isnull(ability))
		return TEST_FAIL("Immortality wish should grant wish_granter_revive action")

	user.death()
	if(user.stat != DEAD)
		return TEST_FAIL("User should be dead before revive test")
	ability.revive()
	if(user.stat == DEAD)
		return TEST_FAIL("wish_granter_revive should revive dead owner")

	// Calling revive() with null owner must not runtime
	ability.Remove(user)
	ability.revive()
