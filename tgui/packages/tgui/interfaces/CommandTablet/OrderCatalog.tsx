import { type ReactNode, useMemo, useState } from 'react';
import {
  Box,
  Button,
  DmIcon,
  Icon,
  Section,
  Stack,
  Tabs,
} from 'tgui-core/components';
import { SearchBar } from '../common/SearchBar';
import { type CommandData, wholeNumber } from './data';
import { buttonState, PriceRange } from './Fields';

export type CatalogProduct = NonNullable<CommandData['catalog']>[number];

export function matchesProduct(product: CatalogProduct, term: string) {
  return (
    !term ||
    product.name.toLowerCase().includes(term) ||
    product.description?.toLowerCase().includes(term) ||
    product.contents.some((item) => item.name.toLowerCase().includes(term))
  );
}

export function OrderCatalog(props: {
  catalog: CatalogProduct[];
  ready: boolean;
  rows: { pack: string; count: string }[];
  onChange: (product: CatalogProduct, quantity: number) => void;
  total: ReactNode;
  refresh: () => void;
  close: () => void;
}) {
  const { catalog, rows, ready, onChange, total, refresh, close } = props;
  const [query, setQuery] = useState('');
  const [group, setGroup] = useState('');
  const [expanded, setExpanded] = useState('');
  const groups = useMemo(() => {
    const term = query.trim().toLowerCase();
    const results = catalog
      .filter((entry) => matchesProduct(entry, term))
      .sort((a, b) => a.name.localeCompare(b.name, 'ru'));
    const byGroup = new Map<string, CatalogProduct[]>();
    for (const product of results) {
      const category = product.group || 'Прочее';
      const entries = byGroup.get(category);
      if (entries) entries.push(product);
      else byGroup.set(category, [product]);
    }
    return new Map<string, CatalogProduct[]>([
      ['', results],
      ...[...byGroup].sort(([a], [b]) => a.localeCompare(b, 'ru')),
    ]);
  }, [catalog, query]);
  const active = groups.has(group) ? group : '';
  const products = groups.get(active) ?? [];
  const quantities = new Map(
    rows.map((row) => [row.pack, wholeNumber(row.count, 100)]),
  );

  return (
    <Section
      fill
      title="Каталог товаров"
      className="CommandTabletOps__catalog"
      buttons={
        <Button
          icon="rotate"
          aria-label="Обновить каталог"
          tooltip="Обновить каталог"
          onClick={refresh}
        />
      }
    >
      <Stack fill vertical>
        <Stack.Item>
          <SearchBar
            query={query}
            placeholder="Поиск по названию, описанию или составу"
            onSearch={(value) => {
              setQuery(value);
              setGroup('');
            }}
          />
        </Stack.Item>
        <Stack.Item grow minHeight={0}>
          <Stack fill>
            <Stack.Item
              width="32%"
              minWidth={12}
              maxWidth={16}
              overflowY="auto"
            >
              <Tabs vertical>
                {[...groups].map(([name, entries]) => (
                  <Tabs.Tab
                    key={name}
                    selected={active === name}
                    rightSlot={entries.length}
                    onClick={() => setGroup(name)}
                  >
                    {name || 'Все товары'}
                  </Tabs.Tab>
                ))}
              </Tabs>
            </Stack.Item>
            <Stack.Item
              grow
              minWidth={0}
              overflowY="auto"
              key={`${active}:${query}`}
            >
              {!products.length && (
                <Box color="label" p={1}>
                  {!ready
                    ? 'Загружаем каталог…'
                    : query
                      ? 'Ничего не найдено'
                      : 'Нет доступных товаров'}
                </Box>
              )}
              {products.map((product) => {
                const {
                  id,
                  name,
                  icon,
                  iconState,
                  description,
                  contents,
                  price,
                  maxPrice,
                } = product;
                const quantity = quantities.get(id) ?? 0;
                const open = expanded === id;
                const fallback = <Icon name="box" color="label" size={1.5} />;
                return (
                  <Box
                    key={id}
                    className="CommandTabletOps__product candystripe"
                  >
                    <Stack align="center" wrap="wrap">
                      <Stack.Item grow basis="16rem" minWidth={0}>
                        <Button
                          className="CommandTabletOps__productInfo"
                          {...buttonState()}
                          fluid
                          color="transparent"
                          aria-label={`Состав: ${name}`}
                          aria-expanded={open}
                          onClick={() => setExpanded(open ? '' : id)}
                        >
                          {icon && iconState != null ? (
                            <DmIcon
                              icon={icon}
                              icon_state={iconState}
                              width="32px"
                              height="32px"
                              fallback={fallback}
                            />
                          ) : (
                            fallback
                          )}
                          <Box>
                            <Box bold>{name}</Box>
                            <Box color="average">
                              <PriceRange min={price} max={maxPrice ?? price} />
                            </Box>
                          </Box>
                          <Icon
                            color="label"
                            name={open ? 'chevron-up' : 'chevron-down'}
                          />
                        </Button>
                      </Stack.Item>
                      <Stack.Item ml="auto">
                        {!!quantity && (
                          <>
                            <Button
                              icon="minus"
                              aria-label={`Убавить: ${name}`}
                              onClick={() => onChange(product, quantity - 1)}
                            />
                            <Box inline width={2.25} textAlign="center" bold>
                              {quantity}
                            </Box>
                          </>
                        )}
                        <Button
                          icon="plus"
                          aria-label={`Добавить: ${name}`}
                          disabled={
                            quantity >= 100 ||
                            (rows.length >= 20 && !quantities.has(id))
                          }
                          onClick={() => onChange(product, quantity + 1)}
                        />
                      </Stack.Item>
                    </Stack>
                    {open && (
                      <Box p={0.5} lineHeight={1.4}>
                        {!!description && (
                          <Box color="label" mb={1}>
                            {description}
                          </Box>
                        )}
                        {contents.length ? (
                          <Box className="CommandTabletOps__productContents">
                            <Box bold mb={0.5}>
                              В одной упаковке
                            </Box>
                            {contents.map((entry) => (
                              <Stack key={entry.name} align="baseline" py={0.5}>
                                <Stack.Item grow minWidth={0}>
                                  {entry.name}
                                </Stack.Item>
                                <Stack.Item bold nowrap>
                                  {entry.amount || 1} шт.
                                </Stack.Item>
                              </Stack>
                            ))}
                          </Box>
                        ) : (
                          <Box color="label">Состав не указан</Box>
                        )}
                      </Box>
                    )}
                  </Box>
                );
              })}
            </Stack.Item>
          </Stack>
        </Stack.Item>
        <Stack.Item>
          <Stack align="center" wrap="wrap">
            <Stack.Item grow>
              В заявке · {rows.length}/20
              {!!total && <Box bold>{total}</Box>}
            </Stack.Item>
            <Stack.Item>
              <Button
                className="CommandTablet__primary"
                icon="cart-shopping"
                onClick={close}
              >
                К оформлению
              </Button>
            </Stack.Item>
          </Stack>
        </Stack.Item>
      </Stack>
    </Section>
  );
}
