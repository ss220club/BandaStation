import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';

import * as actions from '../events/act';
import { gameDataAtom, resetStore, store } from '../events/store';
import { StationTrafficControl } from './StationTrafficControl';

afterEach(resetStore);

const traffic = {
  sector: 'Эпсилон Эридана',
  target: 'Трурль',
  epsilon_locked: 0,
  lockdown: null,
  docks: [
    { id: 'm1', name: 'М-1', dock_class: 'M', status: 'free' },
    { id: 'm2', name: 'М-2', dock_class: 'M', status: 'free' },
  ],
  requests: [
    {
      ship_id: 'raven',
      token: 'request:1',
      ship: 'Raven',
      ship_class: 'medium',
      approved: 0,
      seconds_left: 45,
      compatible_docks: ['m2'],
    },
  ],
};

it('assigns the selected compatible berth to the displayed request', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    store.set(gameDataAtom, traffic);
    render(<StationTrafficControl />);
    expect(screen.queryByRole('option', { name: /М-1/ })).toBeNull();
    expect(screen.queryByText('Поднять гермозатворы')).toBeNull();
    fireEvent.change(screen.getByRole('combobox'), { target: { value: 'm2' } });
    fireEvent.click(screen.getByRole('button', { name: /Назначить причал/ }));
    expect(sendAct).toHaveBeenLastCalledWith('approve', {
      ship_id: 'raven',
      token: 'request:1',
      dock_id: 'm2',
    });
  } finally {
    sendAct.mockRestore();
  }
});

it('hides the previous traffic data under Epsilon and restores the station view on release', () => {
  const station = {
    ...traffic,
    target: 'Кибериада',
    lockdown: { total: 3, closed: 3, can_lift: 1 },
  };
  store.set(gameDataAtom, station);
  const view = render(<StationTrafficControl />);
  store.set(gameDataAtom, { ...station, epsilon_locked: 1 });
  view.rerender(<StationTrafficControl />);
  expect(screen.getByText('Управление стыковкой приостановлено')).toBeDefined();
  expect(screen.queryByText('Кибериада')).toBeNull();
  expect(screen.queryByText('Эпсилон Эридана')).toBeNull();
  expect(screen.queryByText('Raven')).toBeNull();
  expect(screen.queryByText('Поднять гермозатворы')).toBeNull();

  store.set(gameDataAtom, station);
  view.rerender(<StationTrafficControl />);
  expect(screen.getByText('Кибериада')).toBeDefined();
  expect(screen.getByText('Raven')).toBeDefined();
  expect(screen.getByText('Поднять гермозатворы')).toBeDefined();
});
