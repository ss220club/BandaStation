import { type ReactNode, useEffect, useRef, useState } from 'react';
import {
  Box,
  Button,
  Input,
  NoticeBox,
  NumberInput,
  ProgressBar,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { type Law, type LawBroadcast, NeuralLaws } from './AiLaws';
import type { DisplayTelemetry } from './displayFeedback';
import { NeuralCatalog } from './NeuralCatalog';
import { NetworkHeader } from './NeuralHeader';
import { NeuralNavigation } from './NeuralNavigation';
import { NeuralShell } from './NeuralOS';
import {
  type BackupReadout,
  NeuralActiveWork,
  NeuralOverview,
  NeuralProcessFault,
  type OverviewDiagnostic,
  type ProcessDiagnostic,
} from './NeuralOverview';
import {
  NeuralProfiles,
  type WorkProfile,
  type WorkProfilePreview,
} from './NeuralProfiles';
import { NeuralTelemetry, type TelemetryHistory } from './NeuralTelemetry';
import { lacksProgramCpu, safeRatio } from './resourceMath';

type Project = ProcessDiagnostic & {
  name: string;
  display_name?: string;
  description: string;
  short_description?: string | null;
  category: string;
  ram_required: number;
  runtime_cpu_cost?: number;
  available: BooleanLike;
  assigned_cpu: number;
  research_progress: number;
  research_cost: number;
  research_requirements: string;
  running: BooleanLike;
  can_be_run: BooleanLike;
  memory_priority: number;
};
type Ability = {
  name: string;
  project_name: string;
  uses: number;
  max_uses: number;
  progress: number;
  cost: number;
  assigned_cpu: number;
};
type Data = {
  display_telemetry?: DisplayTelemetry;
  requested_section?: string;
  requested_program?: string | null;
  navigation_revision?: number;
  battery_percent?: number | null;
  on_backup_power?: BooleanLike;
  memory_fault_count?: number;
  memory_fault_program?: string | null;
  memory_fault_notice?: string | null;
  memory_fault_label?: string | null;
  integrity_percent?: number;
  laws_available?: BooleanLike;
  laws?: Law[];
  law_broadcast?: LawBroadcast;
  intrusion?: { source: string; elapsed: number } | null;
  subcontroller_connected: BooleanLike;
  subcontroller_areas: number;
  events: { id: number; time: string; message: string; severity: string }[];
  telemetry_recording: BooleanLike;
  telemetry: TelemetryHistory;
  current_cpu: number;
  nominal_cpu?: number;
  cpu_throttle_notice?: string | null;
  profiles: WorkProfile[];
  profile_report: string[];
  profile_preview?: WorkProfilePreview | null;
  maintenance_report?: string | null;
  backup_readout?: BackupReadout | null;
  personal_controls?: {
    can_download: BooleanLike;
    has_tablet: BooleanLike;
    camera_memory_active: BooleanLike;
    camera_memory_target: string;
    camera_target_max_length: number;
  };
  used_cpu: number;
  current_ram: number;
  used_ram: number;
  location_name: string;
  location_coords: string;
  temperature: number;
  temperature_limit: number;
  core_status: string;
  core_status_label?: string;
  identity: string;
  network_name: string;
  contribute_spare_cpu: BooleanLike;
  categories: string[];
  available_projects: Project[];
  completed_projects: Project[];
  chargeable_abilities: Ability[];
};

function overviewDiagnostic(tab: string): OverviewDiagnostic | undefined {
  switch (tab) {
    case 'cooling':
    case 'power':
    case 'maintenance':
    case 'reserve':
      return tab;
  }
}

export function AiDashboard() {
  const { act, data } = useBackend<Data>();
  const [tab, setTab] = useState(data.requested_section || 'overview');
  const [focusedProgram, setFocusedProgram] = useState(data.requested_program);
  const request = data.requested_section;
  const requestedProgram = data.requested_program;
  const revision = data.navigation_revision;
  const commandDeck = useRef<HTMLDivElement>(null);
  const diagnosticTab = overviewDiagnostic(tab);
  const overviewTab = tab === 'overview' || !!diagnosticTab;
  useEffect(() => {
    if (revision && request) {
      setTab(request);
      setFocusedProgram(requestedProgram);
    }
  }, [request, requestedProgram, revision]);
  useEffect(() => {
    const workspace = commandDeck.current?.closest('.AiOS__workspace');
    workspace?.scrollTo(0, 0);
    if (tab === 'active' && focusedProgram) {
      const program = workspace?.querySelector<HTMLDetailsElement>(
        '[data-focused-program]',
      );
      if (program) {
        program.open = true;
        const row = program.querySelector<HTMLElement>('summary');
        row?.focus({ preventScroll: true });
        row?.scrollIntoView({ block: 'nearest' });
      }
    }
    if (diagnosticTab) {
      const diagnostic = workspace?.querySelector<HTMLElement>(
        '[data-ai-diagnostic]',
      );
      diagnostic?.focus({ preventScroll: true });
      diagnostic?.scrollIntoView({ block: 'nearest' });
    }
  }, [tab, focusedProgram, revision, diagnosticTab]);
  const navigate = (destination: string, program?: string | null) => {
    setTab(destination);
    setFocusedProgram(program);
  };
  const projectsTab = [
    'active',
    'research',
    'programs',
    'abilities',
    'profiles',
  ].includes(tab);
  const [selectedName, setSelectedName] = useState('');
  const [search, setSearch] = useState('');
  const [category, setCategory] = useState('All');
  const [showFilters, setShowFilters] = useState(false);
  const [cameraDraft, setCameraDraft] = useState<string | null>(null);
  const controls = data.personal_controls;
  const cameraTarget = cameraDraft ?? controls?.camera_memory_target ?? '';
  const cameraControls = !!controls?.camera_memory_active && (
    <Stack align="center" wrap="wrap" mb={1}>
      <Stack.Item grow>
        <Input
          fluid
          aria-label="Цель наблюдения камер"
          placeholder="Цель наблюдения камер (полное имя)"
          value={cameraTarget}
          maxLength={controls.camera_target_max_length}
          onChange={setCameraDraft}
        />
      </Stack.Item>
      <Stack.Item>
        <Button
          icon="check"
          disabled={cameraTarget.trim() === controls.camera_memory_target}
          onClick={() => {
            act('set_camera_target', { target: cameraTarget });
            setCameraDraft(null);
          }}
        >
          {cameraTarget.trim() ? 'Задать цель' : 'Снять цель'}
        </Button>
      </Stack.Item>
    </Stack>
  );
  const projects =
    (tab === 'research' ? data.available_projects : data.completed_projects) ||
    [];
  const filtered = projects.filter(
    (p) =>
      (category === 'All' || p.category === category) &&
      `${p.display_name || p.name} ${p.name} ${p.process_name || ''} ${p.short_description || ''} ${p.description}`
        .toLowerCase()
        .includes(search.toLowerCase()),
  );
  const selectedProject =
    filtered.find((project) => project.name === selectedName) || filtered[0];
  const freeCpu = Math.max(0, 1 - data.used_cpu);
  const freeRam = Math.max(0, data.current_ram - data.used_ram);
  return (
    <Window title="Нейронная панель ИИ" width={760} height={590}>
      <Window.Content fitted className="AiOS">
        <NeuralShell
          application="Нейронная панель"
          telemetry={data.display_telemetry}
        >
          <NetworkHeader
            headerRef={commandDeck}
            title={data.identity || 'ИИ'}
            subtitle={`${data.core_status_label || 'Нет связи'} · ${data.network_name || '—'}`}
            signal={
              data.intrusion
                ? 'alert'
                : data.core_status === 'Online' && !data.on_backup_power
                  ? 'nominal'
                  : 'degraded'
            }
            actions={
              controls && (
                <>
                  <Button
                    disabled={!controls.has_tablet}
                    onClick={() => act('open_tablet')}
                  >
                    КПК
                  </Button>
                  <Button
                    selected={!!controls.can_download}
                    onClick={() =>
                      act('set_download_permission', {
                        allowed: controls.can_download ? 0 : 1,
                      })
                    }
                  >
                    {controls.can_download
                      ? 'Выгрузка разрешена'
                      : 'Выгрузка запрещена'}
                  </Button>
                </>
              )
            }
          />
          <div className="AiOS__commandLayout">
            <aside className="AiOS__commandNav">
              <NeuralNavigation
                selected={
                  projectsTab ? 'active' : overviewTab ? 'overview' : tab
                }
                onSelect={navigate}
                items={[
                  { id: 'overview', label: 'Состояние' },
                  { id: 'active', label: 'Проекты' },
                  { id: 'laws', label: 'Законы' },
                ]}
              />
              {projectsTab && (
                <NeuralNavigation
                  label="Разделы проектов"
                  selected={tab}
                  onSelect={navigate}
                  items={[
                    { id: 'active', label: 'В работе' },
                    { id: 'research', label: 'Исследования' },
                    { id: 'programs', label: 'Программы' },
                    { id: 'abilities', label: 'Заряды' },
                    { id: 'profiles', label: 'Профили' },
                  ]}
                />
              )}
              {!projectsTab && tab !== 'laws' && (
                <NeuralNavigation
                  label="Диагностика ИИ"
                  selected={tab}
                  onSelect={navigate}
                  items={[
                    { id: 'events', label: 'Журнал' },
                    { id: 'telemetry', label: 'Графики' },
                  ]}
                />
              )}
            </aside>
            <main className="AiOS__commandContent">
              {!!data.intrusion && tab !== 'laws' && (
                <Button
                  fluid
                  color="danger"
                  icon="triangle-exclamation"
                  onClick={() => navigate('laws')}
                >
                  Вмешательство в законы · открыть директивы
                </Button>
              )}
              {overviewTab ? (
                <NeuralOverview
                  data={data}
                  onNavigate={navigate}
                  diagnostic={diagnosticTab}
                  onRequest={controls ? act : undefined}
                />
              ) : tab === 'active' ? (
                <NeuralActiveWork
                  data={data}
                  onNavigate={navigate}
                  focusedProgram={focusedProgram}
                  cameraControls={cameraControls}
                  act={act}
                />
              ) : tab === 'laws' ? (
                <>
                  {!!data.intrusion && (
                    <NoticeBox danger>
                      Подключение к стойке законов обнаружено{' '}
                      {data.intrusion.elapsed} с назад. Источник:{' '}
                      {data.intrusion.source}. Экипаж может отключить устройство
                      правым кликом пустой рукой по вашему ядру или исходной
                      стойке (10 секунд). Переход в другое ядро разрывает
                      соединение.
                    </NoticeBox>
                  )}
                  <NeuralLaws
                    available={!!data.laws_available}
                    laws={data.laws || []}
                    broadcast={data.law_broadcast}
                    onPrint={() => act('print_laws')}
                    onBroadcast={(laws, channel) =>
                      act('state_laws', { laws, channel })
                    }
                  />
                </>
              ) : tab === 'profiles' ? (
                <NeuralProfiles
                  profiles={data.profiles || []}
                  report={data.profile_report || []}
                  preview={data.profile_preview}
                  act={act}
                />
              ) : tab === 'telemetry' ? (
                <NeuralTelemetry history={data.telemetry} />
              ) : tab === 'events' ? (
                <Section title="Журнал местных наблюдений">
                  <Box
                    color={data.telemetry_recording ? 'good' : 'label'}
                    mb={1}
                  >
                    {data.telemetry_recording
                      ? 'Запись местной телеметрии'
                      : 'Телеметрия недоступна'}
                  </Box>
                  <Box color="label" mb={2}>
                    {' '}
                    Последние 64 наблюдения, сначала новые. Время соответствует
                    обнаружению, а не моменту отказа. Отсутствие ответа не
                    раскрывает причину. События вне вашей сети или во время
                    перерывов наблюдения неизвестны.{' '}
                  </Box>
                  {!data.events?.length && (
                    <NoticeBox info> Местных наблюдений пока нет. </NoticeBox>
                  )}
                  {(data.events || []).map((event) => (
                    <div
                      key={event.id}
                      className={`AiOS__logEntry${event.severity === 'warning' ? ' AiOS__logEntry--warning' : ''}`}
                    >
                      <time>{event.time}</time>
                      <span>{event.message}</span>
                    </div>
                  ))}
                </Section>
              ) : tab === 'abilities' ? (
                <>
                  {!data.chargeable_abilities?.length && (
                    <NoticeBox info>
                      {' '}
                      Исследуйте активную способность, чтобы открыть действия с
                      восстанавливаемыми зарядами.{' '}
                    </NoticeBox>
                  )}
                  {(data.chargeable_abilities || []).map((ability) => (
                    <Section key={ability.project_name} title={ability.name}>
                      <Box mb={1}>
                        {' '}
                        Заряды: {ability.uses} / {ability.max_uses}
                      </Box>
                      <ProgressBar
                        value={safeRatio(ability.progress, ability.cost)}
                        color="blue"
                      >
                        {ability.progress.toFixed(0)} / {ability.cost} CPU·с{' '}
                      </ProgressBar>
                      <Box mt={1}>
                        {' '}
                        CPU на восстановление зарядов{' '}
                        <NumberInput
                          value={(ability.assigned_cpu || 0) * 100}
                          unit="%"
                          minValue={0}
                          maxValue={
                            (freeCpu + (ability.assigned_cpu || 0)) * 100
                          }
                          disabled={
                            !data.current_cpu ||
                            ability.uses >= ability.max_uses
                          }
                          onChange={(value) =>
                            act('allocate_recharge_cpu', {
                              project_name: ability.project_name,
                              amount: value / 100,
                            })
                          }
                        />
                      </Box>
                    </Section>
                  ))}
                </>
              ) : (
                <NeuralCatalog
                  tools={
                    <div className="AiOS__catalogTools">
                      <div className="AiOS__catalogSearch">
                        <Input
                          fluid
                          aria-label="Поиск проектов"
                          value={search}
                          onChange={setSearch}
                          placeholder="Поиск проектов…"
                        />
                        <button
                          type="button"
                          className="Button Button--color--transparent"
                          aria-expanded={showFilters}
                          onClick={() => setShowFilters(!showFilters)}
                        >
                          Фильтры{category === 'All' ? '' : ` · ${category}`}
                        </button>
                      </div>
                      {showFilters && (
                        <div className="AiOS__catalogOptions">
                          <label>
                            Категория
                            <select
                              value={category}
                              onChange={(event) =>
                                setCategory(event.currentTarget.value)
                              }
                            >
                              <option value="All">Все категории</option>
                              {(data.categories || []).map((item) => (
                                <option key={item} value={item}>
                                  {item}
                                </option>
                              ))}
                            </select>
                          </label>
                          {tab === 'research' && (
                            <Button
                              selected={!!data.contribute_spare_cpu}
                              tooltip="Передавать свободный CPU на исследования станции"
                              onClick={() => act('toggle_contribute_cpu')}
                            >
                              CPU на науку ·{' '}
                              {data.contribute_spare_cpu ? 'вкл.' : 'выкл.'}
                            </Button>
                          )}
                        </div>
                      )}
                    </div>
                  }
                  key={tab}
                  filterKey={`${category}:${search}`}
                  title={tab === 'research' ? 'ИССЛЕДОВАНИЯ' : 'ПРОГРАММЫ'}
                  selected={selectedProject?.name}
                  onSelect={setSelectedName}
                  items={filtered.map((project) => ({
                    name: project.name,
                    label: project.display_name || project.name,
                    summary: project.short_description,
                    memory: project.ram_required,
                    memoryAfterResearch: tab === 'research',
                    cpu: project.assigned_cpu,
                    tone:
                      project.running || project.assigned_cpu
                        ? 'active'
                        : tab === 'research' && !project.available
                          ? 'locked'
                          : 'ready',
                    status: project.running
                      ? 'Работает'
                      : project.assigned_cpu
                        ? 'Исследуется'
                        : tab === 'programs'
                          ? project.stop_code || undefined
                          : project.available
                            ? undefined
                            : 'Нужны другие исследования',
                    progress:
                      tab === 'research'
                        ? safeRatio(
                            project.research_progress,
                            project.research_cost,
                          )
                        : undefined,
                  }))}
                >
                  {selectedProject && (
                    <ProjectDossier
                      project={selectedProject}
                      research={tab === 'research'}
                      currentCpu={data.current_cpu}
                      freeCpu={freeCpu}
                      freeRam={freeRam}
                      act={act}
                      cameraControls={cameraControls}
                    />
                  )}
                </NeuralCatalog>
              )}
            </main>
          </div>
        </NeuralShell>
      </Window.Content>
    </Window>
  );
}

function ProjectDossier({
  project,
  research,
  currentCpu,
  freeCpu,
  freeRam,
  act,
  cameraControls,
}: {
  project: Project;
  research: boolean;
  currentCpu: number;
  freeCpu: number;
  freeRam: number;
  act: (action: string, params: Record<string, unknown>) => void;
  cameraControls?: ReactNode;
}) {
  const params = { project_name: project.name };
  const assignedCpu = project.assigned_cpu || 0;
  const missingRam = Math.max(0, project.ram_required - freeRam);
  const missingCpu = lacksProgramCpu(freeCpu, project.runtime_cpu_cost);
  const runtimeCpu = Math.round((project.runtime_cpu_cost || 0) * 100);
  const launchResources = [
    project.ram_required > 0 ? `${project.ram_required} ТБ RAM` : '',
    runtimeCpu > 0 ? `${runtimeCpu}% CPU` : '',
  ].filter(Boolean);
  const progress = safeRatio(project.research_progress, project.research_cost);
  const canStartResearch = currentCpu > 0 && freeCpu > 0;
  return (
    <Section title={project.display_name || project.name}>
      <div className="AiOS__dossierLead">
        {(project.short_description || project.description) && (
          <p className="AiOS__dossierEffect">
            {project.short_description || project.description}
          </p>
        )}
        {research ? (
          !project.available ? (
            <NoticeBox>
              {project.research_requirements
                ? `Требуется ${project.research_requirements}`
                : 'Исследование недоступно'}
            </NoticeBox>
          ) : (
            <div className="AiOS__workControls">
              {assignedCpu > 0 ? (
                <Button
                  onClick={() => act('allocate_cpu', { ...params, amount: 0 })}
                >
                  Приостановить
                </Button>
              ) : (
                <>
                  <Button
                    disabled={!canStartResearch}
                    onClick={() => act('max_cpu', params)}
                  >
                    {project.research_progress > 0
                      ? 'Продолжить исследование'
                      : 'Начать исследование'}
                  </Button>
                  {!canStartResearch && (
                    <span>
                      {currentCpu > 0 ? 'Весь CPU занят' : 'Нет доступного CPU'}
                    </span>
                  )}
                </>
              )}
            </div>
          )
        ) : project.can_be_run ? (
          <>
            {!!project.stop_reason && <NeuralProcessFault {...project} />}
            <div className="AiOS__workControls">
              <Button
                color={project.running ? 'average' : 'good'}
                disabled={!project.running && (missingRam > 0 || missingCpu)}
                onClick={() =>
                  act(project.running ? 'stop_project' : 'run_project', params)
                }
              >
                {project.running ? 'Остановить' : 'Запустить'}
              </Button>
              {!project.running && missingRam > 0 && (
                <span>Не хватает {missingRam} ТБ RAM</span>
              )}
              {!project.running && missingCpu && (
                <span>Нужно {runtimeCpu}% свободного CPU</span>
              )}
            </div>
          </>
        ) : (
          <Box color="good">Улучшение установлено</Box>
        )}
      </div>
      {research && (
        <div className="AiOS__dossierGroup">
          <ProgressBar
            value={progress}
            color={project.available ? 'blue' : 'grey'}
          >
            {project.research_progress.toFixed(0)} / {project.research_cost}{' '}
            CPU·с
          </ProgressBar>
          {assignedCpu > 0 && currentCpu > 0 && (
            <Box color="label">
              До завершения примерно{' '}
              {Math.ceil(
                Math.max(0, project.research_cost - project.research_progress) /
                  (assignedCpu * currentCpu),
              )}{' '}
              с
            </Box>
          )}
          {!!project.available && (
            <div className="AiOS__workControls">
              <span>Доля CPU</span>
              <NumberInput
                unit="%"
                value={assignedCpu * 100}
                minValue={0}
                maxValue={(freeCpu + assignedCpu) * 100}
                disabled={!currentCpu}
                onChange={(value) =>
                  act('allocate_cpu', { ...params, amount: value / 100 })
                }
              />
              {assignedCpu > 0 && (
                <Button
                  disabled={!canStartResearch}
                  onClick={() => act('max_cpu', params)}
                >
                  Выделить остаток
                </Button>
              )}
            </div>
          )}
        </div>
      )}
      {research && (
        <div className="AiOS__projectOutcome">
          <strong>После исследования</strong>
          <span>
            {project.can_be_run
              ? launchResources.length > 0
                ? `Для запуска во вкладке «Программы» потребуется ${launchResources.join(' и ')}.`
                : 'Запускается во вкладке «Программы» без выделения CPU и RAM.'
              : 'Результат доступен сразу после завершения.'}
          </span>
          {!!project.can_be_run && missingRam > 0 && (
            <span>
              При текущем распределении не хватает {missingRam} ТБ RAM.
            </span>
          )}
        </div>
      )}
      {!research && (launchResources.length > 0 || project.process_name) && (
        <div className="AiOS__dossierGroup">
          {project.process_name && (
            <div className="AiOS__processName">
              <span>Процесс</span>
              <code>{project.process_name}</code>
            </div>
          )}
          {project.ram_required > 0 && (
            <Box color="label">
              RAM программы: {project.ram_required} ТБ · свободно {freeRam} ТБ
            </Box>
          )}
          {runtimeCpu > 0 && (
            <Box color="label">CPU программы: {runtimeCpu}%</Box>
          )}
          {!!project.can_be_run && project.ram_required > 0 && (
            <>
              <div className="AiOS__workControls" aria-label="Приоритет RAM">
                <span>Приоритет RAM</span>
                {['Фоновый', 'Обычный', 'Важный'].map((label, index) => (
                  <Button
                    key={label}
                    compact
                    selected={project.memory_priority === index + 1}
                    onClick={() =>
                      act('set_memory_priority', {
                        ...params,
                        priority: index + 1,
                      })
                    }
                  >
                    {label}
                  </Button>
                ))}
              </div>
              <Box color="label">
                Сначала останавливаются фоновые программы. При равном приоритете
                первой остановится программа, которую запустили раньше.
              </Box>
            </>
          )}
        </div>
      )}
      {!research && project.name === 'Camera Memory Tracker' && cameraControls}
      {!!project.short_description &&
        project.short_description !== project.description && (
          <p className="AiOS__projectDescription">{project.description}</p>
        )}
    </Section>
  );
}
