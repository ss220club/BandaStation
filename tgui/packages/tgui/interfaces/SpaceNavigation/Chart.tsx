import { useEffect, useRef, useState } from 'react';
import { Button } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useApproachClock } from './Descent';
import {
  BiosignatureGlyph,
  HullGlyph,
  JumpPointGlyph,
  PlanetGlyph,
  StationGlyph,
  SunGlyph,
  ZoneArt,
} from './DisplayArt';
import {
  type ChartData,
  contactName,
  distanceLabel,
  type FiringSector,
  type LandingPad,
  type Position,
  type RadarEmission,
  VECTOR_SECONDS,
} from './types';

/** Seconds a sensor pulse takes to spread from the hull to the edge of sensor range. */
const SCAN_WAVE = 1.5;
/** Seconds a distress signal keeps pulsing on the chart after a sensor pulse finds it. */
const SOS_PULSE = 10;

/** Sensor pulse ring: spreads from the hull, slowing towards the edge of sensor range, and fades out. */
function ScanWave(props: {
  age: number;
  x: number;
  y: number;
  radius: number;
}) {
  const { age, x, y, radius } = props;
  const seconds = useApproachClock(age, SCAN_WAVE);
  if (seconds >= SCAN_WAVE) return null;
  const progress = seconds / SCAN_WAVE;
  return (
    <circle
      cx={x}
      cy={y}
      r={radius * (1 - (1 - progress) ** 2)}
      fill="none"
      stroke="#82de89"
      strokeWidth={2}
      strokeOpacity={1 - progress}
      pointerEvents="none"
    />
  );
}

function RadarPulse({
  position,
  radius,
  age,
  duration,
}: {
  position: Position;
  radius: number;
  age: RadarEmission['age'];
  duration: RadarEmission['duration'];
}) {
  const [delay] = useState(() => -(age ?? 0));
  const timing = { animationDelay: `${delay}s` };
  return (
    <g transform={`translate(${position.x} ${position.y})`}>
      <title>Примерный источник радиолокационного импульса</title>
      <circle
        className="SpaceNavigation__radar-pulse"
        r={radius}
        fill="none"
        stroke="#82de89"
        style={timing}
      />
      <circle
        className="SpaceNavigation__radar-echo"
        r={2.5}
        fill="#a9d9cb"
        style={{ ...timing, animationDuration: `${duration ?? 12}s` }}
      />
    </g>
  );
}

const aimKeys: Partial<Record<string, Position>> = {
  ArrowUp: { x: 0, y: 10 },
  ArrowRight: { x: 10, y: 0 },
  ArrowDown: { x: 0, y: -10 },
  ArrowLeft: { x: -10, y: 0 },
};

export type MuzzleFlash = {
  id: string;
  heading: number;
  color?: string | null;
  plasma?: BooleanLike;
};

type Props = {
  data: ChartData;
  station?: boolean;
  tactical?: boolean;
  hideWeaponEffects?: boolean;
  rangeGrid?: { min: number; max: number; detailed: boolean };
  zoom: number;
  firingSector?: FiringSector;
  firingSectors?: FiringSector[];
  muzzleFlashes?: MuzzleFlash[];
  aimPoint?: Position | null;
  aimValid?: boolean;
  onAim?: (position: Position) => void;
  hoveredTarget: string | null;
  focusedContact: number | null;
  onContact: (id: number) => void;
  onSite?: (id: string) => void;
  selectableSites?: string[];
  onPad?: (number: number) => void;
  onZoomStep?: (step: number) => void;
};

// Keep the incoming bearing readable when the sector projection is smaller than the hull glyph.
const OWN_IMPACT_MIN_RADIUS = 22;

