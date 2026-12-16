import { useCallback, useState } from 'react';
import { Button, Icon } from 'tgui-core/components';

import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { Annunciator } from './Annunciator';
import { BluespaceJump, formatSeconds } from './BluespaceJump';
import { Chart } from './Chart';
import { Compartments } from './Compartments';
import { Descent } from './Descent';
import { navigationZoomLevels, ZoomKnob } from './DisplayArt';
import { Docking } from './Docking';
import { AxisBar, FuelGauges, ThrustMeter } from './Fuel';
import { Scanner } from './Scanner';
import {
  contactName,
  cruisePhaseLabels,
  distanceLabel,
  type NavigationData,
  radarStatusLabel,
  type Site,
  speedInLightSpeed,
  speedLabel,
  stealthStatusLabel,
} from './types';
import { useHelm } from './useHelm';

const buttonRole = { role: 'button' };
const siteIcons: Record<string, string> = {
  planet: 'globe',
  station: 'satellite',
  jump: 'circle-notch',
  signal: 'tower-broadcast',
};

function siteName(site: Site) {
  return site.kind === 'signal' && !site.sos ? site.type : site.name;
}

function heading(degrees: number) {
  return `${String(Math.round(degrees) % 360).padStart(3, '0')}°`;
}

function FlightInstruments({ data }: { data: NavigationData }) {
  return (
    <div className="SpaceNavigation__instruments">
      <svg viewBox="-25 -25 50 50" width="48" height="48" aria-hidden="true">
        <g fill="none" stroke="currentColor">
          <circle r="21" opacity=".4" />
          <circle
            r="19"
            strokeWidth="3"
            pathLength="48"
            strokeDasharray="1 1"
          />
          <path d="M0-24v9 M0 24v-9 M-24 0h9 M24 0h-9" strokeWidth="2" />
        </g>
        {!data.jumping && (
          <g transform={`rotate(${data.course})`}>
            <path d="M0-15 6 9 0 5-6 9Z" fill="var(--nav-amber)" />
            <path d="M0-15 6 9 0 5Z" fill="#d69140" />
          </g>
        )}
      </svg>
      <div>
        Курс
        <strong>{data.jumping ? '—' : heading(data.course)}</strong>
      </div>
      <div>
        Скорость
        <strong>
          {data.jumping ? '—' : speedLabel(data.speed, data.au_scale)}
        </strong>
      </div>
    </div>
  );
}

function DriveSwitch(props: {
  label: string;
  pressed: boolean;
  disabled: boolean;
  tooltip: string;
  onClick: () => void;
}) {
  const { label, pressed, disabled, tooltip, onClick } = props;
  return (
    <div className="SpaceNavigation__mode-control">
      <Button
        className="SpaceNavigation__mode-switch"
        aria-label={label}
        aria-pressed={pressed}
        disabled={disabled}
        tooltip={tooltip}
        onClick={onClick}
      >
        <span className="SpaceNavigation__rocker" aria-hidden="true" />
      </Button>
      <span className="SpaceNavigation__rocker-lamp" aria-hidden="true" />
      <span aria-hidden="true">{label}</span>
    </div>
  );
}

export const SpaceNavigation = () => {
  const { data } = useBackend<NavigationData>();
  return (
    <Window width={1320} height={820}>
      <Window.Content>
        {data.sector ? (
          <Navigation key={data.sector} data={data} />
        ) : (
          'Нет связи с навигационным комплексом'
        )}
      </Window.Content>
    </Window>
  );
};

