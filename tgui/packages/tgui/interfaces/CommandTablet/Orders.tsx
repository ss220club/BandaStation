import { useMemo, useState } from 'react';
import {
  Box,
  Button,
  Collapsible,
  Icon,
  Input,
  Section,
  Stack,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  cargoSupplier as cargo,
  groupOrders,
  type Order,
  type OrderGroup,
  orderActionLabel,
  orderGroupActionLabel,
  orderGroupTitle,
  orderSections,
  orderStates,
} from './data';
import {
  buttonState,
  Credits,
  EntrySelect,
  LoadDetails,
  PriceRange,
  ReasonField,
  Status,
  StatusGroups,
} from './Fields';
import { HubApproval } from './HubApproval';
import { OrderForm, ProposalForm } from './OrderForms';
import { OrderLine } from './OrderLine';
import { useReturnScroll } from './useReturnScroll';

const orderFilters = [
  { id: '', name: 'Все состояния' },
  ...Object.entries(orderStates).map(([id, [name]]) => ({ id, name })),
];
const cargoOrderFilters = [
  orderFilters[0],
  { id: 'to_buy', name: 'К закупке' },
  { id: 'to_deliver', name: 'К доставке' },
  ...orderFilters.slice(1),
];
const queueLabels = {
  all: 'Все',
  incoming: 'Входящие',
  outgoing: 'Исходящие',
  pending: 'Требуют решения',
};
type Queue = keyof typeof queueLabels;
const emptyQueues: Record<Queue, string> = {
  all: 'Заявок за смену пока нет.',
  incoming: 'Вашему отделу пока ничего не заказали.',
  outgoing: 'Ваш отдел пока не отправлял заявок.',
  pending: 'Сейчас ни одна заявка не требует вашего решения.',
};