export function Chart({
  aimPoint,
  aimValid,
  data,
  firingSector,
  firingSectors = firingSector ? [firingSector] : [],
  muzzleFlashes,
  focusedContact,
  onAim,
  onContact,
  onSite,
  selectableSites,
  onPad,
  onZoomStep,
  station = false,
  tactical = false,
  hideWeaponEffects = false,
  rangeGrid,
  zoom,
  hoveredTarget,
}: Props) {
  const [pan, setPan] = useState({ x: 0, y: 0 });
  const drag = useRef<Position | null>(null);
  const svg = useRef<SVGSVGElement>(null);
  const stage = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const element = stage.current;
    if (!element || !onZoomStep) return;
    const zoomWithWheel = (event: WheelEvent) => {
      if (event.ctrlKey || !event.deltaY) return;
      event.preventDefault();
      onZoomStep(-Math.sign(event.deltaY));
    };
    element.addEventListener('wheel', zoomWithWheel, { passive: false });
    return () => element.removeEventListener('wheel', zoomWithWheel);
  }, [onZoomStep]);
  const camera = useRef<SVGGElement>(null);
  const anchor = useRef({ x: data.x, y: data.y }).current;
  const scale = 0.16 * zoom;
  const width = 620;
  const height = 440;
  const centre = { x: data.x + pan.x, y: data.y + pan.y };
  const point = (x: number, y: number) => ({
    x: width / 2 + (x - anchor.x) * scale,
    y: height / 2 - (y - anchor.y) * scale,
  });
  const own = point(data.x, data.y);
  const visibleCentre = point(centre.x, centre.y);
  const aim = aimPoint && point(aimPoint.x, aimPoint.y);
  const disabled = !!(data.preparing || data.relocating);
  const centreLabel = station
    ? 'Центрировать на станции'
    : 'Центрировать на корабле';

  useEffect(() => {
    const release = () => {
      drag.current = null;
    };
    const move = (event: MouseEvent) => {
      if (!drag.current || !svg.current) return;
      const matrix = svg.current.getScreenCTM();
      if (!matrix?.a || !matrix.d) return;
      const dx = (event.clientX - drag.current.x) / matrix.a;
      const dy = (event.clientY - drag.current.y) / matrix.d;
      drag.current = { x: event.clientX, y: event.clientY };
      setPan((prior) => ({ x: prior.x - dx / scale, y: prior.y + dy / scale }));
    };
    document.addEventListener('mousemove', move);
    document.addEventListener('mouseup', release);
    document.addEventListener('visibilitychange', release);
    window.addEventListener('blur', release);
    return () => {
      document.removeEventListener('mousemove', move);
      document.removeEventListener('mouseup', release);
      document.removeEventListener('visibilitychange', release);
      window.removeEventListener('blur', release);
    };
  }, [scale]);

  const grid: number[] = [];
  for (
    let x = Math.floor((centre.x - width / 2 / scale) / 250) * 250;
    x <= centre.x + width / 2 / scale;
    x += 250
  )
    grid.push(x);
  const rows: number[] = [];
  for (
    let y = Math.floor((centre.y - height / 2 / scale) / 250) * 250;
    y <= centre.y + height / 2 / scale;
    y += 250
  )
    rows.push(y);
  const bodies = data.celestial_bodies || [];
  const landingPads =
    onPad && zoom >= PAD_ZOOM && focusedContact === null
      ? data.survey?.pads
      : undefined;
  const firstSector = firingSectors[0];
  const distinctSectors = new Map<string, FiringSector>();
  for (const sector of firingSectors) {
    const key = [sector.heading, sector.arc, sector.min_range, sector.range];
    distinctSectors.set(key.join('/'), sector);
  }

  return (
    <div className="SpaceNavigation__chart-stage" ref={stage}>
      <div className="SpaceNavigation__map-controls">
        {' '}
        <Button
          compact
          icon="crosshairs"
          tooltip={centreLabel}
          aria-label={centreLabel}
          onClick={() => setPan({ x: 0, y: 0 })}
        />
      </div>
      <svg
        ref={svg}
        width={width}
        height={height}
        viewBox={`0 0 ${width} ${height}`}
        className="SpaceNavigation__chart"
        aria-label={
          onAim
            ? 'Карта наведения. ЛКМ выбирает точку, стрелки двигают прицел, ПКМ перемещает карту.'
            : 'Карта контактов. Выбор левой кнопкой, перемещение правой.'
        }
        tabIndex={onAim ? 0 : undefined}
        onClick={
          onAim &&
          ((event) => {
            const chart = event.currentTarget;
            const matrix = chart.getScreenCTM();
            const cameraMatrix = camera.current?.getScreenCTM();
            if (!matrix || !cameraMatrix) return;
            const cursor = chart.createSVGPoint();
            cursor.x = event.clientX;
            cursor.y = event.clientY;
            const chartPoint = cursor.matrixTransform(matrix.inverse());
            if (
              !(
                chartPoint.x >= 0 &&
                chartPoint.x <= width &&
                chartPoint.y >= 0 &&
                chartPoint.y <= height
              )
            )
              return;
            const worldPoint = cursor.matrixTransform(cameraMatrix.inverse());
            onAim({
              x: anchor.x + (worldPoint.x - width / 2) / scale,
              y: anchor.y - (worldPoint.y - height / 2) / scale,
            });
          })
        }
        onKeyDown={
          onAim &&
          ((event) => {
            const step = aimKeys[event.key];
            if (!step || !firstSector || event.target !== event.currentTarget) {
              return;
            }
            event.preventDefault();
            const angle = (firstSector.heading * Math.PI) / 180;
            const distance = (firstSector.range + firstSector.min_range) / 2;
            const origin = aimPoint || {
              x: data.x + Math.sin(angle) * distance,
              y: data.y + Math.cos(angle) * distance,
            };
            onAim({ x: origin.x + step.x, y: origin.y + step.y });
          })
        }
        onContextMenu={(event) => event.preventDefault()}
        onMouseDown={(event) => {
          if (event.button !== 2) return;
          event.preventDefault();
          drag.current = { x: event.clientX, y: event.clientY };
        }}
      >
        <defs>
          <filter id="sensor-noise">
            <feTurbulence type="fractalNoise" baseFrequency="0.9" />
            <feColorMatrix values="0 0 0 0 0.85 0 0 0 0 0.9 0 0 0 0 0.75 0 0 0 1.4 -0.6" />
          </filter>
        </defs>
        <g transform={`translate(${-pan.x * scale} ${pan.y * scale})`}>
          <g
            ref={camera}
            style={{
              transform: `translate(${width / 2 - own.x}px, ${height / 2 - own.y}px)`,
            }}
          >
            <g className="nav-grid" stroke="#233936" strokeOpacity=".65">
              {grid.map((x) => (
                <line
                  key={x}
                  x1={point(x, 0).x}
                  x2={point(x, 0).x}
                  y1={visibleCentre.y - height}
                  y2={visibleCentre.y + height}
                />
              ))}
              {rows.map((y) => (
                <line
                  key={y}
                  y1={point(0, y).y}
                  y2={point(0, y).y}
                  x1={visibleCentre.x - width}
                  x2={visibleCentre.x + width}
                />
              ))}
            </g>
            <g
              fill="none"
              stroke="#64796b"
              strokeOpacity=".4"
              strokeDasharray="3 3"
            >
              {bodies.map((body) => (
                <circle
                  key={body.name}
                  cx={point(body.orbit_x, body.orbit_y).x}
                  cy={point(body.orbit_x, body.orbit_y).y}
                  r={
                    Math.hypot(body.x - body.orbit_x, body.y - body.orbit_y) *
                    scale
                  }
                />
              ))}
              {data.routes
                .filter((site) => site.kind === 'planet')
                .map((site) => (
                  <circle
                    key={site.id}
                    cx={point(0, 0).x}
                    cy={point(0, 0).y}
                    r={Math.hypot(site.x, site.y) * scale}
                  />
                ))}
              {bodies.length > 0 &&
                data.routes
                  .filter((site) => site.kind === 'station')
                  .map((site) => (
                    <circle
                      key={site.id}
                      cx={point(bodies[0].x, bodies[0].y).x}
                      cy={point(bodies[0].x, bodies[0].y).y}
                      r={
                        Math.hypot(site.x - bodies[0].x, site.y - bodies[0].y) *
                        scale
                      }
                    />
                  ))}
            </g>
            {bodies
              .filter(
                (body) =>
                  !data.routes.some(
                    (site) =>
                      site.kind === 'planet' &&
                      Math.hypot(site.x - body.x, site.y - body.y) < 1,
                  ),
              )
              .map((body) => (
                <g
                  key={body.name}
                  transform={`translate(${point(body.x, body.y).x} ${point(body.x, body.y).y})`}
                >
                  <title>{body.name}</title>
                  <PlanetGlyph
                    radius={Math.max(16, body.radius)}
                    kind={body.kind}
                  />
                </g>
              ))}
            {data.zones.map((zone, index) => (
              <g
                className="SpaceNavigation__map-feature"
                key={index}
                transform={`translate(${point(zone.x, zone.y).x} ${point(zone.x, zone.y).y})`}
              >
                <circle
                  r={zone.radius * scale}
                  fill="transparent"
                  stroke="none"
                />
                <title>
                  {zone.kind === 'meteors' ? 'Метеоритный поток' : zone.name}
                </title>
                <ZoneArt
                  kind={zone.kind}
                  radius={zone.radius * scale}
                  direction={zone.direction}
                />
                <text
                  className="nav-feature-label nav-chart-label nav-chart-label--muted"
                  x={zone.radius * scale * 0.8 + 7}
                  y="0"
                  pointerEvents="none"
                >
                  {zone.kind === 'meteors' ? 'Метеоритный поток' : zone.name}
                </text>
              </g>
            ))}
            {!tactical && data.star && (
              <g
                transform={`translate(${point(data.star.x, data.star.y).x} ${point(data.star.x, data.star.y).y})`}
                className="SpaceNavigation__map-feature"
              >
                {data.star.name && <title>{data.star.name}</title>}
                <circle
                  r={data.star.radius * 1.8}
                  fill="transparent"
                  stroke="none"
                />
                <SunGlyph radius={data.star.radius} />
                <text
                  className="nav-feature-label nav-chart-label"
                  x={-data.star.radius - 8}
                  y={-data.star.radius - 5}
                  textAnchor="end"
                >
                  {data.star.name}
                </text>
              </g>
            )}
            <g stroke="#bdad80" strokeWidth={0.65}>
              {data.terrain.map((rock, index) => (
                <line
                  key={index}
                  x1={point(rock.x, rock.y).x}
                  y1={point(rock.x, rock.y).y}
                  x2={point(rock.end_x, rock.end_y).x}
                  y2={point(rock.end_x, rock.end_y).y}
                />
              ))}
            </g>
            {data.path?.length > 0 && (
              <polyline
                fill="none"
                stroke="#a48e65"
                points={[own, ...data.path.map(([x, y]) => point(x, y))]
                  .map((p) => `${p.x},${p.y}`)
                  .join(' ')}
              />
            )}
            {Array.from(distinctSectors, ([key, sector]) => {
              const outer = sector.range * scale;
              const inner = sector.min_range * scale;
              const arc = Math.min(sector.arc, 179.99);
              const polar = (radius: number, degrees: number) => {
                const radians = (degrees * Math.PI) / 180;
                return [
                  radius * Math.sin(radians),
                  -radius * Math.cos(radians),
                ].join(' ');
              };
              const ring = (radius: number) =>
                sector.arc >= 180
                  ? `M0 ${-radius} a${radius} ${radius} 0 0 1 0 ${radius * 2} a${radius} ${radius} 0 0 1 0 ${-radius * 2}`
                  : `M${polar(radius, -arc)} A${radius} ${radius} 0 ${arc > 90 ? 1 : 0} 1 ${polar(radius, arc)}`;
              return (
                <g
                  key={key}
                  role="img"
                  aria-label={`Сектор огня · до ${distanceLabel(sector.range, data.au_scale)}`}
                  fill="none"
                  stroke="#d3ad71"
                  strokeWidth={0.7}
                  style={{
                    transform: `translate(${own.x}px, ${own.y}px) rotate(${sector.heading}deg)`,
                  }}
                  pointerEvents="none"
                >
                  <path
                    d={ring(outer) + (inner > 0 ? ring(inner) : '')}
                    opacity={0.76}
                  />
                  <path
                    d={[0.25, 0.5, 0.75]
                      .map((fraction) =>
                        ring(inner + (outer - inner) * fraction),
                      )
                      .join(' ')}
                    opacity={0.34}
                  />
                  <path
                    d={Array.from({ length: 9 }, (_, i) => {
                      const bearing = -arc + (i * arc) / 4;
                      return `M${polar(inner, bearing)} L${polar(outer, bearing)}`;
                    }).join(' ')}
                    opacity={0.34}
                  />
                </g>
              );
            })}
            {rangeGrid && (
              <g
                style={{ transform: `translate(${own.x}px, ${own.y}px)` }}
                fill="none"
                stroke="#d3ad71"
                strokeWidth={0.7}
                pointerEvents="none"
              >
                {[
                  rangeGrid.min,
                  ...(rangeGrid.detailed
                    ? [0.25, 0.5, 0.75].map(
                        (n) =>
                          rangeGrid.min + n * (rangeGrid.max - rangeGrid.min),
                      )
                    : []),
                  rangeGrid.max,
                ]
                  .filter((radius) => radius > 0)
                  .map((radius) => (
                    <circle
                      key={radius}
                      r={radius * scale}
                      opacity={radius === rangeGrid.max ? 0.76 : 0.38}
                    />
                  ))}
              </g>
            )}
            {tactical &&
              data.combat_sites?.map((site) => {
                const p = point(site.x, site.y);
                const radius = site.radius * scale;
                return (
                  <g
                    key={site.id}
                    role="img"
                    aria-label={site.name}
                    transform={`translate(${p.x} ${p.y})`}
                    color="var(--nav-phosphor)"
                    pointerEvents="none"
                  >
                    <circle
                      r={radius}
                      fill="none"
                      stroke="currentColor"
                      strokeOpacity={0.65}
                      strokeDasharray="3 3"
                    />
                    {site.berths?.map((berth, index) => (
                      <rect
                        key={index}
                        x={(berth.x - berth.width / 2) * scale}
                        y={(-berth.y - berth.height / 2) * scale}
                        width={berth.width * scale}
                        height={berth.height * scale}
                        fill="none"
                        stroke="var(--nav-amber)"
                        strokeWidth={0.8}
                        pointerEvents="all"
                      >
                        <title>Стыковочный причал</title>
                      </rect>
                    ))}
                    <g transform="scale(.5)">
                      <StationGlyph />
                    </g>
                    <text className="nav-chart-label" x={radius + 4} y={3}>
                      {site.name}
                    </text>
                  </g>
                );
              })}
            {data.routes.map((site, siteIndex) => {
              const p = point(site.x, site.y);
              const selectSite =
                !selectableSites || selectableSites.includes(site.id)
                  ? onSite
                  : undefined;
              const selected =
                focusedContact === null &&
                site.id === (data.inspected || data.selected);
              const labelStart =
                site.kind !== 'planet'
                  ? 13
                  : landingPads && site.id === data.selected
                    ? PAD_PLANET_RADIUS + 6
                    : 27;
              return (
                <g
                  key={site.id}
                  transform={`translate(${p.x} ${p.y})`}
                  data-destination={site.id === data.selected}
                  className={`SpaceNavigation__marker ${selected ? 'is-selected' : ''} ${hoveredTarget === `site:${site.id}` ? 'is-hovered' : ''}`}
                  role={selectSite ? 'button' : undefined}
                  tabIndex={selectSite ? 0 : undefined}
                  aria-label={site.name}
                  aria-disabled={
                    selectSite ? disabled || !!site.failed : undefined
                  }
                  onClick={
                    selectSite &&
                    (() => !disabled && !site.failed && selectSite(site.id))
                  }
                  onKeyDown={
                    selectSite &&
                    ((event) => {
                      if (event.key === 'Enter' && !disabled && !site.failed)
                        selectSite(site.id);
                    })
                  }
                  stroke={
                    selected ? '#edc587' : site.sos ? '#e0533f' : '#7b9c86'
                  }
                >
                  <title>{site.name}</title>
                  <circle
                    className="nav-marker-focus"
                    r={site.kind === 'planet' ? 33 : 15}
                    pointerEvents="none"
                  />
                  <circle
                    r={site.kind === 'planet' ? 31 : 18}
                    fill="transparent"
                    stroke="none"
                  />
                  <g
                    style={{
                      color: selected ? '#e7c689' : '#9cc8b7',
                    }}
                  >
                    {site.kind === 'planet' ? (
                      <PlanetGlyph
                        radius={selected ? 25 : 17}
                        kind={
                          bodies.find(
                            (body) =>
                              Math.hypot(body.x - site.x, body.y - site.y) < 1,
                          )?.kind || 'barren'
                        }
                      />
                    ) : site.kind === 'station' ? (
                      <StationGlyph />
                    ) : site.kind === 'jump' ? (
                      <>
                        <circle
                          className="SpaceNavigation__jump-range"
                          r={(data.jump_point_range || 0) * scale}
                        />
                        <JumpPointGlyph />
                      </>
                    ) : (
                      <g>
                        <path d="M0-8L8 0L0 8L-8 0Z" fill="#10221d" />
                        <path d="M-3 0H3M0-3V3" strokeWidth="1" />
                      </g>
                    )}
                  </g>
                  <g
                    className="nav-object-label"
                    pointerEvents="none"
                    fill="none"
                    strokeWidth=".6"
                    strokeOpacity=".55"
                  >
                    <path
                      d={`M${labelStart} -4l11-${siteIndex % 2 ? 13 : 25}h50`}
                    />
                  </g>
                  <text
                    className={`nav-object-label nav-chart-label ${selected ? 'nav-chart-label--selected' : ''}`}
                    x={labelStart + 12}
                    y={siteIndex % 2 ? -20 : -32}
                    pointerEvents="none"
                  >
                    {site.kind === 'signal' && !site.sos
                      ? site.type
                      : site.name}
                  </text>
                  {!!site.sos &&
                    data.scan_age !== null &&
                    data.scan_age < SOS_PULSE && (
                      <circle
                        r={9}
                        fill="none"
                        stroke="#e0533f"
                        className="SpaceNavigation__sos"
                      />
                    )}
                </g>
              );
            })}
            {onPad &&
              landingPads &&
              data.routes
                .filter(
                  (site) => site.kind === 'planet' && site.id === data.selected,
                )
                .map((site) => (
                  <LandingPads
                    key={site.id}
                    at={point(site.x, site.y)}
                    pads={landingPads}
                    kind={
                      bodies.find(
                        (body) =>
                          Math.hypot(body.x - site.x, body.y - site.y) < 1,
                      )?.kind || 'barren'
                    }
                    disabled={disabled}
                    onPad={onPad}
                  />
                ))}
            {!tactical && !!data.radar?.online && (
              <circle
                cx={own.x}
                cy={own.y}
                r={data.sensor_range * scale}
                fill="none"
                stroke="#619c81"
                strokeOpacity={0.6}
                pointerEvents="none"
              >
                <title>Радиус пассивного радара</title>
              </circle>
            )}
            {!tactical && !!data.radar?.online && (
              <circle
                cx={own.x}
                cy={own.y}
                r={data.radar.active_range * scale}
                fill="none"
                stroke="#62826f"
                strokeDasharray="2 8"
                pointerEvents="none"
              >
                <title>Радиус активного радара</title>
              </circle>
            )}
            {data.emissions?.map((emission) => {
              const position = point(emission.x, emission.y);
              return (
                <RadarPulse
                  key={[emission.x, emission.y, emission.pulse].join(':')}
                  position={position}
                  radius={emission.radius * scale}
                  age={emission.age}
                  duration={emission.duration}
                />
              );
            })}
            {data.ship_contacts.map((contact) => {
              const p = point(contact.x, contact.y);
              const locked = !tactical && data.target_lock?.id === contact.id;
              const course =
                (Math.atan2(contact.vx ?? 0, contact.vy ?? 0) * 180) / Math.PI;
              const lost =
                contact.trackable === 0 || contact.trackable === false;
              const radius =
                tactical && contact.radius ? contact.radius * scale : null;
              const chartedHull = tactical && !!contact.outline?.length;
              return (
                <g
                  key={contact.id}
                  className={`SpaceNavigation__marker ${locked ? 'is-locked' : ''} ${contact.id === focusedContact ? 'is-selected' : ''} ${hoveredTarget === `contact:${contact.id}` ? 'is-hovered' : ''}`}
                  style={{ transform: `translate(${p.x}px, ${p.y}px)` }}
                  role="button"
                  tabIndex={0}
                  aria-label={`${contact.fauna ? 'Биосигнатура' : 'Контакт'} ${contact.id} · ${contactName(contact)}`}
                  aria-pressed={contact.id === focusedContact}
                  opacity={lost ? 0.45 : 1}
                  onClick={() => onContact(contact.id)}
                  onKeyDown={(event) => {
                    if (event.key === 'Enter' || event.key === ' ') {
                      event.preventDefault();
                      onContact(contact.id);
                      onAim?.({ x: contact.x, y: contact.y });
                    }
                  }}
                >
                  <title>{`К${contact.id} · ${contactName(contact)} · ${contact.stale ? 'Последняя отметка' : `${Math.floor(contact.age)} с`}`}</title>
                  <circle
                    r={radius ?? 13}
                    fill="transparent"
                    stroke={radius ? 'var(--nav-phosphor)' : 'none'}
                    strokeOpacity={0.65}
                    strokeDasharray="3 3"
                  />
                  <circle
                    className="nav-marker-focus"
                    r="10"
                    pointerEvents="none"
                  />
                  <g
                    color={
                      locked
                        ? '#ed8585'
                        : contact.id === focusedContact
                          ? '#edc587'
                          : contact.age >= 20
                            ? '#6e7664'
                            : contact.fauna || contact.identity
                              ? '#9cdcb1'
                              : '#d2a46a'
                    }
                  >
                    {contact.fauna ? (
                      <BiosignatureGlyph dead={!!contact.fauna.dead} />
                    ) : contact.unknown_object ? (
                      <circle r={3} fill="currentColor" />
                    ) : tactical || locked || contact.outline?.length ? (
                      <g
                        transform={`rotate(${contact.heading ?? course}) scale(${chartedHull ? 1 : 0.8})`}
                      >
                        <HullGlyph
                          outline={contact.outline}
                          cellScale={chartedHull ? scale : undefined}
                          center={
                            chartedHull ? contact.outline_center : undefined
                          }
                        />
                      </g>
                    ) : (
                      <circle r={5} fill="none" stroke="currentColor" />
                    )}
                  </g>
                  <text
                    className="nav-object-label nav-chart-label nav-chart-label--contact"
                    x={tactical && contact.id === focusedContact ? 25 : 14}
                    y={4}
                    pointerEvents="none"
                  >
                    К{contact.id} / {contactName(contact, '?')}
                    {locked && ' · ЗАХВАТ'}
                  </text>
                  {(locked || contact.id === focusedContact) &&
                    contact.vx !== undefined &&
                    contact.vy !== undefined && (
                      <Velocity
                        origin={{ x: 0, y: 0 }}
                        vx={contact.vx}
                        vy={contact.vy}
                        scale={scale}
                      />
                    )}
                </g>
              );
            })}
            {data.scan_age !== null && data.scan_age < SCAN_WAVE && (
              <ScanWave
                age={data.scan_age}
                x={own.x}
                y={own.y}
                radius={(data.radar?.active_range ?? data.sensor_range) * scale}
              />
            )}
            {data.trajectory.map(({ x, y, seconds }, index) => {
              const previous = index ? data.trajectory[index - 1] : data;
              const dx = x - previous.x,
                dy = y - previous.y;
              if (!dx && !dy) return null;
              const angle = Math.atan2(dx, dy);
              const cos = Math.cos(angle);
              const sin = Math.sin(angle);
              const position = point(x, y);
              return (
                <path
                  key={seconds}
                  className="nav-prediction SpaceNavigation__trajectory-point"
                  d="M0-5L3.5 3L0 1L-3.5 3Z"
                  style={{
                    // A matrix keeps the rotation continuous across the atan2 seam.
                    transform: `translate(${position.x}px, ${position.y}px) matrix(${cos}, ${sin}, ${-sin}, ${cos}, 0, 0) scale(${1 - index * 0.12})`,
                  }}
                  fill="#91d7d0"
                  fillOpacity={1 - index * 0.2}
                  stroke="#080e0d"
                  strokeWidth=".65"
                  pointerEvents="none"
                >
                  <title>{`+${seconds} с`}</title>
                </path>
              );
            })}
            <g
              style={{
                color: '#c4e9d7',
                transform: `translate(${own.x}px, ${own.y}px)`,
              }}
              pointerEvents="none"
            >
              {!tactical && (
                <circle
                  r={(station ? data.sensor_range : data.dock_range) * scale}
                  fill="none"
                  stroke="#a6d4c3"
                  strokeWidth=".5"
                  strokeOpacity=".35"
                  strokeDasharray="2 5"
                >
                  <title>
                    {station
                      ? 'Дальность импульса'
                      : 'Дальность стыковки и посадки'}
                  </title>
                </circle>
              )}
              {!hideWeaponEffects && !!data.shield_up && (
                <circle
                  r={tactical && data.own_radius ? data.own_radius * scale : 18}
                  fill="none"
                  stroke="#8bcfdc"
                  strokeWidth={1}
                  opacity={0.8}
                >
                  <title>Щит поднят</title>
                </circle>
              )}
              {!station && (
                <g
                  className="nav-own-ship"
                  transform={`rotate(${data.course})`}
                >
                  <HullGlyph
                    outline={data.own_outline}
                    cellScale={tactical ? scale : undefined}
                    center={tactical ? data.own_outline_center : undefined}
                  />
                </g>
              )}
              {muzzleFlashes?.map((flash) => (
                <g key={flash.id} transform={`rotate(${flash.heading})`}>
                  <title>Выстрел орудия</title>
                  {flash.plasma ? (
                    <g transform="translate(0 -15)">
                      <path
                        className="ShipWeapons__muzzle-flash"
                        d="M0 1 Q-3.5 -1 -2 -6 L0 -17 L2 -6 Q3.5 -1 0 1Z"
                        fill="#fff5ff"
                        stroke="#c18be1"
                        strokeWidth={1.5}
                      />
                      <path
                        className="ShipWeapons__plasma-fronts"
                        d="M3.5 -8.3 A6 2 -12 1 0 5.8 -7.4 M4.6 -16.3 A8.5 2.5 -12 1 0 8.2 -15"
                        fill="none"
                        stroke="#ca94ff"
                        strokeWidth={1.2}
                        strokeLinecap="round"
                        vectorEffect="non-scaling-stroke"
                      />
                    </g>
                  ) : (
                    <path
                      className="ShipWeapons__muzzle-flash"
                      d="M0 -15 L-5 -22 L-2 -21 L0 -34 L2 -21 L5 -23 Z"
                      fill={flash.color ?? '#fff3ae'}
                      stroke={flash.color ?? '#ff9344'}
                      strokeWidth={1.5}
                    />
                  )}
                </g>
              ))}
            </g>
            {aim && (
              <g
                aria-label="Точка прицеливания"
                pointerEvents="none"
                fill="none"
                stroke={aimValid ? '#d5edb1' : '#eb9b79'}
              >
                <g
                  style={{ transform: `translate(${aim.x}px, ${aim.y}px)` }}
                  strokeWidth={0.85}
                >
                  <path
                    d="M-13-7v-6h6m14 0h6v6m0 14v6h-6m-14 0h-6V7M0-18v6m0 24v6M-18 0h6m24 0h6"
                    strokeDasharray={aimValid ? undefined : '2 2'}
                  />
                  <path d="M-2 0H2M0-2V2" />
                </g>
              </g>
            )}
            {!hideWeaponEffects &&
              data.impact_waves?.map((impact) => {
                const ownImpact =
                  impact.kind !== 'terrain' && impact.contact === null;
                const location =
                  impact.kind === 'terrain'
                    ? impact
                    : impact.contact === null
                      ? data
                      : data.ship_contacts.find(
                          (contact) => contact.id === impact.contact,
                        );
                if (!location) return null;
                const center = point(location.x, location.y);
                const offsetX =
                  impact.kind === 'terrain' ? 0 : (impact.offset_x ?? 0);
                const offsetY =
                  impact.kind === 'terrain' ? 0 : (impact.offset_y ?? 0);
                const distance = Math.hypot(offsetX, offsetY);
                const impactScale =
                  !tactical && ownImpact && distance
                    ? Math.max(scale, OWN_IMPACT_MIN_RADIUS / distance)
                    : scale;
                return (
                  <g
                    key={impact.id}
                    transform={`translate(${center.x + offsetX * impactScale} ${center.y - offsetY * impactScale})`}
                    pointerEvents="none"
                    aria-hidden="true"
                  >
                    <g
                      className="SpaceNavigation__impact-wave"
                      stroke={impact.kind === 'shield' ? '#87deef' : '#ffab82'}
                      fill="none"
                      strokeWidth={ownImpact ? 2 : 1}
                    >
                      {impact.kind === 'shield' ? (
                        <>
                          <circle r={20} />
                          <circle r={14} strokeDasharray="3 3" />
                        </>
                      ) : impact.kind === 'ship' ? (
                        <>
                          <circle r={15} />
                          <circle r={9} opacity={0.55} />
                        </>
                      ) : (
                        <circle r={11} />
                      )}
                    </g>
                  </g>
                );
              })}
            {data.drop_pods?.map((pod) => {
              const p = point(pod.x, pod.y);
              return (
                <g
                  key={pod.id}
                  transform={`translate(${p.x} ${p.y})`}
                  pointerEvents="none"
                >
                  <title>Дроп-под</title>
                  <path
                    d="M0 -5 L4 0 L0 5 L-4 0 Z"
                    fill="#a1e6ee"
                    stroke="#246171"
                  />
                  <path d="M-7 0 H-4 M4 0 H7" stroke="#a1e6ee" />
                </g>
              );
            })}
            {!hideWeaponEffects &&
              data.kinetic_shots?.map((shot) => {
                const p = point(shot.x, shot.y);
                return (
                  <g
                    key={shot.id}
                    style={{ transform: `translate(${p.x}px, ${p.y}px)` }}
                    opacity={shot.finished ? 0.45 : 1}
                    pointerEvents="none"
                  >
                    <title>Трасса выстрела</title>
                    {!shot.finished && (
                      <g
                        transform={`rotate(${shot.heading ?? 0})`}
                        fill="none"
                        strokeLinecap="round"
                      >
                        <path
                          d="M0 1v17"
                          stroke={shot.color ?? '#ff9f59'}
                          strokeWidth={2.5}
                          opacity={0.45}
                        />
                        <path
                          d="M0-3v12"
                          stroke={shot.color ?? '#fff1ba'}
                          strokeWidth={1}
                        />
                      </g>
                    )}
                  </g>
                );
              })}
          </g>
        </g>
        <g fill="#718870" stroke="#718870">
          <path d={`M12 ${height - 30}h100`} />
          <text x={12} y={height - 12} stroke="none">
            {distanceLabel(100 / scale, data.au_scale)}
          </text>
        </g>
        <text className="nav-system-title" x="14" y="27" pointerEvents="none">
          {data.sector_name}
        </text>
        {data.interference > 0 && (
          <rect
            width={width}
            height={height}
            filter="url(#sensor-noise)"
            opacity={0.6 * data.interference}
            pointerEvents="none"
          />
        )}
      </svg>
    </div>
  );
}

