import { expect, it } from 'bun:test';
import { reportGroups, type SortOrder, type TradeHub } from './report';

it('ranks payouts across hubs within each unit and restores catalogue order', () => {
  const hub = {
    reputation: 50,
    input_problem: null,
    output_problem: null,
    offers: [],
  };
  const open = { status: 'open', quantity: null, preview: null } as const;
  const hubs: TradeHub[] = [
    {
      ...hub,
      id: 'dock',
      name: 'Dock',
      requests: [
        { ...open, id: 'ore', name: 'Ore', unit_reward: 250 },
        { ...open, id: 'relic', name: 'Relic', rate_percent: 0 },
      ],
    },
    {
      ...hub,
      id: 'yard',
      name: 'Yard',
      requests: [
        { ...open, id: 'salvage', name: 'Salvage', rate_percent: 80 },
        { ...open, id: 'scrap', name: 'Scrap', unit_reward: 0 },
      ],
    },
  ];
  function rowIds(sort: SortOrder) {
    return reportGroups(hubs, false, '', sort).map(({ rows }) =>
      rows.map(({ item }) => item.id),
    );
  }
  expect(rowIds('asc')).toEqual([
    ['scrap', 'ore'],
    ['relic', 'salvage'],
  ]);
  expect(rowIds('desc')).toEqual([
    ['ore', 'scrap'],
    ['salvage', 'relic'],
  ]);
  expect(rowIds('hub')).toEqual([
    ['ore', 'relic'],
    ['salvage', 'scrap'],
  ]);
});
