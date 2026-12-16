import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen, within } from '@testing-library/react';

import * as actions from '../events/act';
import { gameDataAtom, resetStore, store } from '../events/store';
import { DockController } from './DockController';

const draft = {
  anchor: [132, 44, 1],
  can_configure: true,
  can_register: true,
  can_rename: true,
  depth_offset: 2,
  dock_class: 'S',
  dock_name: 'Контроллер причала S',
  facing: 1,
  height: 15,
  layout_key: 'draft:2',
  max_depth_offset: 20,
  offset: 2,
  status: 'Площадка ещё не зарегистрирована.',
  width: 7,
};

afterEach(resetStore);

it('requests an offset change for the layout shown in the console', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    store.set(gameDataAtom, draft);
    render(<DockController />);
    const row = within(
      screen.getByRole('group', { name: 'Офсет вдоль стены' }),
    );
    fireEvent.click(row.getByRole('button', { name: 'Увеличить офсет' }));
    expect(sendAct).toHaveBeenLastCalledWith('set_offset', {
      layout_key: 'draft:2',
      value: 3,
    });
    fireEvent.click(row.getByText('Сбросить'));
    expect(sendAct).toHaveBeenLastCalledWith('set_offset', {
      layout_key: 'draft:2',
      value: 0,
    });
  } finally {
    sendAct.mockRestore();
  }
});

it('requests a depth change independently of the offset along the wall', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    store.set(gameDataAtom, draft);
    render(<DockController />);
    const depth = within(
      screen.getByRole('group', { name: 'Офсет по глубине' }),
    );
    fireEvent.click(depth.getByRole('button', { name: 'Увеличить офсет' }));
    expect(sendAct).toHaveBeenLastCalledWith('set_depth_offset', {
      layout_key: 'draft:2',
      value: 3,
    });
  } finally {
    sendAct.mockRestore();
  }
});

it('locks layout controls for mapped docks and shows only current reports', () => {
  store.set(gameDataAtom, {
    ...draft,
    can_configure: false,
    can_register: false,
    configured: true,
    registered: true,
    report: { layout_key: 'old', message: 'Старая ошибка', failed: true },
  });
  render(<DockController />);
  expect(screen.getByText('Офсеты заданы на карте.')).toBeDefined();
  expect(screen.queryByRole('button', { name: 'Увеличить офсет' })).toBeNull();
  expect(screen.queryByText('Старая ошибка')).toBeNull();
  expect(screen.getByText('Подсветить на карте')).toBeDefined();
});

it('requires a new confirmation when the registered berth changes', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    const berth = {
      ...draft,
      can_configure: 0,
      can_register: 0,
      registered: 1,
      layout_key: 'slot:1',
    };
    store.set(gameDataAtom, berth);
    const view = render(<DockController />);
    fireEvent.click(screen.getByText('Снять с регистрации'));
    expect(screen.getByText('Закрыть новые заходы?')).toBeDefined();

    store.set(gameDataAtom, { ...berth, layout_key: 'slot:2' });
    view.rerender(<DockController />);
    fireEvent.click(screen.getByText('Снять с регистрации'));
    expect(sendAct).not.toHaveBeenCalled();
    fireEvent.click(screen.getByText('Закрыть новые заходы?'));
    expect(sendAct).toHaveBeenLastCalledWith('retire', {
      layout_key: 'slot:2',
    });
  } finally {
    sendAct.mockRestore();
  }
});
