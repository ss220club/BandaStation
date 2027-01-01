import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import {
  Box,
  Button,
  Input,
  Modal,
  NumberInput,
  Section,
  Stack,
  Table,
} from 'tgui-core/components';

type BlacklistEntry = {
  key: string;
  name: string;
  time_left: number;
};

type Data = {
  telecomms_blacklist: BlacklistEntry[];
};

export function TelecommsBlacklistScreen() {
  const { act, data } = useBackend<Data>();
  const { telecomms_blacklist = [] } = data;
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState('');
  const [duration, setDuration] = useState(60);

  const submit = () => {
    act('add_telecomms_blacklist', { name, duration });
    setAdding(false);
    setName('');
  };

  return (
    <Stack fill vertical>
      <Stack.Item grow>
        <Section
          fill
          scrollable
          title="Чёрный список связи"
          buttons={
            <>
              <Button
                icon="plus"
                tooltip="Добавить имя"
                onClick={() => setAdding(true)}
              />
              <Button
                content="В меню"
                icon="home"
                onClick={() => act('return_home')}
              />
            </>
          }
        >
          <Table>
            <Table.Row header>
              <Table.Cell>Имя</Table.Cell>
              <Table.Cell>До истечения</Table.Cell>
              <Table.Cell>Удалить</Table.Cell>
            </Table.Row>
            {telecomms_blacklist.map((entry) => (
              <Table.Row key={entry.key} className="candystripe">
                <Table.Cell>{entry.name}</Table.Cell>
                <Table.Cell>
                  {entry.time_left < 0 ? 'Бессрочно' : `${entry.time_left} с`}
                </Table.Cell>
                <Table.Cell>
                  <Button
                    icon="trash"
                    color="red"
                    onClick={() =>
                      act('remove_telecomms_blacklist', { key: entry.key })
                    }
                  />
                </Table.Cell>
              </Table.Row>
            ))}
            {!telecomms_blacklist.length && (
              <Table.Row>
                <Table.Cell>
                  <Box color="label">Список пуст</Box>
                </Table.Cell>
              </Table.Row>
            )}
          </Table>
        </Section>
      </Stack.Item>
      {adding && (
        <Modal>
          <Section title="Добавить имя в чёрный список">
            <Stack vertical>
              <Stack.Item>
                <Input
                  autoFocus
                  fluid
                  placeholder="Имя персонажа"
                  value={name}
                  onChange={setName}
                />
              </Stack.Item>
              <Stack.Item>
                <Box color="label" mb={1}>
                  Время в секундах; -1 — бессрочно
                </Box>
                <NumberInput
                  value={duration}
                  minValue={-1}
                  maxValue={2147483647}
                  step={1}
                  onChange={setDuration}
                />
              </Stack.Item>
              <Stack.Item>
                <Button
                  content="Добавить"
                  disabled={!name.trim() || duration === 0 || duration < -1}
                  onClick={submit}
                />
                <Button content="Отмена" onClick={() => setAdding(false)} />
              </Stack.Item>
            </Stack>
          </Section>
        </Modal>
      )}
    </Stack>
  );
}
