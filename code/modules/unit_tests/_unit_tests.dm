//include unit test files in this module in this ifdef
//Keep this sorted alphabetically

#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)

/// For advanced cases, fail unconditionally but don't return (so a test can return multiple results)
#define TEST_FAIL(reason) (Fail(reason || "No reason", __FILE__, __LINE__))

/// Asserts that a condition is true
/// If the condition is not true, fails the test
#define TEST_ASSERT(assertion, reason) if (!(assertion)) { return Fail("Assertion failed: [reason || "No reason"]", __FILE__, __LINE__) }

/// Asserts that a parameter is not null
#define TEST_ASSERT_NOTNULL(a, reason) if (isnull(a)) { return Fail("Expected non-null value: [reason || "No reason"]", __FILE__, __LINE__) }

/// Asserts that a parameter is null
#define TEST_ASSERT_NULL(a, reason) if (!isnull(a)) { return Fail("Expected null value but received [a]: [reason || "No reason"]", __FILE__, __LINE__) }

/// Asserts that the two parameters passed are equal, fails otherwise
/// Optionally allows an additional message in the case of a failure
#define TEST_ASSERT_EQUAL(a, b, message) do { \
	var/lhs = ##a; \
	var/rhs = ##b; \
	if (lhs != rhs) { \
		return Fail("Expected [isnull(lhs) ? "null" : lhs] to be equal to [isnull(rhs) ? "null" : rhs].[message ? " [message]" : ""]", __FILE__, __LINE__); \
	} \
} while (FALSE)

/// Asserts that the two parameters passed are not equal, fails otherwise
/// Optionally allows an additional message in the case of a failure
#define TEST_ASSERT_NOTEQUAL(a, b, message) do { \
	var/lhs = ##a; \
	var/rhs = ##b; \
	if (lhs == rhs) { \
		return Fail("Expected [isnull(lhs) ? "null" : lhs] to not be equal to [isnull(rhs) ? "null" : rhs].[message ? " [message]" : ""]", __FILE__, __LINE__); \
	} \
} while (FALSE)

/// *Only* run the test provided within the parentheses
/// This is useful for debugging when you want to reduce noise, but should never be pushed
/// Intended to be used in the manner of `TEST_FOCUS(/datum/unit_test/math)`
#define TEST_FOCUS(test_path) ##test_path { test_flags = UNIT_TEST_FOCUS; }

/// Run the test provided within the parentheses run_count times
/// Useful for debugging flaky tests that only fail sometimes
#define TEST_REPEAT(test_path, run_count) ##test_path { times_to_run = ##run_count; }

/// Logs a noticable message on GitHub, but will not mark as an error.
/// Use this when something shouldn't happen and is of note, but shouldn't block CI.
/// Does not mark the test as failed.
#define TEST_NOTICE(source, message) source.log_for_test((##message), "notice", __FILE__, __LINE__)

/// Constants indicating unit test completion status
#define UNIT_TEST_PASSED 0
#define UNIT_TEST_FAILED 1
#define UNIT_TEST_SKIPPED 2

#define TEST_PRE 0
#define TEST_DEFAULT 1
/// After most test steps, used for tests that run long so shorter issues can be noticed faster
#define TEST_LONGER 10
/// This must be the one of last tests to run due to the inherent nature of the test iterating every single tangible atom in the game and qdeleting all of them (while taking long sleeps to make sure the garbage collector fires properly) taking a large amount of time.
#define TEST_CREATE_AND_DESTROY 9001
/**
 * For tests that rely on create and destroy having iterated through every (tangible) atom so they don't have to do something similar.
 * Keep in mind tho that create and destroy will absolutely break the test platform, anything that relies on its shape cannot come after it.
 */
#define TEST_AFTER_CREATE_AND_DESTROY INFINITY

// Unit test bitflags

/// If any unit test has this bitflag, only unit tests with UNIT_TEST_FOCUS will run.
#define UNIT_TEST_FOCUS (1<<0)
/// This unit test only runs on specially designated unit test maps (Should only ever be one).
#define UNIT_TEST_DEBUG_MAP_ONLY (1<<1)

#define UNIT_TEST_BASIC (UNIT_TEST_DEBUG_MAP_ONLY)
#define UNIT_TEST_MAP_TEST (NONE)

