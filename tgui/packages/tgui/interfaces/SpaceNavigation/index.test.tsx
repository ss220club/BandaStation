import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';
import fixture from 'tgui-dev-server/preview/fixtures/space-navigation.json';

import * as actions from '../../events/act';
import { gameDataAtom, resetStore, store } from '../../events/store';
import { descentPlot } from './Descent';
import { SpaceNavigation } from './index';
import type { NavigationData } from './types';

afterEach(resetStore);

it('shows and clears the navigation radar lock on an open helm chart', () => {
  const contact = fixture.data.ship_contacts[0];
  const chart = { ...fixture.data, target_lock: null };
  store.set(gameDataAtom, chart);
  const view = render(<SpaceNavigation />);

  const marker = screen.getByRole('button', {
    name: new RegExp(`^Контакт ${contact.id} ·`),
  });
  expect(marker.textContent).not.toContain('ЗАХВАТ');
  store.set(gameDataAtom, { ...chart, target_lock: contact });
  view.rerender(<SpaceNavigation />);
  expect(marker.classList.contains('is-locked')).toBe(true);
  expect(marker.textContent).toContain('ЗАХВАТ');
  store.set(gameDataAtom, chart);
  view.rerender(<SpaceNavigation />);
  expect(marker.classList.contains('is-locked')).toBe(false);
  expect(marker.textContent).not.toContain('ЗАХВАТ');
});

it('shows signed velocity along both hull axes at high speed', () => {
  store.set(gameDataAtom, {
    ...fixture.data,
    au_scale: 0.001,
    course: 90,
    vx: 300,
    vy: 150,
    speed: Math.hypot(300, 150),
  });
  render(<SpaceNavigation />);

  const forward = screen.getByRole('meter', { name: 'Продольная скорость' });
  const side = screen.getByRole('meter', { name: 'Поперечная скорость' });
  expect(Number(forward.getAttribute('aria-valuenow'))).toBeGreaterThan(100);
  expect(Number(side.getAttribute('aria-valuenow'))).toBeLessThan(-50);
  expect(forward.getAttribute('aria-valuetext')).toContain('Вперёд');
  expect(side.getAttribute('aria-valuetext')).toContain('Влево');
});

it('requests spin damping even with no linear speed or main drive', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    const data = {
      ...fixture.data,
      speed: 0,
      angular_velocity: -8,
      engines_running: false,
    };
    store.set(gameDataAtom, data);
    const view = render(<SpaceNavigation />);
    const stabilize = screen.getByRole('button', { name: 'Гашение вращения' });
    fireEvent.click(stabilize);
    expect(sendAct).toHaveBeenLastCalledWith('stabilize');
    store.set(gameDataAtom, { ...data, stabilizing: true });
    view.rerender(<SpaceNavigation />);
    expect(stabilize.getAttribute('aria-pressed')).toBe('true');
  } finally {
    sendAct.mockRestore();
  }
});

it('releases held orders on pointer up or loss of focus', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    store.set(gameDataAtom, { ...fixture.data, throttle: 0 });
    render(<SpaceNavigation />);

    fireEvent.pointerDown(screen.getByLabelText('Тяга вперёд'), {
      button: 0,
      pointerId: 1,
    });
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      forward: 1,
      side: 0,
      yaw: 0,
      button: true,
    });

    fireEvent.keyDown(document.body, { code: 'KeyA', key: 'ф' });
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      forward: 1,
      side: -1,
      yaw: 0,
      button: false,
    });

    fireEvent.pointerUp(document.body, { button: 0, pointerId: 1 });
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      forward: 0,
      side: -1,
      yaw: 0,
      button: false,
    });

    fireEvent.blur(window);
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      forward: 0,
      side: 0,
      yaw: 0,
      button: false,
    });

    fireEvent.click(screen.getByRole('tab', { name: 'КОНТАКТЫ' }));
    expect(sendAct).toHaveBeenLastCalledWith('interface_click');
  } finally {
    sendAct.mockRestore();
  }
});