function Navigation({ data }: { data: NavigationData }) {
  const { act } = useBackend();
  const helm = useHelm(data);
  const [rangeGrid, setRangeGrid] = useState(0);
  const rangeLabel = [
    'Боевая сетка: выключена',
    'Боевая сетка: границы',
    'Боевая сетка: деления',
  ][rangeGrid];
  const [chartZoom, setChartZoom] = useState(1);
  const zoomByStep = useCallback((step: number) => {
    setChartZoom((zoom) => {
      const levels: readonly number[] = navigationZoomLevels;
      const index = Math.max(
        0,
        Math.min(levels.length - 1, levels.indexOf(zoom) + step),
      );
      return levels[index];
    });
  }, []);
  const [hoveredTarget, setHoveredTarget] = useState<string | null>(null);
  const [focusedContact, setFocusedContact] = useState<number | null>(null);
  const [panel, setPanel] = useState<'objects' | 'contacts' | 'scanner'>(
    'objects',
  );
  const [overviewPage, setOverviewPage] = useState(0);
  const overviewPageSize = 8;
  const overviewCount =
    panel === 'objects' ? data.routes.length : data.ship_contacts.length;
  const overviewPages = Math.ceil(overviewCount / overviewPageSize);
  const currentPage = Math.max(0, Math.min(overviewPage, overviewPages - 1));
  const overviewStart = currentPage * overviewPageSize;
  const cruise = data.cruise;
  const cruisePhase = cruise?.phase ?? 0;
  const cruiseCanStop = cruisePhase === 1 || cruisePhase === 2;
  const cruiseWarning = cruise?.impact
    ? cruise.impact === 'meteors'
      ? 'ВНИМАНИЕ: МЕТЕОРИТНЫЙ ПОТОК'
      : 'ВНИМАНИЕ: СТОЛКНОВЕНИЕ С АСТЕРОИДОМ'
    : cruise?.no_brake
      ? 'ПОТЕРЯ ТЯГИ — ТОРМОЖЕНИЕ НЕВОЗМОЖНО'
      : cruisePhase === 3
        ? 'ВНИМАНИЕ: АВТОМАТИЧЕСКОЕ ТОРМОЖЕНИЕ'
        : cruisePhase === 4
          ? 'ПЕРЕЗАГРУЗКА КОРАБЕЛЬНЫХ СИСТЕМ'
          : cruise?.critical_heat
            ? 'ПЕРЕГРЕВ ЯДРА'
            : undefined;
  const moored = !!(data.docked || data.coupled);
  const contact = data.ship_contacts.find(
    (record) => record.id === focusedContact,
  );
  const shipContact = contact?.fauna ? undefined : contact;
  const boarding = data.boarding;
  const siteBoarding =
    focusedContact === null && data.can_board_site != null && !moored;
  const releaseEta = data.boarding_release_eta;
  const releasing = releaseEta != null;
  const boardingStatus = releasing
    ? `Размыкание захватов · ${Math.ceil(releaseEta)} с`
    : boarding
      ? `${boarding.incoming ? 'Входящий абордаж' : 'Подготовка абордажа'} · ${Math.ceil(boarding.eta)} с`
      : '';
  const boardingLabel = data.boarding_connected
    ? releasing
      ? 'Отменить расстыковку'
      : 'Разомкнуть захват'
    : boarding
      ? 'Отменить абордаж'
      : 'Принудительная стыковка';
  const stationDocking =
    focusedContact === null && data.station_docking?.required
      ? data.station_docking
      : null;
  let dockAction = 'dock';
  let dockValue: string | number | null = data.selected;
  let dockDisabled = !data.can_dock;
  let dockTooltip = data.landing ? 'Посадка' : 'Стыковка';
  let clearanceStatus = '';
  if (contact?.fauna) {
    const rescueTarget =
      contact.fauna.kind === 'human' &&
      data.selected_biosignature === contact.id;
    dockDisabled ||= !rescueTarget;
    dockTooltip = rescueTarget
      ? 'Стыковка с зоной спасения'
      : 'Стыковка недоступна';
  } else if (focusedContact !== null) {
    dockAction = 'ship_dock';
    dockValue = focusedContact;
    dockDisabled = !contact || !data.dockable_contacts.includes(contact.id);
    dockTooltip = `Запрос стыковки К${focusedContact}`;
  } else if (stationDocking?.state === 'approved') {
    const { dockName } = stationDocking;
    dockTooltip = dockName
      ? `Начать стыковку с «${dockName}»`
      : 'Начать стыковку';
    clearanceStatus = dockName
      ? `Назначен причал «${dockName}»`
      : 'Стыковка разрешена';
  } else if (stationDocking) {
    const pending = stationDocking.state === 'pending';
    dockAction = 'request_station_dock';
    dockDisabled = pending || !stationDocking.canRequest;
    dockTooltip = pending
      ? stationDocking.automatic
        ? 'Автоматика подбирает причал'
        : 'Ожидается назначение причала'
      : 'Запросить стыковку с выбранным объектом';
    if (pending) {
      clearanceStatus = dockTooltip;
    }
  }
  // A planet is landed on only once surveyed, and on the pad chosen on the chart.
  if (focusedContact === null && data.landing && data.survey) {
    if (data.survey.failed) {
      dockTooltip = 'Поверхность не поддаётся съёмке';
    } else if (!data.survey.mapped) {
      dockTooltip = data.survey.covered
        ? 'Идёт картографирование местности'
        : 'Требуется сканирование местности';
    } else if (!data.survey.pads?.some((pad) => pad.chosen)) {
      dockTooltip = 'Выберите площадку на карте (масштаб 4×)';
    }
  }
  if (clearanceStatus && typeof stationDocking?.expiresIn === 'number') {
    clearanceStatus += ` (${Math.ceil(stationDocking.expiresIn)} с)`;
  }
  const distance = (value: number) => distanceLabel(value, data.au_scale);
  const destination = data.routes.find((site) => site.id === data.selected);
  const destinationName = destination
    ? siteName(destination)
    : data.selected
      ? 'Нет данных'
      : 'Не выбрана';
  const speed = speedInLightSpeed(data.speed, data.au_scale);
  const speedScale = Math.max(10, Math.ceil(speed / 5) * 5);
  const courseRad = (data.course * Math.PI) / 180;
  const forwardVelocity =
    data.vx * Math.sin(courseRad) + data.vy * Math.cos(courseRad);
  const rightVelocity =
    data.vx * Math.cos(courseRad) - data.vy * Math.sin(courseRad);
  const inspectContact = (id: number, showScanner = true) => {
    act('interface_click');
    setFocusedContact(id);
    if (showScanner) setPanel('scanner');
  };
  const selectSite = (id: string) => {
    setFocusedContact(null);
    act('select', { value: id });
  };

  return (
    <main className="SpaceNavigation SpaceNavigation--bridge SpaceNavigation--helm">
      <header>
        <div className="SpaceNavigation__nameplate">
          <strong title={data.vessel_name}>
            {data.vessel_name || 'НАВИГАЦИЯ'}
          </strong>
          <span>NAV–01 / НАВИГАЦИЯ</span>
        </div>
        <FlightInstruments data={data} />
        <Annunciator data={data} />
        <ZoomKnob
          zoom={chartZoom}
          onChange={setChartZoom}
          disabled={!!data.approach}
        />
        <div className="SpaceNavigation__utility-group">
          <Button
            className="SpaceNavigation__utility-key"
            aria-label={rangeLabel}
            tooltip={data.weapon_range ? rangeLabel : 'Корабельных орудий нет'}
            selected={!!rangeGrid && !!data.weapon_range}
            aria-pressed={!!rangeGrid && !!data.weapon_range}
            disabled={!data.weapon_range || !!data.approach}
            onClick={() => setRangeGrid((mode) => (mode + 1) % 3)}
          >
            <Icon name="border-all" />
          </Button>
        </div>
      </header>
      <div className="SpaceNavigation__body">
        <div className="SpaceNavigation__left-bank">
          <div
            className="SpaceNavigation__tabs"
            role="tablist"
            aria-label="Данные навигации"
          >
            {(
              [
                ['objects', 'ОБЪЕКТЫ'],
                ['contacts', 'КОНТАКТЫ'],
                ['scanner', 'СКАНЕР'],
              ] as const
            ).map(([id, label]) => (
              <button
                type="button"
                key={id}
                className={`Button ${panel === id ? 'Button--selected' : ''}`}
                role="tab"
                aria-selected={panel === id}
                onClick={() => {
                  act('interface_click');
                  setPanel(id);
                  setOverviewPage(0);
                }}
              >
                {label}
              </button>
            ))}
          </div>
          <aside className="SpaceNavigation__contacts" aria-label="Объекты">
            <div className="SpaceNavigation__screen-label">
              <span>
                {panel === 'scanner'
                  ? 'АНАЛИЗ ЦЕЛИ'
                  : `ОБЗОР · ${overviewCount}`}
              </span>
              {panel !== 'scanner' && overviewPages > 1 && (
                <div className="SpaceNavigation__overview-pages">
                  <Button
                    icon="chevron-left"
                    aria-label="Предыдущая страница обзора"
                    disabled={currentPage === 0}
                    onClick={() => setOverviewPage(currentPage - 1)}
                  />
                  <span>
                    {currentPage + 1}/{overviewPages}
                  </span>
                  <Button
                    icon="chevron-right"
                    aria-label="Следующая страница обзора"
                    disabled={currentPage === overviewPages - 1}
                    onClick={() => setOverviewPage(currentPage + 1)}
                  />
                </div>
              )}
            </div>

            {panel === 'scanner' ? (
              <Scanner data={data} focusedContact={focusedContact} />
            ) : (
              <div className="SpaceNavigation__routes SpaceNavigation__directory">
                {panel === 'objects' &&
                  data.routes
                    .slice(overviewStart, overviewStart + overviewPageSize)
                    .map((site) => (
                      <Button
                        key={site.id}
                        fluid
                        data-destination={site.id === data.selected}
                        className={site.sos ? 'is-distress' : undefined}
                        tooltip={siteName(site)}
                        selected={
                          focusedContact === null &&
                          site.id === (data.inspected || data.selected)
                        }
                        disabled={
                          site.failed || data.preparing || data.relocating
                        }
                        onMouseEnter={() => setHoveredTarget(`site:${site.id}`)}
                        onMouseLeave={() => setHoveredTarget(null)}
                        onClick={() => selectSite(site.id)}
                      >
                        <Icon
                          name={
                            site.sos
                              ? 'triangle-exclamation'
                              : siteIcons[site.kind]
                          }
                        />
                        <strong>{siteName(site)}</strong>
                        <small>
                          {site.sos
                            ? 'SOS'
                            : site.kind === 'signal'
                              ? 'Сигнал'
                              : site.type}
                        </small>
                        <span>{distance(site.distance)}</span>
                      </Button>
                    ))}
                {panel === 'contacts' &&
                  data.ship_contacts
                    .slice(overviewStart, overviewStart + overviewPageSize)
                    .map((record) => (
                      <Button
                        key={`contact-${record.id}`}
                        fluid
                        tooltip={contactName(record)}
                        selected={record.id === focusedContact}
                        onMouseEnter={() =>
                          setHoveredTarget(`contact:${record.id}`)
                        }
                        onMouseLeave={() => setHoveredTarget(null)}
                        onClick={() =>
                          inspectContact(record.id, !!record.fauna)
                        }
                      >
                        <Icon
                          name={record.fauna ? 'heart-pulse' : 'satellite-dish'}
                        />
                        <strong>{contactName(record)}</strong>
                        <small>К{record.id}</small>
                        <span>
                          {distance(
                            Math.hypot(record.x - data.x, record.y - data.y),
                          )}
                        </span>
                      </Button>
                    ))}
                {((panel === 'objects' && !data.routes.length) ||
                  (panel === 'contacts' && !data.ship_contacts.length)) && (
                  <p className="SpaceNavigation__help">Нет отметок</p>
                )}
              </div>
            )}
          </aside>
          <div className="SpaceNavigation__hull-screen">
            <Compartments
              rooms={data.compartments}
              hull={data.hull}
              thrusters={data.thrusters}
            />
          </div>
        </div>
        <section className="SpaceNavigation__plot">
          {data.jumping ? (
            <BluespaceJump data={data} />
          ) : (
            <>
              <div className="SpaceNavigation__screen-label">
                <span>
                  <Icon name="location-crosshairs" /> {data.sector_name}
                </span>
                {!data.approach && !cruisePhase && (
                  <span className="SpaceNavigation__map-hints">
                    ПКМ · сдвиг / Колесо · масштаб
                  </span>
                )}
                {!!cruisePhase && (
                  <span>
                    {cruisePhaseLabels[cruisePhase]}
                    {(cruisePhase === 1 || cruisePhase === 2) &&
                      ` · ${Math.ceil(cruise?.phase_seconds ?? 0)} с`}
                  </span>
                )}
              </div>
              {data.approach?.scene === 'planet' ? (
                <Descent approach={data.approach} />
              ) : data.approach ? (
                <Docking approach={data.approach} />
              ) : (
                <Chart
                  zoom={chartZoom}
                  hoveredTarget={hoveredTarget}
                  data={data}
                  rangeGrid={
                    rangeGrid && data.weapon_range
                      ? { ...data.weapon_range, detailed: rangeGrid === 2 }
                      : undefined
                  }
                  focusedContact={focusedContact}
                  onContact={inspectContact}
                  onSite={selectSite}
                  onZoomStep={zoomByStep}
                  onPad={(number) => act('landing_pad', { value: number })}
                />
              )}
              {cruiseWarning && (
                <div
                  className="SpaceNavigation__cruise-warning"
                  role="status"
                  aria-atomic="true"
                >
                  <strong>{cruiseWarning}</strong>
                  {cruise?.impact_seconds != null ? (
                    <span>До удара {cruise.impact_seconds} с</span>
                  ) : cruisePhase === 4 ? (
                    <span>Восстановлено {cruise?.reboot ?? 0} из 4</span>
                  ) : cruise?.reason ? (
                    <span>{cruise.reason}</span>
                  ) : null}
                  {!!cruise?.impact && !!cruise.no_brake && (
                    <span>Потеря тяги. Торможение невозможно.</span>
                  )}
                </div>
              )}
              {!data.approach && (
                <>
                  <div className="SpaceNavigation__legend">
                    <span title="Прогноз по измеренной скорости или приказу автоматики">
                      <Icon name="location-arrow" /> Прогноз +20 / 40 / 60 с
                    </span>
                    <span>Масштаб {chartZoom}×</span>
                  </div>
                  <div className="SpaceNavigation__destination">
                    <Icon name="crosshairs" />
                    <div>
                      {data.autopilot ? 'Цель автопилота' : 'Цель полёта'}
                      <strong title={destinationName}>{destinationName}</strong>
                    </div>
                    <div>
                      Дистанция
                      <strong>
                        {data.selected ? distance(data.distance) : '—'}
                      </strong>
                    </div>
                    <div title="Время до входа в зону сближения при текущей относительной скорости">
                      До сближения
                      <strong>
                        {data.selected && data.eta != null
                          ? formatSeconds(data.eta)
                          : '—'}
                      </strong>
                    </div>
                  </div>
                </>
              )}
            </>
          )}
        </section>

        <aside className="SpaceNavigation__telemetry" aria-label="Управление">
          <div className="SpaceNavigation__engraving">
            <span>ДВИГАТЕЛЬНАЯ УСТАНОВКА</span>
            <span>01</span>
          </div>
          <div className="SpaceNavigation__engine-control">
            <Button
              className="SpaceNavigation__engine"
              icon="power-off"
              selected={!!data.engines_running}
              tooltip={
                data.engines_running
                  ? 'Выключить двигатели'
                  : 'Запустить двигатели'
              }
              aria-label="Двигатели"
              aria-pressed={!!data.engines_running}
              disabled={
                data.preparing ||
                data.relocating ||
                (!data.engines_running && !data.can_start_engines)
              }
              onClick={() =>
                act('engine', { value: data.engines_running ? 0 : 1 })
              }
            >
              <span className="SpaceNavigation__key-label">ДВИГАТЕЛИ</span>
            </Button>
            <Button
              className="SpaceNavigation__engine"
              icon="compass"
              selected={!!data.flight_assist}
              tooltip="Ассистент полёта"
              aria-label="Ассистент полёта"
              aria-pressed={!!data.flight_assist}
              disabled={cruisePhase === 2 || cruisePhase === 3}
              onClick={() => act('flight_assist')}
            >
              <span className="SpaceNavigation__key-label">FA</span>
            </Button>

            <Button
              className="SpaceNavigation__scan"
              selected={!!data.radar?.active_enabled}
              tooltip={radarStatusLabel(data.radar)}
              {...buttonRole}
              aria-label="Активный радар"
              aria-pressed={!!data.radar?.active_enabled}
              disabled={!data.scan_ready}
              onClick={() => act('scan')}
            >
              <Icon name="satellite-dish" />
              <span className="SpaceNavigation__key-label">РАДАР</span>
              <span
                role="status"
                aria-label={radarStatusLabel(data.radar)}
                className={`SpaceNavigation__lamp ${data.radar?.active_enabled && data.radar.active_powered ? 'ready' : ''}`}
              />
            </Button>
          </div>

          {data.board && (
            <div className="SpaceNavigation__relay">
              {data.board.jumps.map((route) => (
                <Button
                  key={route.id}
                  icon="meteor"
                  disabled={!route.available}
                  tooltip={`Блюспейс-переход · ${route.name}`}
                  onClick={() => act('jump', { value: route.id })}
                >
                  {route.name}
                </Button>
              ))}
              {data.board.transponder && (
                <Button
                  icon="broadcast-tower"
                  selected={!!data.board.transponder.enabled}
                  tooltip={data.board.transponder.callsign || 'Транспондер'}
                  onClick={() => act('transponder')}
                >
                  Транспондер
                </Button>
              )}
            </div>
          )}
          <div className="SpaceNavigation__gauges">
            <ThrustMeter
              label="Продольная тяга"
              value={data.forward_thrust ?? 0}
              rating={data.afterburner ? 150 : 100}
            />
            <ThrustMeter
              label="Поперечная тяга"
              value={data.lateral_thrust ?? 0}
              rating={data.afterburner && data.flight_assist ? 150 : 100}
            />
            {!!data.fuel?.length && <FuelGauges gauges={data.fuel} />}
          </div>
          <div className="SpaceNavigation__flight-screen">
            <div className="SpaceNavigation__screen-label">
              <span>ПОЛЁТНЫЕ ДАННЫЕ</span>
              <span>02</span>
            </div>
            <dl>
              <dt>КООРДИНАТА X</dt>
              <dd>{distance(data.x)}</dd>
              <dt>КООРДИНАТА Y</dt>
              <dd>{distance(data.y)}</dd>
              <dt>ЗАДАННЫЙ КУРС</dt>
              <dd>{heading(data.ordered_course)}</dd>
              <dt>ВРАЩЕНИЕ</dt>
              <dd>
                {data.angular_velocity == null
                  ? '—'
                  : `${data.angular_velocity.toFixed(1)} °/с`}
              </dd>
              <dt>ТОРМОЗНОЙ ПУТЬ</dt>
              <dd>
                {data.braking_distance === null
                  ? '—'
                  : distance(data.braking_distance)}
              </dd>
            </dl>
          </div>

          <div className="SpaceNavigation__engraving">
            <span>МАНЁВРЫ</span>
            <span>03</span>
          </div>
          <div className="SpaceNavigation__helm">
            <div
              className="SpaceNavigation__thrust-gauges"
              role="group"
              aria-label="Скорость по осям"
            >
              <VelocityGauge
                value={forwardVelocity}
                scale={data.au_scale}
                scaleMax={speedScale}
                label="Продольная скорость"
                caption="ПРОД. СКОРОСТЬ"
                positive="Вперёд"
                negative="Назад"
              />
              <VelocityGauge
                value={rightVelocity}
                scale={data.au_scale}
                scaleMax={speedScale}
                label="Поперечная скорость"
                caption="БОК. СКОРОСТЬ"
                positive="Вправо"
                negative="Влево"
              />
            </div>
            <div
              className="SpaceNavigation__maneuvers"
              role="group"
              aria-label="Управление кораблём"
            >
              <div
                className="SpaceNavigation__lever is-vertical"
                role="group"
                aria-label="Рычаг продольной тяги"
                {...helm.lever('forward')}
              >
                <Button
                  {...helm.hold('forward')}
                  tooltip="Тяга вперёд · W / ↑"
                  selected={data.throttle > 0}
                  aria-label="Тяга вперёд"
                >
                  <kbd>W</kbd>
                  Вперёд
                </Button>
                <Button
                  {...helm.hold('reverse')}
                  tooltip={
                    data.flight_assist
                      ? 'Торможение · S / ↓'
                      : 'Тяга назад · S / ↓'
                  }
                  selected={data.throttle < 0}
                  aria-label={
                    data.flight_assist ? 'Торможение удержанием' : 'Тяга назад'
                  }
                >
                  <kbd>S</kbd>
                  {data.flight_assist ? 'Тормоз' : 'Назад'}
                </Button>
                <span className="SpaceNavigation__grip" aria-hidden="true" />
              </div>
              <div className="SpaceNavigation__yaw">
                <Button
                  {...helm.hold('yawLeft')}
                  tooltip="Рыскание влево · Q"
                  selected={data.yaw === -1}
                  aria-label="Рыскание влево"
                >
                  <kbd>Q</kbd>
                  <Icon name="rotate-left" />
                </Button>
                <Button
                  {...helm.hold('yawRight')}
                  tooltip="Рыскание вправо · E"
                  selected={data.yaw === 1}
                  aria-label="Рыскание вправо"
                >
                  <kbd>E</kbd>
                  <Icon name="rotate-right" />
                </Button>
              </div>
              <div className="SpaceNavigation__lever-label">
                {data.flight_assist ? 'Поворот' : 'Боковая тяга'}
              </div>
              <div
                className="SpaceNavigation__lever is-horizontal"
                role="group"
                aria-label={
                  data.flight_assist ? 'Рычаг поворота' : 'Рычаг боковой тяги'
                }
                {...helm.lever('side')}
              >
                <Button
                  {...helm.hold('left')}
                  tooltip={
                    data.flight_assist
                      ? 'Рыскание влево · A / ←'
                      : 'Боковая тяга влево · A / ←'
                  }
                  selected={data.maneuver_direction === 8}
                  aria-label={
                    data.flight_assist ? 'Поворот влево' : 'Боковая тяга влево'
                  }
                >
                  <kbd>A</kbd>
                </Button>
                <Button
                  {...helm.hold('right')}
                  tooltip={
                    data.flight_assist
                      ? 'Рыскание вправо · D / →'
                      : 'Боковая тяга вправо · D / →'
                  }
                  selected={data.maneuver_direction === 4}
                  aria-label={
                    data.flight_assist
                      ? 'Поворот вправо'
                      : 'Боковая тяга вправо'
                  }
                >
                  <kbd>D</kbd>
                </Button>
                <span className="SpaceNavigation__grip" aria-hidden="true" />
              </div>
            </div>
            <div className="SpaceNavigation__helm-buttons">
              <Button
                fluid
                disabled={
                  helm.blocked ||
                  data.planning ||
                  !data.selected ||
                  data.selected === data.docked ||
                  data.engines <= 0
                }
                className="SpaceNavigation__auto"
                icon="route"
                aria-label="Автопилот"
                tooltip="Автопилот к выбранной цели"
                selected={!!data.autopilot}
                onClick={() => act('autopilot')}
              >
                <span className="SpaceNavigation__key-label">АВТОПИЛОТ</span>
              </Button>
              <div className="SpaceNavigation__brakes">
                <Button
                  className="SpaceNavigation__stop"
                  icon="pause"
                  aria-label="Торможение"
                  selected={!!data.braking}
                  tooltip={
                    data.can_cancel_jump ? 'Отменить прыжок' : 'Торможение'
                  }
                  disabled={helm.stopBlocked}
                  onClick={helm.brake}
                >
                  <span className="SpaceNavigation__key-label">ТОРМОЗ</span>
                </Button>
                <Button
                  className="SpaceNavigation__stabilize"
                  {...buttonRole}
                  tooltip="Погасить вращение маневровыми соплами"
                  aria-label="Гашение вращения"
                  aria-pressed={!!data.stabilizing}
                  selected={!!data.stabilizing}
                  disabled={
                    helm.manualBlocked || moored || !data.angular_velocity
                  }
                  onClick={() => act('stabilize')}
                >
                  <svg
                    width="20"
                    height="20"
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="2"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    aria-hidden="true"
                  >
                    <path d="M20 9a8 8 0 1 0 0 6m0-10v4h-4M9 10v4m4-4v4" />
                  </svg>
                  <span className="SpaceNavigation__key-label">СТАБ.</span>
                </Button>
              </div>
            </div>
          </div>

          <div className="SpaceNavigation__lower-controls">
            <div
              className="SpaceNavigation__dock-bank"
              role="group"
              aria-label="Стыковочные операции"
            >
              <div className="SpaceNavigation__dock-plate-label">
                СТЫКОВОЧНЫЕ ОПЕРАЦИИ
              </div>
              <section
                className="SpaceNavigation__docking"
                aria-label="Стыковка"
              >
                <Button
                  fluid
                  aria-label={dockTooltip}
                  tooltip={dockTooltip}
                  disabled={dockDisabled}
                  selected={!!clearanceStatus}
                  onClick={() => act(dockAction, { value: dockValue })}
                >
                  <Icon name="right-to-bracket" />
                  <span className="SpaceNavigation__key-label">СТЫК</span>
                </Button>
                <Button
                  fluid
                  aria-label="Отстыковка или взлёт"
                  tooltip={data.landed ? 'Взлёт' : 'Отстыковка'}
                  disabled={
                    !moored ||
                    !!data.boarding_connected ||
                    !data.engines_running ||
                    data.preparing ||
                    data.relocating ||
                    data.engines <= 0
                  }
                  onClick={() => act('depart')}
                >
                  <Icon name="right-from-bracket" />
                  <span className="SpaceNavigation__key-label">ОТСТЫК</span>
                </Button>
                <Button
                  className="SpaceNavigation__boarding-key"
                  aria-label={boardingLabel}
                  disabled={
                    !!boarding?.incoming ||
                    (data.boarding_connected
                      ? !(releasing
                          ? data.can_cancel_release
                          : data.boarding_release_ready)
                      : !boarding &&
                        !(siteBoarding
                          ? data.can_board_site
                          : shipContact &&
                            data.boardable_contacts?.includes(shipContact.id)))
                  }
                  tooltip={
                    data.boarding_connected
                      ? releasing
                        ? 'Отменить подготовку можно с мостика, который её начал'
                        : 'Для размыкания удерживайте тягу 90 секунд'
                      : boarding
                        ? boardingLabel
                        : siteBoarding
                          ? 'Подойдите к свободному причалу со скоростью до 1 км/с. Активный запрос на стыковку нужно отменить.'
                          : 'Подойдите на дистанцию стыковки. Скорость обоих бортов должна быть не выше 1 км/с'
                  }
                  onClick={() => {
                    if (data.boarding_connected) {
                      act(
                        releasing
                          ? 'cancel_boarding_release'
                          : 'release_boarding',
                      );
                    } else if (boarding) {
                      act('cancel_boarding');
                    } else if (shipContact) {
                      act('board_ship', { value: shipContact.id });
                    } else if (siteBoarding) {
                      act('board_site', { value: data.selected });
                    }
                  }}
                >
                  <Icon
                    name={data.boarding_connected ? 'link-slash' : 'link'}
                  />
                </Button>
              </section>
              <div
                className="SpaceNavigation__request"
                role="group"
                aria-label="Входящий запрос стыковки"
              >
                <Button
                  fluid
                  tooltip={
                    data.docking_request
                      ? `Принять запрос К${data.docking_request.contact ?? '?'}`
                      : 'Нет запроса'
                  }
                  aria-label="Принять запрос стыковки"
                  disabled={
                    !data.docking_request || !data.can_request_ship_dock
                  }
                  onClick={() =>
                    act('accept_ship_dock', {
                      value: data.docking_request?.token,
                    })
                  }
                >
                  <Icon name="check" />
                </Button>
                <Button
                  fluid
                  aria-label={
                    data.docking_request
                      ? 'Отклонить запрос стыковки'
                      : 'Отменить запрос на стыковку'
                  }
                  tooltip={
                    data.docking_request
                      ? 'Отклонить запрос стыковки'
                      : 'Отменить запрос или разрешение на стыковку'
                  }
                  disabled={!data.docking_request && !stationDocking?.canCancel}
                  onClick={() =>
                    data.docking_request
                      ? act('decline_ship_dock', {
                          value: data.docking_request.token,
                        })
                      : act('cancel_station_dock', { value: data.selected })
                  }
                >
                  <Icon name="xmark" />
                </Button>
              </div>
            </div>
            <div
              className="SpaceNavigation__mode-bank"
              role="group"
              aria-label="Режимы тяги"
            >
              <DriveSwitch
                label="Круиз"
                pressed={cruiseCanStop}
                disabled={
                  !cruise ||
                  (!cruiseCanStop && (!!cruisePhase || !!cruise.blocked))
                }
                tooltip={
                  cruiseCanStop
                    ? 'Выйти из крейсерского режима'
                    : cruise?.blocked ||
                      cruise?.reason ||
                      'Включить крейсерский ход'
                }
                onClick={() => act('cruise')}
              />
              <DriveSwitch
                label="Форсаж"
                pressed={!!data.afterburner}
                disabled={!data.can_afterburner}
                tooltip={
                  data.afterburner
                    ? 'Выключить форсаж'
                    : 'Повышает тягу при удержании W. Без тяги корабль движется по инерции'
                }
                onClick={() => act('afterburner')}
              />
            </div>
          </div>
        </aside>
        <footer
          className="SpaceNavigation__status"
          role="status"
          title={boardingStatus || clearanceStatus || data.status}
          data-boarding={!!boarding}
        >
          <span className="SpaceNavigation__status-dot" />
          <span>{boardingStatus || clearanceStatus || data.status}</span>
          {boarding?.incoming && (
            <span className="SpaceNavigation__boarding-warning">
              Разгон выше 1 км/с сорвёт захват
            </span>
          )}
          {data.quiet_phase && (
            <span title="Тихий режим" aria-label="Тихий режим">
              <Icon name="volume-mute" />{' '}
              {data.quiet_phase === 'entering'
                ? 'Переход'
                : data.quiet_phase === 'recovering'
                  ? 'Восстановление'
                  : 'Тихий ход'}
            </span>
          )}
          {data.own_stealth && (
            <span title={stealthStatusLabel(data.own_stealth)}>
              <Icon
                name={
                  data.own_stealth.status === 'masked' ? 'eye-slash' : 'eye'
                }
              />{' '}
              <span aria-label={stealthStatusLabel(data.own_stealth)}>
                Стелс
              </span>
            </span>
          )}
          {data.own_signature && (
            <span
              title={`Корпус ${data.own_signature.hull} · тепло ${data.own_signature.thermal} · излучение ${data.own_signature.electromagnetic}`}
            >
              СИГ {data.own_signature.total}
            </span>
          )}
        </footer>
      </div>
    </main>
  );
}