/// Change color to red on ANSI terminal output, if enabled with -DANSICOLORS.
#ifdef ANSICOLORS
#define TEST_OUTPUT_RED(text) "\x1B\x5B1;31m[text]\x1B\x5B0m"
#else
#define TEST_OUTPUT_RED(text) (text)
#endif
/// Change color to green on ANSI terminal output, if enabled with -DANSICOLORS.
#ifdef ANSICOLORS
#define TEST_OUTPUT_GREEN(text) "\x1B\x5B1;32m[text]\x1B\x5B0m"
#else
#define TEST_OUTPUT_GREEN(text) (text)
#endif
/// Change color to yellow on ANSI terminal output, if enabled with -DANSICOLORS.
#ifdef ANSICOLORS
#define TEST_OUTPUT_YELLOW(text) "\x1B\x5B1;33m[text]\x1B\x5B0m"
#else
#define TEST_OUTPUT_YELLOW(text) (text)
#endif
/// A trait source when adding traits through unit tests
#define TRAIT_SOURCE_UNIT_TESTS "unit_tests"
/// Helper to allocate a new object with the implied type (the type of the variable it's assigned to) in the corner of the test room
#define EASY_ALLOCATE(arguments...) allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left, ##arguments)

// BANDASTATION ADDITION START - Complete cybernetic rejection regression tests
#include "../../../modular_bandastation/quirks/code/tests/cybernetic_rejection.dm"
#include "../../../modular_bandastation/quirks/code/tests/cybernetic_rejection_implants.dm"
#include "../../../modular_bandastation/quirks/code/tests/cybernetic_rejection_limbs.dm"
#include "../../../modular_bandastation/quirks/code/tests/cybernetic_rejection_mmi.dm"
// BANDASTATION ADDITION END - Complete cybernetic rejection regression tests

