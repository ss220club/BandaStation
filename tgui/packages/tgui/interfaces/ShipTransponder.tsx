import { Box, Button, Icon, NoticeBox } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';

type Data = {
  enabled: BooleanLike;
  transmitting: BooleanLike;
  callsign: string | null;
  faction: string | null;
};

export const ShipTransponder = () => {
  const { act, data } = useBackend<Data>();
  return (
    <Window width={390} height={232}>
      <Window.Content className="ShipConsole" scrollable>
        <ShipConsoleHeader
          code="ID-01"
          title="Судовой транспондер"
          status={
            <Box
              color={
                data.transmitting ? 'good' : data.enabled ? 'average' : 'label'
              }
            >
              <Icon name="tower-broadcast" mr={0.5} />
              {data.transmitting
                ? 'Передача'
                : data.enabled
                  ? 'Нет передачи'
                  : 'Отключён'}
            </Box>
          }
        />
        <dl className="ShipEngineering__readings">
          <div>
            <dt>Позывной</dt>
            <dd>{data.callsign || '—'}</dd>
          </div>
          <div>
            <dt>Принадлежность</dt>
            <dd>{data.faction || '—'}</dd>
          </div>
        </dl>
        {(!data.callsign || !data.faction) && (
          <NoticeBox>На плате нет полных регистрационных данных</NoticeBox>
        )}
        <Button
          {...{ role: 'button' }}
          fluid
          icon="power-off"
          selected={!!data.enabled}
          aria-pressed={!!data.enabled}
          onClick={() => act('toggle')}
        >
          {data.enabled ? 'Отключить ответчик' : 'Включить ответчик'}
        </Button>
      </Window.Content>
    </Window>
  );
};