export function Orders(props: {
  reference?: string;
  decisionOnly?: boolean;
  create?: boolean;
  openHistory?: (reference: string) => void;
}) {
  const { data } = useBackend<CommandData>();
  const { orders = [], budgets = [], pda, requestDepartments } = data;
  const cargoView = !!(data.canCargo || data.cargoLogistics);
  const reviewsSecurity = requestDepartments?.some(
    (source) => source.canOrderCargo,
  );
  const [filter, setFilter] = useState('');
  const [queue, setQueue] = useState<Queue>(
    props.decisionOnly ? 'pending' : 'all',
  );
  const [search, setSearch] = useState('');
  const [collapsed, setCollapsed] = useState<Record<string, boolean>>({});
  const [selected, setSelected] = useState(props.reference ?? '');
  const [creating, setCreating] = useState(!!props.create);
  const sources = useMemo(
    () => requestDepartments ?? budgets.filter((budget) => budget.canSpend),
    [requestDepartments, budgets],
  );
  const queues = useMemo(() => {
    const accounts = new Set(
      budgets.filter((budget) => budget.canSpend).map((budget) => budget.id),
    );
    const all = groupOrders(orders).sort((a, b) => Number(b.id) - Number(a.id));
    return {
      all,
      incoming: all.filter(
        ({ items }) =>
          ((items[0].supplier || cargo.id) === data.role ||
            (data.canCargo && (items[0].supplier || cargo.id) === cargo.id)) &&
          items.some(
            (row) =>
              row.status !== 'department_review' && row.status !== 'rejected',
          ),
      ),
      outgoing: all.filter(
        ({ items }) =>
          items[0].isRequester || accounts.has(items[0].departmentId),
      ),
      pending: all.filter(orderGroupActionLabel),
    };
  }, [orders, data.role, data.canCargo, budgets]);
  const sections = useMemo(
    () => orderSections(queues[queue], search, filter),
    [queues, queue, search, filter],
  );
  const group = queues.all.find(
    (entry) =>
      entry.id === selected || entry.items.some((item) => item.id === selected),
  );
  const canCreate = sources.length > 0;
  const savePosition = useReturnScroll(
    creating && canCreate ? 'create' : group?.id,
  );
  const availableQueues: Queue[] = ['all'];
  if (!data.adjunct) availableQueues.push('pending');
  if (!pda && !data.adjunct) {
    if (data.suppliers?.some((supplier) => supplier.id === data.role)) {
      availableQueues.push('incoming');
    }
    if (sources.length) availableQueues.push('outgoing');
  }

  if (creating && canCreate) {
    return (
      <OrderForm
        sources={sources}
        close={() => setCreating(false)}
        openOrder={setSelected}
      />
    );
  }
  if (group) {
    if (group.items[0].summary) {
      return (
        <LoadDetails
          page="orders"
          reference={selected}
          close={() => setSelected('')}
        />
      );
    }
    return (
      <OrderDetail
        key={group.id}
        group={group}
        selected={selected}
        close={() => setSelected('')}
        openHistory={props.openHistory}
      />
    );
  }

  return (
    <Section
      title={
        reviewsSecurity
          ? 'Закупки СБ и мои заявки'
          : pda && !cargoView
            ? 'Мои заявки и грузы'
            : 'Заявки отделов'
      }
      buttons={
        canCreate && (
          <Button
            className="CommandTablet__primary"
            icon="plus"
            id="tablet-create-order"
            onClick={(event) => {
              savePosition(event.currentTarget);
              setCreating(true);
            }}
          >
            Новая заявка
          </Button>
        )
      }
    >
      {availableQueues.length > 1 && (
        <div
          className="CommandTabletRecords__switch"
          role="group"
          aria-label="Группы заявок"
        >
          {availableQueues.map((key) => (
            <Button
              key={key}
              icon={
                key === 'pending' && queues.pending.length > 0
                  ? 'clock'
                  : undefined
              }
              selected={queue === key}
              {...buttonState()}
              aria-pressed={queue === key}
              onClick={() => {
                setCollapsed({});
                setQueue(key);
              }}
            >
              {queueLabels[key]} · {queues[key].length}
            </Button>
          ))}
        </div>
      )}
      {orders.length > 0 && (
        <Stack mb={1} align="center" wrap="wrap">
          <Stack.Item grow basis="16rem">
            <Input
              fluid
              aria-label="Поиск заявок"
              placeholder="Название, номер или отдел"
              value={search}
              onChange={(value) => {
                setCollapsed({});
                setSearch(value);
              }}
            />
          </Stack.Item>
          <Stack.Item width={20} maxWidth="100%">
            <EntrySelect
              options={cargoView ? cargoOrderFilters : orderFilters}
              value={filter}
              onChange={(value) => {
                setCollapsed({});
                setFilter(value);
              }}
              placeholder="Все состояния"
            />
          </Stack.Item>
        </Stack>
      )}
      {!sections.length ? (
        <Box color="label">
          {filter || search.trim()
            ? 'По заданным условиям заявок нет.'
            : emptyQueues[queue]}
          {!!(filter || search.trim()) && (
            <Button
              ml={1}
              onClick={() => {
                setFilter('');
                setSearch('');
                setCollapsed({});
              }}
            >
              Сбросить поиск и статус
            </Button>
          )}
        </Box>
      ) : (
        <StatusGroups
          groups={sections}
          collapsed={collapsed}
          onChange={setCollapsed}
        >
          {({ group, match }) => {
            const row = group.items[0];
            const title = orderGroupTitle(group);
            return (
              <button
                type="button"
                key={group.id}
                className="CommandTabletOps__orderRow candystripe"
                aria-label={`Открыть заявку №${group.id} · ${title}`}
                id={`tablet-order-${group.id}`}
                onClick={(event) => {
                  savePosition(event.currentTarget);
                  setSelected(match.id);
                }}
              >
                <span className="CommandTabletOps__orderInfo">
                  <strong>
                    {title}
                    {group.items.length === 1 && ` · ${row.count} шт.`}
                  </strong>
                  <span className="CommandTabletOps__orderMeta">
                    №{group.id} · {row.department} <Icon name="arrow-right" />{' '}
                    {row.supplierName || cargo.name}
                  </span>
                  {cargoView &&
                    (!row.supplier || row.supplier === cargo.id) && (
                      <CargoRoute group={group} />
                    )}
                </span>
                <span>
                  <GroupStatus group={group} />
                  <span className="CommandTabletOps__orderMeta">
                    {orderActionLabel(match)}
                  </span>
                </span>
                <Icon name="chevron-right" color="label" aria-hidden="true" />
              </button>
            );
          }}
        </StatusGroups>
      )}
    </Section>
  );
}

