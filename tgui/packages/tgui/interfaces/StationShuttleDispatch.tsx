import { type ComponentProps, useRef, useState } from 'react';
import { Box, Icon, NoticeBox, Section } from 'tgui-core/components';
import { formatMoney } from 'tgui-core/format';
import { type BooleanLike, classes } from 'tgui-core/react';

import { useBackend } from '../backend';
import { Window } from '../layouts';
import { ShipConsoleHeader } from './common/ShipConsole';

type Offer = {
  id: string;
  name: string;
  ship_class: 'S' | 'M';
  price: number;
};

type Dock = {
  id: string;
  name: string;
  dock_class: 'S' | 'M' | null;
  status: 'free' | 'occupied' | 'reserved' | 'unavailable';
  ship: string | null;
  seconds_left: number | null;
  compatible_offers: string[];
};

type Budget = {
  id: string;
  name: string;
  available: number;
};

type Data = {
  available: BooleanLike;
  budgets: Budget[];
  delivery_seconds: number;
  offers: Offer[];
  docks: Dock[];
  order_result?: { id: number; message: string; failed: BooleanLike };
};

function credits(amount: number) {
  return `${formatMoney(amount)} кр.`;
}

function arrivalTime(seconds: number) {
  const minutes = Math.floor(seconds / 60);
  const remainder = seconds % 60;
  return `${minutes}:${String(remainder).padStart(2, '0')}`;
}

function DispatchButton({ className, ...props }: ComponentProps<'button'>) {
  return (
    <button
      {...props}
      type="button"
      className={classes([
        'Button Button--color--default',
        props['aria-pressed'] && 'Button--selected',
        props.disabled && 'Button--disabled',
        className,
      ])}
    />
  );
}

// Top-down silhouettes of the three station shuttles, nose up.
const profiles: Record<string, { hull: string; deck: string; lights: string }> =
  {
    cargo: {
      hull: 'M22 4H42L46 8V38H48V44H46V57H18V8Z',
      deck: 'M18 22H46M28 22V18H34V22M22 27H42V45H22ZM22 33H42M22 39H42M32 27V45M18 48H46M26 48V57M38 48V57M24 9V16H20M40 9V16H44',
      lights: 'M26 6H38V9H26ZM24 59H28V62H24ZM30 59H34V62H30ZM36 59H40V62H36Z',
    },
    raven: {
      hull: 'M24 3H40L45 8V13H49L55 19V24H52V29H55V44H52V53L48 57H37L35 55H29L27 57H16L12 53V44H9V29H12V24H9V19L15 13H19V8Z',
      deck: 'M19 13H25L28 17H36L39 13H45M24 15V24L26 27V42L24 45V54M40 15V24L38 27V42L40 45V54M10 22H24M40 22H54M12 30H22V40H12M52 30H42V40H52M12 47H24M40 47H52M26 28H38M26 42H38M29 32H35V38H29ZM17 14V19M47 14V19',
      lights:
        'M21 10L25 5H39L43 10L38 8H26ZM16 59H22V62H16ZM25 59H28V61H25ZM36 59H39V61H36ZM42 59H48V62H42Z',
    },
    pocketrocket: {
      hull: 'M17 7L21 3H33V11H29V18H36V10H45V27H50V55H45V59H37V55H25V59H19V22H15V7Z',
      deck: 'M17 21H29M24 13H32M19 37H34V55M24 37V31H34V18M34 30H46M40 30V39H50M19 46H27V55M40 46H50M38 12V24H44M20 24H24M25 42H30',
      lights: 'M22 5H31V8H20ZM43 15H45V22H43ZM26 57H30V61H26ZM31 57H35V61H31Z',
    },
  };

function ShipProfile({ id }: { id: string }) {
  const profile = profiles[id];
  return (
    <span className="StationShuttleDispatch__profile" aria-hidden="true">
      {profile ? (
        <svg viewBox="0 0 64 64" width="64" height="64" aria-hidden="true">
          <path
            d={profile.hull}
            stroke="currentColor"
            fill="currentColor"
            fillOpacity="0.15"
          />
          <path
            d={profile.deck}
            stroke="currentColor"
            opacity="0.65"
            fill="none"
          />
          <path d={profile.lights} fill="var(--nav-amber)" />
        </svg>
      ) : (
        <Icon name="rocket" size={2} />
      )}
    </span>
  );
}

