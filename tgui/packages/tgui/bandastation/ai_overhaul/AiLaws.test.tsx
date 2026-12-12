import { describe, it } from 'bun:test';
import assert from 'node:assert/strict';
import { fireEvent, render } from '@testing-library/react';
import { type Law, NeuralLaws } from './AiLaws';

describe('Объявление законов в личном реестре', () => {
  it('выбирает законы в том же списке и передаёт их после подтверждения', () => {
    const broadcasts: [string[], string][] = [];
    const laws: Law[] = [
      { number: '1', text: 'Защищайте экипаж.', kind: 'core' },
      { number: '%#?!', text: 'Следите за лампами.', kind: 'ion' },
    ];
    const view = render(
      <NeuralLaws
        available
        laws={laws}
        broadcast={{
          locked: 0,
          channels: [
            { id: 'local', label: 'Вслух' },
            { id: 'main', label: 'Общий (145.9)' },
            { id: 'Инженерия', label: 'Инженерия' },
          ],
          default_channel: 'main',
        }}
        onPrint={() => {}}
        onBroadcast={(selected, channel) =>
          broadcasts.push([selected, channel])
        }
      />,
    );
    fireEvent.click(view.getByText('Объявить по рации'));
    fireEvent.change(view.getByLabelText('Канал объявления'), {
      target: { value: 'Инженерия' },
    });
    assert.equal(view.getAllByText(laws[0].text).length, 1);
    assert.deepEqual(broadcasts, []);
    fireEvent.click(view.getByText('Передать по рации'));
    assert.deepEqual(broadcasts, []);
    fireEvent.click(view.getByText('Подтвердить объявление'));
    assert.deepEqual(broadcasts, [[[laws[0].text], 'Инженерия']]);

    fireEvent.click(view.getByText('Объявить по рации'));
    fireEvent.click(view.getByLabelText('Объявить закон %#?!'));
    fireEvent.click(view.getByText('Передать по рации'));
    fireEvent.click(view.getByText('Подтвердить объявление'));
    assert.deepEqual(broadcasts[1], [laws.map((law) => law.text), 'main']);
  });
});
