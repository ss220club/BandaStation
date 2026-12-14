import { useMemo, useRef, useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  NoticeBox,
  Section,
  Stack,
  Table,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type Budget,
  type CommandData,
  groupOrders,
  orderActionLabel,
  orderGroupActionLabel,
  orderGroupTitle,
  wholeNumber,
} from './data';
import { Credits, crewOption, EntrySelect } from './Fields';

type OpenQueue = (reference?: string, decisionOnly?: boolean) => void;
export type Payment = 'transfer' | 'bonus';

export function Finance(props: {
  payment?: Payment;
  setPayment: (payment?: Payment) => void;
  newOrder: () => void;
  openOrders: OpenQueue;
  openTasks: OpenQueue;
  openHistory: () => void;
}) {
  const { openOrders, openTasks, openHistory, payment, setPayment } = props;
  const { data } = useBackend<CommandData>();
  const { budgets = [], orders = [], tasks = [] } = data;
  const [sources, totals] = useMemo(() => {
    const sources: Budget[] = [];
    const totals = { balance: 0, reserved: 0, available: 0, spendable: 0 };
    for (const budget of budgets) {
      if (budget.canSpend) {
        sources.push(budget);
        totals.spendable += budget.available;
      }
      totals.balance += budget.balance;
      totals.reserved += budget.reserved;
      totals.available += budget.available;
    }
    return [sources, totals] as const;
  }, [budgets]);
  const orderDecisions = useMemo(
    () => groupOrders(orders).filter(orderGroupActionLabel),
    [orders],
  );
  const taskDecisions = useMemo(
    () => tasks.filter((task) => task.status === 'review' && task.canClose),
    [tasks],
  );
  const canPay = !!data.canWrite && !data.adjunct && sources.length > 0;
  const showsOtherAccounts = budgets.length > sources.length;

  if (canPay && payment) {
    return (
      <PaymentForm
        key={payment}
        payment={payment}
        sources={sources}
        close={() => setPayment(undefined)}
      />
    );
  }

  const decisions = orderDecisions.length + taskDecisions.length;
  return (
    <Stack vertical>
      <Stack.Item>
        <Section
          title={budgets.length === 1 ? budgets[0].name : 'Финансовая сводка'}
          buttons={
            <Button icon="clock-rotate-left" onClick={openHistory}>
              Операции
            </Button>
          }
        >
          {budgets.length ? (
            <Box className="CommandTabletOps__balances">
              <div>
                <Box color="label">
                  {canPay ? 'Доступно к расходу' : 'Свободно на счетах'}
                </Box>
                <Box className="CommandTabletOps__spendable">
                  <Credits
                    value={canPay ? totals.spendable : totals.available}
                  />
                </Box>
              </div>
              <dl className="CommandTabletOps__balanceDetails">
                <div>
                  <dt>Баланс</dt>
                  <dd>
                    <Credits value={totals.balance} />
                  </dd>
                </div>
                <div>
                  <dt>В резерве</dt>
                  <dd>
                    <Credits value={totals.reserved} />
                  </dd>
                </div>
                {canPay && showsOtherAccounts && (
                  <div>
                    <dt>Свободно на всех счетах</dt>
                    <dd>
                      <Credits value={totals.available} />
                    </dd>
                  </div>
                )}
              </dl>
            </Box>
          ) : (
            <Box color="label">Для вашей роли нет доступных счетов.</Box>
          )}
          {(canPay || !!data.requestDepartments?.length) && (
            <Stack mt={1} wrap="wrap">
              <Stack.Item>
                <Button
                  className="CommandTablet__primary"
                  icon="plus"
                  onClick={props.newOrder}
                >
                  Новая заявка
                </Button>
              </Stack.Item>
              {canPay && (
                <Stack.Item>
                  <Button
                    icon="right-left"
                    onClick={() => setPayment('transfer')}
                  >
                    Перевод
                  </Button>
                  <Button icon="award" onClick={() => setPayment('bonus')}>
                    Премия
                  </Button>
                </Stack.Item>
              )}
            </Stack>
          )}
        </Section>
      </Stack.Item>
      {!data.adjunct && (
        <Stack.Item>
          <Section
            title={
              decisions ? `Требуют решения · ${decisions}` : 'Требуют решения'
            }
          >
            {!decisions && (
              <Box color="label">
                Нет заявок и поручений, которые ждут вашего решения.
              </Box>
            )}
            {orderDecisions.slice(0, 3).map((order) => (
              <DecisionLink
                key={order.id}
                title={orderGroupTitle(order)}
                detail={orderGroupActionLabel(order)}
                onClick={() =>
                  openOrders(order.items.find(orderActionLabel)?.id ?? order.id)
                }
              />
            ))}
            {orderDecisions.length > 3 && (
              <Button
                icon="list"
                mt={0.5}
                onClick={() => openOrders(undefined, true)}
              >
                Все заявки · {orderDecisions.length}
              </Button>
            )}
            {taskDecisions.slice(0, 3).map((task) => (
              <DecisionLink
                key={task.id}
                title={task.title}
                detail="Проверить поручение"
                onClick={() => openTasks(task.id)}
              />
            ))}
            {taskDecisions.length > 3 && (
              <Button
                icon="list"
                mt={0.5}
                onClick={() => openTasks(undefined, true)}
              >
                Все поручения · {taskDecisions.length}
              </Button>
            )}
          </Section>
        </Stack.Item>
      )}
      {budgets.length > 1 && (
        <Stack.Item>
          <Section title="Счета отделов">
            <Table>
              <Table.Row header>
                <Table.Cell header color="label" pb={0.75}>
                  Отдел
                </Table.Cell>
                <Table.Cell header color="label" textAlign="right" pb={0.75}>
                  Баланс
                </Table.Cell>
                <Table.Cell header color="label" textAlign="right" pb={0.75}>
                  Резерв
                </Table.Cell>
                <Table.Cell header color="label" textAlign="right" pb={0.75}>
                  Свободно
                </Table.Cell>
              </Table.Row>
              {budgets.map((budget) => (
                <Table.Row key={budget.id} className="candystripe">
                  <Table.Cell
                    py={0.7}
                    pl={0.75}
                    style={{ overflowWrap: 'anywhere' }}
                  >
                    {budget.name}
                  </Table.Cell>
                  <Table.Cell textAlign="right" pl={1}>
                    <Credits value={budget.balance} />
                  </Table.Cell>
                  <Table.Cell
                    color={budget.reserved ? undefined : 'label'}
                    textAlign="right"
                    pl={1}
                  >
                    <Credits value={budget.reserved} />
                  </Table.Cell>
                  <Table.Cell bold textAlign="right" pl={1} pr={0.75}>
                    <Credits value={budget.available} />
                  </Table.Cell>
                </Table.Row>
              ))}
            </Table>
          </Section>
        </Stack.Item>
      )}
    </Stack>
  );
}

