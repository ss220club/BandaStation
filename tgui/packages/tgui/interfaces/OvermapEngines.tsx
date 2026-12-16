import {
  Box,
  Button,
  NoticeBox,
  ProgressBar,
  Section,
  Table,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';

type Data = {
  missing?: BooleanLike;
  engines_running: BooleanLike;
  total: number;
  engines: {
    id: string;
    number: number;
    size: string;
    power: number;
    enabled: BooleanLike;
    integrity: number;
    status: string;
    thrust: number;
  }[];
};

export const OvermapEngines = () => {
  const { act, data } = useBackend<Data>();
  const engines = data.missing ? [] : (data.engines ?? []);
  const enabled = engines.filter((engine) => engine.enabled).length;
  const damaged = engines.filter((engine) => engine.integrity < 100).length;
  return (
    <Window width={700} height={engines.length ? 440 : 160}>
      <Window.Content className="ShipConsole" scrollable>
        <ShipConsoleHeader
          code="ENG-01"
          title="Маршевые двигатели"
          status={
            data.missing ? (
              'Нет связи'
            ) : (
              <Box color={data.engines_running ? 'good' : 'label'}>
                {data.engines_running ? 'Запущены' : 'Остановлены'}
              </Box>
            )
          }
        />
        {data.missing ? (
          <NoticeBox>Пульт не установлен на корабле</NoticeBox>
        ) : !engines.length ? (
          <NoticeBox>На корабле нет установленных сопел</NoticeBox>
        ) : (
          <>
            <dl className="ShipEngineering__readings">
              <div>
                <dt>Доступная тяга</dt>
                <dd>{data.total} %</dd>
              </div>
              <div>
                <dt>Включено сопел</dt>
                <dd>
                  {enabled} / {engines.length}
                </dd>
              </div>
              <div>
                <dt>Повреждено</dt>
                <dd data-warning={damaged > 0}>{damaged}</dd>
              </div>
            </dl>
            <Section title="Управление соплами">
              <Table>
                <Table.Row header>
                  <Table.Cell collapsing>№</Table.Cell>
                  <Table.Cell>Размер</Table.Cell>
                  <Table.Cell textAlign="center">Мощность</Table.Cell>
                  <Table.Cell>Состояние</Table.Cell>
                  <Table.Cell>Целостность</Table.Cell>
                  <Table.Cell textAlign="right">Тяга</Table.Cell>
                  <Table.Cell collapsing />
                </Table.Row>
                {engines.map((engine) => (
                  <Table.Row key={engine.id} className="candystripe">
                    <Table.Cell py={0.5} bold>
                      {engine.number}
                    </Table.Cell>
                    <Table.Cell>{engine.size}</Table.Cell>
                    <Table.Cell textAlign="center">{engine.power}</Table.Cell>
                    <Table.Cell
                      color={
                        !engine.enabled
                          ? 'label'
                          : !engine.thrust
                            ? 'bad'
                            : data.engines_running && engine.thrust < 100
                              ? 'average'
                              : undefined
                      }
                    >
                      {engine.status}
                    </Table.Cell>
                    <Table.Cell width="20%">
                      <ProgressBar
                        value={engine.integrity / 100}
                        ranges={{
                          good: [0.7, Infinity],
                          average: [0.3, 0.7],
                          bad: [-Infinity, 0.3],
                        }}
                      />
                    </Table.Cell>
                    <Table.Cell textAlign="right" collapsing>
                      {engine.thrust} %
                    </Table.Cell>
                    <Table.Cell collapsing>
                      <Button
                        {...{ role: 'button' }}
                        icon="power-off"
                        selected={!!engine.enabled}
                        aria-pressed={!!engine.enabled}
                        aria-label={`Сопло №${engine.number}`}
                        tooltip={
                          engine.enabled ? 'Отключить сопло' : 'Включить сопло'
                        }
                        onClick={() => act('toggle', { id: engine.id })}
                      >
                        {engine.enabled ? 'Вкл' : 'Выкл'}
                      </Button>
                    </Table.Cell>
                  </Table.Row>
                ))}
              </Table>
            </Section>
          </>
        )}
      </Window.Content>
    </Window>
  );
};
