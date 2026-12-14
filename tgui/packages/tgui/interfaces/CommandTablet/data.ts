import type { BooleanLike } from 'tgui-core/react';

export type Entry = {
  id: string;
  name: string;
};

export const cargoSupplier = { id: 'CAR', name: 'Снабжение' };
export const personalAccount = 'personal';

export type OrderSource = Entry & {
  supplierRole?: string;
  needsReview?: BooleanLike;
  canOrderCargo?: BooleanLike;
};

export type Budget = OrderSource & {
  balance: number;
  reserved: number;
  available: number;
  canSpend: BooleanLike;
};

export type CrewMember = Entry & {
  rank: string;
  canTask?: BooleanLike;
};

export type Role = Entry & {
  canAssign?: BooleanLike;
  holder?: string;
  holderName?: string;
  members?: Entry[];
};

export type Device = Entry & {
  owner: string;
  frozen: BooleanLike;
};

export type Task = {
  id: string;
  summary?: BooleanLike;
  title: string;
  description: string;
  status: string;
  author: string;
  target: string;
  assignees?: Entry[];
  comment?: string;
  priority?: string;
  deadline?: string;
  history?: HistoryEntry[];
  canReport: BooleanLike;
  canClose: BooleanLike;
  reward?: number;
  rewardAccount?: string;
  revision?: number;
  canClaim?: BooleanLike;
  canRelease?: BooleanLike;
  unitLimit?: number;
  unitsPaid?: number;
  unitsPending?: number;
  reports?: (Entry & {
    workerId: string;
    count: number;
    comment: string;
  })[];
};

export type Order = {
  id: string;
  summary?: BooleanLike;
  groupId?: string;
  title: string;
  count: number;
  purchased: number;
  delivered: number;
  received: number;
  status: string;
  department: string;
  departmentId: string;
  supplier?: string;
  supplierName?: string;
  stationStock?: BooleanLike;
  destination: string;
  recipientName?: string;
  requesterName?: string;
  isRequester?: BooleanLike;
  requestedPack?: string;
  minPrice?: number;
  maxPrice?: number;
  hubOptions?: (Entry & { price: number; stock: number })[];
  offerRevision?: number;
  rejectionComment?: string;
  reason?: string;
  hub?: string;
  offerItems?: {
    id: string;
    pack: string;
    count: number;
    remaining: number;
    unitPrice?: number;
  }[];
  autoApproveLimit?: number;
  total?: number;
  expires?: string;
  pickups?: OrderPickup[];
  collectors?: { name: string; count: number }[];
  canApproveHub?: BooleanLike;
  canReview?: BooleanLike;
  canAccept?: BooleanLike;
  canDecline?: BooleanLike;
  canFulfill?: BooleanLike;
  canPropose?: BooleanLike;
  canApprove?: BooleanLike;
  canCancel?: BooleanLike;
  canDispatch?: BooleanLike;
  canReceive?: BooleanLike;
};

export type OrderPickup = {
  id: string;
  collector: string;
  hub: string;
  pack: string;
  remaining: number;
  revision: number;
};

export function needsNewQuote(status: string) {
  return status === 'offer_expired' || status === 'revision_requested';
}

export function orderActionLabel(order: Order) {
  if (order.canReview) return 'Согласовать заявку';
  if (order.canApproveHub) return 'Одобрить закупку';
  if (order.canPropose && needsNewQuote(order.status))
    return 'Выставить новую цену';
  if (order.canAccept && order.canPropose) return 'Выбрать способ снабжения';
  if (order.canAccept) return 'Рассмотреть заявку';
  if (order.canFulfill) return 'Отметить готовность';
  if (order.canReceive) return 'Подтвердить получение';
  if (order.canApprove) return 'Утвердить цену';
  if (order.canPropose && order.status === 'submitted')
    return 'Подобрать товар';
  if (order.canDispatch) return 'Отметить доставку';
}

export type OrderGroup = { id: string; items: Order[] };

