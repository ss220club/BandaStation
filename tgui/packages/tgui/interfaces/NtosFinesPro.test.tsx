import { expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';
import * as actions from '../events/act';
import { gameDataAtom, store } from '../events/store';
import { NtosFinesPro } from './NtosFinesPro';

it('retries an unacknowledged fine with its original number and accepts its own receipt', () => {
  const previous = store.get(gameDataAtom);
  const send = spyOn(actions, 'sendAct');
  const data = {
    authorized: 1,
    records: [{ ref: 'crew', name: 'Иван', rank: 'Assistant' }],
    paper_count: 2,
    max_fine: 2000,
    program_uid: 15,
    submission_number: 7,
    handled_submission: null,
    feedback: null,
  };
  try {
    store.set(gameDataAtom, data);
    const view = render(<NtosFinesPro />);
    fireEvent.click(screen.getByText(/^Иван \(/));
    fireEvent.change(screen.getAllByRole('textbox')[0], {
      target: { value: '101' },
    });
    fireEvent.change(screen.getByRole('spinbutton'), {
      target: { value: '8' },
    });
    fireEvent.click(screen.getByText('Выписать и напечатать'));
    fireEvent.click(screen.getByText('Подтвердить штраф'));
    // Until the server replies, only the original fine can be retried.
    store.set(gameDataAtom, { ...data, paper_count: 0 });
    view.rerender(<NtosFinesPro />);
    fireEvent.click(screen.getByText('К списку экипажа'));
    expect(
      screen.queryByPlaceholderText('Поиск по имени или должности'),
    ).toBeNull();
    fireEvent.click(screen.getByText('Повторить отправку'));
    fireEvent.click(screen.getByText('Подтвердить штраф'));
    const requests = send.mock.calls.filter(
      ([action]) => action === 'issue_fine',
    );
    expect(requests).toHaveLength(2);
    expect(requests[0][1]).toMatchObject({
      submission_number: 7,
      amount: 8,
      details: '',
    });
    expect(requests[1]).toEqual(requests[0]);

    // A card swap can briefly hide a successful receipt.
    store.set(gameDataAtom, { ...data, authorized: 0, records: [] });
    view.rerender(<NtosFinesPro />);
    // A second viewer has already finished the following submission.
    store.set(gameDataAtom, {
      ...data,
      submission_number: 9,
      handled_submission: 7,
    });
    view.rerender(<NtosFinesPro />);
    expect(
      screen.getByPlaceholderText('Поиск по имени или должности'),
    ).toBeDefined();
  } finally {
    send.mockRestore();
    store.set(gameDataAtom, previous);
  }
});
