import { useState } from 'react';
import { Button, Icon, ProgressBar } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import {
  type StealthTelemetry,
  stealthStatusLabel,
} from './SpaceNavigation/types';

const circuits = [
  { id: 'shields', name: 'Щиты', icon: 'shield-alt' },
  { id: 'engines', name: 'Системы', icon: 'rocket' },
  { id: 'weapons', name: 'Орудия', icon: 'crosshairs' },
] as const;

type Circuit = (typeof circuits)[number]['id'];
type Shares = Record<Circuit, number>;

const allocationLimit = 200;

const presets: { name: string; shares: Shares }[] = [
  { name: 'Баланс', shares: { shields: 30, engines: 40, weapons: 30 } },
  { name: 'Щиты', shares: { shields: 65, engines: 20, weapons: 15 } },
  { name: 'Системы', shares: { shields: 15, engines: 70, weapons: 15 } },
  { name: 'Орудия', shares: { shields: 15, engines: 20, weapons: 65 } },
];

type Telemetry = {
  missing?: BooleanLike;
  vessel?: string;
  online: BooleanLike;
  revision: number;
  shares: Shares;
  watts: Shares;
  available_watts: number;
  max_watts: number;
  thrust_limit: number;
  engine_watts: number;
  engine_requested_watts: number;
  engine_rated_watts: number;
  shield_present: BooleanLike;
  shield_working: BooleanLike;
  shield_enabled: BooleanLike;
  shield_raised: BooleanLike;
  shield_charge: number;
  shield_capacity: number;
  shield_sustained: BooleanLike;
  shield_recovery: number;
  gun_charge: number;
  gun_capacity: number;
  stealth?: StealthTelemetry;
};

export function ShipCombatPower() {
  const { data } = useBackend<Telemetry>();
  return (
    <Window width={795} height={478}>
      <Window.Content>
        {data.missing || !data.shares ? (
          <main className="SpaceNavigation SpaceNavigation--bridge ShipCombatPower">
            <p className="SpaceNavigation__help" role="status">
              Распределитель боевого питания недоступен
            </p>
          </main>
        ) : (
          <CombatPower data={data} />
        )}
      </Window.Content>
    </Window>
  );
}

function CombatPower({ data }: { data: Telemetry }) {
  const { act } = useBackend();
  const [draft, setDraft] = useState<{
    shares: Shares;
    revision: number;
    edited: Circuit;
    initialShares: Shares;
  } | null>(null);
  const currentDraft = draft?.revision === data.revision ? draft : null;
  const shares = currentDraft?.shares ?? data.shares;
  const total = shares.shields + shares.engines + shares.weapons;
  const changed = circuits.some(({ id }) => shares[id] !== data.shares[id]);
  const replaced =
    draft &&
    !currentDraft &&
    circuits.some(({ id }) => draft.shares[id] !== data.shares[id]);

  function adjustShare(circuit: Circuit, value: number) {
    setDraft((previous) => {
      let initialShares = data.shares;
      if (previous?.revision === data.revision) {
        // Keep the ratio stable across consecutive steps on the same slider.
        initialShares =
          previous.edited === circuit
            ? previous.initialShares
            : previous.shares;
      }
      return {
        shares: compensateShares(initialShares, circuit, value),
        revision: data.revision,
        edited: circuit,
        initialShares,
      };
    });
  }

  return (
    <main className="SpaceNavigation SpaceNavigation--bridge ShipCombatPower">
      <header>
        <div className="SpaceNavigation__nameplate">
          <strong>{data.vessel || 'Боевое питание'}</strong>
          <span>PWR-02 / РАСПРЕДЕЛИТЕЛЬ БОЕВОГО ПИТАНИЯ</span>
        </div>
        <div className="ShipCombatPower__input">
          <span>{data.online ? 'ДОСТУПНО ШИНЕ' : 'НЕТ ПОДАЧИ'}</span>
          <strong>{kilo(data.available_watts, 'кВт')}</strong>
          <span>Предел шины {kilo(data.max_watts, 'кВт')}</span>
        </div>
      </header>

      <div className="ShipCombatPower__layout">
        <section
          className="SpaceNavigation__contacts"
          aria-label="Распределение мощности"
        >
          <div className="SpaceNavigation__screen-label">
            <span>КОНТУРЫ</span>
            <span>ЛИМИТ КОНТУРА / ПОТРЕБЛЕНИЕ</span>
          </div>
          <div className="ShipCombatPower__circuits">
            {circuits.map(({ id, name, icon }) => (
              <div className="ShipCombatPower__circuit" key={id}>
                <div className="ShipCombatPower__circuit-label">
                  <Icon name={icon} /> {name}
                </div>
                <label className="ShipCombatPower__share">
                  <input
                    type="range"
                    aria-label={`Доля мощности · ${name}`}
                    value={shares[id]}
                    style={{ backgroundSize: `${shares[id]}% 6px, 100% 6px` }}
                    aria-valuetext={`${shares[id]}%`}
                    min={0}
                    max={100}
                    step={1}
                    onChange={({ currentTarget }) =>
                      adjustShare(id, currentTarget.valueAsNumber)
                    }
                  />
                  <span aria-hidden="true">{shares[id]}%</span>
                </label>
                <span className="ShipCombatPower__watts">
                  {kilo(data.watts[id], 'кВт')}
                </span>
              </div>
            ))}
            <div className="ShipCombatPower__actions">
              <span role="status">
                Сумма долей · {total}% / {allocationLimit}%
              </span>
              <Button
                icon="check"
                disabled={!currentDraft || !changed}
                onClick={() => {
                  if (currentDraft) {
                    act('allocate', {
                      ...currentDraft.shares,
                      revision: currentDraft.revision,
                    });
                  }
                }}
              >
                Применить
              </Button>
            </div>
            {replaced && (
              <p className="SpaceNavigation__help" role="status">
                Настройки изменились. Показаны текущие доли.
              </p>
            )}
            <div
              className="ShipCombatPower__presets"
              aria-label="Режимы питания"
            >
              {presets.map((preset) => (
                <Button
                  key={preset.name}
                  selected={circuits.every(
                    ({ id }) => data.shares[id] === preset.shares[id],
                  )}
                  onClick={() => {
                    setDraft(null);
                    act('allocate', {
                      ...preset.shares,
                      revision: data.revision,
                    });
                  }}
                >
                  {preset.name}
                </Button>
              ))}
            </div>
            <p className="SpaceNavigation__help">
              Приоритет систем — пассивный радар и управление → маскировка →
              двигатели → активный радар. При дефиците приёмник теряет
              дальность, а передатчик сначала замедляет импульсы, затем
              приостанавливает их.
            </p>
          </div>
        </section>

        <div className="ShipCombatPower__readouts">
          <section className="SpaceNavigation__contacts" aria-label="Щит">
            <div className="SpaceNavigation__screen-label">
              <span>ЩИТ</span>
              <span data-raised={!!data.shield_raised}>
                {shieldStatus(data)}
              </span>
            </div>
            <div className="ShipCombatPower__readout">
              <ProgressBar
                value={data.shield_charge}
                maxValue={data.shield_capacity}
                color="teal"
              >
                {kilo(data.shield_charge, 'кДж')} /{' '}
                {kilo(data.shield_capacity, 'кДж')}
              </ProgressBar>
              <Button
                icon="power-off"
                disabled={!data.shield_working}
                onClick={() => act('toggle_shield')}
              >
                {data.shield_enabled ? 'Опустить щит' : 'Поднять щит'}
              </Button>
            </div>
          </section>
          <section
            className="SpaceNavigation__contacts"
            aria-label="Тяга и накопители"
          >
            <div className="SpaceNavigation__screen-label">
              ТЯГА И НАКОПИТЕЛИ
            </div>
            <div className="ShipCombatPower__readout">
              <div className="ShipCombatPower__thrust">
                <span
                  title={`При полной тяге требуется ${kilo(data.engine_rated_watts, 'кВт')}`}
                >
                  Тяга от шины · {kilo(data.engine_watts, 'кВт')} /{' '}
                  {kilo(data.engine_requested_watts, 'кВт')}
                </span>
                <strong>{data.thrust_limit}%</strong>
              </div>
              <ProgressBar
                value={data.gun_charge}
                maxValue={Math.max(1, data.gun_capacity)}
              >
                {data.gun_capacity
                  ? `Орудия · ${kilo(data.gun_charge, 'кДж')} / ${kilo(data.gun_capacity, 'кДж')}`
                  : 'Орудия отсутствуют'}
              </ProgressBar>
            </div>
          </section>
          <StealthControl stealth={data.stealth} />
        </div>
      </div>
    </main>
  );
}

