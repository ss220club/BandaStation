import type { BooleanLike } from 'tgui-core/react';

export type StealthTelemetry = {
  status:
    | 'ready'
    | 'starting'
    | 'masked'
    | 'thrust'
    | 'overdrive'
    | 'shields'
    | 'recovering'
    | 'cooldown'
    | 'core'
    | 'unpowered'
    | 'broken';
  requested: BooleanLike;
  seconds: number;
  watts: number;
  rated_watts: number;
} | null;

export function stealthStatusLabel(stealth: StealthTelemetry | undefined) {
  const seconds = Math.ceil(stealth?.seconds ?? 0);
  return stealth
    ? {
        ready: 'Готова',
        starting: `Активация · ${seconds} с`,
        masked: 'Поле эффективно',
        thrust: 'Поле нарушено · тяга',
        overdrive: 'Поле нарушено · форсаж',
        shields: 'Поле нарушено · щиты',
        recovering: `Восстановление поля · ${seconds} с`,
        cooldown: `Перезарядка · ${seconds} с`,
        core: 'Ядро не готово',
        unpowered: 'Нет питания',
        broken: 'Неисправна',
      }[stealth.status]
    : 'Модуль отсутствует';
}

export const weaponStatusLabels = {
  ready: 'Готово',
  firing: 'Ведёт огонь',
  charging: 'Накопитель заряжается',
  reload: 'Перезарядка',
  empty: 'Нет боеприпасов',
  low_power: 'Не хватает питания на выстрел',
  fault: 'Неисправно',
  moored: 'Вне свободного полёта',
  obstructed: 'Дуло перекрыто',
};

export type Position = { x: number; y: number };
export type HullOutline = ([number, number] | null)[];
export type Site = Position & {
  id: string;
  name: string;
  kind: string;
  type: string;
  distance: number;
  failed: BooleanLike;
  /** A distress beacon transmits there. */
  sos?: BooleanLike;
};
export type Contact = Position & {
  id: number;
  age: number;
  mode: string;
  trackable?: BooleanLike;
  stale?: BooleanLike;
  vx?: number;
  vy?: number;
  outline?: HullOutline | null;
  outline_center?: [number, number];
  radius?: number;
  heading?: number;
  unknown_object?: BooleanLike;
  fauna?: { kind: string; name: string; dead: BooleanLike };
  identity?: {
    callsign: string;
    faction: string;
    name?: string;
    class?: string;
    registration?: string;
  } | null;
};
export type RadarEmission = Position & {
  radius: number;
  pulse?: number;
  age?: number;
  duration?: number;
};
export type RadarStatus = {
  online: BooleanLike;
  active_enabled?: BooleanLike;
  active_powered?: BooleanLike;
  active_range: number;
  cooldown: number;
};

export function radarStatusLabel(radar?: RadarStatus) {
  const passive = radar?.online ? 'Пассивный работает' : 'Пассивный отключён';
  if (!radar?.active_enabled) {
    return `${passive} · Активный выключен`;
  }
  if (!radar.active_powered) {
    return `${passive} · Активный приостановлен`;
  }
  const cooldown = Math.ceil(radar.cooldown);
  return cooldown > 0
    ? `${passive} · Следующий импульс через ${cooldown} с`
    : `${passive} · Активный включён`;
}

export function contactName(contact: Contact, unknown = 'Неопознанное судно') {
  if (contact.fauna) {
    return `${contact.fauna.name} · ${contact.fauna.dead ? 'мёртв' : 'жив'}`;
  }
  if (contact.identity?.callsign) {
    return contact.identity.callsign;
  }
  if (contact.unknown_object) {
    return 'Неопознанный объект';
  }
  if (contact.outline?.length) {
    return 'Неопознанный корабль';
  }
  return unknown;
}

export type CelestialBody = Position & {
  name: string;
  radius: number;
  kind: string;
  orbit_x: number;
  orbit_y: number;
};
export type FuelGauge = {
  name: string;
  /** Gas defaults to moles. Solid fuel reports its unit explicitly. */
  unit?: string;
  amount: number;
  /** Standard fill in the same units as amount, 0 without a supply. */
  capacity: number;
};
/** Share of the connected canisters' standard fill, 0 to 1; 0 without a canister. */
export function fuelShare(gauge: FuelGauge) {
  return gauge.capacity > 0 ? Math.min(1, gauge.amount / gauge.capacity) : 0;
}

/** Below a fifth of the standard fill, or nothing connected at all. */
export function fuelLow(gauge: FuelGauge) {
  return fuelShare(gauge) < 0.2;
}

export type Compartment = {
  name: string;
  /** Mean floor pressure in the compartment, kPa; null without open floor. */
  pressure: number | null;
  low_pressure: BooleanLike;
  fire: BooleanLike;
  /** Hull tiles open to space. */
  breaches: number;
};
/** A landing pad of a surveyed planet; x and y are its share of the surface square from the south-west */
export type LandingPad = {
  number: number;
  x: number;
  y: number;
  label: string;
  free: BooleanLike;
  chosen: BooleanLike;
};

