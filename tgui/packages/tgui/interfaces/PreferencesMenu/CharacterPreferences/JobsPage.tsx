import { groupBy, sortBy } from 'es-toolkit';
import type { CSSProperties, ReactNode } from 'react';
import { useBackend } from 'tgui/backend';
import { Color } from 'tgui-core/color';
import {
  Box,
  Button,
  Dropdown,
  Section,
  Stack,
  Tooltip,
} from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { JOBS_RU } from '../../../bandastation/ru_jobs'; // BANDASTATION EDIT
import {
  createSetPreference,
  type Job,
  JoblessRole,
  JobPriority,
  type PreferencesMenuData,
} from '../types';
import { useServerPrefs } from '../useServerPrefs';
import { JobSlotDropdown } from './JobSlotDropdown';

function sortJobs(entries: [string, Job][], head?: string) {
  return sortBy(entries, [
    ([key, _]) => (key === head ? -1 : 1),
    ([key, _]) => key,
  ]);
}

type PriorityButtonProps = {
  name: string;
  position: number;
  modifier?: string;
  accessibleName?: string;
  selected: boolean;
  onClick: () => void;
};

function PriorityButton(props: PriorityButtonProps) {
  const className = `PreferencesMenu__PriorityButton`;
  const positionVariable = {
    '--button-position': props.position,
  } as CSSProperties;
  const accessibility = {
    role: 'button',
    'aria-label': props.accessibleName,
    'aria-pressed': props.selected,
  };

  return (
    <Button
      className={classes([
        className,
        props.modifier,
        props.selected && 'selected',
      ])}
      style={positionVariable}
      {...accessibility}
      onClick={props.onClick}
    >
      {props.name}
    </Button>
  );
}

type CreateSetPriority = (priority: JobPriority | null) => () => void;

const createSetPriorityCache: Record<string, CreateSetPriority> = {};

function createCreateSetPriorityFromName(jobName: string): CreateSetPriority {
  if (createSetPriorityCache[jobName] !== undefined) {
    return createSetPriorityCache[jobName];
  }

  const perPriorityCache: Map<JobPriority | null, () => void> = new Map();

  function createSetPriority(priority: JobPriority | null) {
    const existingCallback = perPriorityCache.get(priority);
    if (existingCallback !== undefined) {
      return existingCallback;
    }

    function setPriority() {
      const { act } = useBackend<PreferencesMenuData>();

      act('set_job_preference', {
        job: jobName,
        level: priority,
      });
    }

    perPriorityCache.set(priority, setPriority);
    return setPriority;
  }

  createSetPriorityCache[jobName] = createSetPriority;
  return createSetPriority;
}

type PriorityButtonsProps = {
  createSetPriority: CreateSetPriority;
  isOverflow?: boolean;
  jobTitle?: string;
  priority: JobPriority | null;
};

export function PriorityButtons(props: PriorityButtonsProps) {
  const { createSetPriority, isOverflow, jobTitle, priority } = props;
  const priorityName = (level: string) =>
    jobTitle ? `${jobTitle} — ${level}` : undefined;

  return (
    <Stack className="PreferencesMenu__Priority">
      {isOverflow ? (
        <>
          <PriorityButton
            name="Откл."
            modifier="off"
            position={1}
            selected={!priority}
            onClick={createSetPriority(null)}
          />

          <PriorityButton
            name="Вкл."
            modifier="high"
            position={0}
            selected={!!priority}
            onClick={createSetPriority(JobPriority.High)}
          />
        </>
      ) : (
        <>
          <PriorityButton
            name="Откл."
            modifier="off"
            position={3}
            accessibleName={priorityName('Отключено')}
            selected={!priority}
            onClick={createSetPriority(null)}
          />

          <PriorityButton
            name="Низк."
            modifier="low"
            position={2}
            accessibleName={priorityName('Низкий приоритет')}
            selected={priority === JobPriority.Low}
            onClick={createSetPriority(JobPriority.Low)}
          />

          <PriorityButton
            name="Сред."
            modifier="mid"
            position={1}
            accessibleName={priorityName('Средний приоритет')}
            selected={priority === JobPriority.Medium}
            onClick={createSetPriority(JobPriority.Medium)}
          />

          <PriorityButton
            name="Выс."
            modifier="high"
            position={0}
            accessibleName={priorityName('Высокий приоритет')}
            selected={priority === JobPriority.High}
            onClick={createSetPriority(JobPriority.High)}
          />
        </>
      )}
    </Stack>
  );
}