// BANDASTATION ADDITION - Fork regression tests in the sorted include block.
// BANDASTATION ADDITION - Lighting regression tests in the sorted include block
// BEGIN_INCLUDE
#include "../../../modular_bandastation/augmentation_preferences/code/tests/robotic_eyes_tests.dm"
#include "../../../modular_bandastation/cyberpsychosis/tests/cyberpsychosis.dm"
#include "../../../modular_bandastation/cyberpsychosis/tests/existing_effects.dm"
#include "../../../modular_bandastation/cyberpsychosis/tests/health_scan.dm"
#include "../../../modular_bandastation/cyberpsychosis/tests/implant.dm"
#include "../../../modular_bandastation/cyberpsychosis/tests/outcomes.dm"
#include "../../../modular_bandastation/cyberpsychosis/tests/ssd.dm"
#include "../../../modular_bandastation/explorers/code/tests.dm"
#include "../../../modular_bandastation/space_combat/code/combat_site_tests.dm"
#include "../../../modular_bandastation/space_combat/code/kinetic_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_appearance_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_cleaning_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_culinary_drink_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_dna_vault_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_drink_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_emote_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_extinguisher_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_fabrication_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_mood_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_power_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_preferences_hud_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_radiation_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_reagent_effect_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_reagent_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_remains_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_surgery_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_ui_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_upgrade_tests.dm"
#include "../../../modular_bandastation/species/code/tests/wolpin_tests.dm"
#include "aas_configs.dm"
#include "abductor_baton_spell.dm"
#include "abductor_spawn.dm"
#include "ablative_hud.dm"
#include "achievements.dm"
#include "ai_behavior_tree.dm"
#include "ai_pathfinding.dm"
#include "alerts.dm"
#include "alt_job_titles.dm"
#include "anchored_mobs.dm"
#include "anonymous_themes.dm"
#include "antag_conversion.dm"
#include "antag_moodlets.dm"
#include "antag_winloss_panel.dm"
#include "area_contents.dm"
#include "armor_verification.dm"
#include "asset_smart_cache.dm"
#include "atmospherics_sanity.dm"
#include "autowiki.dm"
#include "bake_a_cake.dm"
#include "barsigns.dm"
#include "baseturfs.dm"
#include "baton.dm"
#include "bee.dm"
#include "bespoke_id.dm"
#include "binary_insert.dm"
#include "bitrunning.dm"
#include "blindness.dm"
#include "blood_volume_procs.dm"
#include "bloody_footprints.dm"
#include "borg_optics.dm"
#include "borg_tools.dm"
#include "bot_access.dm"
#include "boulder_processing.dm"
#include "breath.dm"
#include "buckle.dm"
#include "burning.dm"
#include "cable_powernets.dm"
#include "can_see.dm"
#include "card_mismatch.dm"
#include "cardboard_cutouts.dm"
#include "cargo_crate_sanity.dm"
#include "cargo_crates_and_exclusions.dm"
#include "cargo_dep_order_locations.dm"
#include "cargo_selling.dm"
#include "cargorilla.dm"
#include "chain_pull_through_space.dm"
#include "chameleon.dm"
#include "changeling.dm"
#include "chat_filter.dm"
#include "circuit_component_category.dm"
#include "client_colours.dm"
#include "closets.dm"
#include "clothing_drops_items.dm"
#include "clothing_under_armor_subtype_check.dm"
#include "combat.dm"
#include "combat_blocking.dm"
#include "combat_cuffs.dm"
#include "combat_eyestab.dm"
#include "combat_flash.dm"
#include "combat_help.dm"
#include "combat_pistol_whip.dm"
#include "combat_stamina.dm"
#include "combat_welder.dm"
#include "command_tablet.dm"
#include "component_tests.dm"
#include "confusion.dm"
#include "connect_loc.dm"
#include "container_sanity.dm"
#include "crafting.dm"
#include "crayons.dm"
#include "create_and_destroy.dm"
#include "cuffed_item.dm"
#include "damp_rag.dm"
#include "dcs_check_list_arguments.dm"
#include "dcs_get_id_from_elements.dm"
#include "death_moodlets.dm"
#include "deep_fryer_servings.dm"
#include "designs.dm"
#include "detomatix.dm"
#include "dismemberment.dm"
#include "dna_console_appearance.dm"
#include "dna_infusion.dm"
#include "door_access.dm"
#include "door_control_assembly.dm"
#include "dragon_expiration.dm"
#include "drink_icons.dm"
#include "droid_relay.dm"
#include "droid_relay_control.dm"
#include "dropper.dm"
#include "dummy_spawn.dm"
#include "dynamic_ruleset_sanity.dm"
#include "egg_glands.dm"
#include "embedding.dm"
#include "emoting.dm"
#include "emp_flashlight.dm"
#include "ethereal_revival.dm"
#include "explosion_action.dm"
#include "firedoor_regions.dm"
#include "fish_unit_tests.dm"
#include "flyperson.dm"
#include "focus_only_tests.dm"
#include "font_awesome_icons.dm"
#include "food_edibility_check.dm"
#include "food_processor.dm"
#include "full_heal.dm"
#include "gas_transfer.dm"
#include "get_turf_pixel.dm"
#include "geyser.dm"
#include "gloves_and_shoes_armor.dm"
#include "greyscale_config.dm"
#include "hallucination_icons.dm"
#include "held_slowdown.dm"
#include "help_ticket.dm"
#include "heretic_knowledge.dm"
#include "heretic_rituals.dm"
#include "high_five.dm"
#include "holder_loving.dm"
#include "holidays.dm"
#include "holofan_placement.dm"
#include "huds.dm"
#include "hulk.dm"
#include "human_through_recycler.dm"
#include "hunger_curse.dm"
#include "hydroponics_extractor_storage.dm"
#include "hydroponics_harvest.dm"
#include "hydroponics_self_mutations.dm"
#include "hydroponics_validate_genes.dm"
#include "icon_state.dm"
#include "icon_state_inhand.dm"
#include "icon_state_worn.dm"
#include "icons_missing.dm"
#include "id_access.dm"
#include "id_card.dm"
#include "illustrated_books.dm"
#include "interaction_door.dm"
#include "interaction_silicon.dm"
#include "interaction_structures.dm"
#include "job_display_order.dm"
#include "job_experience.dm"
#include "job_icons.dm"
#include "json_savefile_importing.dm"
#include "keybinding_init.dm"
#include "keybindings_mouse_buttons.dm"
#include "kinetic_crusher.dm"
#include "knockoff_component.dm"
#include "language_key_conflicts.dm"
#include "language_transfer.dm"
#include "lawyer_role.dm"
#include "leash.dm"
#include "lesserform.dm"
#include "light_replacer.dm"
#include "lighting_lumcount.dm"
#include "limbsanity.dm"
#include "ling_decap.dm"
#include "liver.dm"
#include "load_map_security.dm"
#include "lootpanel.dm"
#include "lungs.dm"
#include "machine_disassembly.dm"
#include "mafia.dm"
#include "make_vegan_wellington.dm"
#include "map_landmarks.dm"
#include "mapload_space_verification.dm"
#include "mapping.dm"
#include "mapping_nearstation_test.dm"
#include "market.dm"
#include "mecha_build.dm"
#include "mecha_damage.dm"
#include "mecha_equipment.dm"
#include "medical_wounds.dm"
#include "merge_type.dm"
#include "metabolizing.dm"
#include "mindbound_actions.dm"
#include "mob_chains.dm"
#include "mob_damage.dm"
#include "mob_faction.dm"
#include "mob_spawn.dm"
#include "modify_fantasy_variable.dm"
#include "modsuit.dm"
#include "modular_map_loader.dm"
#include "monkey_business.dm"
#include "mouse_bite_cable.dm"
#include "move_pulled.dm"
#include "movement_order_sanity.dm"
#include "mutant_hands_consistency.dm"
#include "mutant_organs.dm"
#include "neurine_trauma_cleanup.dm"
#include "ninja_combat.dm"
#include "ninja_mission.dm"
#include "ninja_spider_os.dm"
#include "ninja_suit_modules.dm"
#include "novaflower_burn.dm"
#include "nuke_cinematic.dm"
#include "nutrient_paste.dm"
#include "omnitools.dm"
#include "operating_table.dm"
#include "orderable_items.dm"
#include "organ_bodypart_shuffle.dm"
#include "organs.dm"
#include "orphaned_genturf.dm"
#include "outfit_sanity.dm"
#include "overmap_argos.dm"
#include "overmap_away_crew.dm"
#include "overmap_carrier.dm"
#include "overmap_carrier_multideck.dm"
#include "overmap_docking.dm"
#include "overmap_generator.dm"
#include "overmap_mule.dm"
#include "overmap_nt_patrol.dm"
#include "overmap_passage.dm"
#include "overmap_planet.dm"
#include "overmap_planet_help.dm"
#include "overmap_plasma.dm"
#include "overmap_power.dm"
#include "overmap_propulsion.dm"
#include "overmap_radar.dm"
#include "overmap_ship_core.dm"
#include "overmap_ship_docking.dm"
#include "overmap_space_worm.dm"
#include "overmap_standard_dock.dm"
#include "overmap_surface_dock.dm"
#include "overmap_thruster.dm"
#include "oxyloss_suffocation.dm"
#include "paintings.dm"
#include "pills.dm"
#include "pirate_crew.dm"
#include "placing_on_space.dm"
#include "plane_double_transform.dm"
#include "plane_dupe_detector.dm"
#include "plane_sanity.dm"
#include "plantgrowth_tests.dm"
#include "preference_species.dm"
#include "preferences.dm"
#include "projectiles.dm"
#include "punpun.dm"
#include "quirks.dm"
#include "range_return.dm"
#include "rcd.dm"
#include "reachable_soup.dm"
#include "reagent_container_defaults.dm"
#include "reagent_mob_expose.dm"
#include "reagent_mod_procs.dm"
#include "reagent_names.dm"
#include "reagent_recipe_collisions.dm"
#include "reagent_transfer.dm"
#include "recycle_recycling.dm"
#include "required_map_items.dm"
#include "resist.dm"
#include "reskin_validation.dm"
#include "reta_system.dm"
#include "say.dm"
#include "screenshot_airlocks.dm"
#include "screenshot_antag_icons.dm"
#include "screenshot_basic.dm"
#include "screenshot_debrain.dm"
#include "screenshot_digi.dm"
#include "screenshot_dynamic_human_icons.dm"
#include "screenshot_hair_gradient.dm"
#include "screenshot_high_luminosity_eyes.dm"
#include "screenshot_humanoids.dm"
#include "screenshot_husk.dm"
#include "screenshot_saturnx.dm"
#include "security_levels.dm"
#include "security_officer_distribution.dm"
#include "serving_tray.dm"
#include "simple_animal_freeze.dm"
#include "siunit.dm"
#include "slapcrafting.dm"
#include "slime_mood.dm"
#include "slips.dm"
#include "spawn_humans.dm"
#include "spawn_mobs.dm"
#include "species_change_clothing.dm"
#include "species_change_organs.dm"
#include "species_config_sanity.dm"
#include "species_unique_id.dm"
#include "species_whitelists.dm"
#include "spell_invocations.dm"
#include "spell_jaunt.dm"
#include "spell_mindswap.dm"
#include "spell_names.dm"
#include "spell_shapeshift.dm"
#include "spell_timestop.dm"
#include "spies.dm"
#include "spraycan.dm"
#include "spritesheets.dm"
#include "srt_escort.dm"
#include "stack_singular_name.dm"
#include "stacked_metab.dm"
#include "station_trait_tests.dm"
#include "status_effect_validity.dm"
#include "stomach.dm"
#include "storage.dm"
#include "strange_reagent.dm"
#include "strippable.dm"
#include "stuns.dm"
#include "style_hotswapping.dm"
#include "subsystem_flags.dm"
#include "subsystem_init.dm"
#include "suit_sensor.dm"
#include "suit_storage_icons.dm"
#include "surgeries.dm"
#include "syringe_gun.dm"
#include "tail_wag.dm"
#include "tanya_relay.dm"
#include "tanya_relay_control.dm"
#include "tanya_relay_delta.dm"
#include "teleporters.dm"
#include "text.dm"
#include "tgui_create_message.dm"
#include "throwing.dm"
#include "tile_replacement.dm"
#include "timer_sanity.dm"
#include "torn_wall.dm"
#include "trade_hub.dm"
#include "trait_addition_and_removal.dm"
#include "traitor.dm"
#include "traitor_mail_content_check.dm"
#include "trash_food.dm"
#include "trauma_granting.dm"
#include "turf_icons.dm"
#include "tutorial_sanity.dm"
#include "unequip_defib.dm"
#include "unit_test.dm"
#include "verify_config_tags.dm"
#include "verify_emoji_names.dm"
#include "wallmount.dm"
#include "washing.dm"
#include "weird_food.dm"
#include "wizard_loadout.dm"
// END_INCLUDE
// BANDASTATION ADDITION START - Vox port regression tests
#include "../../../modular_bandastation/species/code/tests/vox_mechanics_tests.dm"
#include "../../../modular_bandastation/species/code/tests/resomi_species.dm"
#include "../../../modular_bandastation/species/code/tests/vox_appearance_tests.dm"
#include "../../../modular_bandastation/species/code/tests/vox_emote_tests.dm"
#include "../../../modular_bandastation/species/code/tests/vox_paradise_toggle_tests.dm"
#include "../../../modular_bandastation/species/code/tests/vox_quill_mask_tests.dm"
// BANDASTATION ADDITION END - Vox port regression tests
// BANDASTATION ADDITION - Shadow Demon port regression tests
#include "../../../modular_bandastation/shadow_demon/code/shadow_demon_tests.dm"
#include "../../../modular_bandastation/shadow_demon/code/shadow_demon_dynamic_regression_tests.dm"
#include "../../../modular_bandastation/shadow_demon/code/shadow_demon_light_regression_tests.dm"
#include "../../../modular_bandastation/interaction_panel/code/interaction_panel_tests.dm"
#ifdef REFERENCE_TRACKING_DEBUG //Don't try and parse this file if ref tracking isn't turned on. IE: don't parse ref tracking please mr linter
#include "find_reference_sanity.dm"
#endif

