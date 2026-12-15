import { useEffect, useMemo, useState } from 'react';
import {
  Box,
  Button,
  Icon,
  Input,
  LabeledList,
  Section,
  Stack,
  TextArea,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import {
  type CommandData,
  type CrewMember,
  type Entry,
  groupTasks,
  type Task,
  taskEventStates,
  taskStates,
  wholeNumber,
} from './data';
import {
  buttonState,
  Credits,
  crewOption,
  EntrySelect,
  LoadDetails,
  ReasonField,
  Status,
  StatusGroups,
} from './Fields';
import { useReturnScroll } from './useReturnScroll';

const taskFilters = [
  { id: '', name: 'Все состояния' },
  { id: 'decision', name: 'Ждут проверки' },
  ...Object.entries(taskStates).map(([id, [name]]) => ({ id, name })),
];

function unitsAvailable(task: Task) {
  return (
    (task.unitLimit ?? 0) - (task.unitsPaid ?? 0) - (task.unitsPending ?? 0)
  );
}

function onRewardBoard(task: Task) {
  return !!(task.canClaim || task.ownPosting);
}

const postingStates: typeof taskStates = {
  ...taskStates,
  rework: ['На доработке', 'average'],
  closed: ['Выплачено', taskStates.closed[1]],
};

function TaskStatus({ task }: { task: Task }) {
  return (
    <Status
      value={task.status}
      states={task.ownPosting ? postingStates : taskStates}
    />
  );
}

export function Tasks(props: {
  employee: boolean;
  reference?: string;
  decisionOnly?: boolean;
}) {
  const { employee, reference, decisionOnly } = props;
  const { data } = useBackend<CommandData>();
  const { tasks = [] } = data;
  const [filter, setFilter] = useState(decisionOnly ? 'decision' : '');
  const [query, setQuery] = useState('');
  const [selected, setSelected] = useState(reference ?? '');
  const [creating, setCreating] = useState<'task' | 'reward'>();
  const [board, setBoard] = useState(false);
  const [collapsed, setCollapsed] = useState<Record<string, boolean>>({});
  const canCreate = !employee && !!data.canWrite && !data.adjunct;
  const boardCount = useMemo(() => tasks.filter(onRewardBoard).length, [tasks]);
  function showBoard(value: boolean) {
    setBoard(value);
    setCollapsed({});
    setFilter('');
    setQuery('');
  }
  const groups = useMemo(() => {
    const term = query.trim().toLowerCase();
    const visible = tasks
      .filter((task) => {
        if (employee && onRewardBoard(task) !== board) return false;
        if (
          filter === 'decision' &&
          !(task.status === 'review' && task.canClose)
        )
          return false;
        if (filter && filter !== 'decision' && task.status !== filter)
          return false;
        return (
          !term ||
          [
            task.title,
            task.author,
            task.target,
            task.rewardAccount,
            `№${task.id}`,
          ].some((value) => value?.toLowerCase().includes(term)) ||
          task.contributors?.some(({ name }) =>
            name.toLowerCase().includes(term),
          )
        );
      })
      .reverse();
    return groupTasks(visible);
  }, [tasks, filter, query, employee, board]);
  const task = tasks.find((task) => task.id === selected);
  useEffect(() => {
    // A reward taken by someone else can disappear and later return to the board.
    if (employee && selected && !task) setSelected('');
  }, [employee, selected, task]);
  const savePosition = useReturnScroll(
    creating && canCreate ? 'create' : task?.id,
  );

  if (creating && canCreate) {
    return (
      <TaskForm
        rewarded={creating === 'reward'}
        openTask={setSelected}
        close={() => setCreating(undefined)}
      />
    );
  }
  if (task) {
    if (task.summary) {
      return (
        <LoadDetails
          page="tasks"
          reference={selected}
          close={() => setSelected('')}
        />
      );
    }
    return (
      <TaskDetail
        key={
          task.reward && !task.unitLimit
            ? `${task.id}:${task.revision}`
            : task.id
        }
        task={task}
        close={() => {
          if (employee && board !== onRewardBoard(task)) {
            showBoard(onRewardBoard(task));
          }
          setSelected('');
        }}
      />
    );
  }

  return (
    <Section
      title={employee ? undefined : 'Поручения отдела'}
      buttons={
        canCreate && (
          <>
            {!!data.rewardBudgets?.length && (
              <Button
                icon="coins"
                id="tablet-create-reward"
                onClick={(event) => {
                  savePosition(event.currentTarget);
                  setCreating('reward');
                }}
              >
                Объявить награду
              </Button>
            )}
            <Button
              className="CommandTablet__primary"
              icon="plus"
              id="tablet-create-task"
              onClick={(event) => {
                savePosition(event.currentTarget);
                setCreating('task');
              }}
            >
              Новое поручение
            </Button>
          </>
        )
      }
    >
      {employee && (
        <div
          className="CommandTabletRecords__switch"
          role="group"
          aria-label="Разделы поручений"
        >
          <Button
            {...buttonState()}
            aria-pressed={!board}
            icon="clipboard-list"
            selected={!board}
            onClick={() => showBoard(false)}
          >
            Мои поручения · {tasks.length - boardCount}
          </Button>
          <Button
            {...buttonState()}
            aria-pressed={board}
            icon="coins"
            selected={board}
            onClick={() => showBoard(true)}
          >
            Доска наград · {boardCount}
          </Button>
        </div>
      )}
      {tasks.length > 0 && (
        <Box
          mb={0.85}
          className={board ? undefined : 'CommandTabletRecords__tools'}
        >
          <Input
            fluid
            value={query}
            onChange={(value) => {
              setCollapsed({});
              setQuery(value);
            }}
            aria-label="Поиск поручений"
            placeholder={
              board
                ? 'Название, отдел, автор, исполнитель или номер'
                : 'Название, исполнитель, автор или номер'
            }
          />
          {!board && (
            <EntrySelect
              options={
                employee
                  ? taskFilters.filter(
                      (entry) => entry.id !== 'decision' && entry.id !== 'open',
                    )
                  : taskFilters
              }
              value={filter}
              onChange={(value) => {
                setCollapsed({});
                setFilter(value);
              }}
              placeholder="Все состояния"
            />
          )}
        </Box>
      )}
      {!groups.length ? (
        <Box color="label">
          {filter || query
            ? 'Подходящих поручений нет.'
            : board
              ? 'Свободных поручений с наградой пока нет.'
              : !employee
                ? 'Поручений за смену пока нет.'
                : tasks.some((task) => task.ownPosting)
                  ? 'Ваши объявления и ход работы — на доске наград.'
                  : 'У вас пока нет поручений.'}
          {!!(filter || query) && (
            <Button
              ml={1}
              onClick={() => {
                setFilter('');
                setQuery('');
                setCollapsed({});
              }}
            >
              Сбросить фильтры
            </Button>
          )}
        </Box>
      ) : (
        <StatusGroups
          groups={groups}
          collapsed={collapsed}
          onChange={setCollapsed}
        >
          {(row) => (
            <TaskRow
              key={row.id}
              row={row}
              employee={employee}
              onOpen={(control) => {
                savePosition(control);
                setSelected(row.id);
              }}
            />
          )}
        </StatusGroups>
      )}
    </Section>
  );
}

function TaskRow(props: {
  row: Task;
  employee: boolean;
  onOpen: (control: HTMLElement) => void;
}) {
  const { row, employee, onOpen } = props;
  return (
    <button
      type="button"
      className="CommandTabletRecords__task"
      id={`tablet-task-${row.id}`}
      onClick={(event) => onOpen(event.currentTarget)}
    >
      <span>
        <strong>{row.title}</strong>
        {!!row.reward && (
          <span className="CommandTabletRecords__meta">
            {row.rewardAccount}
          </span>
        )}
        <span className="CommandTabletRecords__meta">
          №{row.id} ·{' '}
          {row.ownPosting ? (
            <strong className="color-average">Ваше объявление</strong>
          ) : employee || row.unitLimit || !row.target ? (
            `От ${row.author}`
          ) : (
            row.target
          )}
          {employee && (row.assignees?.length ?? 0) > 1 && ` · ${row.target}`}
        </span>
        {!!row.ownPosting && !!row.target && (
          <span className="CommandTabletRecords__meta">
            Исполнитель · {row.target}
          </span>
        )}
        {!!row.contributors?.length && (
          <span className="CommandTabletRecords__meta">
            {row.contributors.length === 1 ? 'Исполнитель' : 'Исполнители'} ·{' '}
            {row.contributors
              .slice(0, 2)
              .map(({ name }) => name)
              .join(', ')}
            {row.contributors.length > 2 &&
              ` и ещё ${row.contributors.length - 2}`}
          </span>
        )}
      </span>
      <span>
        {!!row.reward && (
          <Box as="span" className="CommandTabletRecords__reward" bold>
            <Icon name="coins" /> <Credits value={row.reward} />
            {!!row.unitLimit && ' за шт.'}
          </Box>
        )}
        <TaskStatus task={row} />
        {!!row.unitLimit && (
          <span className="CommandTabletRecords__meta">
            {row.status === 'closed' || row.status === 'canceled'
              ? `Оплачено ${row.unitsPaid ?? 0} из ${row.unitLimit} шт.`
              : unitsAvailable(row)
                ? `Осталось ${unitsAvailable(row)} из ${row.unitLimit} шт.`
                : 'Весь остаток на проверке'}
          </span>
        )}
        {(row.priority === 'urgent' || row.deadline) && (
          <span className="CommandTabletRecords__meta">
            {[row.priority === 'urgent' && 'Срочное', row.deadline]
              .filter(Boolean)
              .join(' · ')}
          </span>
        )}
      </span>
      <Icon color="label" name="chevron-right" aria-hidden="true" />
    </button>
  );
}

function AssigneePicker(props: {
  crew: CrewMember[];
  selected: Entry[];
  onChange: (selected: Entry[]) => void;
}) {
  const { crew, selected, onChange } = props;
  const [query, setQuery] = useState('');
  const visible = useMemo(() => {
    const term = query.trim().toLowerCase();
    return crew.filter((entry) =>
      crewOption(entry).name.toLowerCase().includes(term),
    );
  }, [crew, query]);

  const remove = (id: string) =>
    onChange(selected.filter((entry) => entry.id !== id));

  return (
    <Stack vertical>
      {selected.length > 0 && (
        <Stack.Item>
          <Stack wrap="wrap">
            {selected.map((entry) => (
              <Stack.Item key={entry.id}>
                <Button
                  compact
                  icon="xmark"
                  tooltip={`Убрать ${entry.name} из исполнителей`}
                  onClick={() => remove(entry.id)}
                >
                  {entry.name}
                </Button>
              </Stack.Item>
            ))}
          </Stack>
        </Stack.Item>
      )}
      <Stack.Item>
        <Input
          fluid
          value={query}
          onChange={setQuery}
          aria-label="Поиск исполнителей"
          placeholder="Поиск по имени или должности"
        />
      </Stack.Item>
      <Stack.Item>
        <Box maxHeight={8} style={{ overflowY: 'auto' }}>
          {visible.map((entry) => {
            const checked = selected.some((member) => member.id === entry.id);
            return (
              <Button.Checkbox
                key={entry.id}
                fluid
                checked={checked}
                onClick={() =>
                  checked ? remove(entry.id) : onChange([...selected, entry])
                }
              >
                {crewOption(entry).name}
              </Button.Checkbox>
            );
          })}
          {!visible.length && (
            <Box color="label">
              {crew.length
                ? 'Сотрудники не найдены.'
                : 'Нет доступных сотрудников.'}
            </Box>
          )}
        </Box>
      </Stack.Item>
    </Stack>
  );
}

function TaskForm(props: {
  rewarded: boolean;
  openTask: (id: string) => void;
  close: () => void;
}) {
  const { act, data } = useBackend<CommandData>();
  const { rewarded, openTask, close } = props;
  const { rewardBudgets = [], taskReply } = data;
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [assignees, setAssignees] = useState<Entry[]>([]);
  const [role, setRole] = useState('');
  const [assignRole, setAssignRole] = useState(false);
  const [priority, setPriority] = useState('');
  const [deadline, setDeadline] = useState('');
  const [account, setAccount] = useState(
    rewardBudgets.find((entry) => entry.id === data.role)?.id ??
      (rewardBudgets.length === 1 ? rewardBudgets[0].id : ''),
  );
  const [amount, setAmount] = useState('');
  const [bulk, setBulk] = useState(false);
  const [limit, setLimit] = useState('');
  const [requestId, setRequestId] = useState('');
  const waiting = !!requestId && requestId !== taskReply?.requestId;
  const source = rewardBudgets.find((entry) => entry.id === account);
  const reward = wholeNumber(amount);
  const unitLimit = bulk ? wholeNumber(limit) : 1;
  const reserve = reward && unitLimit && reward * unitLimit;
  const funded =
    !!source &&
    !!reserve &&
    reserve <= 10_000_000 &&
    reserve <= source.available;
  useEffect(() => {
    if (requestId && requestId === taskReply?.requestId && taskReply.taskId) {
      openTask(taskReply.taskId);
      close();
    }
  }, [requestId, taskReply, openTask, close]);
  const crew = (data.crew ?? []).filter(
    (entry) => entry.canTask == null || entry.canTask,
  );
  const roles = (data.roles ?? []).filter(
    (entry) => entry.id !== 'adjunct' && entry.id !== 'captain',
  );
  const validAssignees =
    assignees.length > 0 &&
    assignees.every((entry) =>
      crew.some((candidate) => candidate.id === entry.id),
    );
  const validRole = data.canAdmin && roles.some((entry) => entry.id === role);
  const minutes = wholeNumber(deadline);

  return (
    <Section
      title={rewarded ? 'Объявить награду' : 'Новое поручение'}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К поручениям
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Название">
          <Input
            autoFocus
            fluid
            maxLength={120}
            value={title}
            onChange={setTitle}
            aria-label="Название поручения"
            placeholder="Какой результат нужен"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Описание">
          <TextArea
            fluid
            height="5rem"
            maxLength={1000}
            value={description}
            onChange={setDescription}
            aria-label="Описание поручения"
            placeholder="Подробности, если нужны"
          />
        </LabeledList.Item>
        <LabeledList.Item label={rewarded ? 'Бюджет' : 'Кому'}>
          {!rewarded && !!data.canAdmin && roles.length > 0 && (
            <Box mb={0.75}>
              <Button
                selected={!assignRole}
                onClick={() => setAssignRole(false)}
              >
                Сотрудникам
              </Button>
              <Button selected={assignRole} onClick={() => setAssignRole(true)}>
                По должности
              </Button>
            </Box>
          )}
          {rewarded ? (
            <EntrySelect
              options={rewardBudgets}
              value={account}
              onChange={setAccount}
              placeholder="Выберите бюджет"
            />
          ) : assignRole ? (
            <EntrySelect
              options={roles}
              value={role}
              placeholder="Выберите должность главы"
              onChange={setRole}
            />
          ) : (
            <AssigneePicker
              crew={crew}
              selected={assignees}
              onChange={setAssignees}
            />
          )}
        </LabeledList.Item>
        {rewarded && (
          <LabeledList.Item label="Награда">
            <Box mb={0.75}>
              <Button selected={!bulk} onClick={() => setBulk(false)}>
                Разовая
              </Button>
              <Button selected={bulk} onClick={() => setBulk(true)}>
                Массовая
              </Button>
            </Box>
            <Input
              width={bulk ? 9 : 14}
              value={amount}
              onChange={setAmount}
              aria-label={bulk ? 'Ставка за штуку, кр.' : 'Сумма награды, кр.'}
              placeholder={bulk ? 'Ставка' : 'Целое число'}
            />
            {bulk ? (
              <>
                {' кр./шт. × '}
                <Input
                  width={9}
                  value={limit}
                  onChange={setLimit}
                  aria-label="Общий лимит, шт."
                  placeholder="Общий лимит"
                />
                {' шт.'}
              </>
            ) : (
              ' кр.'
            )}
            {source && (
              <Box color="label" mt={0.5}>
                {bulk && !!reserve && (
                  <>
                    Резерв <Credits value={reserve} /> ·{' '}
                  </>
                )}
                Свободно <Credits value={source.available} />
              </Box>
            )}
            {!!amount && !reward && (
              <Box color="bad" mt={0.5}>
                Введите целую сумму от 1 до 10 000 000 кр.
              </Box>
            )}
            {bulk && !!limit && !unitLimit && (
              <Box color="bad" mt={0.5}>
                Лимит должен быть от 1 до 10 000 000 шт.
              </Box>
            )}
            {reserve && reserve > 10_000_000 ? (
              <Box color="bad" mt={0.5}>
                Резерв не может превышать 10 000 000 кр.
              </Box>
            ) : (
              source &&
              reserve &&
              !funded && (
                <Box color="bad" mt={0.5}>
                  Недостаточно свободных средств.
                </Box>
              )
            )}
            <Box color="label" mt={0.5}>
              {bulk ? (
                'Сотрудники могут сдавать работу партиями. Оплата за каждую принятую единицу. При публикации отдел резервирует всю сумму, при отмене освобождает остаток.'
              ) : (
                <>
                  Поручение получит первый, кто возьмёт его на ПДА. Сумма
                  резервируется в бюджете при публикации. Исполнитель получит
                  деньги после приёмки отчёта. Отмена поручения снимает резерв.
                </>
              )}
            </Box>
          </LabeledList.Item>
        )}
        <LabeledList.Item label="Приоритет">
          <EntrySelect
            options={[
              { id: 'normal', name: 'Обычный' },
              { id: 'urgent', name: 'Срочный' },
            ]}
            value={priority || 'normal'}
            onChange={setPriority}
            placeholder="Обычный"
          />
        </LabeledList.Item>
        <LabeledList.Item label="Срок, мин.">
          <Input
            width={16}
            value={deadline}
            onChange={setDeadline}
            aria-label="Срок, мин."
            placeholder="Без срока"
          />
        </LabeledList.Item>
      </LabeledList>
      <Box mt={1}>
        <Button
          className="CommandTablet__primary"
          icon="check"
          disabled={
            waiting ||
            !title.trim() ||
            (rewarded ? !funded : assignRole ? !validRole : !validAssignees) ||
            (!!deadline && !minutes)
          }
          onClick={() => {
            const fields = {
              title: title.trim(),
              description: description.trim(),
              priority: priority || undefined,
              deadline: minutes ? `${minutes} мин.` : undefined,
            };
            if (rewarded) {
              const id = `${Date.now()}-${Math.random().toString(36).slice(2)}`;
              setRequestId(id);
              act('create_task', {
                ...fields,
                account,
                reward,
                ...(bulk ? { unitLimit } : {}),
                requestId: id,
              });
              return;
            }
            act('create_task', {
              ...fields,
              targets: assignRole
                ? undefined
                : assignees.map((entry) => entry.id),
              role: assignRole ? role : undefined,
            });
            close();
          }}
        >
          {!rewarded ? (
            'Назначить поручение'
          ) : waiting ? (
            'Публикуем…'
          ) : reserve ? (
            <>
              Опубликовать за <Credits value={reserve} />
            </>
          ) : (
            'Опубликовать награду'
          )}
        </Button>
      </Box>
    </Section>
  );
}

function BulkReport(props: {
  task: Task;
  entry?: NonNullable<Task['reports']>[number];
  manage?: boolean;
}) {
  const { task, entry, manage } = props;
  const { act, data } = useBackend<CommandData>();
  const [quantity, setQuantity] = useState(String(entry?.count ?? 1));
  const [comment, setComment] = useState('');
  const maximum = entry?.count ?? unitsAvailable(task);
  const count = wholeNumber(quantity, maximum);
  const payout = count && <Credits value={count * (task.reward ?? 0)} />;
  const update = (status: 'review' | 'accept' | 'reject') =>
    act('update_task', {
      id: task.id,
      revision: task.revision,
      status,
      comment: status === 'accept' ? '' : comment.trim(),
      ...(entry ? { reportId: entry.id } : {}),
      ...(status !== 'reject' ? { count } : {}),
    });

  if (!entry) {
    // Keep the draft if another delivery temporarily occupies the last units.
    if (!task.canReport) return null;
    return (
      <>
        <Box mb={0.5}>
          Сдать{' '}
          <Input
            width={7}
            aria-label="Количество к сдаче"
            value={quantity}
            onChange={setQuantity}
          />
          {' шт. '}
          {count ? (
            <>· за всю партию {payout}</>
          ) : (
            <Box inline color="bad">
              От 1 до {maximum} шт.
            </Box>
          )}
        </Box>
        <Box className="CommandTablet__actions">
          <Input
            maxLength={600}
            aria-label="Комментарий к сдаче"
            placeholder="Комментарий (необязательно)"
            value={comment}
            onChange={setComment}
          />
          <Button
            className="CommandTablet__primary"
            icon="check"
            {...buttonState(!count)}
            onClick={() => update('review')}
          >
            Сдать на проверку
          </Button>
        </Box>
        <Box color="label" mt={0.5}>
          Оплата за принятое количество. Следующую партию можно сдать после
          проверки.
        </Box>
      </>
    );
  }

  return (
    <div
      className="CommandTabletRecords__report"
      id={`tablet-report-${entry.id}`}
      role="group"
      aria-label={`Сдача — ${entry.name}`}
    >
      <Stack align="baseline" wrap="wrap" gc={3} mb={0.5}>
        <Stack.Item grow bold>
          {entry.name}
        </Stack.Item>
        <Stack.Item>{entry.count} шт.</Stack.Item>
        <Stack.Item bold>
          <Credits value={entry.count * (task.reward ?? 0)} />
        </Stack.Item>
      </Stack>
      {!!entry.comment && (
        <Box style={{ overflowWrap: 'anywhere', whiteSpace: 'pre-wrap' }}>
          {entry.comment}
        </Box>
      )}
      {manage && (
        <Box mt={0.5}>
          {entry.workerId === data.memberId ? (
            <Box color="label">
              Вашу сдачу должен принять другой руководитель.
            </Box>
          ) : (
            <Box>
              Количество{' '}
              <Input
                width={7}
                aria-label="Принять, шт."
                value={quantity}
                onChange={setQuantity}
              />
              {' шт. '}
              <Button.Confirm
                key={count}
                className="CommandTablet__primary"
                icon="coins"
                disabled={!count}
                confirmContent={<>Выплатить {payout}?</>}
                onClick={() => update('accept')}
              >
                Принять и выплатить {payout}
              </Button.Confirm>
              {!!count && count < maximum && (
                <Box inline color="label" ml={0.5}>
                  В остаток вернётся {maximum - count} шт.
                </Box>
              )}
              {!count && (
                <Box inline color="bad">
                  От 1 до {maximum} шт.
                </Box>
              )}
            </Box>
          )}
          <ReasonField
            label="Причина отклонения"
            placeholder="Для отклонения укажите причину"
            maxLength={600}
            value={comment}
            onChange={setComment}
          >
            <Button
              icon="xmark"
              color="bad"
              {...buttonState(!comment.trim())}
              onClick={() => update('reject')}
            >
              Отклонить сдачу
            </Button>
          </ReasonField>
        </Box>
      )}
    </div>
  );
}

function TaskDetail(props: { task: Task; close: () => void }) {
  const { task, close } = props;
  const { act, data } = useBackend<CommandData>();
  const [comment, setComment] = useState('');
  const [assignees, setAssignees] = useState<Entry[]>();
  const active = task.status !== 'closed' && task.status !== 'canceled';
  const remaining = unitsAvailable(task);
  const report =
    active &&
    !!task.canReport &&
    !data.adjunct &&
    (task.status === 'working' ||
      (!task.reward && (task.status === 'new' || task.status === 'blocked')));
  const manage = active && !!task.canClose && !data.adjunct;
  const release = active && !!task.reward && !!task.canRelease && !data.adjunct;
  const crew = (data.crew ?? []).filter(
    (entry) => entry.canTask == null || entry.canTask,
  );
  const currentAssignees = task.assignees ?? [];
  const ownReport = currentAssignees.some(
    (entry) => entry.id === data.memberId,
  );
  const changedAssignees =
    assignees?.length !== currentAssignees.length ||
    assignees.some(
      (entry) => !currentAssignees.some((current) => current.id === entry.id),
    );
  const update = (status: string) => {
    act('update_task', {
      id: task.id,
      ...(task.reward ? { revision: task.revision } : {}),
      status,
      comment: comment.trim(),
    });
    if (!task.reward) setComment('');
  };

  return (
    <Section
      className="CommandTabletRecords__detail"
      title={`№${task.id} · ${task.title}`}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          К поручениям
        </Button>
      }
    >
      <LabeledList>
        <LabeledList.Item label="Состояние">
          <TaskStatus task={task} />
        </LabeledList.Item>
        {!!task.reward && (
          <>
            <LabeledList.Item label={task.unitLimit ? 'Ставка' : 'Награда'}>
              <Box inline bold>
                <Icon name="coins" /> <Credits value={task.reward} />
                {!!task.unitLimit && ' за шт.'}
              </Box>
              {' · '}
              {active && task.unitLimit ? (
                <>
                  В резерве{' '}
                  <Credits
                    value={
                      task.reward * (task.unitLimit - (task.unitsPaid ?? 0))
                    }
                  />
                </>
              ) : active ? (
                'В резерве'
              ) : task.status === 'closed' ? (
                'Выплачено'
              ) : (
                'Резерв снят'
              )}
            </LabeledList.Item>
            {!!task.unitLimit && (
              <LabeledList.Item label="Общий лимит">
                {task.unitLimit} шт. · оплачено {task.unitsPaid ?? 0}
                {active && (
                  <>
                    {' '}
                    · на проверке {task.unitsPending ?? 0}
                    <Box bold color={remaining ? 'good' : 'label'}>
                      {remaining
                        ? `Осталось для сдачи ${remaining} шт.`
                        : 'Весь остаток на проверке'}
                    </Box>
                  </>
                )}
              </LabeledList.Item>
            )}
            <LabeledList.Item label="Бюджет">
              {task.rewardAccount}
            </LabeledList.Item>
          </>
        )}
        <LabeledList.Item label="Автор">
          {task.author}
          {!!task.ownPosting && ' (вы)'}
        </LabeledList.Item>
        {!task.unitLimit && (
          <LabeledList.Item label={task.reward ? 'Исполнитель' : 'Исполнители'}>
            <Box style={{ overflowWrap: 'anywhere' }}>
              {task.target || 'Нет исполнителя'}
            </Box>
          </LabeledList.Item>
        )}
        {!!task.contributors?.length && (
          <LabeledList.Item label="Исполнители">
            {task.contributors.map((worker, index) => (
              <Box key={index} mb={0.5} style={{ overflowWrap: 'anywhere' }}>
                <Box bold>{worker.name}</Box>
                {!!worker.paid && <Box>Оплачено {worker.paid} шт.</Box>}
                {!!worker.pending && (
                  <Box color="average">На проверке {worker.pending} шт.</Box>
                )}
                {!!worker.rejected && <Box color="bad">Сдача отклонена</Box>}
                {!worker.pending && !worker.paid && !worker.rejected && (
                  <Box color="label">Сдача отменена</Box>
                )}
              </Box>
            ))}
          </LabeledList.Item>
        )}
        {task.priority && (
          <LabeledList.Item label="Приоритет">
            {task.priority === 'urgent'
              ? 'Срочный'
              : task.priority === 'normal'
                ? 'Обычный'
                : task.priority}
          </LabeledList.Item>
        )}
        {task.deadline && (
          <LabeledList.Item label="Срок">{task.deadline}</LabeledList.Item>
        )}
      </LabeledList>
      {(!!task.description || !!task.comment) && (
        <dl className="CommandTabletRecords__notes">
          {!!task.description && (
            <>
              <dt>Описание</dt>
              <dd>{task.description}</dd>
            </>
          )}
          {!!task.comment && (
            <>
              <dt>
                {task.reward && !task.unitLimit && task.status === 'review'
                  ? 'Отчёт исполнителя'
                  : 'Последний комментарий'}
              </dt>
              <dd>{task.comment}</dd>
            </>
          )}
        </dl>
      )}
      {!!task.unitLimit && active && (
        <Box mt={1}>
          {!data.adjunct && !!(task.canClaim || task.canReport) && (
            <BulkReport task={task} />
          )}
          {!!task.reports?.length && (
            <>
              <Box bold mb={0.5}>
                {data.pda ? 'Ваша сдача на проверке' : 'Сдачи на проверке'}
              </Box>
              {task.reports.map((entry) => (
                <BulkReport
                  key={entry.id}
                  task={task}
                  entry={entry}
                  manage={manage}
                />
              ))}
            </>
          )}
          {manage && (
            <Box mt={1}>
              <ReasonField
                label="Причина отмены"
                placeholder="Причина отмены всего объявления (обязательно)"
                maxLength={600}
                value={comment}
                onChange={setComment}
              >
                <Button.Confirm
                  key={task.revision}
                  color="bad"
                  icon="xmark"
                  {...buttonState(!comment.trim())}
                  confirmContent="Подтвердить отмену"
                  onClick={() => update('canceled')}
                >
                  Отменить объявление
                </Button.Confirm>
              </ReasonField>
            </Box>
          )}
        </Box>
      )}
      {!task.unitLimit &&
        !!task.reward &&
        !!task.canClaim &&
        task.status === 'open' &&
        !data.adjunct && (
          <Box mt={1}>
            <Button
              className="CommandTablet__primary"
              icon="play"
              onClick={() => update('claim')}
            >
              Взять за награду
            </Button>
            <Box color="label" mt={0.75}>
              Награда поступит на ваш счёт, когда глава отдела примет отчёт.
            </Box>
          </Box>
        )}
      {!task.unitLimit && task.status === 'review' && !manage && !!data.pda && (
        <Box color="label" mt={1}>
          {task.ownPosting
            ? 'Отчёт ждёт проверки на командном планшете.'
            : 'Отчёт отправлен. Дождитесь решения руководителя.'}
        </Box>
      )}
      {!task.unitLimit && (report || manage || release) && (
        <Box mt={2}>
          <Box color="label" mb={0.5}>
            {manage
              ? task.status === 'review' || release
                ? 'Для возврата или отмены укажите причину.'
                : 'Для отмены укажите причину.'
              : task.reward && report
                ? 'Для сдачи нужен отчёт. При отказе автор получит ваш комментарий, если вы его оставите.'
                : task.status === 'working'
                  ? 'Чтобы сообщить о препятствии, опишите его.'
                  : 'Комментарий необязателен.'}
          </Box>
          <TextArea
            fluid
            height="4rem"
            maxLength={600}
            value={comment}
            onChange={setComment}
            aria-label="Комментарий к поручению"
            placeholder={
              !task.reward
                ? 'Результат, препятствие или причина изменения'
                : manage
                  ? 'Укажите причину возврата или отмены'
                  : report
                    ? 'Отчёт о работе или причина отказа'
                    : 'Причина отказа (необязательно)'
            }
          />
          <Box className="CommandTablet__actions" mt={1}>
            {report && (task.status === 'new' || task.status === 'blocked') && (
              <Button
                className="CommandTablet__primary"
                icon="play"
                onClick={() => update('working')}
              >
                Взять в работу
              </Button>
            )}
            {report && task.status === 'working' && (
              <>
                <Button
                  className="CommandTablet__primary"
                  icon="check"
                  disabled={!!task.reward && !comment.trim()}
                  onClick={() => update('review')}
                >
                  Сдать на проверку
                </Button>
                {!task.reward && (
                  <Button
                    icon="triangle-exclamation"
                    disabled={!comment.trim()}
                    onClick={() => update('blocked')}
                  >
                    Сообщить о препятствии
                  </Button>
                )}
              </>
            )}
            {manage && task.status === 'review' && (
              <>
                {task.reward && ownReport ? (
                  <Box color="label" mb={0.5}>
                    Ваш отчёт должен принять другой руководитель отдела.
                  </Box>
                ) : task.reward ? (
                  <Button.Confirm
                    className="CommandTablet__primary"
                    icon="coins"
                    confirmContent={
                      <>
                        Выплатить <Credits value={task.reward} />?
                      </>
                    }
                    onClick={() => update('closed')}
                  >
                    Принять и выплатить <Credits value={task.reward} />
                  </Button.Confirm>
                ) : (
                  <Button
                    className="CommandTablet__primary"
                    icon="check"
                    onClick={() => update('closed')}
                  >
                    Принять результат
                  </Button>
                )}
                <Button
                  icon="rotate-left"
                  disabled={!comment.trim()}
                  onClick={() => update('working')}
                >
                  Вернуть на доработку
                </Button>
              </>
            )}
            {release && (
              <Button.Confirm
                icon="rotate-left"
                disabled={manage && !comment.trim()}
                confirmContent={
                  manage ? 'Подтвердить возврат' : 'Подтвердить отказ'
                }
                onClick={() => update('release')}
              >
                {manage ? 'Вернуть на доску' : 'Отказаться'}
              </Button.Confirm>
            )}
            {manage && (
              <Button.Confirm
                color="bad"
                icon="xmark"
                disabled={!comment.trim()}
                confirmContent="Подтвердить отмену"
                onClick={() => update('canceled')}
              >
                Отменить поручение
              </Button.Confirm>
            )}
          </Box>
          {manage && !task.reward && crew.length > 0 && (
            <Box mt={1}>
              {assignees ? (
                <>
                  <AssigneePicker
                    crew={crew}
                    selected={assignees}
                    onChange={setAssignees}
                  />
                  <Box mt={1}>
                    <Button
                      className="CommandTablet__primary"
                      icon="check"
                      disabled={
                        !changedAssignees ||
                        !assignees.length ||
                        assignees.some(
                          (entry) =>
                            !crew.some(
                              (candidate) => candidate.id === entry.id,
                            ),
                        )
                      }
                      onClick={() => {
                        act('update_task', {
                          id: task.id,
                          targets: assignees.map((entry) => entry.id),
                          comment: comment.trim(),
                        });
                        setAssignees(undefined);
                        setComment('');
                      }}
                    >
                      Сохранить исполнителей
                    </Button>
                    <Button onClick={() => setAssignees(undefined)}>
                      Свернуть
                    </Button>
                  </Box>
                </>
              ) : (
                <Button
                  icon="user-pen"
                  onClick={() => setAssignees(currentAssignees)}
                >
                  Изменить исполнителей
                </Button>
              )}
            </Box>
          )}
        </Box>
      )}
      {!!task.history?.length && (
        <Box mt={2}>
          <Box bold mb={1}>
            Ход поручения
          </Box>
          <Stack vertical>
            {task.history.map((entry, index) => (
              <Stack.Item
                key={entry.id ?? index}
                className="candystripe"
                p={0.75}
              >
                <Box color="label">
                  {entry.time} · {entry.actor}
                </Box>
                <Status value={entry.type} states={taskEventStates} />
                {!!entry.reason && (
                  <Box style={{ overflowWrap: 'anywhere' }}>{entry.reason}</Box>
                )}
              </Stack.Item>
            ))}
          </Stack>
        </Box>
      )}
    </Section>
  );
}
