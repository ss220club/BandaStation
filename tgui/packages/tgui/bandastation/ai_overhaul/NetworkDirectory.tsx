import { useEffect, useEffectEvent, useRef, useState } from 'react';
import { Collapsible, Icon, NoticeBox, Section } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

export type DirectoryNode = {
  ref: string;
  name: string;
  kind: string;
  subnet: string | null;
  area: string | null;
  status: string;
  attention: BooleanLike;
  previewable: BooleanLike;
};

export type DirectoryPreview = {
  node: string;
  network: string;
  revision: number;
  image: string | null;
  camera_jump?: BooleanLike | null;
};

export type DirectoryPreviewRetry = Pick<
  DirectoryPreview,
  'node' | 'network' | 'revision'
> & { after_ms: number };

export function NetworkDirectory({
  nodes,
  subnets,
  preview,
  retry,
  onPreview,
  onJump,
}: {
  nodes: DirectoryNode[];
  subnets: { ref: string; name: string }[];
  preview?: DirectoryPreview | null;
  retry?: DirectoryPreviewRetry | null;
  onPreview: (node: string) => void;
  onJump: (node: string) => void;
}) {
  const [attention, setAttention] = useState(false);
  const [selected, setSelected] = useState('');
  const hoverTimer = useRef<number | undefined>(undefined);
  const requestedNode = useRef('');
  useEffect(() => () => window.clearTimeout(hoverTimer.current), []);

  const visibleNodes = attention
    ? nodes.filter((node) => node.attention)
    : nodes;
  const canRetry = visibleNodes.some(
    (node) => node.ref === selected && node.previewable,
  );
  const retryPreview = useEffectEvent(onPreview);
  useEffect(() => {
    if (!retry || retry.node !== selected || !canRetry) return;
    const timer = window.setTimeout(
      () => retryPreview(retry.node),
      retry.after_ms,
    );
    return () => window.clearTimeout(timer);
  }, [canRetry, retry, selected]);

  const bySubnet = new Map<string, DirectoryNode[]>();
  for (const node of visibleNodes) {
    const key = node.subnet ?? '';
    const group = bySubnet.get(key) ?? [];
    group.push(node);
    bySubnet.set(key, group);
  }
  const names = new Map(subnets.map((subnet) => [subnet.ref, subnet.name]));
  const inspect = (node: DirectoryNode) => {
    window.clearTimeout(hoverTimer.current);
    setSelected(node.ref);
    if (node.previewable && requestedNode.current !== node.ref) {
      requestedNode.current = node.ref;
      onPreview(node.ref);
    } else if (!node.previewable) {
      requestedNode.current = '';
    }
  };

  return (
    <Section
      title="Узлы сети"
      buttons={
        <button
          type="button"
          className={`Button Button--color--transparent${attention ? ' Button--selected' : ''}`}
          aria-pressed={attention}
          onClick={() => {
            window.clearTimeout(hoverTimer.current);
            setAttention(!attention);
          }}
        >
          Требуют внимания · {nodes.filter((node) => node.attention).length}
        </button>
      }
    >
      {visibleNodes.length ? (
        <div className="AiOS__nodeDirectory">
          {[...bySubnet].map(([ref, group]) => (
            <Collapsible
              key={ref}
              open
              title={`${names.get(ref) || 'Без кабельного сегмента'} · ${group.length}`}
            >
              <ul className="AiOS__nodeList">
                {group.map((node) => (
                  <li className="AiOS__nodeEntry" key={node.ref}>
                    <button
                      type="button"
                      className="AiOS__nodeRow"
                      aria-pressed={node.ref === selected}
                      data-attention={!!node.attention}
                      onPointerEnter={() => {
                        window.clearTimeout(hoverTimer.current);
                        if (selected !== node.ref) {
                          hoverTimer.current = window.setTimeout(
                            () => inspect(node),
                            350,
                          );
                        }
                      }}
                      onPointerLeave={() =>
                        window.clearTimeout(hoverTimer.current)
                      }
                      onClick={() => inspect(node)}
                    >
                      <strong>{node.name}</strong>
                      <span>
                        {node.kind} · {node.area || 'Местоположение неизвестно'}
                      </span>
                      <span className="AiOS__nodeStatus">{node.status}</span>
                    </button>
                    {node.ref === selected && (
                      <NodePreview
                        node={node}
                        preview={preview?.node === node.ref ? preview : null}
                        onJump={onJump}
                      />
                    )}
                  </li>
                ))}
              </ul>
            </Collapsible>
          ))}
        </div>
      ) : (
        <NoticeBox info>
          {attention
            ? 'Все узлы в штатном состоянии.'
            : 'В этой сети нет доступных узлов.'}
        </NoticeBox>
      )}
    </Section>
  );
}

function NodePreview({
  node,
  preview,
  onJump,
}: {
  node: DirectoryNode;
  preview: DirectoryPreview | null;
  onJump: (node: string) => void;
}) {
  const image = node.previewable && preview?.image && (
    <img
      alt={`Участок 3×3 вокруг узла «${node.name}»`}
      src={`data:image/png;base64,${preview.image}`}
    />
  );

  return (
    <aside className="AiOS__nodeInspector" aria-label="Схема узла">
      {image ? (
        preview?.camera_jump ? (
          <button
            type="button"
            className="AiOS__nodeJump"
            aria-label={`Перевести камеру к узлу «${node.name}»`}
            onClick={() => onJump(node.ref)}
          >
            <span className="AiOS__nodeImage">{image}</span>
            <span>
              <Icon name="video" /> Перевести камеру
            </span>
          </button>
        ) : (
          <>
            <span className="AiOS__nodeImage">{image}</span>
            {preview?.camera_jump != null && <span>Нет покрытия камер</span>}
          </>
        )
      ) : (
        <span role="status">
          {!node.previewable || preview
            ? 'Схема недоступна'
            : 'Загрузка схемы…'}
        </span>
      )}
    </aside>
  );
}
