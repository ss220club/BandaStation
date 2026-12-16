import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';

import * as actions from '../events/act';
import { gameDataAtom, resetStore, store } from '../events/store';
import { StationShuttleDispatch } from './StationShuttleDispatch';

afterEach(resetStore);

const raven = { id: 'raven', name: 'Raven', ship_class: 'M', price: 15000 };
const berth = {
  id: 'm1',
  name: 'М-1',
  dock_class: 'M',
  status: 'free',
  compatible_offers: ['raven'],
};
const dispatch = {
  available: 1,
  delivery_seconds: 300,
  offers: [raven],
  budgets: [
    { id: 'eng', name: 'Инженерия', available: 3000 },
    { id: 'cargo', name: 'Снабжение', available: 18000 },
  ],
  docks: [
    {
      id: 's1',
      name: 'S-1',
      dock_class: 'S',
      status: 'free',
      compatible_offers: [],
    },
    berth,
  ],
};

const button = (name: RegExp) => screen.getByRole('button', { name });

function chooseRaven(data = dispatch) {
  store.set(gameDataAtom, data);
  const view = render(<StationShuttleDispatch />);
  fireEvent.click(button(/Raven/i));
  fireEvent.click(button(/Выбрать причал «М-1»/));
  return view;
}

it('submits one paid order even if the berth is clicked again before the reply', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    const view = chooseRaven();
    fireEvent.click(button(/Снабжение/i));
    fireEvent.click(button(/Заказать/i));
    expect(button(/Raven/i).hasAttribute('disabled')).toBe(true);
    expect(button(/Инженерия/i).hasAttribute('disabled')).toBe(true);
    fireEvent.click(button(/Выбрать причал «М-1»/));
    fireEvent.click(button(/Заказать/i));
    expect(sendAct).toHaveBeenCalledTimes(1);
    expect(sendAct).toHaveBeenCalledWith('order', {
      offer_id: 'raven',
      dock_id: 'm1',
      budget_id: 'cargo',
      expected_price: 15000,
      request_id: 1,
    });
    store.set(gameDataAtom, {
      ...dispatch,
      order_result: { id: 1, failed: 0, message: 'Заказ принят.' },
    });
    view.rerender(<StationShuttleDispatch />);
    expect(screen.getByText('Заказ принят.')).toBeDefined();
    expect(button(/Raven/i).hasAttribute('disabled')).toBe(false);
  } finally {
    sendAct.mockRestore();
  }
});

it('dispatches the free Raven without a payment account', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    chooseRaven({ ...dispatch, budgets: [], offers: [{ ...raven, price: 0 }] });
    fireEvent.click(button(/Вызвать бесплатно/i));
    expect(sendAct).toHaveBeenCalledWith('order', {
      offer_id: 'raven',
      dock_id: 'm1',
      budget_id: undefined,
      expected_price: 0,
      request_id: 1,
    });
  } finally {
    sendAct.mockRestore();
  }
});

it('allows only a compatible berth and an account with enough credits', () => {
  chooseRaven();
  expect(
    screen.queryByRole('button', { name: /Выбрать причал «S-1»/ }),
  ).toBeNull();
  fireEvent.click(button(/Инженерия/i));
  expect(button(/Заказать/i).hasAttribute('disabled')).toBe(true);
  expect(screen.getByText(/не хватает/)).toBeDefined();
  fireEvent.click(button(/Снабжение/i));
  expect(button(/Заказать/i).hasAttribute('disabled')).toBe(false);
});

it.each([
  'berth',
  'price',
])('blocks a stale order when the %s changes', (field) => {
  const view = chooseRaven();
  fireEvent.click(button(/Снабжение/i));
  expect(button(/Заказать/i).hasAttribute('disabled')).toBe(false);
  const update =
    field === 'berth'
      ? { docks: [{ ...berth, status: 'occupied' }] }
      : { offers: [{ ...raven, price: 0 }] };
  store.set(gameDataAtom, { ...dispatch, ...update });
  view.rerender(<StationShuttleDispatch />);
  expect(button(/Заказать|Вызвать бесплатно/i).hasAttribute('disabled')).toBe(
    true,
  );
});