it('drags through neutral and releases only the captured axis when capture is lost', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    store.set(gameDataAtom, fixture.data);
    render(<SpaceNavigation />);
    const lever = screen.getByLabelText('Рычаг продольной тяги');
    Object.assign(lever, {
      getBoundingClientRect: () => new DOMRect(0, 0, 100, 100),
      setPointerCapture() {},
      hasPointerCapture: () => true,
    });
    const drag = (clientY: number) =>
      fireEvent.pointerMove(lever, { pointerId: 1, clientY, buttons: 1 });
    fireEvent.pointerDown(screen.getByLabelText('Тяга вперёд'), {
      pointerId: 1,
      button: 0,
      altKey: true,
    });
    drag(10);
    expect(sendAct).not.toHaveBeenCalled();
    fireEvent.keyDown(document.body, { code: 'KeyD' });
    sendAct.mockClear();
    fireEvent.pointerDown(lever, { pointerId: 1, clientY: 50, button: 0 });
    drag(15);
    drag(10);
    drag(50);
    drag(90);
    fireEvent.lostPointerCapture(lever, { pointerId: 1 });
    drag(10);
    expect(sendAct.mock.calls).toEqual(
      [1, 0, -1, 0].map((forward) => [
        'manual_helm',
        { forward, side: 1, yaw: 0, button: !!forward },
      ]),
    );
    fireEvent.keyUp(document.body, { code: 'KeyD' });
  } finally {
    sendAct.mockRestore();
  }
});

it('blocks cruise thrust on keys and buttons without disabling steering or stop', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    store.set(gameDataAtom, {
      ...fixture.data,
      cruise: { phase: 2 },
      flight_assist: true,
    });
    render(<SpaceNavigation />);
    const forward = screen.getByLabelText('Тяга вперёд');
    const reverse = screen.getByLabelText('Торможение удержанием');
    expect(forward.classList.contains('Button--disabled')).toBe(true);
    expect(reverse.classList.contains('Button--disabled')).toBe(true);
    for (const code of ['KeyW', 'KeyS', 'ArrowUp', 'ArrowDown']) {
      fireEvent.keyDown(document.body, { code });
      fireEvent.keyUp(document.body, { code });
    }
    fireEvent.pointerDown(reverse, { button: 0, pointerId: 1 });
    fireEvent.keyDown(forward, { key: 'Enter' });
    expect(sendAct).not.toHaveBeenCalled();

    fireEvent.keyDown(document.body, { code: 'KeyQ' });
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      forward: 0,
      side: 0,
      yaw: -1,
      button: false,
    });
    fireEvent.keyDown(document.body, { key: ' ' });
    expect(sendAct).toHaveBeenLastCalledWith('stop');
  } finally {
    sendAct.mockRestore();
  }
});

it('renews only the axes that survive a cruise transition', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  const intervals = spyOn(window, 'setInterval');
  try {
    const setPhase = (phase: number) =>
      store.set(gameDataAtom, {
        ...fixture.data,
        cruise: { phase },
        flight_assist: true,
      });
    setPhase(0);
    const view = render(<SpaceNavigation />);
    const changePhase = (phase: number) => {
      setPhase(phase);
      view.rerender(<SpaceNavigation />);
    };
    const renew = intervals.mock.calls.find(([, ms]) => ms === 250)?.[0];
    if (typeof renew !== 'function') throw new Error('Missing helm timer');
    const released = { forward: 0, side: 0, yaw: 0, button: false };

    fireEvent.keyDown(document.body, { code: 'KeyA' });
    changePhase(1);
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', released);
    fireEvent.keyDown(document.body, { code: 'KeyS' });
    fireEvent.keyDown(document.body, { code: 'KeyD' });
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      ...released,
      forward: -1,
      side: 1,
    });
    changePhase(2);
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      ...released,
      side: 1,
    });
    renew();
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', { renew: true });

    changePhase(3);
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', released);
    sendAct.mockClear();
    fireEvent.keyDown(document.body, { code: 'KeyQ' });
    fireEvent.pointerDown(screen.getByLabelText('Поворот влево'), {
      button: 0,
      pointerId: 1,
    });
    renew();
    changePhase(4);
    renew();
    expect(sendAct).not.toHaveBeenCalled();

    fireEvent.keyDown(document.body, { code: 'KeyW' });
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      ...released,
      forward: 1,
    });
    fireEvent.keyUp(document.body, { code: 'KeyW' });

    // A natural cruise timeout skips forced braking but still drops the helm.
    changePhase(0);
    changePhase(1);
    changePhase(2);
    fireEvent.keyDown(document.body, { code: 'KeyE' });
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', {
      ...released,
      yaw: 1,
    });
    changePhase(4);
    expect(sendAct).toHaveBeenLastCalledWith('manual_helm', released);
    sendAct.mockClear();
    renew();
    expect(sendAct).not.toHaveBeenCalled();
  } finally {
    intervals.mockRestore();
    sendAct.mockRestore();
  }
});