function compensateShares(shares: Shares, circuit: Circuit, value: number) {
  const next = { ...shares, [circuit]: value };
  const [first, second] = circuits
    .map(({ id }) => id)
    .filter((id) => id !== circuit);
  const otherTotal = next[first] + next[second];
  const remaining = allocationLimit - value;
  if (otherTotal > remaining) {
    next[first] = Math.round((next[first] * remaining) / otherTotal);
    next[second] = remaining - next[first];
  }
  return next;
}

function StealthControl({ stealth }: { stealth: Telemetry['stealth'] }) {
  const { act } = useBackend();
  return (
    <section className="SpaceNavigation__contacts" aria-label="Маскировка">
      <div className="SpaceNavigation__screen-label">
        <span>МАСКИРОВКА</span>
        <span data-raised={stealth?.status === 'masked'}>
          {stealthStatusLabel(stealth)}
        </span>
      </div>
      {stealth && (
        <div className="ShipCombatPower__readout">
          <Button
            icon="eye-slash"
            selected={!!stealth.requested}
            disabled={!stealth.requested && stealth.status !== 'ready'}
            onClick={() => act('stealth')}
          >
            {stealth.requested ? 'Отключить' : 'Включить'}
          </Button>
          {stealth.rated_watts > 0 && (
            <span title="Фактическая и номинальная мощность установки">
              {stealth.watts / 1000} / {stealth.rated_watts / 1000} кВт
            </span>
          )}
        </div>
      )}
    </section>
  );
}

function shieldStatus(data: Telemetry) {
  if (!data.shield_present) return 'ГЕНЕРАТОР ОТСУТСТВУЕТ';
  if (!data.shield_working) return 'ГЕНЕРАТОР НЕДОСТУПЕН';
  if (!data.shield_enabled) return 'ВЫКЛЮЧЕН';
  if (data.shield_raised) return 'ПОДНЯТ';
  if (data.shield_recovery > 0)
    return `ВОССТАНОВЛЕНИЕ · ${data.shield_recovery.toFixed(1)} с`;
  if (!data.shield_sustained) return 'НЕ ХВАТАЕТ ПИТАНИЯ';
  return 'НАБИРАЕТ ЗАРЯД';
}

function kilo(value: number, unit: string) {
  return `${(value / 1000).toFixed(1)} ${unit}`;
}