type JobRowProps = {
  className?: string;
  name: string;
  job: Job;
};

function JobRow(props: JobRowProps) {
  const { act, data } = useBackend<PreferencesMenuData>();
  const { className, job, name } = props;
  const publicTitle = data.donor_job_titles?.[name] || JOBS_RU[name] || name;
  const chosenTitle = data.alt_job_titles?.[name];
  const standardTitle = `Стандартное (${JOBS_RU[name] || name})`;

  const jobPreference = data.job_preferences.find((pref) => pref.job === name);
  const priority = jobPreference?.priority ?? null;
  const isOverflow = data.overflow_role === name;
  const createSetPriority = createCreateSetPriorityFromName(name);

  let rightSide: ReactNode;
  const donorTier = data.locked_donor_jobs?.[name];
  const ageRestriction = data.job_age_restrictions?.[name];
  const experienceNeeded = data.job_required_experience?.[name];
  const daysLeft = data.job_days_left ? data.job_days_left[name] : 0;

  if (donorTier) {
    rightSide = (
      <Stack.Item className="restricted">
        Уровень доната: <b>{donorTier}</b>
        {priority && <Button onClick={createSetPriority(null)}>Откл.</Button>}
      </Stack.Item>
    );
  } else if (experienceNeeded) {
    const { experience_type, required_playtime } = experienceNeeded;
    const hoursNeeded = Math.ceil(required_playtime / 60);

    rightSide = (
      <Stack.Item className="restricted">
        <b>{hoursNeeded}ч.</b> как{' '}
        <Tooltip content={experience_type}>
          <span>{experience_type}</span>
        </Tooltip>
      </Stack.Item>
    );
  } else if (daysLeft > 0) {
    rightSide = (
      <Stack.Item className="restricted">
        Нужно еще дней: <b>{daysLeft}</b>
      </Stack.Item>
    );
  } else if (data.job_bans && data.job_bans.indexOf(name) !== -1) {
    rightSide = <Stack.Item className="restricted ban">Забанен</Stack.Item>;
  } else if (ageRestriction) {
    rightSide = (
      <>
        <JobSlotDropdown name={name} />
        <Tooltip content={ageRestriction.reason}>
          <Stack.Item className="restricted">
            <b>{ageRestriction.minimum}+</b>
          </Stack.Item>
        </Tooltip>
        {priority && <Button onClick={createSetPriority(null)}>Откл.</Button>}
      </>
    );
  } else {
    rightSide = (
      <>
        {!!job.alt_titles?.length && (
          <Tooltip
            content={`Название для активного персонажа: ${chosenTitle || standardTitle}`}
          >
            <div>
              <Dropdown
                noChevron
                iconOnly
                icon="id-badge"
                width="auto"
                menuWidth="auto"
                selected={chosenTitle || standardTitle}
                options={[
                  { value: name, displayText: standardTitle },
                  ...job.alt_titles.map((title) => ({
                    value: title,
                    displayText: title,
                  })),
                ]}
                onSelected={(title) =>
                  act('set_alt_job_title', { job: name, title })
                }
              />
            </div>
          </Tooltip>
        )}
        {!!job.variant_titles && job.variant_titles.length > 1 && (
          <Dropdown
            iconOnly
            noChevron
            icon="tag"
            menuWidth="auto"
            options={job.variant_titles}
            selected={publicTitle}
            onSelected={(title) =>
              act('set_donor_job_title', { job: name, title })
            }
          />
        )}
        <JobSlotDropdown name={name} />
        <PriorityButtons
          createSetPriority={createSetPriority}
          isOverflow={isOverflow}
          priority={priority}
        />
      </>
    );
  }

  return (
    <Stack.Item className={className}>
      <Stack fill align="center">
        <Tooltip
          content={
            ageRestriction
              ? `${ageRestriction.reason} ${job.description}`
              : job.description
          }
          position="bottom-start"
        >
          <Stack.Item grow className="job-name">
            {!!job.job_icon && (
              <img
                src={`data:image/png;base64,${job.job_icon}`}
                alt=""
                width={16}
                height={16}
                style={{
                  imageRendering: 'pixelated',
                  marginRight: '0.35rem',
                  verticalAlign: 'middle',
                }}
              />
            )}
            {publicTitle}
            {chosenTitle && (
              <Box fontSize="0.85em" opacity={0.8}>
                {chosenTitle}
              </Box>
            )}
          </Stack.Item>
        </Tooltip>
        <Stack.Item className="options">{rightSide}</Stack.Item>
      </Stack>
    </Stack.Item>
  );
}