it('approaches the inspected person and docks only to their own rescue site', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  try {
    const human = { kind: 'human', name: 'Человек', dead: 0 };
    store.set(gameDataAtom, {
      ...fixture.data,
      control_revision: 17,
      can_approach_biosignature: 1,
      can_dock: 1,
      selected: 'rescue-site',
      selected_biosignature: 8,
      rescue_bearing: {
        contact_id: 8,
        exit: 'Выход с середины восточного борта',
        route: '12 кл. на восток и 25 кл. на север',
      },
      ship_contacts: [
        { id: 7, x: 805, y: 420, age: 1, mode: 'active', fauna: human },
        {
          id: 8,
          x: 820,
          y: 400,
          age: 2,
          mode: 'active',
          fauna: { ...human, dead: 1 },
        },
      ],
    });
    render(<SpaceNavigation />);

    fireEvent.click(screen.getByLabelText('Биосигнатура 7 · Человек · жив'));
    expect(screen.queryByText('Пеленг на цель')).toBeNull();
    fireEvent.click(screen.getByText('Подлететь'));
    expect(sendAct).toHaveBeenLastCalledWith('approach_biosignature', {
      value: 7,
      revision: 17,
    });
    expect(
      screen
        .getByLabelText('Стыковка недоступна')
        .classList.contains('Button--disabled'),
    ).toBe(true);

    fireEvent.click(screen.getByLabelText('Биосигнатура 8 · Человек · мёртв'));
    expect(screen.getByText('12 кл. на восток и 25 кл. на север')).toBeTruthy();
    fireEvent.click(screen.getByLabelText('Стыковка с зоной спасения'));
    expect(sendAct).toHaveBeenLastCalledWith('dock', { value: 'rescue-site' });
  } finally {
    sendAct.mockRestore();
  }
});

it('starts the plotted entry only at the announced atmospheric cue', () => {
  const approach: NonNullable<NavigationData['approach']> = {
    elapsed: 0,
    duration: 170,
    departing: false,
    site: 'Test planet',
    scene: 'planet',
    biome: null,
    loading: true,
    planet_timing: {
      orbit_duration: 120,
      descent_start: null,
      entry_start: null,
      entry_end: null,
      liftoff: null,
      ascent_cloud: null,
      ascent_orbit: null,
    },
  };

  const loading = descentPlot(approach, 145);
  expect(loading.heat).toBe(0);
  expect(loading.countdown).toBe(false);
  expect(loading.flown).toBeGreaterThan(descentPlot(approach, 120).flown);

  approach.planet_timing!.descent_start = 145;
  approach.planet_timing!.entry_start = 148;
  approach.planet_timing!.entry_end = 154;
  expect(descentPlot(approach, 145).flown).toBe(loading.flown);
  expect(descentPlot(approach, 147).heat).toBe(0);
  expect(descentPlot(approach, 151).heat).toBe(1);
  expect(descentPlot(approach, 154).heat).toBe(0);
});
