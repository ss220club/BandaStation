import {
  Box,
  Button,
  LabeledList,
  NoticeBox,
  ProgressBar,
  Section,
} from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';

export const PortableGenerator = (props) => {
  const { act, data } = useBackend();
  const { stack_percent, ship_generator: ship } = data;
  const stackPercentState =
    (stack_percent > 50 && 'good') ||
    (stack_percent > 15 && 'average') ||
    'bad';
  return (
    <Window width={ship ? 470 : 450} height={ship ? 510 : 340}>
      <Window.Content scrollable className={ship ? 'ShipConsole' : undefined}>
        {!!ship && (
          <ShipConsoleHeader
            code="GEN-01"
            title="Корабельный генератор"
            status={data.active ? data.power_output : 'Остановлен'}
          />
        )}
        {!data.anchored && (
          <NoticeBox>
            {ship ? 'Генератор не закреплён.' : 'Generator not anchored.'}
          </NoticeBox>
        )}
        {!!ship && (
          <Section title="Корабельный режим">
            <Button
              role="button"
              selected={data.auto_mode}
              onClick={() => act('ship_auto')}
            >
              {data.auto_mode ? 'Авто · до 200 кВт' : 'Ручной режим'}
            </Button>
            <Button
              role="button"
              selected={data.overload}
              disabled={
                !data.overload &&
                (data.tripped || (data.interlock && data.current_heat > 50))
              }
              onClick={() => act('ship_overload')}
            >
              Перегрузка · 300 кВт
            </Button>
            <Button
              role="button"
              selected={data.interlock}
              color={data.interlock ? undefined : 'bad'}
              onClick={() => act('ship_interlock')}
            >
              {data.interlock ? 'Защита включена' : 'Защита отключена'}
            </Button>
            <Box mt={1}>
              <ProgressBar
                value={data.current_heat}
                maxValue={data.interlock ? 120 : 300}
                color={
                  data.tripped || data.current_heat >= 120
                    ? 'bad'
                    : data.current_heat >= 100
                      ? 'average'
                      : 'teal'
                }
              >
                Нагрев · {Math.round(data.current_heat)} %
              </ProgressBar>
            </Box>
            {!!data.tripped && (
              <NoticeBox danger>
                Остановка по перегреву. Для повторного пуска дождитесь
                охлаждения до 50 %.
              </NoticeBox>
            )}
            {!data.interlock && (
              <NoticeBox danger>
                Защита отключена. Предельный перегрев приведёт к взрыву.
              </NoticeBox>
            )}
          </Section>
        )}
        <Section title={ship ? 'Состояние и топливо' : 'Status'}>
          <LabeledList>
            <LabeledList.Item label={ship ? 'Питание' : 'Power switch'}>
              <Button
                icon={data.active ? 'power-off' : 'times'}
                onClick={() => act('toggle_power')}
                disabled={!data.ready_to_boot}
              >
                {ship
                  ? data.active
                    ? 'Остановить'
                    : 'Запустить'
                  : data.active
                    ? 'On'
                    : 'Off'}
              </Button>
            </LabeledList.Item>
            <LabeledList.Item
              label={
                ship
                  ? `${data.sheet_name} · листы`
                  : `${data.sheet_name} sheets`
              }
            >
              <Box inline color={stackPercentState}>
                {data.sheets}
              </Box>
              {data.sheets >= 1 && (
                <Button
                  ml={1}
                  icon="eject"
                  disabled={data.active}
                  onClick={() => act('eject')}
                >
                  {ship ? 'Выгрузить' : 'Eject'}
                </Button>
              )}
            </LabeledList.Item>
            <LabeledList.Item
              label={ship ? 'Остаток текущего листа' : 'Current sheet level'}
            >
              <ProgressBar
                value={data.stack_percent / 100}
                ranges={{
                  good: [0.1, Infinity],
                  average: [0.01, 0.1],
                  bad: [-Infinity, 0.01],
                }}
              />
            </LabeledList.Item>
            {!ship && (
              <LabeledList.Item label="Heat level">
                {data.current_heat < 100 ? (
                  <Box inline color="good">
                    Nominal
                  </Box>
                ) : data.current_heat < 200 ? (
                  <Box inline color="average">
                    Caution
                  </Box>
                ) : (
                  <Box inline color="bad">
                    DANGER
                  </Box>
                )}
              </LabeledList.Item>
            )}
          </LabeledList>
        </Section>
        <Section title={ship ? 'Электросеть' : 'Output'}>
          <LabeledList>
            <LabeledList.Item label={ship ? 'Выработка' : 'Current output'}>
              {data.power_output}
            </LabeledList.Item>
            <LabeledList.Item label={ship ? 'Регулировка' : 'Adjust output'}>
              <Button
                icon="minus"
                aria-label={ship ? 'Уменьшить мощность' : undefined}
                role={ship ? 'button' : undefined}
                disabled={ship && data.auto_mode}
                onClick={() => act(ship ? 'ship_lower_power' : 'lower_power')}
              >
                {data.power_generated}
              </Button>
              <Button
                icon="plus"
                aria-label={ship ? 'Увеличить мощность' : undefined}
                role={ship ? 'button' : undefined}
                disabled={ship && data.auto_mode}
                onClick={() => act(ship ? 'ship_higher_power' : 'higher_power')}
              >
                {data.power_generated}
              </Button>
              {!!ship && !data.auto_mode && (
                <Box inline ml={1}>
                  Задание: {data.manual_percent} %
                </Box>
              )}
            </LabeledList.Item>
            <LabeledList.Item
              label={ship ? 'Доступная мощность' : 'Power available'}
            >
              <Box inline color={!data.connected && 'bad'}>
                {data.connected
                  ? data.power_available
                  : ship
                    ? 'Нет подключения'
                    : 'Unconnected'}
              </Box>
            </LabeledList.Item>
          </LabeledList>
        </Section>
      </Window.Content>
    </Window>
  );
};
