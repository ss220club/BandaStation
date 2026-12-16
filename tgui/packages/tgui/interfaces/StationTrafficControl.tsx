import { useState } from 'react';
import {
  Box,
  Button,
  Icon,
  NoticeBox,
  Section,
  Stack,
} from 'tgui-core/components';
import { type BooleanLike, classes } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';

const dockStatuses = {
  free: { label: 'Свободен', color: 'good' },
  approved: { label: 'Заход разрешён', color: 'average' },
  reserved: { label: 'Зарезервирован', color: 'average' },
  occupied: { label: 'Занят', color: 'label' },
  unavailable: { label: 'Недоступен', color: 'bad' },
} as const;

const shipClassLabels = {
  small: 'Класс S',
  medium: 'Класс M',
  capital: 'Крупный корабль',
} as const;

type Dock = {
  id: string;
  name: string;
  dock_class: string | null;
  status: keyof typeof dockStatuses;
  ship: string | null;
};

type DockingRequest = {
  ship_id: string;
  token: string;
  ship: string;
  ship_class: keyof typeof shipClassLabels;
  dock_id: string | null;
  dock: string | null;
  approved: BooleanLike;
  seconds_left: number;
  compatible_docks: string[];
};

type LockdownStatus = {
  total: number;
  closed: number;
  can_lift?: BooleanLike;
};

type TrafficData = {
  sector?: string | null;
  target?: string | null;
  epsilon_locked?: BooleanLike;
  docks: Dock[];
  requests: DockingRequest[];
  lockdown?: LockdownStatus | null;
};

function formatDeadline(seconds: number) {
  const minutes = Math.floor(seconds / 60);
  const remainder = String(seconds % 60).padStart(2, '0');
  return `${minutes}:${remainder}`;
}

function dockClassLabel(dockClass: string | null) {
  if (!dockClass) return 'Штатный';
  return dockClass === 'Ангар' ? dockClass : `Класс ${dockClass}`;
}

function RequestRow({
  request,
  docks,
}: {
  request: DockingRequest;
  docks: Dock[];
}) {
  const { act } = useBackend<TrafficData>();
  const [dockId, setDockId] = useState('');
  const candidates = docks.filter(
    (dock) =>
      dock.status === 'free' && request.compatible_docks.includes(dock.id),
  );
  const shipClass = shipClassLabels[request.ship_class];
  const selectedDock = candidates.find((dock) => dock.id === dockId);
  const actionParams = { ship_id: request.ship_id, token: request.token };

  return (
    <div
      className="StationTrafficControl__request"
      data-approved={!!request.approved}
    >
      <Stack align="baseline">
        <Stack.Item grow minWidth={0}>
          <Box bold fontSize={1.125} className="StationTrafficControl__name">
            {request.ship}
          </Box>
          <Box color="label">
            {shipClass && `${shipClass} · `}
            {request.approved ? 'Заход разрешён' : 'Ожидает назначения'}
          </Box>
        </Stack.Item>
        <Stack.Item>
          <Box
            color={request.seconds_left <= 15 ? 'bad' : 'average'}
            className="StationTrafficControl__time"
          >
            <Icon name="clock" mr={0.5} />
            Осталось {formatDeadline(request.seconds_left)}
          </Box>
        </Stack.Item>
      </Stack>
      <Stack align="center" wrap="wrap" mt={0.75}>
        <Stack.Item grow basis="14rem" minWidth={0}>
          {request.approved ? (
            <Box bold className="StationTrafficControl__name">
              {request.dock}
            </Box>
          ) : candidates.length ? (
            <>
              <select
                aria-label={`Причал для корабля «${request.ship}»`}
                className="Input StationTrafficControl__select"
                onChange={(event) => setDockId(event.currentTarget.value)}
                title={selectedDock?.name}
                value={selectedDock?.id ?? ''}
              >
                <option value="" disabled>
                  Выберите причал
                </option>
                {candidates.map((dock) => (
                  <option key={dock.id} value={dock.id}>
                    {dock.dock_class
                      ? `${dock.name} · ${dockClassLabel(dock.dock_class)}`
                      : dock.name}
                  </option>
                ))}
              </select>
              {dockId && !selectedDock && (
                <div role="status">
                  <Box color="average" mt={0.5}>
                    Выбранный причал стал недоступен.
                  </Box>
                </div>
              )}
            </>
          ) : (
            <Box color="average">Нет свободных совместимых причалов.</Box>
          )}
        </Stack.Item>
        <Stack.Item className="StationTrafficControl__actions">
          {!request.approved && (
            <button
              type="button"
              className={classes([
                'Button Button--color--default',
                !selectedDock && 'Button--disabled',
              ])}
              aria-label={`Назначить причал кораблю «${request.ship}»`}
              disabled={!selectedDock}
              onClick={() => {
                if (selectedDock) {
                  act('approve', { ...actionParams, dock_id: selectedDock.id });
                }
              }}
            >
              <Icon name="check" mr={0.5} aria-hidden="true" />
              Назначить причал
            </button>
          )}
          <button
            type="button"
            className="Button Button--color--default"
            aria-label={
              request.approved
                ? `Отозвать разрешение корабля «${request.ship}»`
                : `Отклонить заявку корабля «${request.ship}»`
            }
            onClick={() => act('deny', actionParams)}
          >
            {request.approved ? 'Отозвать разрешение' : 'Отклонить'}
          </button>
        </Stack.Item>
      </Stack>
    </div>
  );
}