type DepartmentProps = {
  department: string;
};

function Department(props: DepartmentProps) {
  const { department: name } = props;
  const className = `PreferencesMenu__Department`;

  const data = useServerPrefs();
  if (!data) {
    return;
  }

  const { departments, jobs, jobs_sorted } = data.jobs;
  const department = departments[name];

  if (!department) {
    return null;
  }

  const jobsForDepartment = jobs_sorted
    .map((jobName) => [jobName, jobs[jobName]] as const)
    .filter(([, job]) => job.department === name && !job.donor_tier);

  return (
    <Box
      style={
        {
          '--department-color': Color.fromHex(department.color)
            .darken(10)
            .toString(),
        } as CSSProperties
      }
    >
      <Stack fill vertical g={0}>
        {jobsForDepartment.map(([jobName, job]) => {
          return (
            <JobRow
              key={jobName}
              name={jobName}
              job={job}
              className={classes([
                className,
                `${className}--${name.replace(' ', '')}`,
                jobName === department.head && 'head',
              ])}
            />
          );
        })}
      </Stack>
    </Box>
  );
}

function JoblessRoleDropdown() {
  const { act, data } = useBackend<PreferencesMenuData>();
  const selected = data.character_preferences.misc.joblessrole;
  const options = [
    {
      displayText: `Присоединиться за ${JOBS_RU[data.overflow_role] || data.overflow_role}`,
      value: JoblessRole.BeOverflow,
    },
    {
      displayText: `Выбрать случайную должность`,
      value: JoblessRole.BeRandomJob,
    },
    {
      displayText: `Вернуться в лобби`,
      value: JoblessRole.ReturnToLobby,
    },
  ];

  const setPreference = createSetPreference(act, 'joblessrole');
  return (
    <Section title="Что делать если не удалось войти?">
      <Stack fill textAlign="center">
        {options.map((option) => (
          <Stack.Item grow key={option.value}>
            <Button
              fluid
              color="transparent"
              selected={selected === option.value}
              onClick={() => setPreference(option.value)}
            >
              {option.displayText}
            </Button>
          </Stack.Item>
        ))}
      </Stack>
    </Section>
  );
}

export function JobsPage() {
  return (
    <Stack fill vertical g={0}>
      <Stack.Item>
        <JoblessRoleDropdown />
      </Stack.Item>
      <Stack.Divider />
      <Stack.Item grow>
        <Section fill>
          <Stack fill g={1} align="center" className="PreferencesMenu__Jobs">
            <Stack.Item grow minWidth={0}>
              <Stack vertical>
                <Department department="Engineering" />
                <Department department="Science" />
                <Department department="Silicon" />
                <Department department="Assistant" />
              </Stack>
            </Stack.Item>
            <Stack.Item grow minWidth={0}>
              <Stack vertical>
                <Department department="Captain" />
                <Department department="NT Representation" />
                <Department department="Service" />
                <Department department="Cargo" />
              </Stack>
            </Stack.Item>
            <Stack.Item grow minWidth={0}>
              <Stack vertical>
                <Department department="Security" />
                <Department department="Justice" />
                <Department department="Medical" />
                <Department department="Expeditionary Corps" />
              </Stack>
            </Stack.Item>
          </Stack>
        </Section>
      </Stack.Item>
    </Stack>
  );
}

export function PremiumJobsPage() {
  const data = useServerPrefs();
  if (!data) {
    return null;
  }

  const { jobs, jobs_sorted } = data.jobs;
  const premiumJobs = jobs_sorted.flatMap((name) => {
    const job = jobs[name];
    return job.donor_tier ? [{ name, job, tier: job.donor_tier }] : [];
  });
  const jobsByTier = groupBy(premiumJobs, ({ tier }) => tier);

  return (
    <Stack vertical className="PreferencesMenu__PremiumJobs">
      {Object.entries(jobsByTier).map(([tier, entries]) => (
        <Stack.Item key={tier}>
          <Section title={`Тир ${tier}`}>
            <Box
              style={
                { '--department-color': 'var(--color-base)' } as CSSProperties
              }
            >
              <Stack vertical g={0}>
                {entries.map(({ name, job }) => (
                  <JobRow
                    key={name}
                    name={name}
                    job={job}
                    className="PreferencesMenu__Department"
                  />
                ))}
              </Stack>
            </Box>
          </Section>
        </Stack.Item>
      ))}
    </Stack>
  );
}