function GroupStatus({ group }: { group: OrderGroup }) {
  const { items } = group;
  if (items.every((item) => item.status === items[0].status))
    return <Status value={items[0].status} states={orderStates} />;
  const received = items.filter((item) => item.status === 'received').length;
  return (
    <span className="CommandTablet__status">
      Выдано {received} из {items.length} поз.
    </span>
  );
}

function CargoRoute({ group }: { group: OrderGroup }) {
  const order = group.items[0];
  return (
    <span className="CommandTabletOps__pickup">
      {group.items.map((item) => (
        <span key={item.id}>
          {item.status === 'approved' &&
            !!item.hub &&
            item.offerItems?.map((product) =>
              product.remaining ? (
                <span key={product.id}>
                  Закупить {product.remaining} шт. · {product.pack} · {item.hub}
                </span>
              ) : null,
            )}
          {item.pickups?.map((pickup) => (
            <span key={pickup.id}>
              {pickup.collector} · к доставке {pickup.remaining} шт. ·{' '}
              {pickup.pack} · {pickup.hub}
            </span>
          ))}
          {!!item.stationStock && item.status === 'in_progress' && (
            <span>
              Со станции · {item.title} · {item.count} шт.
            </span>
          )}
        </span>
      ))}
      <span className="CommandTabletOps__orderMeta">
        Выдача · {order.destination}
        {order.recipientName && ` · ${order.recipientName}`}
      </span>
    </span>
  );
}

