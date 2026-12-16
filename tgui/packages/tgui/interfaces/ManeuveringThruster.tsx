import { Box, NoticeBox, ProgressBar } from 'tgui-core/components';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';

const statusLabels = {
  ready: 'Готов',
  unpowered: 'Нет питания',
  maintenance: 'Обслуживание',
  broken: 'Неисправен',
  unmounted: 'Вне корабля',
};

const directions: Record<number, string> = {
  1: '↑ Север',
  2: '↓ Юг',
  4: '→ Восток',
  8: '← Запад',
};

type Data = {
  status: keyof typeof statusLabels;
  integrity: number;
  max_integrity: number;
  direction: number;
};

export function ManeuveringThruster() {
  const { data } = useBackend<Data>();
  const { status, integrity, max_integrity, direction } = data;
  return (
    <Window width={380} height={232}>
      <Window.Content className="ShipConsole" scrollable>
        <ShipConsoleHeader
          code="RCS-01"
          title="Маневровый двигатель"
          status={
            <Box
              color={
                status === 'ready'
                  ? 'good'
                  : status === 'broken'
                    ? 'bad'
                    : 'average'
              }
            >
              {statusLabels[status]}
            </Box>
          }
        />
        <dl className="ShipEngineering__readings">
          <div>
            <dt>Выхлоп</dt>
            <dd>{directions[direction] || '—'}</dd>
          </div>
          <div>
            <dt>Целостность</dt>
            <dd>
              {integrity} / {max_integrity}
            </dd>
          </div>
        </dl>
        <ProgressBar
          value={integrity / max_integrity}
          ranges={{
            good: [0.7, Infinity],
            average: [0.3, 0.7],
            bad: [-Infinity, 0.3],
          }}
        />
        {status === 'maintenance' && (
          <NoticeBox mt={1}>Панель обслуживания открыта</NoticeBox>
        )}
      </Window.Content>
    </Window>
  );
}
