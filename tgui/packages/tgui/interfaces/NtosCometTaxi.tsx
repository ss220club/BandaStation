import { useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  NoticeBox,
  Section,
  Stack,
  TextArea,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useBackend } from '../backend';
import { NtosWindow } from '../layouts';

type Order = {
  id: number;
  customer: string;
  pickup: string;
  destination: string;
  details: string;
  accepted_by: string | null;
  fare: number | null;
  quote_id: number | null;
  confirmed: BooleanLike;
  arrived: BooleanLike;
};

type Data = {
  crew: BooleanLike;
  crew_count: number;
  online: BooleanLike;
  orders: Order[];
  name: string | null;
  balance: number | null;
  max_fare: number;
};

export const NtosCometTaxi = () => {
  const { data } = useBackend<Data>();
  const { crew, online, orders } = data;

  return (
    <NtosWindow title="Такси «Комета»" width={420} height={480}>
      <NtosWindow.Content fitted>
        <Section
          className="CometTaxi"
          fill
          scrollable
          title={
            <>
              <CometLogo />
              <span>
                <span className="CometTaxi__brand">КОМЕТА</span>
                <span className="CometTaxi__mode">
                  {crew ? `Заказы (${orders.length})` : 'Вызов такси'}
                </span>
              </span>
            </>
          }
          buttons={
            <Box
              className="CometTaxi__status"
              color={online ? 'good' : 'average'}
            >
              <Icon name="circle" size={0.65} mr={0.5} />
              {online ? 'На линии' : 'Нет экипажа'}
            </Box>
          }
        >
          {orders.length ? (
            orders.map((order) => <TaxiOrder key={order.id} order={order} />)
          ) : crew ? (
            <Box textAlign="center" color="label" mt={4}>
              <Icon name="inbox" size={3} mb={1} />
              <Box>Пока нет заказов</Box>
            </Box>
          ) : (
            <RequestForm />
          )}
        </Section>
      </NtosWindow.Content>
    </NtosWindow>
  );
};

const CometLogo = () => (
  <svg className="CometTaxi__logo" viewBox="0 0 76 48" aria-hidden="true">
    <path
      fill="var(--color-gold)"
      d="M56 8 9 23l19-1L0 44l33-13-13 15L59 24Z"
    />
    <path fill="currentColor" d="M54 9 12 20l22 1L4 40l39-15-16 15 31-18Z" />
    <path fill="var(--comet-glint)" d="m52 13-34 7 28-1-23 12 31-9Z" />
    <path
      fill="var(--color-white)"
      d="M55 0 60 14 76 19 60 24 55 39 50 24 34 19 50 14Z"
    />
    <path
      fill="var(--comet-glint)"
      d="m21 2 1 4 4 1-4 1-1 4-1-4-4-1 4-1Zm46 29 1 3 3 1-3 1-1 3-1-3-3-1 3-1Z"
    />
  </svg>
);

const RequestForm = () => {
  const { act, data } = useBackend<Data>();
  const { name, online } = data;
  const [pickup, setPickup] = useState('');
  const [destination, setDestination] = useState('');
  const [details, setDetails] = useState('');

  if (!name) {
    return <NoticeBox>Привяжите ID-карту к КПК в главном меню.</NoticeBox>;
  }

  return (
    <Box className="CometTaxi__request">
      <Box color="label" mb={1.5} style={{ overflowWrap: 'anywhere' }}>
        <Icon name="circle-user" mr={1} />
        {name}
      </Box>
      <Box bold mb={0.75}>
        <Icon name="circle-dot" className="CometTaxi__accent" mr={1} />
        Откуда
      </Box>
      <Input
        fluid
        maxLength={64}
        placeholder="Кибериада, зал прибытия"
        value={pickup}
        onChange={setPickup}
      />
      <Box bold mt={1.5} mb={0.75}>
        <Icon name="flag-checkered" className="CometTaxi__accent" mr={1} />
        Куда
      </Box>
      <Input
        fluid
        maxLength={64}
        placeholder="Закусочная «Хряк Форсаж»"
        value={destination}
        onChange={setDestination}
      />
      <Box bold mt={1.5} mb={0.75}>
        <Icon name="suitcase" className="CometTaxi__accent" mr={1} />
        Пассажиры и груз
      </Box>
      <TextArea
        dontUseTabForIndent
        fluid
        maxLength={160}
        placeholder="Например, два пассажира и ящик с припасами"
        value={details}
        onChange={setDetails}
      />
      <Button
        fluid
        className="CometTaxi__primary"
        mt={1.25}
        lineHeight="2.55em"
        textAlign="center"
        icon="taxi"
        disabled={!online || !pickup.trim() || !destination.trim()}
        onClick={() =>
          act('request', {
            pickup: pickup.trim(),
            destination: destination.trim(),
            details: details.trim(),
          })
        }
      >
        {online ? 'Вызвать такси' : 'Нет таксистов на линии'}
      </Button>
    </Box>
  );
};

