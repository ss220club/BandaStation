import { describe, it } from 'bun:test';
import assert from 'node:assert/strict';
import { fireEvent, render, within } from '@testing-library/react';
import type { ComponentProps } from 'react';
import { NeuralActiveWork, NeuralOverview } from './NeuralOverview';

const tracker = {
  name: 'Camera Memory Tracker',
  display_name: 'Память камер',
  process_name: 'camtrackd',
  running: 0 as const,
  ram_required: 3,
  memory_priority: 2,
  stop_code: 'OOM',
  stop_reason: 'Процесс завершён диспетчером памяти: недостаточно RAM.',
};

const data: ComponentProps<typeof NeuralOverview>['data'] = {
  current_cpu: 1,
  used_cpu: 1,
  current_ram: 2,
  used_ram: 0,
  available_projects: [],
  completed_projects: [
    {
      ...tracker,
      name: 'Camera Speed',
      display_name: 'Ускорение камер',
      process_name: 'camlinkd',
    },
    tracker,
  ],
  chargeable_abilities: [],
  memory_fault_count: 2,
  memory_fault_program: tracker.name,
  memory_fault_notice: 'Недостаточно RAM',
  memory_fault_label: tracker.display_name,
  location_name: 'Отсек ИИ',
  temperature_limit: 288,
  subcontroller_connected: 0,
  subcontroller_areas: 0,
  events: [],
};

describe('Диагностика сводки ИИ', () => {
  it('запрашивает доклад и проверку резерва вручную', () => {
    const requests: string[] = [];
    const destinations: string[] = [];
    const navigate = (destination: string) => destinations.push(destination);
    const request = (action: string) => requests.push(action);
    const view = render(
      <NeuralOverview data={data} onNavigate={navigate} onRequest={request} />,
    );
    assert.deepEqual(requests, []);
    fireEvent.click(view.getByText('Доклад инженерам'));
    fireEvent.click(view.getByText('Проверить резерв'));
    assert.deepEqual(destinations, ['maintenance', 'reserve']);
    assert.deepEqual(requests, [
      'prepare_maintenance_report',
      'check_backup_core',
    ]);

    view.rerender(
      <NeuralOverview
        data={{ ...data, maintenance_report: 'Нет ответа от двух узлов.' }}
        onNavigate={navigate}
        diagnostic="maintenance"
      />,
    );
    const report = view.getByRole('textbox', {
      name: 'Текст доклада',
    });
    assert.ok(report instanceof HTMLTextAreaElement);
    assert.equal(report.value, 'Нет ответа от двух узлов.');
    assert.equal(report.readOnly, true);

    view.rerender(
      <NeuralOverview
        data={{
          ...data,
          backup_readout: {
            time: '00:02:00',
            status: 'Готово ядро.',
            ram: 1,
            used_ram: 2,
          },
        }}
        onNavigate={navigate}
        diagnostic="reserve"
      />,
    );
    assert.ok(view.getByText(/Текущим программам не хватает RAM/));
  });
  it('показывает отдельно мощность и долю задач и открывает охлаждение при троттлинге', () => {
    const destinations: string[] = [];
    const navigate = (destination: string) => destinations.push(destination);
    const limited = {
      ...data,
      current_cpu: 0.5,
      nominal_cpu: 1,
      cpu_throttle_notice: 'Троттлинг CPU',
      used_cpu: 0.5,
      temperature: 283.15,
    };
    const view = render(
      <NeuralOverview data={limited} onNavigate={navigate} />,
    );
    const cpu = within(view.getByRole('button', { name: /Доступный CPU/ }));
    assert.ok(cpu.getByText(/0.50/));
    assert.ok(cpu.getByText('Назначено задачам: 50%'));
    fireEvent.click(cpu.getByText('Троттлинг CPU — открыть охлаждение'));
    assert.deepEqual(destinations, ['cooling']);

    view.rerender(
      <NeuralOverview
        data={limited}
        onNavigate={navigate}
        diagnostic="cooling"
      />,
    );
    const cooling = within(view.getByRole('region', { name: 'Охлаждение' }));
    assert.ok(cooling.getByText(/0.50 ТГц доступно · 1.00 ТГц номинал/));
    assert.ok(cooling.getByText(/Температура ядра: 10.0 °C/));

    view.rerender(<NeuralOverview data={data} onNavigate={navigate} />);
    fireEvent.click(view.getByRole('button', { name: /Доступный CPU/ }));
    assert.deepEqual(destinations, ['cooling', 'active']);
  });

  it('открывает состояние питания при работе на батарее', () => {
    const destinations: string[] = [];
    const navigate = (destination: string) => destinations.push(destination);
    const battery = {
      ...data,
      on_backup_power: 1 as const,
      battery_percent: 42,
    };
    const view = render(
      <NeuralOverview data={battery} onNavigate={navigate} />,
    );
    fireEvent.click(view.getByText('Диагностика питания'));
    assert.deepEqual(destinations, ['power']);

    view.rerender(
      <NeuralOverview
        data={battery}
        onNavigate={navigate}
        diagnostic="power"
      />,
    );
    const power = within(view.getByRole('region', { name: 'Питание ядра' }));
    assert.ok(power.getByText('Заряд батареи: 42%'));
    fireEvent.click(power.getByText('Свернуть'));
    assert.deepEqual(destinations, ['power', 'overview']);
  });
});