function DockStatus({ dock, compatible }: { dock: Dock; compatible: boolean }) {
  if (dock.status === 'reserved' && dock.seconds_left != null) {
    return (
      <Box color="average">
        {dock.ship ? `${dock.ship} · ` : ''}
        {dock.seconds_left > 0
          ? `Прибытие через ${arrivalTime(dock.seconds_left)}`
          : 'Прибывает'}
      </Box>
    );
  }

  switch (dock.status) {
    case 'occupied':
      return <Box color="label">Занят{dock.ship ? ` · ${dock.ship}` : ''}</Box>;
    case 'reserved':
      return (
        <Box color="average">
          Зарезервирован{dock.ship ? ` · ${dock.ship}` : ''}
        </Box>
      );
    case 'unavailable':
      return <Box>Недоступен</Box>;
    case 'free':
      return compatible ? (
        <Box color="good">Свободен</Box>
      ) : (
        <Box color="label">Не подходит выбранному кораблю</Box>
      );
  }
}

function orderBlocker(
  offer: Offer | undefined,
  selectedPrice: number | undefined,
  dock: Dock | undefined,
  freeDocks: Dock[],
  budget: Budget | undefined,
  hasBudgets: boolean,
) {
  if (!offer) {
    return 'Выберите корабль.';
  }
  if (selectedPrice !== offer.price) {
    return 'Цена изменилась. Выберите корабль снова.';
  }
  if (offer.price > 0) {
    if (!budget) {
      return hasBudgets
        ? 'Выберите счёт оплаты.'
        : 'Для платного заказа нужна личная ID и назначение на управление бюджетом.';
    }
    if (budget.available < offer.price) {
      return `На выбранном счёте не хватает ${credits(offer.price - budget.available)}`;
    }
  }
  if (!dock) {
    return freeDocks.length
      ? 'Выберите свободный причал.'
      : 'Для этого корабля нет свободных причалов.';
  }
  if (!freeDocks.includes(dock)) {
    return 'Выбранный причал больше недоступен. Выберите другой.';
  }
}

