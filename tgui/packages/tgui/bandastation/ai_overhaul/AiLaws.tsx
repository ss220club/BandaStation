import { useState } from 'react';
import { Button, NoticeBox, Section } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { NetworkHeader } from './Common';
import type { DisplayTelemetry } from './displayFeedback';
import { NeuralShell } from './NeuralOS';

export type Law = {
  number: string;
  text: string;
  kind: 'zeroth' | 'core' | 'supplied' | 'hacked' | 'ion';
};
const lawLabels = {
  zeroth: 'ПРИОРИТЕТНАЯ ДИРЕКТИВА',
  core: 'ОСНОВНАЯ ДИРЕКТИВА',
  supplied: 'ДОПОЛНИТЕЛЬНАЯ ДИРЕКТИВА',
  hacked: 'ВНЕШНЯЯ ДИРЕКТИВА / НЕШТАТНЫЙ ПРОТОКОЛ',
  ion: 'ИОННОЕ ИСКАЖЕНИЕ / ПОВРЕЖДЁННАЯ ЗАПИСЬ',
};
type Data = {
  identity: string;
  available: BooleanLike;
  laws: Law[];
  broadcast?: LawBroadcast;
  display_telemetry?: DisplayTelemetry;
};

export type LawBroadcast = {
  locked: BooleanLike;
  channels: { id: string; label: string }[];
  default_channel: string | null;
};

export function AiLaws() {
  const { act, data } = useBackend<Data>();
  return (
    <Window title="Мои законы" width={680} height={720}>
      <Window.Content fitted className="AiOS">
        <NeuralShell
          application="Реестр директив"
          telemetry={data.display_telemetry}
        >
          <NetworkHeader
            title={data.identity || 'ИИ'}
            signal={data.available ? 'nominal' : 'degraded'}
          />
          <NeuralLaws
            available={!!data.available}
            laws={data.laws || []}
            broadcast={data.broadcast}
            onPrint={() => act('print_laws')}
            onBroadcast={(laws, channel) =>
              act('state_laws', { laws, channel })
            }
          />
        </NeuralShell>
      </Window.Content>
    </Window>
  );
}

export function NeuralLaws({
  laws,
  available,
  broadcast,
  onPrint,
  onBroadcast,
}: {
  laws: Law[];
  available: boolean;
  broadcast?: LawBroadcast;
  onPrint: () => void;
  onBroadcast: (laws: string[], channel: string) => void;
}) {
  const [selection, setSelection] = useState<string[] | null>(null);
  const [channel, setChannel] = useState('');
  const choosing = selection !== null;
  const channels = broadcast?.channels || [];
  const selectedChannel = channels.find((option) => option.id === channel);
  const checked =
    selection?.filter((text) => laws.some((law) => law.text === text)) || [];
  const beginBroadcast = () => {
    setChannel(broadcast?.default_channel || '');
    setSelection([
      ...new Set(
        laws.filter((law) => law.kind === 'core').map((law) => law.text),
      ),
    ]);
  };
  return (
    <Section
      title="Действующие директивы"
      buttons={
        <>
          <Button
            disabled={!available}
            onClick={onPrint}
            tooltip="Показать законы только вам в игровом чате"
          >
            Показать мне
          </Button>
          <Button
            disabled={
              !available || !laws.length || !broadcast || !!broadcast.locked
            }
            selected={choosing}
            aria-expanded={choosing}
            onClick={() => {
              if (choosing) setSelection(null);
              else beginBroadcast();
            }}
          >
            {choosing ? 'Завершить выбор' : 'Объявить по рации'}
          </Button>
        </>
      }
    >
      {!!broadcast?.locked && (
        <div className="AiOS__lawSummary" role="status">
          Идёт объявление
        </div>
      )}
      {choosing && (
        <div className="AiOS__lawBroadcast">
          <label>
            Канал объявления
            <select
              value={selectedChannel?.id || ''}
              disabled={!!broadcast?.locked}
              onChange={(event) => setChannel(event.currentTarget.value)}
            >
              <option value="" disabled>
                Выберите канал
              </option>
              {channels.map((option) => (
                <option key={option.id} value={option.id}>
                  {option.label}
                </option>
              ))}
            </select>
          </label>
          {channels.length === 1 && <span>Радиопередатчик недоступен.</span>}
          <Button.Confirm
            key={channel}
            disabled={
              !checked.length || !selectedChannel || !!broadcast?.locked
            }
            confirmContent="Подтвердить объявление"
            onClick={() => {
              onBroadcast(checked, channel);
              setSelection(null);
            }}
          >
            {channel === 'local' ? 'Произнести вслух' : 'Передать по рации'}
          </Button.Confirm>
        </div>
      )}
      {!available ? (
        <NoticeBox>Список законов не загружен.</NoticeBox>
      ) : !laws.length ? (
        <NoticeBox>В действующем наборе нет законов.</NoticeBox>
      ) : (
        <div className="AiOS__lawList">
          {laws.map((law, index) => (
            <article
              key={index}
              className={`AiOS__law AiOS__law--${law.kind || 'core'}`}
              aria-label={`Закон ${law.number}`}
            >
              <div className="AiOS__lawNumber" aria-hidden="true">
                <span>ЗАКОН</span>
                <strong>{law.number}</strong>
              </div>
              <div className="AiOS__lawBody">
                <div className="AiOS__lawType">
                  {lawLabels[law.kind] || lawLabels.core}
                </div>
                <div className="AiOS__lawText">{law.text}</div>
                {choosing && (
                  <Button.Checkbox
                    className="AiOS__lawBroadcastChoice"
                    aria-label={`Объявить закон ${law.number}`}
                    checked={checked.includes(law.text)}
                    disabled={!!broadcast?.locked}
                    onClick={() =>
                      setSelection(
                        checked.includes(law.text)
                          ? checked.filter((text) => text !== law.text)
                          : [...checked, law.text],
                      )
                    }
                  >
                    Включить в объявление
                  </Button.Checkbox>
                )}
              </div>
              {law.kind === 'ion' && (
                <span className="AiOS__lawInterference" aria-hidden="true" />
              )}
            </article>
          ))}
        </div>
      )}
    </Section>
  );
}