// BANDASTATION ADDITION - Background tests need the native assertion macros.
#include "../../../modular_bandastation/sierra_background/tests/background.dm"
#include "../../../modular_bandastation/sierra_background/tests/skrell_caste.dm"
#include "../../../modular_bandastation/sierra_background/tests/culture_profiles.dm"
#include "../../../modular_bandastation/sierra_background/tests/languages.dm"
#include "../../../modular_bandastation/sierra_background/tests/names.dm"
#include "../../../modular_bandastation/sierra_background/tests/gutter.dm"
#include "../../../modular_bandastation/sierra_background/tests/dependencies.dm"
#include "../../../modular_bandastation/sierra_background/tests/social.dm"
#include "../../../modular_bandastation/sierra_background/tests/corrections.dm"
#include "../../../modular_bandastation/sierra_background/tests/antagonist.dm"

// BANDASTATION ADDITION START - Paradise spacepod port regression tests
#include "../../../modular_bandastation/spacepods/_defines.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_construction_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_job_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_equipment_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_cargo_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_fabricator_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_vehicle_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_actions_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_status_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_speech_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_npc_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_tank_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_life_support_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_hud_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_vacuum_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_wreckage_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_shuttle_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_movement_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_transition_tests.dm"
#include "../../../modular_bandastation/spacepods/code/spacepod_failure_tests.dm"
// BANDASTATION ADDITION END - Paradise spacepod port regression tests

