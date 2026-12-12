import { describe, it, spyOn } from 'bun:test';
import assert from 'node:assert/strict';
import { act, fireEvent, render, screen } from '@testing-library/react';
import { storage } from 'common/storage';
import * as actions from '../../events/act';
import { configAtom, store } from '../../events/store';
import { NeuralShell } from './NeuralOS';

async function checkLatePreference(changeByUser: boolean) {
  const previousConfig = store.get(configAtom);
  const previousMatchMedia = Object.getOwnPropertyDescriptor(
    window,
    'matchMedia',
  );
  Object.defineProperty(window, 'matchMedia', {
    configurable: true,
    value: () => ({
      matches: false,
      addEventListener() {},
      removeEventListener() {},
    }),
  });
  store.set(configAtom, {
    client: { ckey: 'preferences-test', address: '', computer_id: '' },
    interface: { name: 'test', layout: 'default' },
    refreshing: 0,
    status: 2,
    title: 'Test',
    user: { name: 'Test', observer: 0 },
    window: {
      fancy: 1,
      key: 'preferences',
      locked: 0,
      scale: 0,
      size: [700, 600],
    },
  });
  let resolvePreference: (value: string) => void = () => {};
  const get = spyOn(storage, 'get').mockImplementation((key) =>
    key.startsWith('aiOS-effects-v1:')
      ? new Promise<string>((resolve) => {
          resolvePreference = resolve;
        })
      : Promise.resolve(undefined),
  );
  const set = spyOn(storage, 'set').mockResolvedValue(undefined);
  const view = render(<NeuralShell application="Проверка настроек" />);
  try {
    await act(async () => {
      await new Promise((resolve) => window.setTimeout(resolve, 1550));
    });
    fireEvent.click(screen.getByRole('button', { name: 'Настройки экрана' }));
    const animations = screen.getByRole<HTMLSelectElement>('combobox', {
      name: 'Анимации',
    });
    assert.equal(animations.value, 'soft');
    if (changeByUser) {
      fireEvent.change(animations, { target: { value: 'off' } });
    }
    await act(async () => resolvePreference(changeByUser ? 'full' : 'off'));
    assert.equal(animations.value, 'off');
  } finally {
    view.unmount();
    get.mockRestore();
    set.mockRestore();
    store.set(configAtom, previousConfig);
    if (previousMatchMedia) {
      Object.defineProperty(window, 'matchMedia', previousMatchMedia);
    } else {
      Reflect.deleteProperty(window, 'matchMedia');
    }
  }
}

describe('Поздняя загрузка настроек NT OS', () => {
  it('применяет сохранённое значение после временного fallback', async () => {
    await checkLatePreference(false);
  });
  it('сохраняет новый выбор игрока при позднем ответе хранилища', async () => {
    await checkLatePreference(true);
  });
});

