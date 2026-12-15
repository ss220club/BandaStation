import { type ReactNode, useId, useMemo, useRef, useState } from 'react';
import { DmIcon, Icon } from 'tgui-core/components';
import { formatMoney } from 'tgui-core/format';
import { decodeHtmlEntities } from 'tgui-core/string';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import {
  reportGroups,
  type SortOrder,
  type TradeHub,
  type TradeOffer,
  type TradeReport,
  type TradeRequest,
} from './SectorTradeMonitor/report';

function clock(seconds: number) {
  const minutes = Math.floor(seconds / 60);
  return `${minutes}:${String(seconds % 60).padStart(2, '0')}`;
}

function acceptance(request: TradeRequest, hubUnavailable: boolean) {
  if (hubUnavailable) return 'Приём закрыт';
  if (request.status === 'renewing') return 'Смена заявки';
  if (request.status === 'restocking') return 'Партия принята';
  return request.quantity === null ? 'Без лимита' : `${request.quantity} ед.`;
}

function Problem({ message }: { message: string }) {
  return (
    <small className="SectorTradeMonitor__warning">
      <Icon aria-hidden="true" name="triangle-exclamation" /> {message}
    </small>
  );
}

function Source({ hub, problem }: { hub: TradeHub; problem: string | null }) {
  return (
    <>
      <small className="SectorTradeMonitor__source" title={hub.specialization}>
        {hub.name} · Репутация {hub.reputation}/100
      </small>
      {problem && <Problem message={problem} />}
    </>
  );
}

function ProductCell({
  item,
  children,
}: {
  item: TradeOffer | TradeRequest;
  children: ReactNode;
}) {
  const fallback = <Icon name="box" color="label" size={1.5} />;
  return (
    <th scope="row">
      <div className="SectorTradeMonitor__product">
        <span className="SectorTradeMonitor__preview" aria-hidden="true">
          {item.preview ? (
            <DmIcon {...item.preview} fallback={fallback} />
          ) : (
            fallback
          )}
        </span>
        <div>{children}</div>
      </div>
    </th>
  );
}

function OfferRow({
  offer,
  hub,
  showHub,
}: {
  offer: TradeOffer;
  hub: TradeHub;
  showHub: boolean;
}) {
  const [expanded, setExpanded] = useState(false);
  const contentsId = useId();
  return (
    <>
      <tr
        className={
          !offer.stock || hub.output_problem
            ? 'SectorTradeMonitor__unavailable'
            : undefined
        }
      >
        <ProductCell item={offer}>
          <button
            type="button"
            className="SectorTradeMonitor__packToggle"
            aria-label={`Состав поставки: ${offer.name}`}
            aria-expanded={expanded}
            aria-controls={expanded ? contentsId : undefined}
            onClick={() => setExpanded(!expanded)}
          >
            <Icon
              aria-hidden="true"
              name={expanded ? 'chevron-down' : 'chevron-right'}
            />
            {offer.name}
          </button>
          <small>{offer.group}</small>
          {showHub && <Source hub={hub} problem={hub.output_problem} />}
        </ProductCell>
        <td>{offer.stock === 0 ? 'Нет в наличии' : offer.stock}</td>
        <td>{formatMoney(offer.price)} кр.</td>
      </tr>
      {expanded && (
        <tr className="SectorTradeMonitor__detail" id={contentsId}>
          <td colSpan={3}>
            <div className="SectorTradeMonitor__contents">
              <strong>Содержимое поставки</strong>
              {offer.description && (
                <p>{decodeHtmlEntities(offer.description)}</p>
              )}
              {offer.contents?.length ? (
                <ul>
                  {offer.contents.map((entry, index) => (
                    <li key={`${entry.name}:${index}`}>
                      <span>{entry.name}</span> <span>× {entry.amount}</span>
                    </li>
                  ))}
                </ul>
              ) : (
                !offer.description && <p>Точный состав не указан.</p>
              )}
            </div>
          </td>
        </tr>
      )}
    </>
  );
}

