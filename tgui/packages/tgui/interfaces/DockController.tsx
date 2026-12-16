import {
  Box,
  Button,
  Icon,
  NoticeBox,
  NumberInput,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';

type Data = {
  anchor: [number, number, number] | null;
  can_configure: BooleanLike;
  can_register: BooleanLike;
  can_rename: BooleanLike;
  configured: BooleanLike;
  depth_offset: number;
  dock_class: string;
  dock_name: string;
  facing: number;
  hangar: BooleanLike;
  height: number;
  layout_key: string;
  max_depth_offset: number;
  offset: number;
  registered: BooleanLike;
  retiring: BooleanLike;
  status: string;
  width: number;
  report?: {
    layout_key: string;
    message: string;
    failed: BooleanLike;
  };
};

const directions = {
  1: { label: 'Север', angle: 0 },
  2: { label: 'Юг', angle: 180 },
  4: { label: 'Восток', angle: 90 },
  8: { label: 'Запад', angle: -90 },
} as const;

export function DockController() {
  const { act, data } = useBackend<Data>();
  const {
    anchor,
    can_configure,
    can_register,
    can_rename,
    configured,
    depth_offset,
    dock_class,
    dock_name,
    facing,
    hangar,
    height,
    layout_key,
    max_depth_offset,
    offset,
    registered,
    report,
    retiring,
    status,
    width,
  } = data;
  const direction = directions[facing as keyof typeof directions];
  const command = (action: string) => act(action, { layout_key });
  const currentReport = report?.layout_key === layout_key ? report : null;

  return (
    <Window
      title={hangar ? 'Контроллер ангара' : 'Контроллер причала'}
      width={610}
      height={490}
    >
      <Window.Content scrollable className="ShipConsole DockController">
        <ShipConsoleHeader
          code="DCK-01"
          title={dock_name}
          status={hangar ? 'Ангар' : `Причал ${dock_class}`}
        />
        <div className="DockController__status">
          <Box color={retiring ? 'average' : registered ? 'good' : 'label'}>
            <Icon
              name={
                retiring ? 'ban' : registered ? 'anchor' : 'drafting-compass'
              }
              mr={1}
            />
            {status}
          </Box>
          {!!can_rename && (
            <Button icon="pen" onClick={() => command('rename')}>
              Переименовать
            </Button>
          )}
        </div>
        <div className="DockController__layout">
          <Section
            title={hangar ? 'Настил ангара' : 'Схема причала'}
            buttons={
              <Box bold className="DockController__dimensions">
                {width} × {height}
              </Box>
            }
          >
            <DockPlan
              angle={direction?.angle ?? 0}
              depthOffset={depth_offset}
              hangar={!!hangar}
              height={height}
              offset={offset}
              width={width}
            />
          </Section>
          <Section title="Разметка">
            <Box color="label">Направление</Box>
            <Stack align="center" mt={0.5} mb={1.5}>
              <Stack.Item grow>
                <Icon name="compass" mr={0.5} aria-hidden="true" />
                <Box as="span" bold>
                  {direction?.label ?? 'Не задано'}
                </Box>
              </Stack.Item>
              {!!can_configure && (
                <Stack.Item>
                  <Button icon="rotate-right" onClick={() => command('rotate')}>
                    Повернуть
                  </Button>
                </Stack.Item>
              )}
            </Stack>
            <OffsetControl
              label={`Офсет вдоль ${hangar ? 'края' : 'стены'}`}
              max={height - 1}
              value={offset}
              editable={!!can_configure}
              onChange={(value) => act('set_offset', { layout_key, value })}
            />
            <OffsetControl
              label="Офсет по глубине"
              max={max_depth_offset}
              value={depth_offset}
              editable={!!can_configure}
              onChange={(value) =>
                act('set_depth_offset', { layout_key, value })
              }
            />
            {!can_configure && (
              <Box color="label" mt={0.5}>
                {configured
                  ? 'Офсеты заданы на карте.'
                  : registered
                    ? 'Чтобы изменить офсеты, снимите площадку с регистрации.'
                    : 'Закрепите контроллер для настройки.'}
              </Box>
            )}
            <Box color="label" mt={1.5}>
              Начальный угол площадки
            </Box>
            <Box
              className="DockController__coordinates"
              color={anchor ? 'average' : 'bad'}
              mt={0.5}
            >
              {anchor ? `(${anchor.join(', ')})` : 'За пределами палубы'}
            </Box>
          </Section>
        </div>
        <Section>
          <Stack align="center" wrap="wrap">
            <Stack.Item>
              <Button icon="layer-group" onClick={() => command('preview')}>
                Подсветить на карте
              </Button>
            </Stack.Item>
            <Stack.Item grow>
              <Button icon="clipboard-check" onClick={() => command('check')}>
                Проверить площадку
              </Button>
            </Stack.Item>
            <Stack.Item>
              {registered ? (
                <Button.Confirm
                  key={layout_key}
                  icon="ban"
                  disabled={!!retiring}
                  confirmContent="Закрыть новые заходы?"
                  onClick={() => command('retire')}
                >
                  Снять с регистрации
                </Button.Confirm>
              ) : (
                <Button
                  color="good"
                  icon="check"
                  disabled={!can_register}
                  onClick={() => command('register')}
                >
                  Зарегистрировать
                </Button>
              )}
            </Stack.Item>
          </Stack>
          {currentReport && (
            <div className="DockController__report" role="status">
              <NoticeBox
                {...(currentReport.failed ? { danger: true } : { info: true })}
              >
                {currentReport.message}
              </NoticeBox>
            </div>
          )}
        </Section>
      </Window.Content>
    </Window>
  );
}

function OffsetControl({
  label,
  max,
  value,
  editable,
  onChange,
}: {
  label: string;
  max: number;
  value: number;
  editable: boolean;
  onChange: (value: number) => void;
}) {
  return (
    <div role="group" aria-label={label}>
      <Box color="label" mt={1}>
        {label}
      </Box>
      {editable ? (
        <>
          <Stack align="center" mt={0.5}>
            <Stack.Item>
              <button
                type="button"
                className="Button Button--color--default DockController__step"
                aria-label="Уменьшить офсет"
                disabled={value <= 0}
                onClick={() => onChange(Math.min(value - 1, max))}
              >
                <Icon name="minus" />
              </button>
            </Stack.Item>
            <Stack.Item>
              <NumberInput
                value={value}
                minValue={0}
                maxValue={max}
                step={1}
                width={3}
                onChange={onChange}
              />
            </Stack.Item>
            <Stack.Item>
              <button
                type="button"
                className="Button Button--color--default DockController__step"
                aria-label="Увеличить офсет"
                disabled={value >= max}
                onClick={() => onChange(value + 1)}
              >
                <Icon name="plus" />
              </button>
            </Stack.Item>
            <Stack.Item>
              <Button disabled={!value} onClick={() => onChange(0)}>
                Сбросить
              </Button>
            </Stack.Item>
          </Stack>
          <Box color="label" mt={0.5}>
            0–{max} кл.
          </Box>
        </>
      ) : (
        <Box bold mt={0.5}>
          {value} кл.
        </Box>
      )}
    </div>
  );
}

function DockPlan({
  angle,
  depthOffset,
  hangar,
  height,
  offset,
  width,
}: {
  angle: number;
  depthOffset: number;
  hangar: boolean;
  height: number;
  offset: number;
  width: number;
}) {
  const columns = width + (hangar ? 1 : 4) + depthOffset;
  const cellSize = Math.min(12, 176 / Math.max(columns, height));
  const consoleRow = height - offset;

  return (
    <>
      <div className="DockController__canvas" aria-hidden="true">
        <span className="DockController__north">
          <Icon name="caret-up" /> С
        </span>
        <div
          className="DockController__plan"
          style={{
            gridTemplateColumns: `repeat(${columns}, ${cellSize}px)`,
            gridTemplateRows: `repeat(${height}, ${cellSize}px)`,
            transform: `rotate(${angle}deg)`,
            backgroundSize: `${cellSize}px ${cellSize}px`,
          }}
        >
          <span
            className="DockController__hull"
            style={{ gridArea: `1 / 1 / -1 / ${width + 1}` }}
          />
          {!hangar && (
            <>
              <span
                className="DockController__gangway"
                style={{ gridArea: `1 / ${width + 1} / -1 / ${width + 2}` }}
              />
              <span
                className="DockController__wall"
                style={{ gridArea: `1 / ${width + 2} / -1 / ${width + 3}` }}
              />
            </>
          )}
          <span
            className="DockController__origin"
            style={{ gridArea: `${height} / 1` }}
          />
          {consoleRow >= 1 && consoleRow <= height && (
            <span
              className="DockController__console"
              style={{ gridArea: `${consoleRow} / ${columns}` }}
            />
          )}
        </div>
      </div>
      <div className="DockController__legend">
        <span>
          <i className="DockController__hull" />
          {hangar ? 'Настил' : 'Корпус'}
        </span>
        {!hangar && (
          <>
            <span>
              <i className="DockController__gangway" />
              Трап
            </span>
            <span>
              <i className="DockController__wall" />
              Стена
            </span>
          </>
        )}
        <span>
          <i className="DockController__origin" />
          Угол
        </span>
        <span>
          <i className="DockController__console" />
          Консоль
        </span>
      </div>
    </>
  );
}
