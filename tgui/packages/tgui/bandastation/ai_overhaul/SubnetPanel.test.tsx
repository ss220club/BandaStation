import { describe, it } from 'bun:test';
import assert from 'node:assert/strict';
import { fireEvent, render, screen } from '@testing-library/react';
import { SubnetPanel } from './SubnetPanel';

describe('Резерв CPU подсети', () => {
  it('сохраняет бюджет при переходе из автоматического режима с неполным расходом', () => {
    const calls: [string, number][] = [];
    render(
      <SubnetPanel
        subnets={[
          { ref: 'alpha', name: 'Альфа', quota: -1, cpu: 5, budget: 10 },
        ]}
        available={10}
        locked={false}
        activityLocked={false}
        onQuota={(ref, amount) => calls.push([ref, amount])}
        onRename={() => {}}
        onActivity={() => {}}
      />,
    );
    fireEvent.click(screen.getByText('Зарезервировать долю'));
    assert.deepEqual(calls, [['alpha', 1]]);
  });

  it('показывает поле имени длинного сегмента только при переименовании', () => {
    const name =
      'Кабельный сегмент 3 + Кабельный сегмент 4 + Кабельный сегмент 5';
    const calls: [string, string][] = [];
    render(
      <SubnetPanel
        subnets={[{ ref: 'alpha', name, quota: -1, cpu: 0 }]}
        available={1}
        locked={false}
        activityLocked={false}
        onQuota={() => {}}
        onRename={(ref, renamed) => calls.push([ref, renamed])}
        onActivity={() => {}}
      />,
    );

    assert.ok(screen.getByText(name));
    assert.equal(screen.queryByPlaceholderText('Новое имя сегмента'), null);
    fireEvent.click(screen.getByText('Переименовать'));
    const input = screen.getByPlaceholderText('Новое имя сегмента');
    fireEvent.input(input, { target: { value: '  Резервная сеть  ' } });
    fireEvent.click(screen.getByText('Сохранить'));
    assert.deepEqual(calls, [['alpha', 'Резервная сеть']]);
    assert.equal(screen.queryByPlaceholderText('Новое имя сегмента'), null);
  });
});