function RequestRow({
  request,
  hub,
  showHub,
  age,
}: {
  request: TradeRequest;
  hub: TradeHub;
  showHub: boolean;
  age: number;
}) {
  const rate = request.rate_percent;
  const expired = rate != null && age >= (request.rate_seconds_left ?? 0);
  const unavailable = hub.input_problem || expired || request.status !== 'open';
  return (
    <tr className={unavailable ? 'SectorTradeMonitor__unavailable' : undefined}>
      <ProductCell item={request}>
        {request.name}
        {!!request.high_demand && (
          <small className="SectorTradeMonitor__premium">Высокий спрос</small>
        )}
        {showHub && <Source hub={hub} problem={hub.input_problem} />}
      </ProductCell>
      <td>{acceptance(request, !!hub.input_problem)}</td>
      <td>
        {rate == null ? (
          request.unit_reward == null ? (
            '—'
          ) : (
            `${formatMoney(request.unit_reward)} кр./ед.`
          )
        ) : (
          <>
            {rate}%<small>от экспорта</small>
            {expired && (
              <small className="SectorTradeMonitor__warning">Курс истёк</small>
            )}
          </>
        )}
      </td>
    </tr>
  );
}

export function SectorTradeMonitor() {
  const { act, data } = useBackend<TradeReport>();
  const { sector, hubs, can_refresh, age_seconds, refresh_seconds } = data;
  const [query, setQuery] = useState('');
  const [hubId, setHubId] = useState('');
  const [sort, setSort] = useState<SortOrder>('hub');
  const [showOffers, setShowOffers] = useState(false);
  const searchInput = useRef<HTMLInputElement>(null);
  const reportBody = useRef<HTMLElement>(null);
  const selectedHub = hubs?.find((hub) => hub.id === hubId);
  const groups = useMemo(
    () =>
      reportGroups(
        selectedHub ? [selectedHub] : (hubs ?? []),
        showOffers,
        query,
        sort,
      ),
    [selectedHub, hubs, showOffers, query, sort],
  );

  function rewindReport() {
    if (reportBody.current) reportBody.current.scrollTop = 0;
  }

  return (
    <Window
      title="Торговая сводка сектора"
      width={670}
      height={570}
      theme="ntos"
    >
      <Window.Content fitted className="SectorTradeMonitor">
        <header className="SectorTradeMonitor__toolbar">
          <div className="SectorTradeMonitor__masthead">
            <Icon
              className="SectorTradeMonitor__brand"
              aria-hidden="true"
              name="tg-nanotrasen-logo"
            />
            <div>
              <h1>{sector ?? 'Сектор недоступен'}</h1>
              {sector && (
                <small>
                  {age_seconds == null
                    ? 'Сводка ещё не получена'
                    : `Сводка получена ${clock(age_seconds)} назад`}
                </small>
              )}
            </div>
            {!!can_refresh && (
              <button
                type="button"
                className="SectorTradeMonitor__refresh"
                disabled={!sector || refresh_seconds > 0}
                onClick={() => act('refresh')}
              >
                <Icon aria-hidden="true" name="rotate" />{' '}
                {age_seconds == null
                  ? 'Запросить сводку'
                  : refresh_seconds > 0
                    ? `Обновить через ${clock(refresh_seconds)}`
                    : 'Обновить сводку'}
              </button>
            )}
          </div>
          {!!hubs?.length && (
            <div className="SectorTradeMonitor__filters">
              <label className="SectorTradeMonitor__search">
                <Icon aria-hidden="true" name="magnifying-glass" />
                <input
                  ref={searchInput}
                  type="search"
                  aria-label="Поиск по товару, узлу или фракции"
                  placeholder="Товар, узел или фракция"
                  value={query}
                  onChange={(event) => {
                    setQuery(event.currentTarget.value);
                    rewindReport();
                  }}
                />
              </label>
              <select
                aria-label="Торговый узел"
                value={selectedHub?.id ?? ''}
                onChange={(event) => {
                  setHubId(event.currentTarget.value);
                  rewindReport();
                }}
              >
                <option value="">Все узлы</option>
                {hubs.map((hub) => (
                  <option key={hub.id} value={hub.id}>
                    {hub.name}
                  </option>
                ))}
              </select>
              <select
                aria-label="Сортировка по цене"
                value={sort}
                onChange={(event) => {
                  setSort(event.currentTarget.value as SortOrder);
                  rewindReport();
                }}
              >
                <option value="hub">По узлам</option>
                <option value="asc">
                  {showOffers ? 'Сначала дешевле' : 'Выплата ниже'}
                </option>
                <option value="desc">
                  {showOffers ? 'Сначала дороже' : 'Выплата выше'}
                </option>
              </select>
            </div>
          )}
        </header>
        {!!hubs?.length && (
          <nav
            className="SectorTradeMonitor__directions"
            aria-label="Сторона сделки"
          >
            <button
              type="button"
              aria-pressed={!showOffers}
              onClick={() => {
                setShowOffers(false);
                rewindReport();
              }}
            >
              <Icon aria-hidden="true" name="arrow-right-to-bracket" /> Узлы
              покупают
            </button>
            <button
              type="button"
              aria-pressed={showOffers}
              onClick={() => {
                setShowOffers(true);
                rewindReport();
              }}
            >
              <Icon aria-hidden="true" name="arrow-right-from-bracket" /> Узлы
              продают
            </button>
          </nav>
        )}
        <main className="SectorTradeMonitor__body" ref={reportBody}>
          {!sector ? (
            <p>Нет связи с сектором станции. Проверьте консоль позже.</p>
          ) : age_seconds == null ? (
            <p>
              {can_refresh
                ? 'Запросите сводку, чтобы увидеть спрос и ассортимент узлов.'
                : 'Сводка появится, когда её запросит карго или командование.'}
            </p>
          ) : !hubs?.length ? (
            <p>В секторе нет торговых узлов, передавших сводку.</p>
          ) : !groups.length ? (
            <div className="SectorTradeMonitor__empty">
              <p>
                {query.trim()
                  ? 'По этому запросу ничего не найдено.'
                  : 'Доступных позиций нет.'}
              </p>
              {(query.trim() || selectedHub) && (
                <button
                  type="button"
                  onClick={() => {
                    setQuery('');
                    setHubId('');
                    searchInput.current?.focus();
                  }}
                >
                  Сбросить фильтры
                </button>
              )}
            </div>
          ) : (
            <table aria-label={showOffers ? 'Узлы продают' : 'Узлы покупают'}>
              <thead>
                <tr>
                  <th scope="col">Товар</th>
                  <th scope="col">{showOffers ? 'Поставок' : 'К приёму'}</th>
                  <th
                    scope="col"
                    aria-sort={
                      sort === 'hub'
                        ? undefined
                        : sort === 'asc'
                          ? 'ascending'
                          : 'descending'
                    }
                  >
                    {showOffers ? 'Цена поставки' : 'Выплата'}
                  </th>
                </tr>
              </thead>
              {groups.map(({ key, hub, heading, rows }) => {
                const problem = showOffers
                  ? hub?.output_problem
                  : hub?.input_problem;
                return (
                  <tbody key={key}>
                    {(hub || heading) && (
                      <tr className="SectorTradeMonitor__hub">
                        <th colSpan={3} scope="rowgroup">
                          <div
                            className="SectorTradeMonitor__hubName"
                            title={hub?.specialization}
                          >
                            <strong>{hub?.name ?? heading}</strong>
                            {hub && (
                              <span>
                                Ваша репутация <b>{hub.reputation}</b>/100
                              </span>
                            )}
                          </div>
                          {problem && <Problem message={problem} />}
                        </th>
                      </tr>
                    )}
                    {rows.map(({ hub: source, item }) => {
                      const rowKey = `${source.id}:${item.id}`;
                      return 'price' in item ? (
                        <OfferRow
                          key={rowKey}
                          offer={item}
                          hub={source}
                          showHub={!hub}
                        />
                      ) : (
                        <RequestRow
                          key={rowKey}
                          request={item}
                          hub={source}
                          showHub={!hub}
                          age={age_seconds}
                        />
                      );
                    })}
                  </tbody>
                );
              })}
            </table>
          )}
        </main>
      </Window.Content>
    </Window>
  );
}