function Velocity({
  origin,
  vx,
  vy,
  scale,
}: {
  origin: Position;
  vx: number;
  vy: number;
  scale: number;
}) {
  if (Math.hypot(vx, vy) < 0.01) return null;
  const heading = (Math.atan2(vx, vy) * 180) / Math.PI;
  const gap = Math.min(
    26,
    Math.max(12, (Math.hypot(vx, vy) * VECTOR_SECONDS * scale) / 3),
  );
  return (
    <g
      pointerEvents="none"
      transform={`translate(${origin.x} ${origin.y}) rotate(${heading})`}
    >
      {[1, 2, 3].map((step) => (
        <path
          key={step}
          className="nav-prediction"
          d="M0-5L3.5 3L0 1L-3.5 3Z"
          transform={`translate(0 ${-12 - gap * step}) scale(${1.12 - step * 0.12})`}
          fill="#91d7d0"
          fillOpacity={1.2 - step * 0.2}
          stroke="#080e0d"
          strokeWidth={0.65}
        />
      ))}
    </g>
  );
}

/** Chart zoom at which a surveyed planet shows its landing pads */
const PAD_ZOOM = 4;
/** Radius of the planet drawn with its pads */
const PAD_PLANET_RADIUS = 80;

/**
 * A surveyed planet drawn large with its landing pads, each where it lies on the survey schematic: the generated
 * square of the surface is inscribed in the disc.
 */
