import { useState } from 'react';
import {
  Box,
  Button,
  Collapsible,
  LabeledList,
  NoticeBox,
  NumberInput,
  ProgressBar,
  Section,
  Slider,
  Stack,
  Tabs,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';
import {
  type CruiseTelemetry,
  cruisePhaseLabels,
  type StealthTelemetry,
  stealthStatusLabel,
  weaponStatusLabels,
} from './SpaceNavigation/types';

type SystemTelemetry = {
  status?: string;
  watts: number | null;
  requested: number | null;
  effect?: number | null;
};

type ReactorData = {
  id?: string;
  label?: string | null;
  electric?: BooleanLike;
  leaking?: BooleanLike;
  active: BooleanLike;
  tripped: BooleanLike;
  overdrive: BooleanLike;
  interlock: BooleanLike;
  auto: BooleanLike;
  level: number;
  max_level: number;
  target: number;
  output: number;
  thermal_status: string;
  drive_heat_watts?: number;
  thrust_block_reason: string | null;
  temperature: number;
  working_temperature: number;
  warning_temperature: number;
  trip_temperature: number;
  restart_temperature: number;
  damage_temperature: number;
  critical_temperature: number;
  meltdown_seconds?: number | null;
  chamber_heat: number;
  coolant_heat?: number;
  coolant_status?: string;
  power: number;
  fuel_flow: number;
  injection_limit: number;
  injection_max: number;
  grid: BooleanLike;
  batteries: {
    charge: number;
    stored_kj?: number;
    input: number;
    output?: number;
    fault?: BooleanLike;
  }[];
  exhaust_pressure: number;
  room_temperature: number | null;
  radiation: number;
  fuel: { name: string; amount: number; capacity: number; unit?: string }[];
  /** Installation-specific names for the fuel injector and the outlet line. */
  fuel_label?: string;
  exhaust_label?: string;
};

type ShipData = {
  quiet_phase?: 'entering' | 'quiet' | 'recovering' | null;
  quiet_available?: BooleanLike;
  quiet_seconds?: number;
  cruise?: CruiseTelemetry;
  applied_drive?: number;
  ship_systems?: {
    available: number | null;
    engine: SystemTelemetry;
    nozzles: { name: string; status: string; thrust: number }[];
    shield: SystemTelemetry;
    weapon: SystemTelemetry;
    passive_radar: SystemTelemetry;
    active_radar: SystemTelemetry;
    stealth: StealthTelemetry;
    weapons: {
      name: string;
      status: keyof typeof weaponStatusLabels | 'quiet';
    }[];
  } | null;
};

type ReactorEntry = ReactorData & { id: string; label: string };
type Data = ShipData & (ReactorData | { reactors: ReactorEntry[] });
type ReactorAct = (action: string, params?: Record<string, unknown>) => void;

export const OvermapFusionCore = () => {
  const { act, data } = useBackend<Data>();
  const [selection, selectReactor] = useState<string>();
  const reactors = 'reactors' in data ? data.reactors : [];
  const reactor =
    reactors.find(({ id }) => id === selection) ??
    reactors[0] ??
    ('active' in data ? data : undefined);
  const reactorAct: ReactorAct = (action, params) =>
    reactor?.id
      ? act(action, { ...params, reactor: reactor.id })
      : act(action, params);

  const showShip = !!(
    data.cruise ||
    data.ship_systems ||
    (reactor && data.quiet_available)
  );
  return (
    <Window width={720} height={reactor ? 740 : showShip ? 456 : 172}>
      <Window.Content className="ShipConsole" scrollable>
        <ShipConsoleHeader
          code="PWR-01"
          title="Управление ядром"
          status={
            reactor && (
              <Box
                color={
                  reactor.tripped ||
                  reactor.temperature >= reactor.trip_temperature
                    ? 'bad'
                    : reactor.temperature >= reactor.warning_temperature
                      ? 'average'
                      : reactor.active
                        ? 'good'
                        : 'label'
                }
              >
                {reactor.thermal_status}
              </Box>
            )
          }
        />
        {reactors.length > 1 && (
          <Tabs scrollable>
            {reactors.map((entry) => (
              <Tabs.Tab
                key={entry.id}
                selected={entry.id === reactor?.id}
                onClick={() => selectReactor(entry.id)}
              >
                {entry.label}
                <Box
                  inline
                  ml={1}
                  color={
                    entry.tripped || entry.meltdown_seconds != null
                      ? 'bad'
                      : entry.active
                        ? 'good'
                        : 'label'
                  }
                >
                  {entry.meltdown_seconds != null
                    ? 'Разрушение'
                    : entry.tripped
                      ? 'Авария'
                      : entry.active
                        ? 'Включено'
                        : 'Выключено'}
                </Box>
              </Tabs.Tab>
            ))}
          </Tabs>
        )}
        {!!data.quiet_phase && <QuietRunning />}
        {reactor ? (
          <>
            <Reaction key={reactor.id} data={reactor} act={reactorAct} />
            <Safety
              key={reactor.id ? `safety-${reactor.id}` : undefined}
              data={reactor}
              act={reactorAct}
            />
            <Collapsible title="Электросеть и накопители">
              <Grid data={reactor} />
            </Collapsible>
          </>
        ) : (
          <NoticeBox>Ядро корабля не найдено</NoticeBox>
        )}
        {showShip && (
          <Collapsible title="Системы корабля" open={!reactor}>
            {!!reactor && !data.quiet_phase && <QuietRunning />}
            <Flight data={data} driveHeat={reactor?.drive_heat_watts} />
            <Circuits />
          </Collapsible>
        )}
      </Window.Content>
    </Window>
  );
};

function QuietRunning() {
  const { act, data } = useBackend<Data>();
  const phase = data.quiet_phase;
  const enabled = phase === 'entering' || phase === 'quiet';
  const seconds = Math.ceil(data.quiet_seconds ?? 0);
  const status = {
    entering: 'Отключение оборудования',
    quiet: 'Малый ход · работают критические системы',
    recovering: 'Восстановление питания',
  };
  return (
    <Section
      title="Тихий режим"
      buttons={
        <Button
          selected={enabled}
          disabled={
            phase === 'recovering' || (!enabled && !data.quiet_available)
          }
          onClick={() => act('quiet_running', { enabled: enabled ? 0 : 1 })}
        >
          {enabled ? 'Выйти' : 'Включить'}
        </Button>
      }
    >
      {phase
        ? status[phase]
        : data.quiet_available
          ? 'Отключит свет, оборудование и боевые системы'
          : 'Недоступен при текущем состоянии корабля'}
      {seconds > 0 && ` · ${seconds} с`}
    </Section>
  );
}

function Reaction({ data, act }: { data: ReactorData; act: ReactorAct }) {
  const startBlocked =
    !data.active &&
    !!data.interlock &&
    data.temperature >= data.trip_temperature;
  return (
    <Section
      title={
        data.label ?? (data.electric ? 'Нагрев плазмы' : 'Термоядерное ядро')
      }
      buttons={
        <Button
          icon="power-off"
          color={data.active ? 'bad' : 'good'}
          disabled={!!data.tripped || startBlocked}
          onClick={() => act('power')}
        >
          {data.active ? 'Остановить' : 'Запустить'}
        </Button>
      }
    >
      {data.meltdown_seconds != null && (
        <NoticeBox danger>
          До разрушения ядра {data.meltdown_seconds} с. Остановите установку.
        </NoticeBox>
      )}
      {!!data.tripped && (
        <NoticeBox danger>
          Повторный пуск при {data.restart_temperature} °C или ниже.
        </NoticeBox>
      )}
      {startBlocked && !data.tripped && (
        <NoticeBox>
          Запуск возможен при температуре ниже {data.trip_temperature} °C.
        </NoticeBox>
      )}
      {!!data.overdrive && (
        <NoticeBox>
          {data.electric
            ? 'Форсаж с мостика: повышенный расход плазмы и электричества'
            : 'Форсаж с мостика: повышенный расход топлива'}
        </NoticeBox>
      )}
      {!!data.leaking && (
        <NoticeBox danger>Разгерметизация блока: утечка плазмы!</NoticeBox>
      )}
      {!data.interlock && (
        <NoticeBox danger>
          Аварийная защита отключена. При перегреве возможен взрыв.
        </NoticeBox>
      )}
      <dl className="ShipEngineering__readings">
        <div>
          <dt>{data.electric ? 'Потребление:' : 'Выработка:'}</dt>
          <dd>{data.power} кВт</dd>
        </div>
        <div>
          <dt>Температура ядра</dt>
          <dd data-warning={data.temperature >= data.warning_temperature}>
            {data.temperature} °C
          </dd>
        </div>
        <div>
          <dt>Фактическая отдача</dt>
          <dd data-warning={data.output > 100}>{data.output} %</dd>
        </div>
      </dl>
      <Box mb={1} color={data.thrust_block_reason ? 'average' : 'good'}>
        {data.thrust_block_reason ?? 'Ядро готово к тяге'}
      </Box>
      <LabeledList>
        <LabeledList.Item label="Нагрев">
          <ProgressBar
            value={data.temperature}
            maxValue={data.critical_temperature}
            ranges={{
              bad: [data.trip_temperature, Infinity],
              average: [data.warning_temperature, data.trip_temperature],
              good: [data.working_temperature, data.warning_temperature],
            }}
          >
            {data.temperature} °C ·{' '}
            {data.interlock ? 'отсечка' : 'порог защиты'}{' '}
            {data.trip_temperature} °C
          </ProgressBar>
        </LabeledList.Item>
        <LabeledList.Item label="Регулирование">
          <Button
            selected={data.auto}
            onClick={() => !data.auto && act('auto')}
          >
            Автоматический
          </Button>
          <Button
            selected={!data.auto}
            onClick={() => data.auto && act('auto')}
          >
            Ручной
          </Button>
        </LabeledList.Item>
        <LabeledList.Item label="Ручная уставка">
          <Stack align="baseline">
            <Stack.Item grow>
              <Slider
                value={data.level}
                disabled={!!data.auto}
                minValue={0}
                maxValue={data.max_level}
                color={data.level > 100 ? 'average' : undefined}
                step={5}
                unit="%"
                onChange={(_, value) => act('level', { value })}
              />
            </Stack.Item>
            <Stack.Item>
              <NumberInput
                value={data.level}
                disabled={!!data.auto}
                minValue={0}
                maxValue={data.max_level}
                step={5}
                unit="%"
                onChange={(value) => act('level', { value })}
              />
            </Stack.Item>
            {data.level > 100 && !data.auto && (
              <Stack.Item color="average">перегрузка</Stack.Item>
            )}
          </Stack>
        </LabeledList.Item>
        <LabeledList.Item
          label={data.electric ? 'Задание нагревателя' : 'Цель реакции'}
        >
          {data.target} %
        </LabeledList.Item>
        <LabeledList.Item
          label={
            data.fuel_label ??
            (data.electric ? 'Подача плазмы' : 'Впрыск трития')
          }
        >
          {data.fuel_flow} моль/с, предел{' '}
          <NumberInput
            value={data.injection_limit}
            minValue={0}
            maxValue={data.injection_max}
            width={8}
            step={0.1}
            unit="моль/с"
            onChange={(value) => act('injection', { value })}
          />
        </LabeledList.Item>
        {data.fuel.map((gauge) => (
          <LabeledList.Item key={gauge.name} label={`Запас: ${gauge.name}`}>
            <ProgressBar
              value={gauge.capacity ? gauge.amount / gauge.capacity : 0}
              ranges={{
                good: [0.5, Infinity],
                average: [0.2, 0.5],
                bad: [-Infinity, 0.2],
              }}
            >
              {gauge.amount} {gauge.unit ?? 'моль'}
            </ProgressBar>
          </LabeledList.Item>
        ))}
        <LabeledList.Item
          label={
            data.exhaust_label ??
            (data.electric ? 'Магистраль плазмы' : 'Магистраль гелия')
          }
        >
          {data.exhaust_pressure} кПа
        </LabeledList.Item>
      </LabeledList>
    </Section>
  );
}

function Grid({ data }: { data: ReactorData }) {
  return (
    <Section>
      {!data.grid && (
        <NoticeBox>
          {data.electric
            ? 'Под блоком нет кабеля: нагреватель не получает питание'
            : 'Под ядром нет кабеля: питание в сеть не идёт'}
        </NoticeBox>
      )}
      <LabeledList>
        {!data.batteries.length && (
          <LabeledList.Item label="СМЕС">
            Нет подключённых накопителей
          </LabeledList.Item>
        )}
        {data.batteries.map((battery, index) => (
          <LabeledList.Item key={index} label={`СМЕС ${index + 1}`}>
            <ProgressBar
              value={battery.charge / 100}
              ranges={{
                good: [0.5, Infinity],
                average: [0.2, 0.5],
                bad: [-Infinity, 0.2],
              }}
            >
              {battery.charge} %
              {battery.stored_kj != null && ` · ${battery.stored_kj} кДж`}
            </ProgressBar>
            <Box color={battery.fault ? 'bad' : undefined}>
              {battery.fault
                ? 'СМЕС недоступен'
                : `Вход ${Math.round(battery.input)} Вт · выход ${Math.round(battery.output ?? 0)} Вт`}
            </Box>
          </LabeledList.Item>
        ))}
      </LabeledList>
    </Section>
  );
}

function Flight({ data, driveHeat }: { data: ShipData; driveHeat?: number }) {
  const { cruise } = data;
  if (!cruise) {
    return null;
  }
  return (
    <Section title="Маршевая тяга">
      <LabeledList>
        <LabeledList.Item label="Ход корабля">
          {cruisePhaseLabels[cruise.phase]}
          {!!cruise.no_brake && ' · нет встречной тяги'}
        </LabeledList.Item>
        <LabeledList.Item label="Контроллер тяги">
          {cruise.controller_ready
            ? cruise.safeties
              ? 'Исправен · защита включена'
              : 'Исправен · защита снята'
            : 'Недоступен'}
        </LabeledList.Item>
        <LabeledList.Item label="Нагрузка">
          {data.applied_drive ?? 0} % штатной тяги
          {driveHeat != null && ` · ${driveHeat} Вт доп. нагрева ядра`}
        </LabeledList.Item>
        {[1, 2, 4].includes(cruise.phase) && (
          <LabeledList.Item
            label={
              cruise.phase === 1
                ? 'Синхронизация'
                : cruise.phase === 2
                  ? 'Крейсерский цикл'
                  : 'Перезагрузка'
            }
          >
            <ProgressBar value={cruise.progress}>
              {cruise.phase === 4 && `${cruise.reboot} из 4 · `}
              {Math.ceil(cruise.phase_seconds)} с
            </ProgressBar>
          </LabeledList.Item>
        )}
        {(cruise.blocked || cruise.reason) && (
          <LabeledList.Item label="Диагностика круиза">
            {cruise.blocked || cruise.reason}
          </LabeledList.Item>
        )}
      </LabeledList>
    </Section>
  );
}

function Circuits() {
  const { data } = useBackend<Data>();
  const systems = data.ship_systems;
  if (!systems) {
    return null;
  }
  const rows: readonly [string, SystemTelemetry][] = [
    ['Регуляторы тяги', systems.engine],
    ['Щиты', systems.shield],
    [
      'Заряд орудий',
      {
        ...systems.weapon,
        status: systems.weapons.length
          ? systems.weapon.status
          : 'Орудия отсутствуют',
      },
    ],
    ['Пассивный радар', systems.passive_radar],
    ['Заряд сонара', systems.active_radar],
    [
      'Стелс',
      {
        status: stealthStatusLabel(systems.stealth),
        watts: systems.stealth?.watts ?? null,
        requested: systems.stealth?.requested ? systems.stealth.rated_watts : 0,
      },
    ],
  ] as const;
  return (
    <Section title="Боевое питание">
      <LabeledList>
        <LabeledList.Item label="Остаток сети">
          {systems.available == null ? (
            'Распределитель недоступен'
          ) : (
            <span title="После обычной нагрузки">
              {Math.round(systems.available)} Вт
            </span>
          )}
        </LabeledList.Item>
        {rows.map(([label, { watts, requested, effect, status }]) => {
          const power =
            watts == null
              ? null
              : `${Math.round(watts)}${requested ? ` / ${Math.round(requested)}` : ''} Вт`;
          const detail = [status, effect != null ? `${effect} %` : null]
            .filter(Boolean)
            .join(' · ');
          return (
            <LabeledList.Item key={label} label={label}>
              {watts != null && requested != null && requested > 0 ? (
                <ProgressBar
                  value={watts / requested}
                  ranges={{ good: [1, Infinity], average: [0, 1] }}
                >
                  {power}
                </ProgressBar>
              ) : (
                power
              )}
              {detail && <Box fontSize={0.9}>{detail}</Box>}
              {!power && !detail && 'Нет данных'}
            </LabeledList.Item>
          );
        })}
      </LabeledList>
      {!!systems.nozzles.length && (
        <Collapsible mt={1} title={`Сопла (${systems.nozzles.length})`}>
          {systems.nozzles.map((nozzle, index) => (
            <Box key={index}>
              {index + 1}. {nozzle.name} · {nozzle.thrust} % · {nozzle.status}
            </Box>
          ))}
        </Collapsible>
      )}
      {!!systems.weapons.length && (
        <Collapsible title={`Орудия (${systems.weapons.length})`}>
          {systems.weapons.map((weapon, index) => (
            <Box key={index}>
              {weapon.name} ·{' '}
              {weapon.status === 'quiet'
                ? 'Тихий режим'
                : weaponStatusLabels[weapon.status]}
            </Box>
          ))}
        </Collapsible>
      )}
    </Section>
  );
}

function Safety({ data, act }: { data: ReactorData; act: ReactorAct }) {
  return (
    <Section
      title="Защита ядра"
      buttons={
        <Button.Confirm
          key={Number(!!data.interlock)}
          icon="shield-halved"
          color={data.interlock ? 'good' : 'bad'}
          confirmContent={data.interlock ? 'Снять защиту?' : 'Включить защиту?'}
          onClick={() => act('interlock')}
        >
          {data.interlock ? 'Блокировка включена' : 'Блокировка выключена'}
        </Button.Confirm>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Готовность / предупреждение">
          {data.working_temperature} / {data.warning_temperature} °C
        </LabeledList.Item>
        <LabeledList.Item label="Повреждение / разрыв">
          {data.damage_temperature} / {data.critical_temperature} °C
        </LabeledList.Item>
        <LabeledList.Item label="Теплообмен с камерой">
          {data.chamber_heat
            ? `${Math.abs(data.chamber_heat)} кВт ${data.chamber_heat > 0 ? 'в камеру' : 'из камеры'}`
            : '0 кВт'}
        </LabeledList.Item>
        {data.coolant_heat !== undefined && (
          <LabeledList.Item label="Отвод тепла в контур">
            {data.coolant_heat} кВт
            {data.coolant_status && <Box>{data.coolant_status}</Box>}
          </LabeledList.Item>
        )}
        <LabeledList.Item label="Радиация">
          {data.radiation ? `до ${data.radiation} клеток` : 'нет'}
        </LabeledList.Item>
        <LabeledList.Item label="Температура отсека">
          {data.room_temperature ?? '—'} °C
        </LabeledList.Item>
      </LabeledList>
    </Section>
  );
}