function OrderDetail(props: {
  group: OrderGroup;
  selected: string;
  close: () => void;
  openHistory?: (reference: string) => void;
}) {
  const { group, selected, close, openHistory } = props;
  const { data } = useBackend<CommandData>();
  const { items } = group;
  const first = items[0];
  const [lineId, setLineId] = useState(selected);
  const order = items.find((item) => item.id === lineId) ?? first;
  const [proposing, setProposing] = useState(false);
  const showProposal = proposing && !data.adjunct && !!order.canPropose;
  const review = !data.adjunct && !!first.canReview;
  const hubReview = review && !!first.requestedPack && !!data.canCargo;
  const pending = useMemo(
    () => (hubReview ? items : items.filter((item) => item.canApproveHub)),
    [hubReview, items],
  );
  const savePosition = useReturnScroll(showProposal ? 'proposal' : undefined);
  if (showProposal) {
    return <ProposalForm order={order} close={() => setProposing(false)} />;
  }
  const awaitingReview = first.status === 'department_review';
  const choosingHubs = pending.length === items.length;
  const sameRecipient = first.recipientName === first.requesterName;
  let minTotal = 0;
  let maxTotal = 0;
  if (first.requestedPack) {
    for (const item of items) {
      if (item.status === 'canceled' || item.status === 'rejected') continue;
      const remaining = item.count - item.purchased;
      minTotal += item.total ?? remaining * (item.minPrice ?? 0);
      maxTotal += item.total ?? remaining * (item.maxPrice ?? 0);
    }
  }
  return (
    <Stack vertical>
      <Stack.Item>
        <Section
          title={
            <span className="CommandTabletOps__heading">
              Заявка №{group.id}
              <GroupStatus group={group} />
            </span>
          }
          buttons={
            <>
              {openHistory && (
                <Button
                  icon="clock-rotate-left"
                  onClick={() => openHistory(group.id)}
                >
                  История заявки
                </Button>
              )}
              <Button icon="arrow-left" onClick={close}>
                К заявкам
              </Button>
            </>
          }
        >
          <dl className="CommandTabletOps__route">
            <div>
              <dt>{choosingHubs ? 'Счёт' : 'Заказчик'}</dt>
              <dd>{first.department}</dd>
            </div>
            {!choosingHubs && (
              <div>
                <dt>Исполнитель</dt>
                <dd>{first.supplierName || cargo.name}</dd>
              </div>
            )}
            {!!first.requesterName && (
              <div>
                <dt>
                  {sameRecipient ? 'Заявитель и получатель' : 'Заявитель'}
                </dt>
                <dd>{first.requesterName}</dd>
              </div>
            )}
            <div>
              <dt>Место выдачи</dt>
              <dd>{first.destination}</dd>
            </div>
            {!!first.recipientName && !sameRecipient && (
              <div>
                <dt>Получатель</dt>
                <dd>{first.recipientName}</dd>
              </div>
            )}
            {!!first.autoApproveLimit && (
              <div>
                <dt>Автосогласование</dt>
                <dd>
                  {awaitingReview ? 'Запрошено до ' : 'До '}
                  <Credits value={first.autoApproveLimit} /> за всю заявку
                </dd>
              </div>
            )}
          </dl>
          {!!first.reason && <Box mb={1}>Основание — {first.reason}</Box>}
          {first.status === 'rejected' && !!first.rejectionComment && (
            <Box mb={1} color="bad">
              Причина отказа — {first.rejectionComment}
            </Box>
          )}
          {(!choosingHubs || items.length === 1) && (
            <OrderItems
              items={items}
              activeId={order.id}
              onSelect={(id) => {
                setProposing(false);
                setLineId(id);
              }}
            />
          )}
          {maxTotal > 0 && (
            <Box className="CommandTabletOps__total">
              {!data.canCargo &&
                (awaitingReview ||
                  items.some((item) => item.status === 'submitted')) && (
                  <span>
                    Снабжение выберет узлы в пределах указанной суммы.
                  </span>
                )}
              <strong>
                К закупке <PriceRange min={minTotal} max={maxTotal} />
              </strong>
            </Box>
          )}
          {!!order.requestedPack && order.status === 'approved' && (
            <Box mt={0.75}>Резерв до {order.expires}</Box>
          )}
          {order.status === 'approved' && (
            <Box color="label" mt={0.75}>
              Любой грузчик может забрать товар в разделе «Согласованные
              закупки» терминала узла.
            </Box>
          )}
          {order.status === 'approved' && order.hubOptions && (
            <Collapsible
              key={`${order.id}:${order.offerRevision}:${order.purchased}`}
              mt={1}
              title={`Сменить узел · осталось ${order.count - order.purchased} шт.`}
            >
              <HubApproval
                items={[order]}
                activeId={order.id}
                onSelect={setLineId}
                mode="change"
              />
            </Collapsible>
          )}
        </Section>
      </Stack.Item>
      {(pending.length > 0 || review) && (
        <Stack.Item>
          <Section
            title={pending.length ? 'Закупка на узлах' : 'Согласование заявки'}
          >
            {pending.length === 1 && !choosingHubs && (
              <Box bold mb={0.5}>
                {pending[0].title} · {pending[0].count - pending[0].purchased}{' '}
                шт.
              </Box>
            )}
            {pending.length > 0 && (
              <HubApproval
                items={pending}
                activeId={order.id}
                onSelect={setLineId}
                mode={hubReview ? 'review' : 'approve'}
              />
            )}
            {review && (
              <ReviewOrder
                id={group.id}
                limit={first.autoApproveLimit}
                approveHub={hubReview}
              />
            )}
          </Section>
        </Stack.Item>
      )}
      {!awaitingReview && first.status !== 'rejected' && (
        <Stack.Item>
          <OrderLine
            key={order.id}
            order={order}
            propose={(control) => {
              savePosition(control);
              setProposing(true);
            }}
          />
        </Stack.Item>
      )}
    </Stack>
  );
}