export type ThrusterMarker = {
  x: number;
  y: number;
  status: 'ready' | 'unpowered' | 'maintenance' | 'broken' | 'missing';
};

export type CruiseTelemetry = {
  phase: 0 | 1 | 2 | 3 | 4;
  reason: string | null;
  blocked: string | null;
  phase_seconds: number;
  progress: number;
  reboot: number;
  no_brake: BooleanLike;
  controller_ready: BooleanLike;
  safeties: BooleanLike;
  critical_heat?: BooleanLike;
  impact: 'asteroids' | 'meteors' | null;
  impact_seconds: number | null;
};

export const cruisePhaseLabels = [
  'Штатный ход',
  'Подготовка круиза',
  'Крейсерский ход',
  'Принудительное торможение',
  'Перезагрузка корабельных систем',
] as const;

export type NavigationData = Position & {
  cruise?: CruiseTelemetry;
  flight_assist?: BooleanLike;
  thrusters?: ThrusterMarker[];
  board?: {
    jumps: { id: string; name: string; available: BooleanLike }[];
    transponder: { callsign: string | null; enabled: BooleanLike } | null;
  };
  vessel_name?: string;
  au_scale: number;
  status: string;
  sector: string;
  sector_name: string;
  jumping: BooleanLike;
  can_cancel_jump?: BooleanLike;
  /** Share of the current bluespace jump flown, 0-1, or null outside one */
  jump_progress: number | null;
  /** Seconds left in the current jump, or null outside one */
  jump_eta?: number | null;
  /** How close the hull has to be to a jump point to start a jump */
  jump_point_range?: number;
  star: Position & { name: string | null; radius: number };
  celestial_bodies: CelestialBody[];
  vx: number;
  vy: number;
  trajectory: (Position & { seconds: number })[];
  course: number;
  ordered_course: number;
  angular_velocity?: number;
  speed: number;
  /** Held longitudinal order, distinct from the applied thrust. */
  throttle: number;
  throttle_limit?: number;
  forward_thrust?: number;
  lateral_thrust?: number;
  maneuver_direction: number;
  /** Manual yaw order: -1 counter-clockwise (Q), 1 clockwise (E), 0 none. */
  yaw?: number;
  braking: BooleanLike;
  braking_distance: number | null;
  /** Powered manoeuvring thrusters are damping hull rotation. */
  stabilizing?: BooleanLike;
  /** Any compartment has equipment power. */
  ship_power: BooleanLike;
  engines: number;
  engines_running: BooleanLike;
  core_overdrive: BooleanLike;
  afterburner: BooleanLike;
  can_afterburner: BooleanLike;
  core_heat: number | null;
  fuel: FuelGauge[] | null;
  engine_fault: BooleanLike;
  can_start_engines: BooleanLike;
  helm: BooleanLike;
  control_revision: number;
  can_approach_biosignature: BooleanLike;
  selected_biosignature: number | null;
  /** Local EVA directions measured for one human contact on this helm. */
  rescue_bearing: { contact_id: number; exit?: string; route: string } | null;
  autopilot: BooleanLike;
  preparing: BooleanLike;
  planning: BooleanLike;
  relocating: BooleanLike;
  landed: BooleanLike;
  selected: string | null;
  docked: string | null;
  coupled: BooleanLike;
  docking_request: { token: number; contact: number | null } | null;
  station_docking?: {
    required: BooleanLike;
    state: 'none' | 'pending' | 'approved';
    canRequest: BooleanLike;
    canCancel: BooleanLike;
    expiresIn: number | null;
    dockName: string | null;
    automatic: BooleanLike;
  };
  can_request_ship_dock: BooleanLike;
  dockable_contacts: number[];
  boardable_contacts?: number[];
  can_board_site?: BooleanLike | null;
  boarding?: { incoming: BooleanLike; eta: number } | null;
  boarding_connected?: BooleanLike;
  boarding_release_ready?: BooleanLike;
  boarding_release_eta?: number | null;
  can_cancel_release?: BooleanLike;
  landing: BooleanLike;
  distance: number;
  eta: number | null;
  scan_ready: BooleanLike;
  /** Seconds since the last sensor pulse, or null before the first one. */
  scan_age: number | null;
  /** Sensor noise from 0 to 1, as near the star. */
  interference: number;
  sensor_range: number;
  radar?: RadarStatus;
  quiet_phase?: 'entering' | 'quiet' | 'recovering';
  own_stealth?: StealthTelemetry;
  own_signature?: {
    total: number;
    hull: number;
    thermal: number;
    electromagnetic: number;
  };
  emissions?: RadarEmission[];
  target_lock?: Contact | null;
  target_lost?: BooleanLike;
  target_last_known?: Contact | null;
  dock_range: number;
  can_dock: BooleanLike;
  routes: Site[];
  path: [number, number][];
  zones: (Position & {
    name: string;
    kind: string;
    radius: number;
    direction: number;
  })[];
  terrain: (Position & { end_x: number; end_y: number })[];
  ship_contacts: Contact[];
  kinetic_shots?: (Position & {
    id: number;
    heading?: number;
    finished: BooleanLike;
    color?: string | null;
  })[];
  shield_up?: BooleanLike;
  weapon_range?: { min: number; max: number } | null;
  drop_pods?: (Position & { id: number })[];
  impact_waves?: (
    | {
        id: number;
        kind: 'ship' | 'shield';
        contact: number | null;
        offset_x?: number;
        offset_y?: number;
      }
    | (Position & { id: number; kind: 'terrain' })
  )[];
  /** What the selected planet shows to the eye from orbit, before any survey */
  planet_look?: string | null;
  /** Site looked up on the chart while the autopilot flies to the selected one */
  inspected?: string | null;
  /** What the survey has read of the selected planet; a field is missing until enough of the planet is covered */
  planet?: {
    biome?: string;
    atmosphere?: string;
    temperature?: number;
    breathable?: BooleanLike;
    modifiers?: string[];
    caves?: string;
    ore?: string;
  };
  /** This ship's survey of the selected planet */
  survey?: {
    covered: BooleanLike;
    mapping: number;
    mapped: BooleanLike;
    failed: BooleanLike;
    pads: LandingPad[] | null;
  };
  approach: {
    elapsed: number;
    duration: number;
    departing: BooleanLike;
    site: string;
    scene: 'planet' | 'ruin' | 'cargo' | 'asteroids';
    biome: string | null;
    loading: BooleanLike;
    planet_timing?: {
      orbit_duration: number;
      descent_start: number | null;
      entry_start: number | null;
      entry_end: number | null;
      liftoff: number | null;
      ascent_cloud: number | null;
      ascent_orbit: number | null;
    };
  } | null;
  compartments: Compartment[];
  /** Hull silhouette rows, north first: space outside, `#` wall, `!` breach, otherwise the compartment code. */
  hull: string[];
};

