import { useEffect, useMemo, useRef, useState } from 'react';
import { Icon } from 'tgui-core/components';
import { useBackend } from '../backend';
import { NtosWindow, Window } from '../layouts';
import { Access } from './CommandTablet/Access';
import {
  type CommandData,
  groupOrders,
  orderGroupActionLabel,
} from './CommandTablet/data';
import { Finance, type Payment } from './CommandTablet/Finance';
import { History } from './CommandTablet/History';
import { Login } from './CommandTablet/Login';
import { Orders } from './CommandTablet/Orders';
import { Tasks } from './CommandTablet/Tasks';

const title = 'Командный планшет NanoTrasen';
const pages = {
  finance: { label: 'Финансы', icon: 'wallet' },
  orders: { label: 'Заявки', icon: 'boxes-stacked' },
  tasks: { label: 'Поручения', icon: 'clipboard-list' },
  history: { label: 'Журнал', icon: 'clock-rotate-left' },
  access: { label: 'Доступ', icon: 'user-shield' },
};

type Page = keyof typeof pages;
type View = {
  page: Page;
  reference?: string;
  decisionOnly?: boolean;
  create?: boolean;
  payment?: Payment;
};

export function CommandTablet() {
  const { data } = useBackend<CommandData>();
  if (data.pda) {
    return (
      <NtosWindow
        title={
          data.viewPage === 'tasks' ? 'Поручения и награды' : 'Заказы и закупки'
        }
        width={520}
        height={540}
      >
        <NtosWindow.Content fitted>
          <TabletContent key={data.viewPage} />
        </NtosWindow.Content>
      </NtosWindow>
    );
  }

  return (
    <Window title={title} theme="ntos" width={790} height={610}>
      <Window.Content fitted>
        <TabletContent />
      </Window.Content>
    </Window>
  );
}

function TabletContent() {
  const { data } = useBackend<CommandData>();
  if (data.frozen || !data.authenticated) {
    return (
      <Login
        key={`${data.deviceId ?? ''}:${!!data.pda}:${!!data.frozen}:${!!data.canUseActingCode}`}
      />
    );
  }

  return (
    <Workspace
      key={`${data.role ?? ''}:${data.deviceId ?? ''}:${data.memberId ?? ''}`}
    />
  );
}

function Workspace() {
  const { act, data } = useBackend<CommandData>();
  const employee = !!data.pda;
  const [view, setView] = useState<View>({ page: 'finance' });
  const readOnly = !!data.adjunct;
  const pendingOrders = useMemo(
    () => groupOrders(data.orders ?? []).filter(orderGroupActionLabel).length,
    [data.orders],
  );
  const pendingTasks = useMemo(
    () =>
      data.tasks?.filter(
        (task) =>
          (task.canClose && task.status === 'review') ||
          (task.canReport && task.status === 'new'),
      ).length ?? 0,
    [data.tasks],
  );
  const page = employee
    ? data.viewPage === 'tasks'
      ? 'tasks'
      : 'orders'
    : view.page === 'access' && !data.canAdmin
      ? 'finance'
      : view.page;
  const visiblePages = (Object.keys(pages) as Page[]).filter(
    (key) => key !== 'access' || data.canAdmin,
  );
  const serverPage = page === 'finance' && view.payment ? 'payment' : page;
  const loadingPage =
    !employee && data.viewPage && data.viewPage !== serverPage;
  const { reference } = view;
  const requestedView = useRef<{ page?: string; reference?: string }>({
    page: data.viewPage,
  });
  useEffect(() => {
    if (
      employee ||
      (requestedView.current.page === serverPage &&
        requestedView.current.reference === reference)
    ) {
      return;
    }
    const next = { page: serverPage, reference };
    requestedView.current = next;
    act('set_view', next);
  }, [act, employee, serverPage, reference]);

  return (
    <div className="CommandTablet">
      <header className="CommandTablet__header">
        <Icon
          className="CommandTablet__brand"
          name="tg-nanotrasen-logo"
          aria-hidden="true"
        />
        <strong className="CommandTablet__role">
          {data.roleLabel || 'Сотрудник станции'}
        </strong>
        {readOnly && (
          <span className="CommandTablet__readOnly">
            <Icon name="eye" /> Бюджеты доступны для просмотра
          </span>
        )}
        {!!data.deviceId && (
          <span className="CommandTablet__serial">
            Планшет №{data.deviceId}
          </span>
        )}
        {!employee && (
          <button
            type="button"
            className="CommandTablet__logout"
            onClick={() => act('sign_out')}
          >
            <Icon name="right-from-bracket" /> Выйти
          </button>
        )}
      </header>
      {!!data.notice && (
        <div
          className="CommandTablet__notice"
          data-kind={data.noticeKind}
          role={data.noticeKind === 'bad' ? 'alert' : 'status'}
        >
          <Icon
            name={
              data.noticeKind === 'bad' ? 'circle-exclamation' : 'circle-info'
            }
          />
          {data.notice}
        </div>
      )}
      {!employee && (
        <nav className="CommandTablet__nav" aria-label="Разделы планшета">
          {visiblePages.map((key) => {
            const count =
              key === 'orders'
                ? pendingOrders
                : key === 'tasks'
                  ? pendingTasks
                  : 0;
            return (
              <button
                type="button"
                key={key}
                aria-current={page === key ? 'page' : undefined}
                onClick={() => setView({ page: key })}
              >
                <Icon name={pages[key].icon} />
                <span>{pages[key].label}</span>
                {count > 0 && (
                  <span
                    className="CommandTablet__count"
                    aria-label={`Требуют действия: ${count}`}
                  >
                    {count}
                  </span>
                )}
              </button>
            );
          })}
        </nav>
      )}
      <main
        className="CommandTablet__body"
        key={serverPage}
        aria-busy={!!loadingPage}
      >
        {!loadingPage && (
          <>
            {page === 'finance' && (
              <Finance
                payment={view.payment}
                setPayment={(payment) => setView({ page: 'finance', payment })}
                newOrder={() => setView({ page: 'orders', create: true })}
                openOrders={(reference, decisionOnly) =>
                  setView({ page: 'orders', reference, decisionOnly })
                }
                openTasks={(reference, decisionOnly) =>
                  setView({ page: 'tasks', reference, decisionOnly })
                }
                openHistory={() => setView({ page: 'history' })}
              />
            )}
            {page === 'tasks' && (
              <Tasks
                key={`${view.reference ?? ''}:${!!view.decisionOnly}`}
                employee={!!employee}
                reference={view.reference}
                decisionOnly={view.decisionOnly}
              />
            )}
            {page === 'orders' && (
              <Orders
                key={`${view.reference ?? ''}:${!!view.decisionOnly}:${!!view.create}`}
                reference={view.reference}
                decisionOnly={view.decisionOnly}
                create={view.create}
                openHistory={
                  employee
                    ? undefined
                    : (reference) => setView({ page: 'history', reference })
                }
              />
            )}
            {page === 'history' && (
              <History
                key={view.reference ?? ''}
                reference={view.reference}
                openAll={() => setView({ page: 'history' })}
                openTask={(reference) => setView({ page: 'tasks', reference })}
                openOrder={(reference) =>
                  setView({ page: 'orders', reference })
                }
              />
            )}
            {page === 'access' && <Access />}
          </>
        )}
      </main>
    </div>
  );
}