function DockInventory({ docks }: { docks: Dock[] }) {
  if (!docks.length) {
    return <Box color="label">Зарегистрированных причалов нет.</Box>;
  }

  return (
    <table className="Table StationTrafficControl__docks">
      <thead>
        <tr className="Table__row--header">
          <th scope="col" className="Table__cell">
            Причал
          </th>
          <th scope="col" className="Table__cell">
            Состояние
          </th>
          <th scope="col" className="Table__cell">
            Корабль
          </th>
        </tr>
      </thead>
      <tbody>
        {docks.map((dock) => (
          <tr key={dock.id}>
            <td className="Table__cell">
              <Box bold>{dock.name}</Box>
              <Box color="label">{dockClassLabel(dock.dock_class)}</Box>
            </td>
            <td className="Table__cell">
              <Box color={dockStatuses[dock.status].color}>
                <Icon name="circle" mr={0.5} size={0.7} />
                {dockStatuses[dock.status].label}
              </Box>
            </td>
            <td className="Table__cell">{dock.ship || '—'}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

function LockdownControl({ lockdown }: { lockdown: LockdownStatus }) {
  const { act } = useBackend<TrafficData>();
  const active = lockdown.closed > 0;
  const canLift = active && !!lockdown.can_lift;

  return (
    <Section title="Блокировка зоны стыковки">
      {active && (
        <NoticeBox danger className="StationTrafficControl__lockdownNotice">
          Блокировка зоны стыковки активна: закрыто гермозатворов{' '}
          {lockdown.closed} из {lockdown.total}.
        </NoticeBox>
      )}
      <Stack align="center" wrap="wrap">
        <Stack.Item grow basis="14rem" minWidth={0}>
          <Box color="label">
            {active
              ? 'После устранения угрозы поднимите гермозатворы с мостика.'
              : `Все гермозатворы зоны стыковки открыты (${lockdown.total}).`}
          </Box>
        </Stack.Item>
        <Stack.Item className="StationTrafficControl__actions">
          <Button
            className="StationTrafficControl__lockdownButton"
            icon="lock-open"
            color={canLift ? 'good' : undefined}
            disabled={!canLift}
            onClick={() => act('lift_lockdown')}
          >
            Поднять гермозатворы
          </Button>
        </Stack.Item>
      </Stack>
    </Section>
  );
}

function EpsilonLockScreen() {
  return (
    <Section className="StationTrafficControl__epsilonLock">
      <Stack fill vertical align="center" justify="center" textAlign="center">
        <Stack.Item>
          <Icon name="lock" size={3} color="bad" mb={1.5} aria-hidden="true" />
        </Stack.Item>
        <Stack.Item className="StationTrafficControl__epsilonNoticeWrap">
          <NoticeBox danger>
            Консоль заблокирована протоколом «Эпсилон»
          </NoticeBox>
        </Stack.Item>
        <Stack.Item>
          <Box bold fontSize={1.15} mb={0.75}>
            Управление стыковкой приостановлено
          </Box>
          <Box color="label" className="StationTrafficControl__epsilonText">
            На время действия кода «Эпсилон» просмотр причалов, обработка заявок
            и снятие блокировки с этой консоли ограничены
          </Box>
        </Stack.Item>
      </Stack>
    </Section>
  );
}

export function StationTrafficControl() {
  const { data } = useBackend<TrafficData>();
  const {
    docks = [],
    requests = [],
    sector,
    target,
    lockdown,
    epsilon_locked,
  } = data;
  const pending = requests.filter((request) => !request.approved);
  const approved = requests.filter((request) => request.approved);
  const freeDocks = docks.filter((dock) => dock.status === 'free').length;

  return (
    <Window
      title="Центр управления полётами"
      width={680}
      height={lockdown?.total ? 560 : 520}
    >
      <Window.Content scrollable className="ShipConsole StationTrafficControl">
        <ShipConsoleHeader
          code="ATC-01"
          title={
            epsilon_locked || !sector ? 'Управление полётами' : target || sector
          }
          status={
            !epsilon_locked && target && target !== sector ? sector : null
          }
        />
        {epsilon_locked ? (
          <EpsilonLockScreen />
        ) : !sector ? (
          <NoticeBox danger>Нет связи с диспетчерской сетью.</NoticeBox>
        ) : (
          <>
            {!!lockdown?.total && <LockdownControl lockdown={lockdown} />}
            <Section
              title="Заявки на стыковку"
              buttons={
                !!requests.length && (
                  <Box color={pending.length ? 'average' : 'label'}>
                    В очереди {pending.length} · Разрешено {approved.length}
                  </Box>
                )
              }
            >
              {!requests.length ? (
                <Box color="label">Активных заявок на стыковку нет.</Box>
              ) : (
                [...pending, ...approved].map((request) => (
                  <RequestRow
                    key={request.token}
                    request={request}
                    docks={docks}
                  />
                ))
              )}
            </Section>
            <Section
              title="Причалы"
              buttons={
                !!docks.length && (
                  <Box color={freeDocks ? 'good' : 'label'}>
                    Свободно {freeDocks} из {docks.length}
                  </Box>
                )
              }
            >
              <DockInventory docks={docks} />
            </Section>
          </>
        )}
      </Window.Content>
    </Window>
  );
}