function OrderItems(props: {
  items: Order[];
  activeId: string;
  onSelect: (id: string) => void;
}) {
  const { items, activeId, onSelect } = props;
  const { status } = items[0];
  const selectable =
    items.length > 1 && status !== 'department_review' && status !== 'rejected';
  const mixed = items.some((item) => item.status !== status);
  const showPrices = items.some((item) => item.minPrice && item.maxPrice);

  return (
    <div
      className="CommandTabletOps__lineList"
      role="group"
      aria-label="Состав заявки"
      data-prices={showPrices}
    >
      <div className="CommandTabletOps__lineRow CommandTabletOps__columns">
        <span>Состав заявки · {items.length}</span>
        <span>Кол-во</span>
        {showPrices && <span>Цена за шт.</span>}
      </div>
      {items.map((item) => {
        // The last quote can cover only the remainder after a partial purchase.
        const batch =
          item.offerItems?.[0]?.count ?? item.count - item.purchased;
        const content = (
          <>
            <span>
              {selectable && (
                <Icon
                  name={item.id === activeId ? 'circle-check' : 'circle-o'}
                  mr={1}
                />
              )}
              <strong>{item.title}</strong>
              {mixed && (
                <span className="CommandTabletOps__orderMeta">
                  <Status value={item.status} states={orderStates} />
                </span>
              )}
              {!!item.requestedPack && !!item.hub && (
                <span className="CommandTabletOps__orderMeta">{item.hub}</span>
              )}
            </span>
            <span>{item.count} шт.</span>
            {showPrices && (
              <span>
                <UnitPrice item={item} />
                {!!item.minPrice && batch < item.count && (
                  <span className="CommandTabletOps__orderMeta">
                    {item.hub ? 'Последняя партия' : 'Остаток'} · {batch} шт.
                  </span>
                )}
              </span>
            )}
          </>
        );
        return selectable ? (
          <button
            key={item.id}
            className="CommandTabletOps__lineRow"
            type="button"
            aria-pressed={item.id === activeId}
            onClick={() => onSelect(item.id)}
          >
            {content}
          </button>
        ) : (
          <div key={item.id} className="CommandTabletOps__lineRow">
            {content}
          </div>
        );
      })}
    </div>
  );
}

function UnitPrice({ item }: { item: Order }) {
  const price = item.offerItems?.[0]?.unitPrice;
  if (price) return <Credits value={price} />;
  if (!item.minPrice || !item.maxPrice) return null;
  return <PriceRange min={item.minPrice} max={item.maxPrice} />;
}

function ReviewOrder({
  id,
  limit,
  approveHub,
}: {
  id: string;
  limit?: number;
  approveHub: boolean;
}) {
  const { act } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  const [automatic, setAutomatic] = useState(false);
  return (
    <>
      {!!limit && (
        <Box mb={1}>
          <Button.Checkbox
            color="default"
            {...buttonState()}
            aria-pressed={automatic}
            checked={automatic}
            onClick={() => setAutomatic(!automatic)}
          >
            Разрешить автосогласование до <Credits value={limit} />
          </Button.Checkbox>
          <Box color="label" mt={0.5}>
            Без этой отметки цены снабжения нужно будет утвердить вручную.
          </Box>
        </Box>
      )}
      <Box className="CommandTablet__actions">
        {!approveHub && (
          <Button
            {...buttonState()}
            className="CommandTablet__primary"
            icon="check"
            onClick={() =>
              act('review_order', {
                id,
                approve: true,
                autoApproveLimit: automatic ? limit : undefined,
              })
            }
          >
            Согласовать и отправить
          </Button>
        )}
        <ReasonField
          label="Причина отказа"
          placeholder="Для отказа укажите причину"
          value={comment}
          onChange={setComment}
          maxLength={400}
        >
          <Button.Confirm
            color="bad"
            icon="xmark"
            {...buttonState(!comment.trim())}
            confirmContent="Подтвердить отказ"
            onClick={() =>
              act('review_order', {
                id,
                approve: false,
                comment: comment.trim(),
              })
            }
          >
            Отклонить заявку
          </Button.Confirm>
        </ReasonField>
      </Box>
    </>
  );
}
