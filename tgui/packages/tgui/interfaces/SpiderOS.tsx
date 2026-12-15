import { useState } from 'react';
import {
  Box,
  Button,
  DmIcon,
  LabeledList,
  NoticeBox,
  Section,
  Stack,
  Tabs,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import { MODsuitContent } from './MODsuit';

type Program = {
  name: string;
  description: string;
  icon: string;
  state: string;
};
type Data = {
  program_rows: Program[][];
  selected_programs?: (string | null)[];
  can_configure: BooleanLike;
  skin: string;
  preview_icon: string;
};

const skinOptions = [
  { title: 'Крой', options: { classic: 'Классический', new: 'Современный' } },
  {
    title: 'Цвет',
    options: {
      green: 'Зелёный',
      red: 'Красный',
      blue: 'Синий',
      purple: 'Фиолетовый',
    },
  },
  {
    title: 'Голова',
    options: { hood: 'Капюшон', classic: 'Короткий шарф', new: 'Длинный шарф' },
  },
  { title: 'Силуэт', options: { m: 'Мужской', f: 'Женский' } },
] as const;

const Appearance = () => {
  const { act, data } = useBackend<Data>();
  const { can_configure, preview_icon, skin } = data;
  const parts =
    skin === 'ninja' ? ['new', 'green', 'hood', 'm'] : skin.split('_').slice(1);
  const [cut, color, head, fit] = parts;
  const headState = head === 'hood' ? 'hood' : `scarf_${head}`;
  return (
    <Section title="Внешний вид">
      <Stack align="center">
        <Stack.Item>
          <DmIcon
            width="96px"
            height="96px"
            icon={preview_icon}
            icon_state={`ninja_preview_${cut}_${headState}_${color}${fit === 'f' ? '_f' : ''}`}
          />
        </Stack.Item>
        <Stack.Item grow>
          <LabeledList>
            {skinOptions.map(({ title, options }, index) => (
              <LabeledList.Item key={title} label={title}>
                {Object.entries(options).map(([id, label]) => (
                  <Button
                    key={id}
                    disabled={!can_configure}
                    selected={parts[index] === id}
                    onClick={() => {
                      const next = [...parts];
                      next[index] = id;
                      act('set_skin', { skin: `ninja_${next.join('_')}` });
                    }}
                  >
                    {label}
                  </Button>
                ))}
              </LabeledList.Item>
            ))}
          </LabeledList>
        </Stack.Item>
      </Stack>
    </Section>
  );
};

const Programs = () => {
  const { act, data } = useBackend<Data>();
  const { can_configure, selected_programs = [], program_rows } = data;
  return (
    <Section title="Программы костюма">
      {can_configure ? (
        <Box mb={1}>
          Выберите по одной программе из каждого ряда. Выбор сохраняется до
          конца миссии.
        </Box>
      ) : (
        <NoticeBox>Для настройки выключите костюм.</NoticeBox>
      )}
      {program_rows.map((row, index) => (
        <Stack key={row[0].name} mb={0.5}>
          {row.map((program) => (
            <Stack.Item key={program.name} basis={0} grow>
              <Button.Confirm
                fluid
                disabled={!can_configure || !!selected_programs[index]}
                selected={selected_programs[index] === program.name}
                confirmContent="Установить?"
                tooltip={program.description}
                onClick={() => act('choose_program', { name: program.name })}
              >
                <DmIcon
                  icon={program.icon}
                  icon_state={program.state}
                  width="24px"
                  height="24px"
                  verticalAlign="middle"
                />{' '}
                {program.name}
              </Button.Confirm>
            </Stack.Item>
          ))}
        </Stack>
      ))}
    </Section>
  );
};

export const SpiderOS = () => {
  const { data } = useBackend<Data>();
  const { selected_programs } = data;
  const [tab, setTab] = useState('Подготовка');
  return (
    <Window width={640} height={540} title="SpiderOS" theme="hackerman">
      <Window.Content scrollable>
        {selected_programs && (
          <Tabs>
            {['Подготовка', 'Костюм'].map((name) => (
              <Tabs.Tab
                key={name}
                selected={tab === name}
                onClick={() => setTab(name)}
              >
                {name}
              </Tabs.Tab>
            ))}
          </Tabs>
        )}
        {(!selected_programs || tab === 'Костюм') && <MODsuitContent />}
        {selected_programs && tab === 'Подготовка' && (
          <>
            <Programs />
            <Appearance />
          </>
        )}
      </Window.Content>
    </Window>
  );
};