#include "../../../modular_bandastation/quirks/code/tests/porphyria.dm" // BANDASTATION ADDITION - Porphyria

#include "../../../modular_bandastation/bug_reports/tests/bug_reports_test.dm" // BANDASTATION ADDITION - In-game bug reports
#include "../../../modular_bandastation/examine_panel/tests/portrait_preferences.dm"
#include "../../../modular_bandastation/tattoo_artist/code/design_tests.dm"
#include "../../../modular_bandastation/tattoo_artist/code/persistence_tests.dm"
#include "../../../modular_bandastation/tattoo_artist/code/removal_tests.dm"
#include "../../../modular_bandastation/tattoo_artist/code/session_tests.dm"
#include "../../../modular_bandastation/tattoo_artist/code/stencil_tests.dm"

// AI EDIT START - Separate ear slots
// BANDASTATION ADDITION START - Separate ear slots
#include "../../../modular_bandastation/dual_ears/code/inventory_tests.dm"
#include "../../../modular_bandastation/dual_ears/code/radio_tests.dm"
#include "../../../modular_bandastation/dual_ears/code/appearance_tests.dm"
#include "../../../modular_bandastation/dual_ears/code/mannequin_tests.dm"
#include "../../../modular_bandastation/dual_ears/code/multi_slot_tests.dm"
#include "../../../modular_bandastation/dual_ears/code/multi_slot_hud_tests.dm"
// BANDASTATION ADDITION END
// AI EDIT END

