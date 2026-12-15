import { expect, it } from 'bun:test';
import {
  groupOrders,
  groupTasks,
  type Order,
  orderSections,
  type Task,
} from './data';

function task(id: string, status: string, reward = 100): Task {
  return {
    id,
    status,
    reward,
    title: id,
    description: '',
    author: 'Автор',
    target: '',
    canReport: 0,
    canClose: 0,
  };
}

it('groups rewards by the visible status, keeping list order within each group', () => {
  const rows = [
    task('6', 'canceled'),
    task('5', 'open'),
    task('4', 'rework'),
    task('3', 'closed'),
    task('2', 'working'),
    { ...task('1', 'review'), unitLimit: 10, unitsPending: 2 },
  ];
  expect(
    groupTasks(rows).map(({ items }) => items.map((row) => row.id)),
  ).toEqual([['1'], ['4', '2'], ['5'], ['6', '3']]);
});

it('keeps ordinary assignments separate and omits empty reward groups', () => {
  const ordinary = [task('3', 'blocked', 0), task('1', 'review', 0)];
  const reward = task('2', 'review');
  const groups = groupTasks([ordinary[0], reward, ordinary[1]]);
  expect(groups.map(({ items }) => items)).toEqual([ordinary, [reward]]);
  expect(groupTasks(ordinary)).toEqual([{ title: '', items: ordinary }]);
  expect(groupTasks([])).toEqual([]);
});

function order(
  id: string,
  status: string,
  changes: Partial<Order> = {},
): Order {
  return {
    id,
    title: id,
    status,
    department: 'Engineering',
    departmentId: 'ENG',
    destination: 'Workshop',
    count: 5,
    purchased: 0,
    delivered: 0,
    received: 0,
    ...changes,
  };
}

it('lists a multi-line order once and opens the actionable matching line', () => {
  const rows = [
    order('8', 'received'),
    order('9', 'approved', { groupId: '8', title: 'Glass' }),
    order('10', 'ready', { groupId: '8', canReceive: 1 }),
  ];
  const orders = groupOrders(rows);
  const sections = orderSections(orders, '', '');
  expect(sections).toHaveLength(1);
  expect(sections[0].items).toEqual([{ group: orders[0], match: rows[2] }]);
  expect(orderSections(orders, 'GLASS', '')[0].items[0].match).toBe(rows[1]);
  expect(orderSections(orders, 'Glass', 'received')).toEqual([]);
  expect(
    orderSections(groupOrders(rows.slice(0, 2)), '', '')[0].items[0].match,
  ).toBe(rows[1]);
});

it('keeps partially purchased orders in the requested cargo queue', () => {
  const partial = order('5', 'approved', { purchased: 1, canDispatch: 1 });
  const canceled = order('4', 'canceled', { purchased: 1 });
  const ready = order('3', 'canceled', {
    purchased: 1,
    delivered: 1,
    canReceive: 1,
  });
  const orders = groupOrders([
    partial,
    canceled,
    ready,
    order('2', 'canceled'),
  ]);
  expect(
    orderSections(orders, '', 'to_buy').map((section) => section.title),
  ).toEqual(['К закупке']);
  const delivery = orderSections(orders, '', 'to_deliver');
  expect(delivery[0].title).toBe('К доставке');
  expect(delivery[0].items.map(({ match }) => match)).toEqual([
    partial,
    canceled,
  ]);
  expect(
    orderSections(orders, '', '').map(({ items }) =>
      items.map(({ group }) => group.id),
    ),
  ).toEqual([['5', '4'], ['3'], ['2']]);
});

it('orders non-empty sections by stage and preserves the order of requests within each', () => {
  const orders = groupOrders(
    [
      'received',
      'supplier_declined',
      'rejected',
      'canceled',
      'ready',
      'purchased',
      'approved',
      'in_progress',
      'awaiting_supplier',
      'submitted',
      'proposed',
      'department_review',
      'revision_requested',
      'offer_expired',
    ].map((status) => order(status, status)),
  );
  expect(
    orderSections(orders, '', '').map(({ items }) =>
      items.map(({ group }) => group.id),
    ),
  ).toEqual([
    ['proposed', 'department_review', 'revision_requested', 'offer_expired'],
    ['in_progress', 'awaiting_supplier', 'submitted'],
    ['approved'],
    ['purchased'],
    ['ready'],
    ['received', 'supplier_declined', 'rejected', 'canceled'],
  ]);
});
