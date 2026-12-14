import { useState } from 'react';
import {
  Box,
  Button,
  Input,
  LabeledList,
  Section,
  Stack,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  cargoSupplier,
  needsNewQuote,
  type Order,
  personalAccount,
  wholeNumber,
} from './data';
import { buttonState, Credits, EntrySelect, ReasonField } from './Fields';

export function OrderLine({
  order,
  propose,
}: {
  order: Order;
  propose: (control: HTMLElement) => void;
}) {
  const { act, data } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  const [enteredCount, setCount] = useState<string>();
  const [pickupId, setPickupId] = useState('');
  const pickups = order.pickups ?? [];
  const pickup =
    pickups.length === 1 && !pickupId
      ? pickups[0]
      : pickups.find((entry) => entry.id === pickupId);
  const editable = !data.adjunct || !!order.isRequester;
  const offer = editable && order.canPropose;
  const approvable = editable && order.canApprove;
  const cancelable = editable && order.canCancel;
  const dispatchable = editable && order.canDispatch;
  const receivable = order.canReceive;
  const canAccept = editable && order.canAccept;
  const canDecline = editable && order.canDecline;
  const canFulfill = editable && order.canFulfill;
  const cargoOrder = !order.supplier || order.supplier === cargoSupplier.id;
  const deliverable = pickups.length
    ? (pickup?.remaining ?? 0)
    : order.purchased - order.delivered;
  const acceptable = order.delivered - order.received;
  const receiver =
    order.departmentId === personalAccount
      ? 'Заявитель'
      : order.recipientName
        ? 'Получатель или распорядитель счёта'
        : 'Распорядитель счёта';
  const count =
    enteredCount ??
    (cargoOrder && !order.stationStock ? '1' : String(Math.max(1, acceptable)));
  const quantity = wholeNumber(count);
  const available = data.budgets?.find(
    (budget) => budget.id === order.departmentId,
  )?.available;
  const reasonLabel = canDecline
    ? 'Причина отказа'
    : approvable && cancelable
      ? 'Причина пересмотра или отмены'
      : approvable
        ? 'Причина пересмотра'
        : 'Причина отмены';
  const insufficient =
    available != null && order.total != null && order.total > available;

  return (
    <Stack vertical>
      {!!(
        order.purchased ||
        order.delivered ||
        order.stationStock ||
        order.rejectionComment
      ) && (
        <Stack.Item>
          <Section
            title={
              order.stationStock ? `${order.title} · со станции` : order.title
            }
          >
            {order.status === 'supplier_declined' &&
              !!order.rejectionComment && (
                <Box mb={1}>Причина отказа: {order.rejectionComment}</Box>
              )}
            <Stack justify="space-between" wrap="wrap">
              {cargoOrder && !order.stationStock && (
                <Stack.Item>
                  Куплено{' '}
                  <Box inline bold>
                    {order.purchased}
                  </Box>
                </Stack.Item>
              )}
              <Stack.Item>
                {cargoOrder && !order.stationStock
                  ? 'Доставлено'
                  : 'Подготовлено'}{' '}
                <Box inline bold>
                  {order.delivered}
                </Box>
              </Stack.Item>
              <Stack.Item>
                Получено{' '}
                <Box inline bold>
                  {order.received}
                </Box>
              </Stack.Item>
            </Stack>
            {!!order.collectors?.length && (
              <Box mt={0.75}>
                <Box color="label">Получили на узле</Box>
                {order.collectors.map(({ name, count }, index) => (
                  <Box key={index}>
                    {name} · {count} шт.
                  </Box>
                ))}
              </Box>
            )}
            {order.purchased > order.delivered && (
              <Box mt={0.75}>
                Когда груз на месте выдачи, квартирмейстер или капитан отмечает
                доставку на командном планшете.
              </Box>
            )}
            {acceptable > 0 && (
              <Box mt={0.75}>
                К выдаче · {acceptable} шт. {receiver} подтверждает получение
                после передачи груза.
              </Box>
            )}
            {!!dispatchable && (pickups.length > 1 || !!pickupId) && (
              <EntrySelect
                options={pickups.map((entry) => ({
                  id: entry.id,
                  name: `${entry.collector} · ${entry.remaining} шт. · ${entry.pack} · ${entry.hub}`,
                }))}
                value={pickupId}
                onChange={(id) => {
                  setPickupId(id);
                  setCount(undefined);
                }}
                placeholder="Выберите партию для доставки"
              />
            )}
            {!!(dispatchable || receivable) && (
              <Box mt={1}>
                <Box inline mr={1} color="label">
                  Количество, шт.
                </Box>
                <Input
                  width={6}
                  aria-label="Количество, шт."
                  value={count}
                  onChange={setCount}
                />
                {!!dispatchable && (
                  <Button
                    className={
                      receivable ? undefined : 'CommandTablet__primary'
                    }
                    icon="truck"
                    ml={1}
                    disabled={!quantity || quantity > deliverable}
                    onClick={() =>
                      act('dispatch_order', {
                        id: order.id,
                        count: quantity,
                        pickup: pickup?.id,
                        expectedRevision: pickup?.revision,
                      })
                    }
                  >
                    Отметить доставку
                  </Button>
                )}
                {!!receivable && (
                  <Button
                    className="CommandTablet__primary"
                    icon="box-open"
                    ml={1}
                    disabled={!quantity || quantity > acceptable}
                    onClick={() =>
                      act('receive_order', {
                        id: order.id,
                        count: quantity,
                        expectedReceived: order.received,
                      })
                    }
                  >
                    Подтвердить получение
                  </Button>
                )}
              </Box>
            )}
          </Section>
        </Stack.Item>
      )}
      {pickups.length > 0 && (
        <Stack.Item>
          <Section title="Ожидают доставки">
            <LabeledList>
              {pickups.map((entry) => (
                <LabeledList.Item key={entry.id} label={entry.hub}>
                  {entry.collector} · {entry.pack} · {entry.remaining} шт.
                </LabeledList.Item>
              ))}
            </LabeledList>
          </Section>
        </Stack.Item>
      )}
      {!!order.hub && !order.requestedPack && (
        <Stack.Item>
          <Section
            title={
              order.purchased === order.count
                ? 'Состав закупки'
                : 'Предложение снабжения'
            }
          >
            <LabeledList>
              <LabeledList.Item label="Торговый узел">
                {order.hub}
              </LabeledList.Item>
              {order.offerItems?.map((item, index) => (
                <LabeledList.Item key={item.id} label={`Позиция ${index + 1}`}>
                  {item.pack} · {item.count} шт.
                  {item.unitPrice != null && (
                    <>
                      {' × '}
                      <Credits value={item.unitPrice} />
                    </>
                  )}
                  {item.remaining < item.count &&
                    (item.remaining
                      ? ` · осталось купить ${item.remaining} шт.`
                      : ' · закуплено')}
                </LabeledList.Item>
              ))}
              {order.total != null && order.total > 0 && (
                <LabeledList.Item label="К оплате за остаток">
                  <Credits value={order.total} />
                </LabeledList.Item>
              )}
              {!!order.expires && order.purchased < order.count && (
                <LabeledList.Item label="Действует до">
                  {order.expires}
                </LabeledList.Item>
              )}
              {!!approvable && available != null && (
                <LabeledList.Item label="Свободно на счёте">
                  <Credits value={available} />
                </LabeledList.Item>
              )}
            </LabeledList>
          </Section>
        </Stack.Item>
      )}
      {!!(
        offer ||
        approvable ||
        cancelable ||
        canAccept ||
        canDecline ||
        canFulfill
      ) && (
        <Stack.Item>
          <Section
            title={
              canAccept && offer
                ? 'Способ снабжения'
                : canAccept || canDecline
                  ? 'Ответ исполнителя'
                  : canFulfill
                    ? 'Подготовка к выдаче'
                    : approvable || offer
                      ? 'Согласование'
                      : order.requestedPack
                        ? `Отмена позиции · ${order.title}`
                        : 'Отмена заявки'
            }
          >
            {!!canAccept && (
              <Button
                className="CommandTablet__primary"
                icon={cargoOrder ? 'warehouse' : 'check'}
                onClick={() => act('accept_order', { id: order.id })}
              >
                {cargoOrder ? 'Выдать со станции' : 'Принять в работу'}
              </Button>
            )}
            {!!canFulfill && (
              <Button
                className="CommandTablet__primary"
                icon="box-open"
                onClick={() => act('fulfill_order', { id: order.id })}
              >
                Готово к выдаче · {order.count} шт.
              </Button>
            )}
            {!!offer && (
              <Button
                className={
                  order.status === 'submitted' && !canAccept
                    ? 'CommandTablet__primary'
                    : undefined
                }
                icon="file-invoice"
                id="tablet-prepare-proposal"
                onClick={(event) => propose(event.currentTarget)}
              >
                {needsNewQuote(order.status)
                  ? 'Выставить новую цену'
                  : canAccept
                    ? 'Закупить в торговом узле'
                    : 'Подготовить предложение'}
              </Button>
            )}
            {!!approvable && (
              <Button.Confirm
                className="CommandTablet__primary"
                icon="check"
                disabled={insufficient}
                confirmContent="Утвердить и зарезервировать"
                key={order.offerRevision}
                onClick={() =>
                  act('approve_order', {
                    id: order.id,
                    offerRevision: order.offerRevision,
                  })
                }
              >
                Утвердить предложение
              </Button.Confirm>
            )}
            {!!approvable && insufficient && (
              <Box color="bad" mt={0.75}>
                На счёте недостаточно свободных средств для резерва.
              </Box>
            )}
            {!!(cancelable || approvable || canDecline) && (
              <ReasonField
                label={reasonLabel}
                placeholder="Укажите причину"
                value={comment}
                onChange={setComment}
                maxLength={400}
              >
                {!!canDecline && (
                  <Button.Confirm
                    icon="xmark"
                    color="bad"
                    {...buttonState(!comment.trim())}
                    confirmContent="Подтвердить отказ"
                    onClick={() =>
                      act('decline_order', {
                        id: order.id,
                        comment: comment.trim(),
                      })
                    }
                  >
                    Отказать в поставке
                  </Button.Confirm>
                )}
                {!!approvable && (
                  <Button
                    icon="rotate-left"
                    {...buttonState(!comment.trim())}
                    onClick={() =>
                      act('return_order', {
                        id: order.id,
                        offerRevision: order.offerRevision,
                        comment: comment.trim(),
                      })
                    }
                  >
                    Вернуть на пересмотр
                  </Button>
                )}
                {!!cancelable && (
                  <Button.Confirm
                    icon="xmark"
                    color="bad"
                    {...buttonState(!comment.trim())}
                    confirmContent="Подтвердить отмену"
                    onClick={() =>
                      act('cancel_order', {
                        id: order.id,
                        comment: comment.trim(),
                      })
                    }
                  >
                    {cargoOrder &&
                    !order.stationStock &&
                    (!order.requestedPack || !!order.purchased)
                      ? 'Отменить остаток'
                      : 'Отменить позицию'}
                  </Button.Confirm>
                )}
              </ReasonField>
            )}
          </Section>
        </Stack.Item>
      )}
    </Stack>
  );
}
