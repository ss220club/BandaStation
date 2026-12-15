import type { BooleanLike } from 'tgui-core/react';

type TradeProduct = {
  id: string;
  name: string;
  preview: { icon: string; icon_state: string } | null;
};

export type TradeRequest = TradeProduct & {
  status: 'open' | 'restocking' | 'renewing';
  quantity: number | null;
  unit_reward?: number;
  high_demand?: BooleanLike;
  rate_percent?: number;
  rate_seconds_left?: number;
};

export type TradeOffer = TradeProduct & {
  group: string;
  stock: number;
  price: number;
  description?: string;
  contents?: { name: string; amount: number }[];
};

export type TradeHub = {
  id: string;
  name: string;
  specialization?: string;
  reputation: number;
  input_problem: string | null;
  output_problem: string | null;
  offers: TradeOffer[];
  requests: TradeRequest[];
};

export type TradeReport = {
  sector: string | null;
  hubs: TradeHub[] | null;
  can_refresh: BooleanLike;
  age_seconds: number | null;
  refresh_seconds: number;
};

export type SortOrder = 'hub' | 'asc' | 'desc';
type Quote = TradeOffer | TradeRequest;
type ReportRow = { hub: TradeHub; item: Quote };
type ReportGroup = {
  key: string;
  hub?: TradeHub;
  heading?: string;
  rows: ReportRow[];
};

function price({ item }: ReportRow) {
  return 'price' in item ? item.price : (item.rate_percent ?? item.unit_reward);
}

export function reportGroups(
  hubs: TradeHub[],
  offers: boolean,
  query: string,
  sort: SortOrder,
): ReportGroup[] {
  const search = query.trim().toLocaleLowerCase('ru');
  const matches = (text: string) =>
    text.toLocaleLowerCase('ru').includes(search);
  const grouped: ReportGroup[] = [];
  for (const hub of hubs) {
    const all =
      !search || matches(hub.name) || matches(hub.specialization ?? '');
    const items: Quote[] = offers ? hub.offers : hub.requests;
    const rows = items
      .filter(
        (item) =>
          all || matches(item.name) || ('group' in item && matches(item.group)),
      )
      .map((item) => ({ hub, item }));
    if (rows.length) grouped.push({ key: hub.id, hub, rows });
  }
  if (sort === 'hub') return grouped;

  const credits: ReportRow[] = [];
  const rates: ReportRow[] = [];
  for (const group of grouped) {
    for (const row of group.rows) {
      if ('rate_percent' in row.item && row.item.rate_percent != null) {
        rates.push(row);
      } else {
        credits.push(row);
      }
    }
  }
  function compare(a: ReportRow, b: ReportRow) {
    const left = price(a);
    const right = price(b);
    if (left == null || right == null)
      return Number(left == null) - Number(right == null);
    return sort === 'asc' ? left - right : right - left;
  }
  return [
    {
      key: 'credits',
      heading: rates.length ? 'Выплата за единицу' : undefined,
      rows: credits.sort(compare),
    },
    { key: 'rates', heading: 'Курс от экспорта', rows: rates.sort(compare) },
  ].filter((group) => group.rows.length > 0);
}
