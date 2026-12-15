import { useMemo, useState } from 'react';
import { Box, Button, Icon, Stack } from 'tgui-core/components';
import { formatMoney } from 'tgui-core/format';
import { useBackend } from '../../backend';
import type { Order } from './data';
import { Credits, EntrySelect } from './Fields';

function prepareOffers(items: Order[]) {
  const sources = new Map<
    string,
    { name: string; total: number; lines: number }
  >();
  const lines = items.map((item) => {
    const count = item.count - item.purchased;
    const options = (item.hubOptions ?? []).map((hub) => {
      const name = hub.name.replace(/^Торговый узел /, '');
      const enough = hub.stock >= count;
      if (enough) {
        const source = sources.get(hub.id) ?? { name, total: 0, lines: 0 };
        source.total += hub.price * count;
        source.lines++;
        sources.set(hub.id, source);
      }
      return { ...hub, name, enough, key: `${hub.id}:${hub.price}` };
    });
    options.sort(
      (a, b) =>
        Number(b.enough) - Number(a.enough) ||
        a.price - b.price ||
        b.stock - a.stock,
    );
    return { item, count, options };
  });
  const common = [...sources]
    .filter(([, source]) => source.lines === items.length)
    .sort(([, a], [, b]) => a.total - b.total)
    .map(([id, source]) => ({
      id,
      total: source.total,
      name: `${source.name} · ${formatMoney(source.total)} кр.`,
    }));
  const cheapest = Object.fromEntries(
    lines.map(({ item, options }) => [item.id, options[0]?.key ?? '']),
  );
  const cheapestTotal = lines.reduce(
    (sum, line) => sum + line.count * (line.options[0]?.price ?? 0),
    0,
  );
  return { lines, common, cheapest, cheapestTotal };
}