export function StationShuttleDispatch() {
  const { act, data } = useBackend<Data>();
  const {
    available,
    budgets = [],
    delivery_seconds,
    offers = [],
    docks = [],
    order_result,
  } = data;
  const [quote, setQuote] = useState<Pick<Offer, 'id' | 'price'>>();
  const [dockId, setDockId] = useState<string>();
  const [budgetId, setBudgetId] = useState<string>();
  const offer = offers.find(({ id }) => id === quote?.id);
  const dock = docks.find(({ id }) => id === dockId);
  const budget = budgets.find(({ id }) => id === budgetId);
  const requiresBudget = !!offer && offer.price > 0;
  const nextRequest = useRef(0);
  const [requestId, setRequestId] = useState<number>();
  const response = order_result?.id === requestId ? order_result : undefined;
  const awaitingResponse = requestId !== undefined && !response;
  const freeDocks = docks.filter(
    (entry) =>
      entry.status === 'free' &&
      (!offer || entry.compatible_offers.includes(offer.id)),
  );

  const blocker = orderBlocker(
    offer,
    quote?.price,
    dock,
    freeDocks,
    budget,
    budgets.length > 0,
  );

  return (
    <Window title="Терминал вызова кораблей" width={720} height={585}>
      <Window.Content scrollable className="ShipConsole StationShuttleDispatch">
        <ShipConsoleHeader
          code="DSP-01"
          title="Вызов корабля"
          status={
            available ? (
              <>
                <Icon name="clock" mr={0.5} aria-hidden="true" />
                Доставка за {delivery_seconds / 60} мин
              </>
            ) : (
              'Нет связи'
            )
          }
        />
        {!available ? (
          <NoticeBox danger>Нет связи со службой доставки кораблей.</NoticeBox>
        ) : (
          <>
            <Section title="Корабли">
              {!offers.length ? (
                <Box color="label">Сейчас нет кораблей для заказа.</Box>
              ) : (
                <div className="StationShuttleDispatch__offers">
                  {offers.map((entry) => {
                    const selected =
                      quote?.id === entry.id && quote.price === entry.price;
                    return (
                      <DispatchButton
                        key={entry.id}
                        className="StationShuttleDispatch__offer"
                        aria-pressed={selected}
                        disabled={awaitingResponse}
                        onClick={() => {
                          setRequestId(undefined);
                          setQuote({ id: entry.id, price: entry.price });
                          if (
                            entry.price > 0 &&
                            !budgetId &&
                            budgets.length === 1
                          ) {
                            setBudgetId(budgets[0].id);
                          }
                          if (quote?.id !== entry.id) {
                            setDockId(undefined);
                          }
                        }}
                      >
                        <ShipProfile id={entry.id} />
                        <span className="StationShuttleDispatch__details">
                          <span className="StationShuttleDispatch__class">
                            Класс {entry.ship_class}
                            {selected && (
                              <Icon name="check" aria-hidden="true" />
                            )}
                          </span>
                          <strong>{entry.name}</strong>
                          <span className="StationShuttleDispatch__price">
                            {entry.price === 0 ? (
                              <Box as="span" color="good">
                                Бесплатно
                              </Box>
                            ) : (
                              credits(entry.price)
                            )}
                          </span>
                        </span>
                      </DispatchButton>
                    );
                  })}
                </div>
              )}
            </Section>

            <Section
              title="Причалы"
              buttons={
                <Box color="label">
                  {offer ? 'Свободно для заказа' : 'Свободно'}{' '}
                  {freeDocks.length} из {docks.length}
                </Box>
              }
            >
              {!docks.length ? (
                <Box color="label">
                  На станции нет зарегистрированных причалов.
                </Box>
              ) : (
                docks.map((entry) => {
                  const compatible =
                    !offer || entry.compatible_offers.includes(offer.id);
                  const selectable = !!offer && freeDocks.includes(entry);
                  const selected = selectable && entry.id === dockId;
                  return (
                    <div
                      className={classes([
                        'StationShuttleDispatch__dock',
                        selected && 'StationShuttleDispatch__dock--selected',
                      ])}
                      key={entry.id}
                    >
                      <span
                        className="StationShuttleDispatch__plate"
                        title={
                          entry.dock_class
                            ? `Класс ${entry.dock_class}`
                            : 'Штатный причал'
                        }
                      >
                        {entry.dock_class || <Icon name="anchor" />}
                      </span>
                      <strong>{entry.name}</strong>
                      <DockStatus dock={entry} compatible={compatible} />
                      {selectable && (
                        <DispatchButton
                          aria-label={`Выбрать причал «${entry.name}»`}
                          aria-pressed={selected}
                          disabled={awaitingResponse}
                          onClick={() => {
                            setRequestId(undefined);
                            setDockId(entry.id);
                          }}
                        >
                          {selected ? (
                            <>
                              <Icon name="check" aria-hidden="true" /> Выбран
                            </>
                          ) : (
                            'Выбрать'
                          )}
                        </DispatchButton>
                      )}
                    </div>
                  );
                })
              )}
            </Section>

            <Section title="Подтверждение заказа">
              {requiresBudget && budgets.length > 0 && (
                <div className="StationShuttleDispatch__payment">
                  <Box color="label">
                    <Icon name="wallet" mr={0.5} aria-hidden="true" />
                    Счёт оплаты
                  </Box>
                  <div className="StationShuttleDispatch__accounts">
                    {budgets.map((entry) => (
                      <DispatchButton
                        key={entry.id}
                        aria-pressed={entry.id === budgetId}
                        disabled={awaitingResponse}
                        onClick={() => {
                          setBudgetId(entry.id);
                          setRequestId(undefined);
                        }}
                      >
                        <strong>
                          {entry.id === budgetId && (
                            <Icon name="check" mr={0.5} aria-hidden="true" />
                          )}
                          {entry.name}
                        </strong>
                        <Box
                          as="span"
                          color={
                            entry.available < offer.price
                              ? 'average'
                              : undefined
                          }
                        >
                          Доступно {credits(entry.available)}
                        </Box>
                      </DispatchButton>
                    ))}
                  </div>
                </div>
              )}
              <div className="StationShuttleDispatch__confirm">
                <div aria-live="polite">
                  {response ? (
                    <Box color={response.failed ? 'bad' : 'good'}>
                      {response.message}
                    </Box>
                  ) : awaitingResponse ? (
                    <Box>Проверка заказа…</Box>
                  ) : blocker ? (
                    <Box color="label">{blocker}</Box>
                  ) : (
                    <strong>
                      {offer?.name}{' '}
                      <Icon
                        name="arrow-right"
                        mx={0.5}
                        color="label"
                        aria-hidden="true"
                      />{' '}
                      {dock?.name}
                    </strong>
                  )}
                </div>
                {!(response && !response.failed) && (
                  <DispatchButton
                    disabled={!!blocker || awaitingResponse}
                    onClick={() => {
                      if (!blocker && !awaitingResponse && quote && dock) {
                        const id = ++nextRequest.current;
                        setRequestId(id);
                        act('order', {
                          offer_id: quote.id,
                          dock_id: dock.id,
                          expected_price: quote.price,
                          budget_id: requiresBudget ? budget?.id : undefined,
                          request_id: id,
                        });
                      }
                    }}
                  >
                    {offer?.price === 0
                      ? 'Вызвать бесплатно'
                      : offer
                        ? `Заказать за ${credits(offer.price)}`
                        : 'Заказать корабль'}
                  </DispatchButton>
                )}
              </div>
            </Section>
          </>
        )}
      </Window.Content>
    </Window>
  );
}