function VelocityGauge({
  value,
  scale,
  scaleMax,
  label,
  caption,
  positive,
  negative,
}: {
  value: number;
  scale: number;
  scaleMax: number;
  label: string;
  caption: string;
  positive: string;
  negative: string;
}) {
  const lightSpeed = Math.sign(value) * speedInLightSpeed(value, scale);
  const magnitude = Math.abs(lightSpeed);
  const sign = value > 0 ? '+' : value < 0 ? '−' : '';
  const reading = speedLabel(value, scale);
  const [digits, unit] = reading.split(' ');
  const displayValue =
    magnitude >= 10000
      ? magnitude.toExponential(1).replace('e+', 'e')
      : magnitude >= 100
        ? magnitude.toFixed(0)
        : digits;
  const direction = value > 0 ? positive : value < 0 ? negative : '';
  const description = `${sign}${reading} ${direction}`.trim();
  return (
    <figure
      className="SpaceNavigation__thrust-gauge"
      data-negative={value < 0}
      role="meter"
      aria-label={label}
      aria-valuemin={-scaleMax}
      aria-valuemax={scaleMax}
      aria-valuenow={lightSpeed}
      aria-valuetext={description}
      title={`${label} · ${description}`}
    >
      <figcaption>{caption}</figcaption>
      <output aria-hidden="true">
        {sign}
        {displayValue} {unit}
      </output>
      <AxisBar fraction={lightSpeed / scaleMax} />
    </figure>
  );
}