function LandingPads({
  at,
  pads,
  kind,
  disabled,
  onPad,
}: {
  at: Position;
  pads: LandingPad[];
  kind: string;
  disabled: boolean;
  onPad: (number: number) => void;
}) {
  const half = PAD_PLANET_RADIUS / Math.SQRT2;
  return (
    <g transform={`translate(${at.x} ${at.y})`}>
      <g style={{ color: '#e7c689' }}>
        <circle r={PAD_PLANET_RADIUS + 4} fill="#090f10" />
        <PlanetGlyph radius={PAD_PLANET_RADIUS} kind={kind} />
      </g>
      {pads.map((pad) => {
        const x = (pad.x - 0.5) * 2 * half;
        const y = (0.5 - pad.y) * 2 * half;
        const usable = !disabled && !!pad.free;
        return (
          <g
            key={pad.number}
            transform={`translate(${x} ${y})`}
            className={`SpaceNavigation__pad ${pad.chosen ? 'is-chosen' : ''} ${usable ? '' : 'is-taken'}`}
            role="button"
            tabIndex={usable ? 0 : -1}
            aria-label={`Площадка ${pad.number}: ${pad.label}`}
            aria-disabled={!usable}
            onClick={() => usable && onPad(pad.number)}
            onKeyDown={(event) =>
              event.key === 'Enter' && usable && onPad(pad.number)
            }
          >
            <title>{`Площадка ${pad.number}: ${pad.label}${pad.free ? '' : ' · занята'}`}</title>
            <circle r={9} fill="transparent" stroke="none" />
            <rect x={-5} y={-5} width={10} height={10} />
            <text x={9} y={4}>
              {pad.number}
            </text>
          </g>
        );
      })}
    </g>
  );
}