#include "../../../modular_bandastation/weapon/code/ranged/weapon_choice_tests.dm" // BANDASTATION ADDITION - HoS and Blueshield sidearms
#include "../../../modular_bandastation/weapon/code/ranged/weapon_choice_ui_tests.dm"
#include "../../../modular_bandastation/weapon/code/melee/centcom/legendary_malice_tests.dm"
#include "../../../modular_bandastation/weapon/code/melee/centcom/legendary_sister_tests.dm"
#include "../../../modular_bandastation/weapon/code/melee/centcom/legendary_dark_star_tests.dm"
#include "../../../modular_bandastation/weapon/code/melee/centcom/legendary_liar_tests.dm"

#include "../../../modular_bandastation/underclothing/code/tests.dm" // BANDASTATION ADDITION - Removable underclothing

#include "../../../modular_bandastation/uplink_items/code/tests/syndicate_items.dm"

#include "../../../modular_bandastation/objects/code/tests/lighter_lighting.dm"

#include "../../../modular_bandastation/paperwork/code/paper_bundle_tests.dm"

#include "../../../modular_bandastation/telephones/_defines.dm"
#include "../../../modular_bandastation/telephones/code/telephone_tests.dm"
#include "../../../modular_bandastation/telephones/code/telephone_speech_tests.dm"
#include "../../../modular_bandastation/telephones/code/telephone_audio_tests.dm"

#include "../../../modular_bandastation/species/tests/drask_eyes.dm"
#include "../../../modular_bandastation/species/tests/drask_species.dm"
#include "../../../modular_bandastation/species/tests/drask_temperature.dm"

#include "../../../modular_bandastation/terror_spiders/tests/terror_spiders.dm"

#include "../../../modular_bandastation/dynamic/code/antag_tokens_tests.dm"

#include "../../../modular_bandastation/species/code/tests/ipc_os_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_generation_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_humanity_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_generation_program_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_cyberlink_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_cyberlink_routing_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_cyberlink_pilot_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_cyberlink_feedback_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_netrelay_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_os_program_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_os_illegal_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_os_malware_tests.dm"
#include "../../../modular_bandastation/species/code/tests/ipc_os_revision_tests.dm"

#undef TEST_ASSERT
#undef TEST_ASSERT_EQUAL
#undef TEST_ASSERT_NOTEQUAL
//#undef TEST_FOCUS - This define is used by vscode unit test extension to pick specific unit tests to run and appended later so needs to be used out of scope here
#endif
