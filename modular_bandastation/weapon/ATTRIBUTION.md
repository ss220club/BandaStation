# Legendary sword assets

Imported from [BandaStation #2461](https://github.com/ss220club/BandaStation/pull/2461), commit `df77130c6ede3bb27b1f55993e19118c18c703ca`.

- **Dark Star** sprites (`ds_dualsaber0`, `ds_dualsaberdarkstar1` in `icons/melee/legendary.dmi` and both `icons/melee/inhands` files): **Mooniverse**.
- **Dark Star** and **Liar** sounds (`sound/melee/ds_saber_*.ogg`, `sound/melee/lz_saber_*.ogg`): **Fullonibus**.
- **Liar** sprites (`lz_dualsaber0`, `lz_dualsaberliar1` in the same DMI files): [BandaStation #2461](https://github.com/ss220club/BandaStation/pull/2461), commit `df77130c6ede3bb27b1f55993e19118c18c703ca`.

The known credits above were confirmed by Fullonibus on 2026-10-30. The source PR did not record the Liar sprite author.

## Malice

The five action icons in `icons/melee/legendary_abilities.dmi` were drawn for this build using the open Malice saber, `mid_dualsabermidnight1`. The base item and in-hand sprites came from the Paradise port in [BandaStation #1092](https://github.com/ss220club/BandaStation/pull/1092).

The effects in `icons/melee/malice_rage.dmi`, `malice_critical_strike.dmi` and `malice_guard.dmi` adapt those sprites for the charged strike, its impact and the frontal guard. The spinning trails in `malice_spin.dmi` and the three directional cuts in `malice_harvest.dmi` were drawn for these abilities. The artwork follows the repository's CC BY-SA 3.0 asset license.

`icons/melee/malice_recall.dmi` contains original pixel animations for the blade opening and sparks at the catch. Its action icon shows the open Malice item sprite credited above arcing toward a gloved hand. The icon uses the same CC BY-SA 3.0 license.

The supplied recordings listed below are by **konu_shi**. Permission to use these recordings, including in the mixes listed here, is limited to SS220.

| Game sound in `sound/melee/` | Source recordings |
| --- | --- |
| `malice_dance.ogg` | `kylohup1.mp3`, `kylohup2.mp3` and `kylohup3.mp3` (the “Two Blades” rotation) |
| `malice_dance_hit.ogg` | `kylohit3.mp3`, also supplied as `kylohit3 (1).mp3` (shared by Dance and Shadow) |
| `malice_rage_cry.ogg` | The existing Malice blade sounds and `midnight scream.wav` |
| `malice_rage_hit.ogg` | `kylobounce2.mp3` |
| `malice_harvest_hit1.ogg` | The existing `mid_saberhit.ogg`, `kylohit3.mp3` and `kylohup1.mp3` |
| `malice_harvest_hit2.ogg` | `mid_saberhit.ogg`, `kylobounce2.mp3` and `kylohup2.mp3` |
| `malice_harvest_hit3.ogg` | `mid_saberhit.ogg`, `kylohit3.mp3`, `kylobounce2.mp3` and `kylohup3.mp3` |
| `malice_guard_spin.ogg` | `kylohup1 (1).mp3` (rotation) |
| `malice_guard_block.ogg` | `kylohup1 (1).mp3` and `kyloblock1.mp3` (parry) |
| `malice_recall_launch.ogg` | The existing `mid_saberon.ogg` and `kylohup3.mp3` |
| `malice_recall_flight.ogg` | `kylohup1.mp3`, `kylohup2.mp3` and `kylohup3.mp3` |
| `malice_recall_hit.ogg` | The existing `mid_saberhit.ogg`, `kylohit3.mp3` and `kylobounce2.mp3` |
| `malice_recall_catch.ogg` | `kyloblock1.mp3` and `kylohup1.mp3` |

## Light Sister

The Dome, Silver Sting and Dawn action icons and effects in `icons/melee/` adapt Light Sister's Normandy blade (`norm_dualsabernormandy1`) and its in-hand sprites. The gauntlet grip, blade glint and embedded blade were drawn for these abilities. The new shell and shatter animation in `sister_dome.dmi`, flight, impact and recall effects in `sister_sting.dmi`, and sunburst and blade highlights in `sister_dawn.dmi` and `sister_dawn_blade.dmi` build on these sprites and Silver Blizzard's white petals. The artwork follows the repository's CC BY-SA 3.0 asset license.

`icons/melee/sister_petals_action.dmi` contains the original Silver Blizzard action icon. The rising swords in `icons/melee/sister_petals_blades.dmi` use the north-facing `flight` sprite from `icons/melee/sister_sting.dmi` and dissolve into white petals. The target marker and three waves of the vortex are in `icons/melee/sister_petals.dmi`. All three files use the same CC BY-SA 3.0 asset license.

The five Silver Blizzard cues in `sound/melee/` use Light Sister's ignition, power-down, impact and the original Silver Sting throw (`norm_saberon.ogg`, `norm_saberoff.ogg`, `norm_saberhit.ogg` and the version of `sister_sting_throw.ogg` in commit `8bb348d8da5`). The rise and flight lead into three separate cuts (`sister_petals_wave.ogg`, `sister_petals_wave2.ogg` and `sister_petals_finale.ogg`). The steel accents, air movement and petal rustle are layered edits of the repository's `sound/items/unsheath.ogg`, `sound/items/weapons/parry.ogg`, `sound/items/weapons/thudswoosh.ogg` and `sound/effects/rustle/rustle3.ogg`.

The Dome (`sister_dome_open.ogg`, `sister_dome_break.ogg`), Silver Sting (`sister_sting_throw.ogg`, `sister_sting_hit.ogg`, `sister_sting_pull.ogg`, `sister_sting_recall.ogg`) and Dawn (`sister_dawn.ogg`, `sister_dawn_hit.ogg`) use new mixes of the same three Normandy blade recordings and the steel, movement and rustle samples above. Silver Sting's impact and catch also use the repository's `sound/items/sheath.ogg`. The shield resonance and Dawn's ringing harmonics are filtered delays of the blade samples.

## Dark Star

The button, target marker and impact in `icons/melee/dark_star_cut.dmi` are original pixel art for Dark Star's Judgment Cut. The swing in `icons/melee/dark_star_swing.dmi` animates Mooniverse's `ds_dualsaberdarkstar1` blade with a new violet trail. Both assets use the repository's CC BY-SA 3.0 license.

The four summoned swords, their impact animation in `icons/melee/dark_star_blades.dmi`, and the Phantom Blades button in `icons/melee/dark_star_blades_action.dmi` are original pixel art for Dark Star. The command gesture in `icons/melee/dark_star_swing.dmi` adapts Mooniverse's Dark Star blade for both hands in eight directions. These assets use the repository's CC BY-SA 3.0 license.

The crescent in `icons/melee/dark_star_void_slash.dmi` is original pixel art for Void Slash. Its button in `icons/melee/dark_star_void_action.dmi` combines that crescent with Mooniverse's `ds_dualsaberdarkstar1` sprite. The Void Slash pose in `icons/melee/dark_star_swing.dmi` adapts Mooniverse's original Dark Star blade. These assets use the repository's CC BY-SA 3.0 license.

The violet spirals, wake and finishing slash in `icons/melee/dark_star_stinger.dmi` are original pixel art for «Чёрная комета» (inspired by Deep Stinger). The held animation in `icons/melee/dark_star_stinger_blade.dmi` uses Mooniverse's `ds_dualsaberdarkstar1` blade. The action icon in `icons/melee/dark_star_stinger_action.dmi` combines that blade with the spirals. These assets use the repository's CC BY-SA 3.0 license.

The wall impact and violet sparks in `icons/melee/dark_star_stinger_impact.dmi` are original pixel art for «Чёрная комета», licensed under CC BY-SA 3.0.

The Eclipse Double button in `icons/melee/dark_star_eclipse_action.dmi` and the tile warning, single cut and crossed cut in `icons/melee/dark_star_eclipse.dmi` are original pixel art. The double's sword in the same atlas recolors and retimes the Dark Star swing from `icons/melee/dark_star_swing.dmi`, based on Mooniverse's `ds_dualsaberdarkstar1` blade. Both Eclipse Double assets use the repository's CC BY-SA 3.0 license.

The following Dark Star ability sounds in `sound/melee/` are edits of the supplied compilation `dark star sword sound.wav`. The recording was provided for this build.

| Ability | Audio files | Edit |
| --- | --- | --- |
| Judgment Cut | `ds_judgment_cut.ogg` | A short cut from the sweeping strike near 7.8 seconds. |
| Phantom Blades | `ds_phantom_volley.ogg` | Four staggered blade transients mixed into a single volley. |
| Void Slash | `ds_void_open.ogg`, `ds_void_collapse.ogg` | The first sweep opens the rift. A reversed sweep and a shorter accent accompany its collapse. |
| Чёрная комета | `ds_stinger_launch.ogg`, `ds_stinger_pulse.ogg`, `ds_stinger_wall.ogg` | Separate edits for launch, recurring contact and impact against a wall. |
| Eclipse Double | `ds_eclipse_summon.ogg`, `ds_eclipse_echo.ogg`, `ds_eclipse_cross.ogg` | A layered summon, a short swung echo and two overlapping strikes for the final cross. |

## Liar

The Backstep, Last Lie and Four Faces buttons in `icons/melee/liar_abilities.dmi` use the active Liar sprite (`lz_dualsaberliar1`) from `icons/melee/legendary.dmi`. The additional trails and reflections were drawn for these buttons. The artwork uses the repository's CC BY-SA 3.0 asset license.

The six Liar ability cues in `sound/melee/` were assembled from Fullonibus's Liar ignition, shutdown and impact recordings. Each cue is a mono edit for positional playback in the game.

| Cue | Source and edit |
| --- | --- |
| `lz_backstep_jump.ogg` | A reversed `lz_saber_off.ogg` sweep runs into an accelerating edge from `lz_saber_on.ogg`. |
| `lz_backstep_hit.ogg` | A shortened `lz_saber_hit.ogg` with a low copy of the impact and a bright ignition transient. |
| `lz_last_lie_vanish.ogg` | A slowing `lz_saber_off.ogg` with a reversed, fading layer from the ignition sustain. |
| `lz_last_lie_return.ogg` | The ignition returns with a higher reflection and a quiet reversed shutdown tail. |
| `lz_four_faces_cast.ogg` | Four staggered cuts of `lz_saber_on.ogg` rise in pitch and diminish in level. |
| `lz_four_faces_hit.ogg` | A central `lz_saber_hit.ogg` impact and three short, progressively lighter reflections. |

# Legacy display revolvers

The `anaconda` and `rsh12` sprites in `icons/ranged/ballistic.dmi`, and the added revolver states in `icons/ranged/inhands/ballistic/{lefthand,righthand}.dmi`, were imported from [BandaStation #2756](https://github.com/ss220club/BandaStation/pull/2756), commit `f1089abd748be433a1ebc8cb826673c86f4a29e9` by Ingakem. The source PR is the asset provenance; these resources follow BandaStation's CC BY-SA 3.0 asset license.

# Exploreverse Mk.III

The `laser_gate_mk3`, `laser_gate_mk3_charge1`…`_charge4`, `laser_gate_mk3_empty` and `laser_gate_mk3_nomag` states in `icons/ranged/energy.dmi` are cut from the laser carbine sprites (`laser`, `laser0`…`laser100`) of [SierraBay/SierraBay12 `icons/obj/guns/laser_carbine.dmi`](https://github.com/SierraBay/SierraBay12/blob/c5ad038ddf56f54c7e7f3bfc11883cd28e6e2037/icons/obj/guns/laser_carbine.dmi), commit `c5ad038ddf56f54c7e7f3bfc11883cd28e6e2037`: the base is the empty-charge frame, the charge and empty overlays are the indicator pixels of each level, and the no-magazine body has the indicator strip removed; no other pixel or timing changes. Authorship belongs to the SierraBay/Baystation contributors; CC BY-SA 3.0.

The `exploreverse_battery` and `exploreverse_battery_charge1`…`_charge3` states were drawn for this repository in the carbine's palette.

`sound/ranged/exploreverse_mk3_fire.ogg` is [prifle_flash0_by_OnlyTheGhosts.wav](https://freesound.org/people/onlytheghosts/sounds/251430/) by **OnlyTheGhosts** on Freesound, licensed [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), converted from WAV to Ogg Vorbis without other changes.

# Junior officer's presentation rapier

The `junior_officer_rapier` item and in-hand sprites recolour the hilt of `centcom_sabre` from [BandaStation #842](https://github.com/ss220club/BandaStation/pull/842), contributed by konushi.

The `junior_officer_sheath` and `junior_officer_sheath-full` sprites adapt `centcom_sheath` from the same contribution. The scabbard uses the rapier grip's navy palette and its fittings use the guard's silver tones.
