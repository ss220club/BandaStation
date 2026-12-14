/// Astronomical units per sector unit, for crew-facing distances.
#define OVERMAP_SPACE_AU_SCALE 0.001
/// Refresh interval for the gunnery chart and maximum age of shared chart data.
#define OVERMAP_GUNNERY_REFRESH (0.4 SECONDS)

/// Nominal draw per radar mode from a managed ship's Systems circuit.
#define OVERMAP_RADAR_PASSIVE_POWER (1 KILO WATTS)
#define OVERMAP_RADAR_ACTIVE_POWER (1 KILO WATTS)
/// Energy of one active pulse; a managed transmitter charges it from Systems.
#define OVERMAP_RADAR_PULSE_ENERGY (8 KILO JOULES)
/// The transmitter needs at least half of its rated power to emit.
#define OVERMAP_RADAR_MIN_ACTIVE_POWER 0.5
/// Duration of a bluespace jump between sectors.
#define OVERMAP_SPACE_JUMP_TIME (4 MINUTES)
/// Percent chance that a space ruin holds a fuel cache.
#define OVERMAP_FUEL_CACHE_SPACE_CHANCE 35
/// Percent chance that a planet ruin holds a fuel cache; planets already offer ore and supply crates.
#define OVERMAP_FUEL_CACHE_PLANET_CHANCE 25
/// Volume of the ship consoles' key presses.
#define OVERMAP_CONSOLE_BUTTON_VOLUME 15
/// Landing pads of a planet besides its own berth, each a choice on the survey and a berth for another hull.
#define OVERMAP_PLANET_EXTRA_PADS 2
/// Flight of a called ship to its station berth.
#define OVERMAP_SHUTTLE_DELIVERY_TIME (5 MINUTES)
/// Time between drive activation and entering bluespace.
#define OVERMAP_SPACE_JUMP_WARMUP (4 SECONDS)
/// Time to finish covering realspace after launch.
#define OVERMAP_SPACE_JUMP_REVEAL (1.6 SECONDS)
/// Time the tunnel takes to recede over the destination.
#define OVERMAP_SPACE_JUMP_FADE (2.8 SECONDS)
/// Opacity reached just before the drive commits.
#define OVERMAP_SPACE_JUMP_WARMUP_ALPHA 104
/// Reach of the star's corona from the system centre, in virtual sector units; the nearest rolled objects lie past 500.
#define OVERMAP_STAR_CORONA_RADIUS 350
/// Interval between corona effects on a hull inside it.
#define OVERMAP_STAR_HEAT_INTERVAL (4 SECONDS)
/// Bluespace jumps one anomaly core charges.
#define OVERMAP_BLUESPACE_CORE_JUMPS 2
/// Jumps a bluespace drive can hold.
#define OVERMAP_BLUESPACE_DRIVE_CAPACITY 4
/// Highest relative speed at which two hulls may dock.
#define OVERMAP_SPACE_DOCK_SPEED 0.5
/// How long a ship-to-ship docking request waits for an answer.
#define OVERMAP_SPACE_DOCK_REQUEST_TIME (30 SECONDS)
/// Expected cold approach time for framing the planet during generation.
#define OVERMAP_SPACE_LANDING_TIME (2 MINUTES)
/// Approach to a space destination before its seam is built; a first visit loads the destination meanwhile.
#define OVERMAP_SPACE_APPROACH_TIME (45 SECONDS)
/// The original Voidcrew climb, played from the actual transfer.
#define OVERMAP_PLANET_ASCENT_LENGTH (9 SECONDS)
#define OVERMAP_PLANET_ASCENT_CLOUD (3.3 SECONDS)
#define OVERMAP_PLANET_ASCENT_ORBIT (4.8 SECONDS)
/// Keep the entry cues in step across the hull, ground and helm plot.
#define OVERMAP_PLANET_DESCENT_SCALE 1.7
#define OVERMAP_PLANET_DESCENT_TIME ((11 SECONDS) * OVERMAP_PLANET_DESCENT_SCALE)
#define LANDING_ENTRY_LEAD ((9.2 SECONDS) * OVERMAP_PLANET_DESCENT_SCALE)
#define LANDING_ENTRY_END ((5.6 SECONDS) * OVERMAP_PLANET_DESCENT_SCALE)
/// Centre-to-centre docking range, matching the helm's ring at its default zoom.
#define OVERMAP_SPACE_DOCK_RANGE 150
/// Brief preparation at the old berth before casting off into flight space.
#define OVERMAP_SPACE_DEPARTURE_DELAY (5 SECONDS)
/// Mooring or casting off at a physical berth or another hull.
#define OVERMAP_SPACE_MOORING_TIME (20 SECONDS)
/// Losses overboard from one hull within this time share an open-space level.
#define OVERMAP_LOST_SHARED_TIME (1 MINUTES)
/// Chart distance within which a loss overboard drifts towards a charted object, in virtual sector units.
#define OVERMAP_LOST_WRECK_RANGE 150
/// Rescue berth distance from the open-space level border; the seam needs clearance from the transition edge.
#define OVERMAP_LOST_BERTH_MARGIN 45
/// Part of the departure preparation reserved for closing and folding gangways.
#define OVERMAP_STANDARD_DOCK_RETRACTION_LEAD (4 SECONDS)
/// Width of a standard S slot in tiles.
#define OVERMAP_STANDARD_S_WIDTH 7
/// Length of a standard S slot in tiles.
#define OVERMAP_STANDARD_S_HEIGHT 15
/// Width of a standard M slot in tiles.
#define OVERMAP_STANDARD_M_WIDTH 19
/// Length of a standard M slot in tiles.
#define OVERMAP_STANDARD_M_HEIGHT 25
/// Engine sound levels glide this much of their full range per second.
#define OVERMAP_ENGINE_SOUND_GLIDE 0.8
/// Smallest engine sound level change worth sending to listeners.
#define OVERMAP_ENGINE_SOUND_STEP 0.04
/// Sent by an area when its space parallax background changes: ().
#define COMSIG_AREA_SPACE_PARALLAX_CHANGED "area_space_parallax_changed"
/// Hot-gas temperature giving full nozzle power.
#define SHIP_ENGINE_OPERATING_TEMPERATURE 1000
/// Extra share of nominal nozzle power while the fusion core runs in overdrive.
#define SHIP_AFTERBURNER_THRUST 0.5
/// Tritium the fusion core burns per second at full output, in moles; a standard canister lasts about half an hour.
#define OVERMAP_CORE_FUEL_RATE 1
/// Hot helium the fusion core gives per mole of tritium; full output covers Raven's converters at full thrust.
#define OVERMAP_CORE_HELIUM_YIELD 4.5
/// Temperature of the helium leaving the fusion core.
#define OVERMAP_CORE_EXHAUST_TEMPERATURE 3000
/// Outlet line pressure above which the fusion core stops adding helium, in kPa.
#define OVERMAP_CORE_EXHAUST_PRESSURE 1000
/// Reference power for the fusion core's casing heat calculation.
#define OVERMAP_CORE_POWER (600 KILO WATTS)
/// Electrical rating matched to the two 50 kW charge inputs on Raven and Patrol.
#define OVERMAP_CORE_ELECTRICAL_RATING (100 KILO WATTS)
/// Output multiplier of the fusion core's overdrive.
#define OVERMAP_CORE_OVERDRIVE_OUTPUT 1.5
/// Fuel multiplier of the fusion core's overdrive.
#define OVERMAP_CORE_OVERDRIVE_FUEL 2
/// Neutron reach of the fusion core at full output, in tiles; a common wall stops it.
#define OVERMAP_CORE_RADIATION_RANGE 3
/// Time near a running core before its neutrons irradiate someone.
#define OVERMAP_CORE_RADIATION_EXPOSURE (5 SECONDS)
/// Highest manual output setting of the fusion core, in percent; above 100 is overload.
#define OVERMAP_CORE_MAX_LEVEL 150
/// Lowest output the fusion core's automatic mode keeps to hold the reaction, in percent.
#define OVERMAP_CORE_IDLE_LEVEL 10
/// Temperature rise above 20 °C required for an unprotected rupture.
#define OVERMAP_CORE_MELTDOWN_HEAT 200
/// Minimum real time to respond to an unprotected overheating warning before critical heat can rupture the core.
#define OVERMAP_CORE_MELTDOWN_DELAY (60 SECONDS)
/// Engine power per hull tile that gives the reference speed and acceleration.
#define OVERMAP_SPACE_REFERENCE_THRUST 0.03
/// Top speed of a hull at the reference thrust ratio.
#define OVERMAP_SPACE_REFERENCE_SPEED 5
/// Hull tiles of a ship turning at the base turn rate; lighter hulls turn faster.
#define OVERMAP_SPACE_REFERENCE_MASS 250
/// Linear acceleration of one intact maneuvering thruster, in sector units per second squared.
#define OVERMAP_THRUSTER_ACCEL 0.5
/// Active electrical draw of a firing maneuvering thruster, in watts.
#define OVERMAP_THRUSTER_POWER 400

/// Local to the Comet's doors and standard ship equipment.
#define ACCESS_COMET_CREW "comet_crew"
