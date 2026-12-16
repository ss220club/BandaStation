import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';

import * as actions from '../events/act';
import { gameDataAtom, resetStore, store } from '../events/store';
import { OvermapFusionCore } from './OvermapFusionCore';

afterEach(resetStore);

const source = {
  active: true,
  auto: true,
  interlock: true,
  level: 100,
  max_level: 100,
  target: 100,
  output: 100,
  heat: 0,
  power: 165,
  fuel_flow: 2.6,
  injection_limit: 3.9,
  injection_max: 3.9,
  grid: true,
  batteries: [],
  fuel: [],
  exhaust_pressure: 100,
  room_temperature: 293,
  radiation: 0,
};

it('identifies electrical consumption and a real plasma leak', () => {
  store.set(gameDataAtom, { ...source, electric: true, leaking: true });
  render(<OvermapFusionCore />);
  expect(screen.getByText('Нагрев плазмы')).toBeDefined();
  expect(screen.getByText('Потребление:')).toBeDefined();
  expect(screen.getByText(/утечка плазмы/)).toBeDefined();
  expect(screen.queryByText('Впрыск трития:')).toBeNull();
});

it('retains fusion terminology for an existing reactor', () => {
  store.set(gameDataAtom, source);
  render(<OvermapFusionCore />);
  expect(screen.getByText('Впрыск трития:')).toBeDefined();
  expect(screen.getByText('Выработка:')).toBeDefined();
  expect(screen.queryByText('Потребление:')).toBeNull();
});

it('shows controls for the reactor selected at the console', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  store.set(gameDataAtom, {
    ...source,
    reactors: [
      { ...source, id: 'port', label: 'Левое ядро', active: true },
      { ...source, id: 'starboard', label: 'Правое ядро', active: false },
    ],
  });
  try {
    render(<OvermapFusionCore />);
    expect(screen.getByText('Остановить')).toBeDefined();
    fireEvent.click(screen.getByText('Правое ядро'));
    expect(screen.getByText('Запустить')).toBeDefined();
    expect(screen.queryByText('Остановить')).toBeNull();
    fireEvent.click(screen.getByText('Запустить'));
    expect(sendAct).toHaveBeenCalledWith('power', { reactor: 'starboard' });
  } finally {
    sendAct.mockRestore();
  }
});

it('displays the full manual setting of a fusion reactor', () => {
  store.set(gameDataAtom, {
    ...source,
    auto: false,
    level: 125,
    max_level: 150,
  });
  const { container } = render(<OvermapFusionCore />);
  expect(container.querySelector('.Slider')?.textContent).toContain('125');
});

it('blocks a hot restart without blocking shutdown at the same temperature', () => {
  const hot = {
    ...source,
    active: false,
    temperature: 150,
    trip_temperature: 150,
    critical_temperature: 220,
  };
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    store.set(gameDataAtom, hot);
    const view = render(<OvermapFusionCore />);
    fireEvent.click(screen.getByText('Запустить'));
    expect(sendAct).not.toHaveBeenCalled();
    store.set(gameDataAtom, { ...hot, active: true });
    view.rerender(<OvermapFusionCore />);
    fireEvent.click(screen.getByText('Остановить'));
    expect(sendAct).toHaveBeenCalledWith('power', undefined);
  } finally {
    sendAct.mockRestore();
  }
});
