import type { ReactNode } from 'react';
import {
  Button,
  NumberInput,
  ProgressBar,
  Section,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { NeuralGlyph } from './NeuralGlyph';
import type { TelemetryHistory } from './NeuralTelemetry';
import { lacksProgramCpu, safeRatio } from './resourceMath';

type WorkItem = {
  name: string;
  display_name?: string;
};

export type ProcessDiagnostic = {
  process_name?: string | null;
  stop_code?: string | null;
  stop_reason?: string | null;
};

type WorkData = {
  current_cpu: number;
  used_cpu: number;
  current_ram: number;
  used_ram: number;
  available_projects: (WorkItem & {
    assigned_cpu: number;
    research_progress: number;
    research_cost: number;
    available?: BooleanLike;
    short_description?: string | null;
    ram_required?: number;
  })[];
  completed_projects: (WorkItem &
    ProcessDiagnostic & {
      running: BooleanLike;
      ram_required: number;
      runtime_cpu_cost?: number;
      memory_priority: number;
    })[];
  chargeable_abilities: {
    name: string;
    uses: number;
    max_uses: number;
    assigned_cpu: number;
    project_name: string;
    progress: number;
    cost: number;
  }[];
};

type OverviewData = WorkData & {
  core_status?: string;
  core_status_label?: string;
  on_backup_power?: BooleanLike;
  memory_fault_count?: number;
  memory_fault_program?: string | null;
  memory_fault_notice?: string | null;
  memory_fault_label?: string | null;
  telemetry?: TelemetryHistory;
  nominal_cpu?: number;
  cpu_throttle_notice?: string | null;
  temperature?: number;
  temperature_limit: number;
  integrity_percent?: number;
  battery_percent?: number | null;
  location_name: string;
  subcontroller_connected: BooleanLike;
  subcontroller_areas: number;
  events: { id: number; time: string; message: string; severity: string }[];
  maintenance_report?: string | null;
  backup_readout?: BackupReadout | null;
};

export type BackupReadout = {
  time: string;
  status: string;
  ram?: number;
  used_ram?: number;
};

export type OverviewDiagnostic =
  | 'cooling'
  | 'power'
  | 'maintenance'
  | 'reserve';

function SignalMeter({ value }: { value: number }) {
  const filled = Math.round(safeRatio(value, 1) * 8);
  return (
    <span className="AiOS__signalMeter" aria-hidden="true">
      {[1, 2, 3, 4, 5, 6, 7, 8].map((segment) => (
        <i key={segment} data-filled={segment <= filled || undefined} />
      ))}
    </span>
  );
}

export function NeuralOverview({
  data,
  onNavigate,
  diagnostic,
  onRequest,
}: {
  data: OverviewData;
  onNavigate: (destination: string, program?: string | null) => void;
  diagnostic?: OverviewDiagnostic;
  onRequest?: (
    action: 'prepare_maintenance_report' | 'check_backup_core',
  ) => void;
}) {
  const cpu = data.current_cpu || 0;
  const nominal = data.nominal_cpu || cpu;
  const throttleNotice = data.cpu_throttle_notice;
  const throttled = !!throttleNotice;
  const temperature = data.temperature;
  const temperatureReading =
    temperature !== undefined && temperature > 0
      ? `${(temperature - 273.15).toFixed(1)} °C · предел ${(data.temperature_limit - 273.15).toFixed(1)} °C`
      : 'Нет данных';
  const batteryReading =
    data.battery_percent == null ? 'Нет данных' : `${data.battery_percent}%`;
  const memoryFaults = data.memory_fault_count || 0;
  const latestSample = data.telemetry?.samples?.at(-1);
  const sampleAge = data.telemetry?.age;
  const liveSignal =
    !!data.telemetry?.recording && sampleAge != null && sampleAge <= 5;
  const powerState = data.on_backup_power
    ? 'backup'
    : data.core_status === 'Online'
      ? 'online'
      : 'offline';
  const reservedCpu = data.used_cpu || 0;
  const event = data.events?.[0];
  const programs = (data.completed_projects || []).filter(
    (item) => item.running,
  );
  const jobs = (data.available_projects || []).filter(
    (item) => item.assigned_cpu > 0,
  );
  return (
    <>
      <div className="AiOS__signalBoard">
        <div className={`AiOS__signalCore AiOS__signalCore--${powerState}`}>
          <div className="AiOS__signalEmblem" aria-hidden="true">
            <NeuralGlyph />
          </div>
          <div>
            <span className="AiOS__eyebrow">Физическое ядро</span>
            <strong>{data.location_name || 'Место неизвестно'}</strong>
            <span>
              {data.core_status_label || 'Нет связи'} · целостность{' '}
              {data.integrity_percent ?? '—'}%
            </span>
            <SignalMeter value={(data.integrity_percent ?? 0) / 100} />
            {!liveSignal && (
              <span className="AiOS__signalFreshness">
                {sampleAge == null
                  ? 'Нет телеметрии'
                  : `Последний замер ${Math.ceil(sampleAge)} с назад`}
              </span>
            )}
            {!!data.on_backup_power && (
              <Button
                fluid
                color="transparent"
                onClick={() => onNavigate('power')}
              >
                Диагностика питания
              </Button>
            )}
          </div>
        </div>
        <button
          type="button"
          className={`AiOS__signalPort AiOS__signalPort--cpu${throttled ? ' AiOS__signalPort--limited' : ''}${reservedCpu >= 0.98 && cpu > 0 ? ' AiOS__signalPort--reserved' : ''}`}
          onClick={() => onNavigate(throttled ? 'cooling' : 'active')}
        >
          <span>Доступный CPU</span>
          <strong>
            {cpu.toFixed(2)} <small>ТГц</small>
          </strong>
          <SignalMeter value={reservedCpu} />
          <span>Назначено задачам: {Math.round(reservedCpu * 100)}%</span>
          {throttled && <span>{throttleNotice} — открыть охлаждение</span>}
          <span className="AiOS__signalTrace" aria-hidden="true">
            {liveSignal && cpu > 0 && latestSample && (
              <i key={latestSample.time} />
            )}
          </span>
        </button>
        <button
          type="button"
          className={`AiOS__signalPort AiOS__signalPort--ram${memoryFaults ? ' AiOS__signalPort--limited' : ''}`}
          onClick={() =>
            onNavigate(
              memoryFaults && data.memory_fault_program ? 'active' : 'programs',
              data.memory_fault_program,
            )
          }
        >
          <span>Память программ</span>
          <strong>
            {data.used_ram || 0}/{data.current_ram || 0} <small>ТБ</small>
          </strong>
          <SignalMeter value={safeRatio(data.used_ram, data.current_ram)} />
          <span>
            {memoryFaults
              ? `${data.memory_fault_notice || 'Недостаточно RAM'} — открыть ${data.memory_fault_label || 'программу'}`
              : `Программ в работе: ${programs.length}`}
          </span>
          <span className="AiOS__signalTrace" aria-hidden="true">
            {liveSignal && data.current_ram > 0 && latestSample && (
              <i key={latestSample.time} />
            )}
          </span>
        </button>
      </div>
      <dl className="AiOS__signalDetails">
        <div>
          <dt>Температура ядра</dt>
          <dd>{temperatureReading}</dd>
        </div>
        <div>
          <dt>Батарея ядра</dt>
          <dd>{batteryReading}</dd>
        </div>
        <div>
          <dt>Координатор</dt>
          <dd>
            {data.subcontroller_connected
              ? `Зон без задержки: ${data.subcontroller_areas}`
              : 'Опрос оборудования: 1 с'}
          </dd>
        </div>
      </dl>
      {(diagnostic === 'cooling' || diagnostic === 'power') && (
        <section
          className="AiOS__overviewDiagnostic"
          aria-label={diagnostic === 'cooling' ? 'Охлаждение' : 'Питание ядра'}
          data-ai-diagnostic
          tabIndex={-1}
        >
          <Section
            title={diagnostic === 'cooling' ? 'Охлаждение' : 'Питание ядра'}
            buttons={
              <Button
                color="transparent"
                onClick={() => onNavigate('overview')}
              >
                Свернуть
              </Button>
            }
          >
            {diagnostic === 'cooling' ? (
              <>
                <div>
                  CPU: {cpu.toFixed(2)} ТГц доступно · {nominal.toFixed(2)} ТГц
                  номинал
                </div>
                <div>Температура ядра: {temperatureReading}</div>
                {throttled && (
                  <p>
                    Серверы ограничивают мощность по температуре. Температуру
                    шкафов и пороги восстановления можно проверить в консоли
                    состояния оборудования.
                  </p>
                )}
                <Button
                  color="transparent"
                  icon="chart-line"
                  onClick={() => onNavigate('telemetry')}
                >
                  К графикам
                </Button>
              </>
            ) : (
              <>
                <div>{data.core_status_label || 'Нет связи с ядром'}</div>
                <div>Заряд батареи: {batteryReading}</div>
                {!!data.on_backup_power && (
                  <p>Ядро работает от батареи. Проверьте питание отсека ИИ.</p>
                )}
              </>
            )}
          </Section>
        </section>
      )}
      {(diagnostic === 'maintenance' || diagnostic === 'reserve') && (
        <section
          className="AiOS__overviewDiagnostic"
          aria-label={
            diagnostic === 'maintenance'
              ? 'Черновик доклада'
              : 'Проверка резерва'
          }
          data-ai-diagnostic
          tabIndex={-1}
        >
          <Section
            title={
              diagnostic === 'maintenance'
                ? 'Черновик доклада инженерам'
                : 'Проверка резерва'
            }
            buttons={
              <>
                <Button
                  icon="rotate"
                  onClick={() =>
                    onRequest?.(
                      diagnostic === 'maintenance'
                        ? 'prepare_maintenance_report'
                        : 'check_backup_core',
                    )
                  }
                >
                  Обновить
                </Button>
                <Button
                  color="transparent"
                  onClick={() => onNavigate('overview')}
                >
                  Свернуть
                </Button>
              </>
            }
          >
            {diagnostic === 'maintenance' ? (
              <MaintenanceReport report={data.maintenance_report} />
            ) : data.backup_readout ? (
              <>
                <div>{data.backup_readout.status}</div>
                <div>Проверено в {data.backup_readout.time}</div>
                {data.backup_readout.ram != null &&
                  data.backup_readout.used_ram != null && (
                    <p>
                      {data.backup_readout.ram >= data.backup_readout.used_ram
                        ? 'Текущим программам хватает RAM.'
                        : 'Текущим программам не хватает RAM.'}{' '}
                      Нужно {data.backup_readout.used_ram} ТБ, доступно{' '}
                      {data.backup_readout.ram} ТБ. При переносе внутри сети
                      используется тот же пул памяти.
                    </p>
                  )}
              </>
            ) : (
              <div>Проверяем готовность запасного ядра…</div>
            )}
          </Section>
        </section>
      )}
      <div className="AiOS__signalActivity">
        {onRequest && (
          <>
            <Button
              color="transparent"
              icon="file-lines"
              onClick={() => {
                onRequest('prepare_maintenance_report');
                onNavigate('maintenance');
              }}
            >
              Доклад инженерам
            </Button>
            <Button
              color="transparent"
              icon="server"
              onClick={() => {
                onRequest('check_backup_core');
                onNavigate('reserve');
              }}
            >
              Проверить резерв
            </Button>
          </>
        )}
        <Button
          color="transparent"
          icon="microchip"
          onClick={() => onNavigate('active')}
        >
          В работе · исследований {jobs.length}, программ {programs.length}
        </Button>
        {event && (
          <div className="AiOS__logEntry">
            <time>{event.time}</time>
            <span>{event.message}</span>
          </div>
        )}
      </div>
    </>
  );
}

function MaintenanceReport({ report }: { report?: string | null }) {
  if (!report) return <div>Собираем последние наблюдения…</div>;
  return (
    <>
      <textarea
        className="AiOS__maintenanceReport"
        aria-label="Текст доклада"
        readOnly
        rows={4}
        value={report}
        onFocus={(event) => event.currentTarget.select()}
        onClick={(event) => event.currentTarget.select()}
      />
      <div>
        Нажмите на текст, чтобы выделить его, и скопируйте в нужный канал.
      </div>
    </>
  );
}

export function NeuralProcessFault({
  stop_code,
  stop_reason,
}: ProcessDiagnostic) {
  return (
    <div className="AiOS__processFault">
      {!!stop_code && <code>{stop_code}</code>}
      <span>{stop_reason}</span>
    </div>
  );
}

export function NeuralActiveWork({
  data,
  onNavigate,
  act,
  cameraControls,
  focusedProgram,
}: {
  data: WorkData;
  onNavigate: (destination: string) => void;
  act: (action: string, params: Record<string, unknown>) => void;
  cameraControls?: ReactNode;
  focusedProgram?: string | null;
}) {
  const jobs = (data.available_projects || []).filter(
    (item) => item.assigned_cpu > 0,
  );
  const programs = (data.completed_projects || [])
    .filter((item) => item.running || item.stop_reason)
    .sort(
      (left, right) =>
        Number(right.name === focusedProgram) -
          Number(left.name === focusedProgram) ||
        Number(!!right.stop_reason) - Number(!!left.stop_reason),
    );
  const abilities = data.chargeable_abilities || [];
  const freeCpu = Math.max(0, 1 - (data.used_cpu || 0));
  const freeRam = Math.max(0, (data.current_ram || 0) - (data.used_ram || 0));
  const available = (data.available_projects || []).filter(
    (project) => project.available,
  );
  const suggested =
    available.find(
      (project) => project.name === 'Optimised Camera Acceleration',
    ) ||
    available.find(
      (project) => (project.ram_required || 0) <= data.current_ram,
    ) ||
    available[0];

  return (
    <div className="AiOS__activeWork">
      <header className="AiOS__workSummary">
        <h2>В работе</h2>
        <div>
          <span>
            <strong>{Math.round(freeCpu * 100)}%</strong> CPU для назначения
          </span>
          <span>
            <strong>{freeRam} ТБ</strong> RAM свободно
          </span>
        </div>
      </header>
      {programs.length > 0 && (
        <section className="AiOS__workLane">
          <div className="AiOS__workLaneHeading">
            <h3>Программы</h3>
            <Button color="transparent" onClick={() => onNavigate('programs')}>
              Все
            </Button>
          </div>
          {programs.map((program) => (
            <details
              className="AiOS__workItem"
              key={program.name}
              data-focused-program={
                program.name === focusedProgram || undefined
              }
              open={program.name === focusedProgram || undefined}
            >
              <summary className="AiOS__workRow">
                <strong>{program.display_name || program.name}</strong>
                <span
                  className={program.running ? undefined : 'AiOS__workRowAlert'}
                >
                  {program.running
                    ? `${program.ram_required} ТБ RAM`
                    : program.stop_code === 'OOM'
                      ? 'Недостаточно RAM'
                      : 'Остановлена'}
                </span>
              </summary>
              <div className="AiOS__workItemDetails">
                {!!program.process_name && (
                  <div className="AiOS__processName">
                    <span>Процесс</span>
                    <code>{program.process_name}</code>
                  </div>
                )}
                {program.running ? (
                  <div className="AiOS__workControls">
                    <Button
                      color="transparent"
                      onClick={() =>
                        act('stop_project', { project_name: program.name })
                      }
                    >
                      Остановить
                    </Button>
                  </div>
                ) : (
                  <>
                    <NeuralProcessFault {...program} />
                    <span>
                      {freeRam < program.ram_required
                        ? `Не хватает ${program.ram_required - freeRam} ТБ · свободно ${freeRam}, нужно ${program.ram_required} ТБ`
                        : `Для запуска хватает RAM · ${freeRam} ТБ свободно`}
                    </span>
                    <div className="AiOS__workControls">
                      <Button
                        color="transparent"
                        disabled={
                          freeRam < program.ram_required ||
                          lacksProgramCpu(freeCpu, program.runtime_cpu_cost)
                        }
                        onClick={() =>
                          act('run_project', { project_name: program.name })
                        }
                      >
                        Запустить
                      </Button>
                      {lacksProgramCpu(freeCpu, program.runtime_cpu_cost) && (
                        <span>
                          Нужно{' '}
                          {Math.round((program.runtime_cpu_cost || 0) * 100)}%
                          свободного CPU
                        </span>
                      )}
                    </div>
                  </>
                )}
                {program.ram_required > 0 && (
                  <div
                    className="AiOS__workControls"
                    aria-label="Приоритет RAM"
                  >
                    {['Фоновый', 'Обычный', 'Важный'].map((label, index) => (
                      <Button
                        key={label}
                        compact
                        selected={program.memory_priority === index + 1}
                        tooltip="При нехватке RAM сначала останавливаются фоновые программы."
                        onClick={() =>
                          act('set_memory_priority', {
                            project_name: program.name,
                            priority: index + 1,
                          })
                        }
                      >
                        {label}
                      </Button>
                    ))}
                  </div>
                )}
                {!!program.running &&
                  program.name === 'Camera Memory Tracker' &&
                  cameraControls}
              </div>
            </details>
          ))}
        </section>
      )}
      {jobs.length > 0 ? (
        <section className="AiOS__workLane">
          <div className="AiOS__workLaneHeading">
            <h3>Исследования</h3>
            <Button color="transparent" onClick={() => onNavigate('research')}>
              Каталог
            </Button>
          </div>
          {jobs.map((job) => (
            <details className="AiOS__workItem" key={job.name}>
              <summary className="AiOS__workRow">
                <strong>{job.display_name || job.name}</strong>
                <span>
                  {Math.round(
                    safeRatio(job.research_progress, job.research_cost) * 100,
                  )}
                  % · {Math.round(job.assigned_cpu * 100)}% CPU
                </span>
              </summary>
              <div className="AiOS__workItemDetails">
                <ProgressBar
                  value={safeRatio(job.research_progress, job.research_cost)}
                />
                <div className="AiOS__workControls">
                  <NumberInput
                    value={job.assigned_cpu * 100}
                    unit="% CPU"
                    minValue={0}
                    maxValue={(job.assigned_cpu + freeCpu) * 100}
                    disabled={!data.current_cpu}
                    onChange={(value) =>
                      act('allocate_cpu', {
                        project_name: job.name,
                        amount: value / 100,
                      })
                    }
                  />
                  <Button
                    color="transparent"
                    onClick={() =>
                      act('allocate_cpu', { project_name: job.name, amount: 0 })
                    }
                  >
                    Пауза
                  </Button>
                </div>
              </div>
            </details>
          ))}
        </section>
      ) : (
        <section className="AiOS__workStart">
          <h3>
            {suggested
              ? suggested.display_name || suggested.name
              : 'Очередь исследований пуста'}
          </h3>
          {!!suggested?.short_description && (
            <p>{suggested.short_description}</p>
          )}
          <div className="AiOS__workControls">
            {suggested && (
              <Button
                disabled={!data.current_cpu || freeCpu <= 0}
                onClick={() => act('max_cpu', { project_name: suggested.name })}
              >
                {suggested.research_progress > 0 ? 'Продолжить' : 'Начать'} ·
                свободный CPU
              </Button>
            )}
            <Button color="transparent" onClick={() => onNavigate('research')}>
              Каталог исследований
            </Button>
          </div>
        </section>
      )}
      {abilities.length > 0 && (
        <section className="AiOS__workLane">
          <div className="AiOS__workLaneHeading">
            <h3>Заряды</h3>
            <Button color="transparent" onClick={() => onNavigate('abilities')}>
              Настроить
            </Button>
          </div>
          {abilities.map((ability) => (
            <div className="AiOS__workItem" key={ability.project_name}>
              <strong>{ability.name}</strong>
              <span>
                Готово: {ability.uses}/{ability.max_uses}
              </span>
              {ability.uses < ability.max_uses && (
                <ProgressBar value={safeRatio(ability.progress, ability.cost)}>
                  {Math.round((ability.assigned_cpu || 0) * 100)}% CPU
                </ProgressBar>
              )}
            </div>
          ))}
        </section>
      )}
    </div>
  );
}
