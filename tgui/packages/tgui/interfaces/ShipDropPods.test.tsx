import { afterEach, expect, it } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';
import fixture from 'tgui-dev-server/preview/fixtures/space-navigation.json';

import { gameDataAtom, resetStore, store } from '../events/store';
import { ShipDropPods } from './ShipDropPods';

afterEach(resetStore);

it('does not silently switch to another pod if the selected bay disappears', () => {
  const update = (numbers: number[]) =>
    store.set(gameDataAtom, {
      ...fixture.data,
      launch_ready: 1,
      launch_range: 1600,
      flights: [],
      drop_sites: [],
      launchers: numbers.map((number) => ({
        id: `bay-${number}`,
        number,
        operational: 1,
        has_pod: 1,
        loaded: 1,
      })),
    });
  update([2, 1]);
  const view = render(<ShipDropPods />);
  const selected = (number: number) =>
    screen
      .getByText(`Установка №${number}`)
      .closest('[aria-pressed]')
      ?.getAttribute('aria-pressed');
  expect(selected(1)).toBe('true');
  fireEvent.click(screen.getByText('Установка №2'));
  expect(selected(2)).toBe('true');
  update([1]);
  view.rerender(<ShipDropPods />);
  expect(selected(1)).toBe('false');
  expect(screen.getByText(/Выбранная установка отключена/)).toBeDefined();
  fireEvent.click(screen.getByText('Установка №1'));
  expect(selected(1)).toBe('true');
});