export function groupOrders(rows: Order[]): OrderGroup[] {
  const groups = new Map<string, OrderGroup>();
  for (const row of rows) {
    const id = row.groupId ?? row.id;
    const group = groups.get(id);
    if (group) group.items.push(row);
    else groups.set(id, { id, items: [row] });
  }
  return [...groups.values()];
}

export function orderGroupTitle({ items }: OrderGroup) {
  const title = items
    .slice(0, 2)
    .map((item) => item.title)
    .join(', ');
  return items.length > 2 ? `${title} и ещё ${items.length - 2}` : title;
}

export function orderGroupActionLabel({ items }: OrderGroup) {
  for (const item of items) {
    const action = orderActionLabel(item);
    if (action) return action;
  }
}

export type HistoryEntry = {
  id?: string;
  time: string;
  type: string;
  amount?: number;
  reason: string;
  balance?: number;
  actor?: string;
  from?: string;
  to?: string;
  account?: string;
  reference?: string;
};

export type CommandData = {
  viewPage?: string;
  deviceId?: string;
  memberId?: string;
  pda: BooleanLike;
  portable: BooleanLike;
  frozen: BooleanLike;
  authenticated: BooleanLike;
  canUseActingCode?: BooleanLike;
  role?: string;
  roleLabel?: string;
  canWrite: BooleanLike;
  canAdmin: BooleanLike;
  canCargo: BooleanLike;
  cargoLogistics?: BooleanLike;
  adjunct: BooleanLike;
  notice?: string;
  noticeKind?: 'bad' | 'good';
  budgets: Budget[];
  transferBudgets?: Entry[];
  rewardBudgets?: (Entry & { available: number })[];
  taskReply?: { requestId: string; taskId?: string | null };
  requestDepartments?: OrderSource[];
  catalogAccount?: 'personal' | 'department';
  personalAvailable?: number;
  preferredDepartment?: string;
  suppliers?: Entry[];
  orderReply?: { requestId: string; orderId?: string | null };
  crew: CrewMember[];
  roles: Role[];
  devices: Device[];
  tasks: Task[];
  orders: Order[];
  history: HistoryEntry[];
  historyPage?: number;
  historyMatches?: number;
  historyTotal?: number;
  historyTypes?: Record<string, string> | [];
  historyAccounts?: BooleanLike;
  historyMoney?: BooleanLike;
  catalog?: (Entry & {
    price: number;
    maxPrice?: number;
    group: string;
    description?: string | null;
    contents: { name: string; amount: number }[];
    icon?: string | null;
    iconState?: string | null;
  })[];
  catalogHub?: string;
  hubs?: Entry[];
};

export const taskStates: Record<string, [string, string?]> = {
  open: ['Свободно', 'good'],
  new: ['Назначено', 'label'],
  working: ['В работе', 'primary'],
  blocked: ['Есть препятствие', 'bad'],
  review: ['На проверке', 'average'],
  closed: ['Закрыто', 'good'],
  canceled: ['Отменено', 'label'],
};

export const taskEventStates: Record<string, [string, string?]> = {
  ...taskStates,
  paid: ['Награда выплачена', 'good'],
  rejected: ['Сдача отклонена', 'bad'],
};

export const orderStates: Record<string, [string, string?]> = {
  department_review: ['На согласовании в отделе', 'average'],
  awaiting_supplier: ['Ожидает исполнителя', 'average'],
  in_progress: ['В работе', 'primary'],
  submitted: ['Отправлена', 'label'],
  proposed: ['На согласовании цены', 'average'],
  revision_requested: ['На пересмотре', 'average'],
  offer_expired: ['Срок истёк', 'average'],
  approved: ['Согласована', 'good'],
  purchased: ['Ожидает доставки', 'primary'],
  ready: ['Готова к выдаче', 'primary'],
  received: ['Выдана', 'good'],
  rejected: ['Отклонена', 'bad'],
  supplier_declined: ['Отказ исполнителя', 'bad'],
  canceled: ['Отменена', 'label'],
};

export function wholeNumber(value: string, max = 10_000_000) {
  const parsed = Number(value);
  return /^\d+$/.test(value) && parsed >= 1 && parsed <= max
    ? parsed
    : undefined;
}