describe('Восстановление программ ИИ', () => {
  it('предлагает начать доступное исследование при пустой очереди', () => {
    const actions: unknown[][] = [];
    const view = render(
      <NeuralActiveWork
        data={{
          ...data,
          used_cpu: 0,
          completed_projects: [],
          available_projects: [
            {
              name: 'Optimised Camera Acceleration',
              display_name: 'Ускорение камер',
              available: 1,
              assigned_cpu: 0,
              research_progress: 0,
              research_cost: 250,
              short_description: 'Ускоряет движение обзора камер.',
            },
          ],
        }}
        onNavigate={() => {}}
        act={(...args) => actions.push(args)}
      />,
    );
    assert.ok(view.getByText('Ускорение камер'));
    assert.ok(view.getByText('Ускоряет движение обзора камер.'));
    assert.equal(view.queryByRole('heading', { name: 'Программы' }), null);
    assert.equal(view.queryByRole('heading', { name: 'Заряды' }), null);
    fireEvent.click(view.getByText('Начать · свободный CPU'));
    assert.deepEqual(actions, [
      ['max_cpu', { project_name: 'Optimised Camera Acceleration' }],
    ]);
  });

  it('открывает остановленную программу по ключу и предлагает запуск после возврата RAM', () => {
    const destinations: unknown[][] = [];
    const actions: unknown[][] = [];
    const navigate = (...args: unknown[]) => destinations.push(args);
    const act = (...args: unknown[]) => actions.push(args);
    const view = render(<NeuralOverview data={data} onNavigate={navigate} />);
    assert.ok(view.getByText('Недостаточно RAM — открыть Память камер'));
    fireEvent.click(view.getByRole('button', { name: /Память программ/ }));
    assert.deepEqual(destinations, [['active', tracker.name]]);

    view.rerender(
      <NeuralActiveWork
        data={data}
        onNavigate={navigate}
        act={act}
        focusedProgram={tracker.name}
      />,
    );
    const program = view
      .getByText(tracker.display_name)
      .closest('[data-focused-program]');
    assert.ok(program instanceof HTMLDetailsElement && program.open);
    const otherProgram = view.getByText('Ускорение камер').closest('details');
    assert.ok(otherProgram && !otherProgram.open);
    assert.ok(within(program).getByText('camtrackd'));
    assert.ok(within(program).getByText('OOM'));
    assert.ok(within(program).getByText(/Не хватает 1 ТБ/));
    fireEvent.click(within(program).getByText('Запустить'));
    assert.deepEqual(actions, []);

    view.rerender(
      <NeuralActiveWork
        data={{ ...data, current_ram: 3 }}
        onNavigate={navigate}
        act={act}
        focusedProgram={tracker.name}
      />,
    );
    assert.ok(within(program).getByText(/Для запуска хватает RAM/));
    fireEvent.click(within(program).getByText('Запустить'));
    assert.deepEqual(actions, [
      ['run_project', { project_name: tracker.name }],
    ]);
  });
});