describe('Цветовая схема NT/OS', () => {
  it('отправляет личный выбор и использует цвета приборов из ответа сервера', async () => {
    const previous = store.get(configAtom);
    const config = {
      ...previous,
      client: { ckey: 'palette-test', address: '', computer_id: '' },
      neural_startup: null,
    };
    const blue = {
      id: 'blue',
      core: '#88c8ff',
      cpu: '#6aaff3',
      ram: '#62c5c8',
    } as const;
    const green = {
      id: 'green',
      core: '#b6db9e',
      cpu: '#75c981',
      ram: '#d1d482',
    } as const;
    store.set(configAtom, {
      ...config,
      neural_palette: blue,
    });
    const actOnServer = spyOn(actions, 'sendAct');
    try {
      const first = render(<NeuralShell application="Ресурсы" />);
      const gear = first.getByRole('button', { name: 'Настройки экрана' });
      assert.equal(gear.textContent, '');
      fireEvent.click(gear);
      const palette = screen.getByRole<HTMLSelectElement>('combobox', {
        name: 'Цветовая схема',
      });
      assert.equal(palette.value, 'blue');
      assert.equal(palette.options.length, 5);
      fireEvent.change(palette, { target: { value: 'green' } });
      assert.deepEqual(actOnServer.mock.calls, [
        ['set_neural_palette', { palette: 'green' }],
      ]);
      store.set(configAtom, { ...config, neural_palette: green });
      first.rerender(<NeuralShell application="Ресурсы" />);
      const shell = first.container.firstElementChild as HTMLElement;
      assert.ok(shell.classList.contains('AiOS--green'));
      assert.equal(
        shell.style.getPropertyValue('--neural-meter-cpu'),
        green.cpu,
      );
      assert.equal(
        shell.style.getPropertyValue('--neural-meter-ram'),
        green.ram,
      );
      first.unmount();

      store.set(configAtom, {
        ...config,
        client: { ...config.client, ckey: 'palette-other-player' },
        neural_palette: blue,
      });
      const next = render(<NeuralShell application="Консоль роботехника" />);
      fireEvent.click(next.getByRole('button', { name: 'Настройки экрана' }));
      assert.equal(
        screen.getByRole<HTMLSelectElement>('combobox', {
          name: 'Цветовая схема',
        }).value,
        'blue',
      );
      assert.ok(
        next.container.firstElementChild?.classList.contains('AiOS--blue'),
      );
      next.unmount();
    } finally {
      actOnServer.mockRestore();
      store.set(configAtom, previous);
    }
  });

  it('предлагает серверу перенести старый выбор только до сохранения личной палитры', async () => {
    const previous = store.get(configAtom);
    const config = {
      ...previous,
      client: { ckey: 'legacy-palette', address: '', computer_id: '' },
      neural_startup: null,
      neural_palette: {
        id: 'blue',
        core: '#88c8ff',
        cpu: '#6aaff3',
        ram: '#62c5c8',
        import_legacy: 1,
      },
    } as const;
    store.set(configAtom, config);
    const get = spyOn(storage, 'get').mockImplementation(async (key) =>
      key === 'aiOS-palette:legacy-palette' ? 'graphite' : undefined,
    );
    const actOnServer = spyOn(actions, 'sendAct');
    try {
      const view = render(<NeuralShell application="Законы" />);
      await act(async () => {});
      assert.deepEqual(actOnServer.mock.calls, [
        ['set_neural_palette', { palette: 'graphite', import_legacy: 1 }],
      ]);
      store.set(configAtom, {
        ...config,
        neural_palette: { ...config.neural_palette, import_legacy: 0 },
      });
      view.rerender(<NeuralShell application="Законы" />);
      await act(async () => {});
      assert.equal(actOnServer.mock.calls.length, 1);
      view.unmount();
    } finally {
      get.mockRestore();
      actOnServer.mockRestore();
      store.set(configAtom, previous);
    }
  });
});

describe('Общий запуск NT/OS', () => {
  it('показывает запуск по метке сервера и сразу открывает следующее приложение', async () => {
    const previous = store.get(configAtom);
    const config = {
      ...previous,
      client: { ckey: 'boot-test', address: '', computer_id: '' },
    };
    const first = 'test-ntos-startup';
    const name = /Запуск NT OS/;
    const get = spyOn(storage, 'get').mockResolvedValue('full');
    store.set(configAtom, { ...config, neural_startup: first });
    try {
      const firstWindow = render(<NeuralShell application="Первое окно" />);
      fireEvent.doubleClick(firstWindow.getByRole('button', { name }));
      await act(async () => {});
      assert.equal(firstWindow.queryByRole('button', { name }), null);
      firstWindow.unmount();

      store.set(configAtom, { ...config, neural_startup: null });
      const nextWindow = render(<NeuralShell application="Следующее окно" />);
      await act(async () => {});
      assert.equal(nextWindow.queryByRole('button', { name }), null);
      assert.ok(nextWindow.getByText('Следующее окно'));
      nextWindow.unmount();
    } finally {
      get.mockRestore();
      store.set(configAtom, previous);
    }
  });
});
