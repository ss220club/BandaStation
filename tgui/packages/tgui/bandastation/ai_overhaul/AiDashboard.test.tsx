import { describe, it, spyOn } from 'bun:test';
import assert from 'node:assert/strict';
import { fireEvent, render, screen, within } from '@testing-library/react';
import * as actions from '../../events/act';
import { configAtom, gameDataAtom, store } from '../../events/store';
import { AiDashboard } from './AiDashboard';

describe('Поиск и досье проектов ИИ', () => {
  it('фильтрует каталог, объясняет блокировку и запускает доступный проект', () => {
    const previousConfig = store.get(configAtom);
    const previousData = store.get(gameDataAtom);
    store.set(configAtom, {
      ...previousConfig,
      client: { ckey: 'project-dossier', address: '', computer_id: '' },
    });
    const baseProject = {
      research_progress: 0,
      research_cost: 250,
      ram_required: 0,
      assigned_cpu: 0,
    };
    store.set(gameDataAtom, {
      requested_section: 'research',
      current_cpu: 1,
      used_cpu: 0,
      current_ram: 2,
      used_ram: 0,
      categories: ['Индукция', 'Камеры и обзор'],
      available_projects: [
        {
          ...baseProject,
          name: 'Remote Charge',
          display_name: 'Удалённая зарядка',
          category: 'Индукция',
          short_description: 'Заряжает киборга на расстоянии.',
          description: 'Заряжает видимого киборга на 33%.',
          available: 0,
          research_requirements: 'базовая индукция',
        },
        {
          ...baseProject,
          name: 'Camera Speed',
          display_name: 'Ускорение камер',
          category: 'Камеры и обзор',
          short_description: 'Ускоряет движение обзора.',
          available: 1,
          can_be_run: 1,
          ram_required: 3,
          runtime_cpu_cost: 0.1,
        },
      ],
    });
    const send = spyOn(actions, 'sendAct');
    const view = render(<AiDashboard />);
    try {
      assert.equal(screen.queryByRole('combobox', { name: 'Категория' }), null);
      fireEvent.click(screen.getByRole('button', { name: 'Фильтры' }));
      fireEvent.change(screen.getByRole('combobox', { name: 'Категория' }), {
        target: { value: 'Индукция' },
      });
      assert.equal(screen.queryByText('Ускорение камер'), null);
      fireEvent.click(
        screen.getByRole('button', { name: /Удалённая зарядка/ }),
      );
      const dossier = within(
        screen.getByRole('region', { name: 'Досье выбранного проекта' }),
      );
      assert.ok(dossier.getByText('Требуется базовая индукция'));
      assert.ok(dossier.getByText('Заряжает видимого киборга на 33%.'));
      assert.ok(
        dossier.getByText('Результат доступен сразу после завершения.'),
      );
      assert.equal(dossier.queryByText('Начать исследование'), null);

      fireEvent.click(screen.getByRole('button', { name: 'К каталогу' }));
      assert.ok(screen.getByRole('button', { name: 'Фильтры · Индукция' }));
      fireEvent.change(screen.getByRole('combobox', { name: 'Категория' }), {
        target: { value: 'All' },
      });
      fireEvent.change(
        screen.getByRole('textbox', { name: 'Поиск проектов' }),
        {
          target: { value: 'обзора' },
        },
      );
      assert.equal(screen.queryByText('Удалённая зарядка'), null);
      assert.ok(screen.getByText('3 ТБ RAM для запуска'));
      fireEvent.click(screen.getByRole('button', { name: /Ускорение камер/ }));
      assert.ok(
        screen.getByText(
          'Для запуска во вкладке «Программы» потребуется 3 ТБ RAM и 10% CPU.',
        ),
      );
      assert.ok(
        screen.getByText('При текущем распределении не хватает 1 ТБ RAM.'),
      );
      fireEvent.click(screen.getByText('Начать исследование'));
      assert.deepEqual(send.mock.calls, [
        ['max_cpu', { project_name: 'Camera Speed' }],
      ]);
    } finally {
      view.unmount();
      send.mockRestore();
      store.set(configAtom, previousConfig);
      store.set(gameDataAtom, previousData);
    }
  });
});
