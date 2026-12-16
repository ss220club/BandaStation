import { afterEach, expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';

import * as actions from '../../events/act';
import { gameDataAtom, resetStore, store } from '../../events/store';
import { PlanetSurvey } from './index';

afterEach(resetStore);

it('drops an interrupted probe launch and waits for the launcher to reload', () => {
  const sendAct = spyOn(actions, 'sendAct').mockImplementation(() => {});
  const update = (reload: number) =>
    store.set(gameDataAtom, {
      physics: {
        tiers: [0.3, 0.5, 0.7, 0.9],
        land: 0.5,
        probe_limit: 14,
        orbit_radius: 2,
        orbit_tilt: 30,
        power_spread: 60,
        drift_bend: 0.8,
        miss_reach: 1.15,
        path_points: 30,
        aim_limit: 2.4,
      },
      planet: {
        name: 'Kepler-1148 b',
        probes: 1,
        hits: [],
        flights: [],
        coverage: 0,
        reload,
      },
      archive_count: 0,
    });
  try {
    update(0);
    const view = render(<PlanetSurvey />);
    const field = screen.getByLabelText('Поле запуска зондов');
    Object.assign(field, {
      getScreenCTM: () => ({ a: 100, d: 100, e: 250, f: 250 }),
    });
    const press = () =>
      fireEvent.mouseDown(field, { button: 0, clientX: 275, clientY: 200 });
    const release = () => fireEvent.mouseUp(field, { button: 0 });
    fireEvent.mouseDown(field, {
      button: 0,
      altKey: true,
      clientX: 275,
      clientY: 200,
    });
    release();
    press();
    fireEvent.blur(window);
    release();
    press();
    update(3);
    view.rerender(<PlanetSurvey />);
    release();
    press();
    release();
    expect(sendAct).not.toHaveBeenCalled();

    update(0);
    view.rerender(<PlanetSurvey />);
    press();
    release();
    expect(sendAct).toHaveBeenCalledWith('launch', {
      x: 0.25,
      y: 0.5,
      power: expect.any(Number),
      back: false,
    });
  } finally {
    sendAct.mockRestore();
  }
});