const QuoteForm = ({ id }: { id: number }) => {
  const { act, data } = useBackend<Data>();
  const [amount, setAmount] = useState('');
  const fare = Number(amount);
  const valid = /^\d+$/.test(amount) && fare >= 1 && fare <= data.max_fare;

  return (
    <>
      <Stack align="center" wrap>
        <Stack.Item>Цена, ¢</Stack.Item>
        <Stack.Item grow minWidth="8em">
          <Input
            fluid
            placeholder={`1–${data.max_fare}`}
            value={amount}
            onChange={setAmount}
          />
        </Stack.Item>
        <Stack.Item>
          <Button
            className="CometTaxi__primary"
            icon="paper-plane"
            disabled={!valid}
            onClick={() => act('quote', { id, fare })}
          >
            Предложить цену
          </Button>
        </Stack.Item>
      </Stack>
      {!!amount && !valid && (
        <Box className="CometTaxi__error" mt={0.5}>
          Введите целое число от 1 до {data.max_fare} ¢.
        </Box>
      )}
    </>
  );
};

const QuoteReview = ({ order }: { order: Order }) => {
  const { act, data } = useBackend<Data>();
  const { online, balance } = data;
  const { id, quote_id, fare } = order;
  if (fare == null || quote_id == null) {
    return null;
  }

  const blocked = !online
    ? 'Экипаж не на линии. Подтверждение временно недоступно.'
    : balance == null
      ? 'Вставьте личную ID-карту в КПК или наденьте её.'
      : balance < fare
        ? 'Недостаточно денег на личном счёте.'
        : null;

  return (
    <Box mb={1}>
      {balance != null && <Box bold>На счёте {balance} ¢</Box>}
      <Box my={1}>
        После подтверждения сумма резервируется на вашем счёте. В конце поездки
        её получит экипаж. При отмене резерв снимается.
      </Box>
      {blocked && <NoticeBox>{blocked}</NoticeBox>}
      <Stack wrap>
        <Stack.Item>
          <Button
            className="CometTaxi__primary"
            icon="check"
            disabled={!!blocked}
            onClick={() => act('confirm', { id, quote_id })}
          >
            Подтвердить {fare} ¢
          </Button>
        </Stack.Item>
        <Stack.Item>
          <Button
            icon="rotate-left"
            tooltip="Отклонить цену и вернуть заказ в очередь"
            onClick={() => act('decline', { id, quote_id })}
          >
            Запросить другую цену
          </Button>
        </Stack.Item>
      </Stack>
    </Box>
  );
};

const TaxiOrder = ({ order }: { order: Order }) => {
  const { act, data } = useBackend<Data>();
  const { crew, crew_count } = data;
  const {
    id,
    customer,
    pickup,
    destination,
    details,
    accepted_by,
    fare,
    confirmed,
    arrived,
  } = order;
  const status = arrived
    ? 'Такси на месте'
    : confirmed
      ? 'Цена подтверждена'
      : fare == null
        ? 'В очереди'
        : crew
          ? 'Ждём ответа клиента'
          : 'Согласуйте цену';

  return (
    <Section
      className="CometTaxi__order"
      title={`Заказ №${id}`}
      buttons={<Box color={confirmed ? 'good' : 'average'}>{status}</Box>}
    >
      <Box mb={1}>
        <LabeledList>
          <LabeledList.Item label="Заказчик">{customer}</LabeledList.Item>
          <LabeledList.Item label="Откуда">{pickup}</LabeledList.Item>
          <LabeledList.Item label="Куда">{destination}</LabeledList.Item>
          {!!details && (
            <LabeledList.Item label="Детали">{details}</LabeledList.Item>
          )}
          {fare != null && (
            <LabeledList.Item label="Цена">
              <Box inline bold className="CometTaxi__accent">
                {fare} ¢
              </Box>{' '}
              · {accepted_by}
              {!!confirmed && ' · в резерве'}
            </LabeledList.Item>
          )}
          {!!crew && !!confirmed && fare != null && crew_count > 0 && (
            <LabeledList.Item label="Выплата">
              {crew_count === 2
                ? `По ${(fare / 2).toLocaleString('ru-RU')} ¢ водителю и инженеру`
                : `Вам вся сумма — ${fare} ¢`}
            </LabeledList.Item>
          )}
        </LabeledList>
      </Box>
      {!crew && !confirmed && <QuoteReview order={order} />}
      {crew && fare == null ? (
        <QuoteForm id={id} />
      ) : (
        <Stack wrap>
          {!!crew && !!confirmed && !arrived && (
            <Stack.Item>
              <Button
                className="CometTaxi__primary"
                icon="bell"
                onClick={() => act('arrive', { id })}
              >
                Мы на месте
              </Button>
            </Stack.Item>
          )}
          {!!crew && !!confirmed && (
            <Stack.Item>
              <Button.Confirm
                icon="flag-checkered"
                confirmContent="Завершить?"
                confirmColor="good"
                onClick={() => act('complete', { id })}
              >
                Завершить
              </Button.Confirm>
            </Stack.Item>
          )}
          <Stack.Item>
            <Button.Confirm
              icon="times"
              color="bad"
              confirmContent={
                confirmed ? 'Отменить и снять резерв?' : 'Отменить?'
              }
              onClick={() => act('cancel', { id })}
            >
              Отменить заказ
            </Button.Confirm>
          </Stack.Item>
        </Stack>
      )}
    </Section>
  );
};