/** Data rendered by the shared chart, without helm or docking controls. */
export type ChartData = Pick<
  NavigationData,
  | 'x'
  | 'y'
  | 'sector'
  | 'sector_name'
  | 'vessel_name'
  | 'au_scale'
  | 'course'
  | 'star'
  | 'celestial_bodies'
  | 'preparing'
  | 'relocating'
  | 'routes'
  | 'inspected'
  | 'path'
  | 'zones'
  | 'terrain'
  | 'ship_contacts'
  | 'kinetic_shots'
  | 'drop_pods'
  | 'impact_waves'
  | 'shield_up'
  | 'trajectory'
  | 'sensor_range'
  | 'radar'
  | 'emissions'
  | 'target_lock'
  | 'target_lost'
  | 'target_last_known'
  | 'dock_range'
  | 'jump_point_range'
  | 'survey'
  | 'interference'
  | 'scan_age'
> & {
  selected?: NavigationData['selected'];
  own_outline?: HullOutline | null;
  own_outline_center?: [number, number];
  own_radius?: number;
  combat_sites?: (Position & {
    id: string;
    name: string;
    radius: number;
    berths?: (Position & { width: number; height: number })[];
  })[];
};

export type FiringSector = {
  heading: number;
  arc: number;
  range: number;
  min_range: number;
};

export function compartmentDamaged(room: Compartment) {
  return !!(room.breaches || room.fire || room.low_pressure);
}

/** Seconds of unchanged motion represented by a velocity vector. */
export const VECTOR_SECONDS = 60;

/**
 * Closest point of approach from the sensor fix, dead-reckoned to now.
 * Uses only the observed contact track, so a stale fix gives a stale forecast.
 */
export function closestApproach(own: NavigationData, contact: Contact) {
  if (contact.vx === undefined || contact.vy === undefined) return null;
  const rx = contact.x + contact.vx * contact.age - own.x;
  const ry = contact.y + contact.vy * contact.age - own.y;
  const vx = contact.vx - own.vx;
  const vy = contact.vy - own.vy;
  const closing = vx * vx + vy * vy;
  // Matched velocities keep the current separation; past CPA means opening.
  const time = closing < 1e-6 ? 0 : Math.max(0, -(rx * vx + ry * vy) / closing);
  return { distance: Math.hypot(rx + vx * time, ry + vy * time), time };
}

export function distanceLabel(value: number, scale: number) {
  return `${(value * scale).toFixed(Math.abs(value) >= 10 ? 3 : 5)} а.е.`;
}

const lightSpeedKmPerSecond = 299792.458;

export function speedInLightSpeed(value: number, scale: number) {
  return (Math.abs(value) * scale * 149597870.7) / lightSpeedKmPerSecond;
}

export function speedLabel(value: number, scale: number) {
  const lightSpeed = speedInLightSpeed(value, scale);
  return lightSpeed >= 0.01
    ? `${lightSpeed.toFixed(2)} c`
    : `${Math.round(lightSpeed * lightSpeedKmPerSecond)} км/с`;
}