function DecisionLink(props: {
  title: string;
  detail?: string;
  onClick: () => void;
}) {
  return (
    <Button
      fluid
      className="CommandTabletOps__decision"
      color="transparent"
      textAlign="left"
      onClick={props.onClick}
    >
      <span>{props.title}</span>
      <span>
        {props.detail} <Icon name="chevron-right" />
      </span>
    </Button>
  );
}

function PaymentForm(props: {
  payment: Payment;
  sources: Budget[];
  close: () => void;
}) {
  const { payment, sources, close } = props;
  const { act, data } = useBackend<CommandData>();
  const [account, setAccount] = useState(sources[0].id);
  const [targetType, setTargetType] = useState<'department' | 'crew'>(
    payment === 'bonus' ? 'crew' : 'department',
  );
  const [target, setTarget] = useState('');
  const [amount, setAmount] = useState('');
  const [comment, setComment] = useState('');
  const sent = useRef<{ draft: string; id: string }>(null);
  const bonus = payment === 'bonus';
  const source = sources.find((budget) => budget.id === account);
  const targets =
    targetType === 'department'
      ? (data.transferBudgets ?? []).filter((entry) => entry.id !== account)
      : (data.crew ?? [])
          .filter(
            (entry) =>
              entry.id !== data.memberId &&
              (!bonus || entry.canTask == null || entry.canTask),
          )
          .map(crewOption);
  const recipient = targets.find((entry) => entry.id === target);
  const credits = wholeNumber(amount);
  const valid =
    !!source &&
    !!recipient &&
    !!credits &&
    credits <= source.available &&
    !!comment.trim();

  const submit = () => {
    if (!valid) return;
    const fields = {
      account,
      target,
      amount: credits,
      comment: comment.trim(),
    };
    const draft = JSON.stringify({ ...fields, targetType });
    if (sent.current?.draft !== draft) {
      sent.current = {
        draft,
        id: `${Date.now()}-${Math.random().toString(36).slice(2)}`,
      };
    }
    act(payment, { ...fields, targetType, requestId: sent.current.id });
  };

  return (
    <Section
      title={bonus ? 'Премия сотруднику' : 'Перевод средств'}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К счетам
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Со счёта">
          <EntrySelect
            options={sources}
            value={account}
            onChange={(value) => {
              setAccount(value);
              if (value === target) setTarget('');
            }}
            placeholder="Выберите счёт"
          />
        </LabeledList.Item>
        {!bonus && (
          <LabeledList.Item label="Вид получателя">
            <Button
              selected={targetType === 'department'}
              onClick={() => {
                setTargetType('department');
                if (targetType !== 'department') setTarget('');
              }}
            >
              Отдел
            </Button>
            <Button
              selected={targetType === 'crew'}
              onClick={() => {
                setTargetType('crew');
                if (targetType !== 'crew') setTarget('');
              }}
            >
              Сотрудник
            </Button>
          </LabeledList.Item>
        )}
        <LabeledList.Item label="Получатель">
          <EntrySelect
            options={targets}
            value={target}
            onChange={setTarget}
            placeholder={
              targets.length ? 'Выберите получателя' : 'Нет получателей'
            }
            search
          />
        </LabeledList.Item>
        <LabeledList.Item label="Сумма, кр.">
          <Input
            width={14}
            value={amount}
            onChange={setAmount}
            placeholder="Целое число"
          />
          {source && (
            <Box inline ml={1} color="label">
              Свободно <Credits value={source.available} />
            </Box>
          )}
        </LabeledList.Item>
        <LabeledList.Item label="Основание">
          <Input
            fluid
            maxLength={240}
            value={comment}
            onChange={setComment}
            placeholder="За что перечисляются средства"
          />
        </LabeledList.Item>
      </LabeledList>
      {source && credits && credits > source.available && (
        <NoticeBox danger mt={1}>
          Недостаточно свободных средств.
        </NoticeBox>
      )}
      {!!source && !!recipient && !!credits && credits <= source.available && (
        <div className="CommandTabletOps__paymentReview">
          <span>К перечислению</span>
          <strong>
            <Credits value={credits} />
          </strong>
          <span className="CommandTabletOps__paymentRoute">
            {source.name} → {recipient.name}
          </span>
          <span>Остаток после операции</span>
          <Credits value={source.available - credits} />
        </div>
      )}
      <Box mt={1}>
        <Button.Confirm
          className="CommandTablet__primary"
          icon="check"
          disabled={!valid}
          confirmContent="Подтвердить перечисление"
          onClick={submit}
        >
          {bonus ? 'Выплатить премию' : 'Перевести'}
        </Button.Confirm>
      </Box>
    </Section>
  );
}