export function HubApproval(props: {
  items: Order[];
  activeId: string;
  onSelect: (id: string) => void;
  mode: 'review' | 'approve' | 'change';
}) {
  const { items, activeId, onSelect, mode } = props;
  const { act } = useBackend();
  const { lines, common, cheapest, cheapestTotal } = useMemo(
    () => prepareOffers(items),
    [items],
  );
  // Bind the choice to the quoted price. A changed offer needs a fresh selection.
  const [chosen, setChosen] = useState<Record<string, string>>(cheapest);
  const rows = lines.map((line) => ({
    ...line,
    selected: line.options.find((hub) => hub.key === chosen[line.item.id]),
  }));
  const active = rows.find(({ item }) => item.id === activeId) ?? rows[0];
  const multiple = rows.length > 1;
  const complete = rows.every((row) => row.selected);
  const shortages = rows.filter(
    (row) => row.selected && !row.selected.enough,
  ).length;
  const hubIds = new Set(rows.map(({ selected }) => selected?.id));
  const total = rows.reduce(
    (sum, row) => sum + (row.selected?.price ?? 0) * row.count,
    0,
  );
  const id = items[0].id;

  function chooseHubForAll(hubId: string) {
    setChosen(
      Object.fromEntries(
        lines.map(({ item, options }) => [
          item.id,
          options.find((hub) => hub.id === hubId && hub.enough)?.key ?? '',
        ]),
      ),
    );
  }

  function approve() {
    if (!complete) return;
    const selections = rows.map(({ item, selected }) => ({
      id: item.id,
      hub: selected?.id,
      unitPrice: selected?.price,
      offerRevision: item.offerRevision,
    }));
    if (mode === 'change') {
      act('change_order_hub', { ...selections[0], remaining: active.count });
    } else if (mode === 'review') {
      act('review_order', { id, approve: true, selections });
    } else {
      act('approve_hub_order', { id, selections });
    }
  }

  return (
    <>
      {multiple && (
        <Stack align="center" wrap="wrap" mb={0.75}>
          <Stack.Item>
            <Button
              icon="arrow-down-short-wide"
              tooltip="Для каждой позиции выбрать самый дешёвый узел с достаточным запасом"
              disabled={lines.some((line) => !line.options.length)}
              onClick={() => setChosen(cheapest)}
            >
              По лучшей цене{complete && ` · ${formatMoney(cheapestTotal)} кр.`}
            </Button>
          </Stack.Item>
          <Stack.Item grow basis="18rem" minWidth={0}>
            {common.length === 0 ? (
              <Box color="label">
                Ни на одном узле нет всего заказа в наличии.
              </Box>
            ) : common.length === 1 ? (
              <Button
                fluid
                innerStyle={{ whiteSpace: 'normal' }}
                onClick={() => chooseHubForAll(common[0].id)}
              >
                Всё с одного узла · {common[0].name}
              </Button>
            ) : (
              <EntrySelect
                options={common}
                placeholder={`Всё с одного узла · от ${formatMoney(common[0].total)} кр.`}
                value={
                  complete && hubIds.size === 1
                    ? (rows[0].selected?.id ?? '')
                    : ''
                }
                onChange={chooseHubForAll}
              />
            )}
          </Stack.Item>
        </Stack>
      )}
      <Stack align="start" wrap="wrap">
        {multiple && (
          <Stack.Item grow={2} basis="15rem" minWidth={0}>
            <Box color="label" mb={0.5}>
              Позиции · {rows.length}
            </Box>
            <div
              className="CommandTabletOps__hubList"
              role="group"
              aria-label="Состав заявки"
            >
              {rows.map(({ item, count, selected }) => (
                <Button
                  key={item.id}
                  className="CommandTabletOps__hubLine"
                  fluid
                  selected={item.id === active.item.id}
                  aria-pressed={item.id === active.item.id}
                  onClick={() => onSelect(item.id)}
                >
                  <strong>
                    {item.title} · {count} шт.
                  </strong>
                  {selected ? (
                    <Box color={selected.enough ? 'label' : 'average'}>
                      {selected.name} ·{' '}
                      <Credits value={selected.price * count} />
                      {!selected.enough &&
                        ` · не хватает ${count - selected.stock} шт.`}
                    </Box>
                  ) : (
                    <Box color="average">Узел не выбран</Box>
                  )}
                </Button>
              ))}
            </div>
          </Stack.Item>
        )}
        <Stack.Item grow={3} basis="25rem" minWidth={0}>
          <Box className="CommandTabletOps__hubColumns" color="label" mb={0.5}>
            <span>Торговый узел</span>
            <span>Цена за шт.</span>
            <span>В наличии</span>
          </Box>
          <div
            key={active.item.id}
            className="CommandTabletOps__hubList"
            role="group"
            aria-label={`Узел для товара «${active.item.title}»`}
          >
            {!active.options.length && (
              <Box color="average" p={1}>
                {mode === 'change'
                  ? 'На других узлах нет предложений в пределах цены заявки.'
                  : 'Нет предложений в пределах цены заявки.'}
              </Box>
            )}
            {active.options.map((hub) => {
              const selected = hub.key === active.selected?.key;
              return (
                <Button
                  key={hub.id}
                  fluid
                  className="CommandTabletOps__hubOffer"
                  selected={selected}
                  aria-pressed={selected}
                  onClick={() =>
                    setChosen({ ...chosen, [active.item.id]: hub.key })
                  }
                >
                  <span>
                    <Icon
                      name={selected ? 'circle-check' : 'circle-o'}
                      mr={0.5}
                    />
                    {hub.name}
                  </span>
                  <Credits value={hub.price} />
                  <Box color={hub.enough ? 'good' : 'average'}>
                    {!hub.enough && (
                      <Icon name="triangle-exclamation" mr={0.5} />
                    )}
                    {hub.stock} шт.
                  </Box>
                </Button>
              );
            })}
          </div>
        </Stack.Item>
      </Stack>
      {!complete && (multiple || active.options.length > 0) && (
        <Box color="average" mt={0.5}>
          Цена или наличие изменились. Выберите узел заново.
        </Box>
      )}
      {shortages > 0 && (
        <Box color="average" mt={0.5}>
          {multiple
            ? `Позиций с нехваткой товара — ${shortages}.`
            : `В наличии ${active.selected?.stock} из ${active.count} шт.`}{' '}
          После частичной закупки можно сменить узел для остатка.
        </Box>
      )}
      <Stack align="center" wrap="wrap" gc={3} mt={2}>
        <Stack.Item>
          <Button
            className="CommandTablet__primary"
            icon="check"
            disabled={!complete}
            onClick={approve}
          >
            {mode === 'change' ? 'Подтвердить смену узла' : 'Одобрить закупку'}
          </Button>
        </Stack.Item>
        {complete && (
          <Stack.Item>
            <Box as="span" color="label" mr={1}>
              {mode === 'change' ? 'Новый резерв' : 'В резерв'}
            </Box>
            <strong>
              <Credits value={total} />
            </strong>
          </Stack.Item>
        )}
        {complete && multiple && (
          <Stack.Item>
            <Box as="span" color="label" mr={1}>
              Узлов
            </Box>
            <strong>{hubIds.size}</strong>
          </Stack.Item>
        )}
        <Stack.Item ml="auto">
          <Button
            icon="rotate"
            tooltip="Обновить цены и остатки"
            aria-label="Обновить цены и остатки"
            onClick={() => act('set_view', { page: 'orders', reference: id })}
          >
            Обновить
          </Button>
        </Stack.Item>
      </Stack>
    </>
  );
}
