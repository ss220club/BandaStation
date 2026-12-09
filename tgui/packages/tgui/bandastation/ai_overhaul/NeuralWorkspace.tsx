import { type PropsWithChildren, type ReactNode, useState } from 'react';
import { Button } from 'tgui-core/components';

export function NeuralWorkspace({
  children,
  navigation,
  instruments,
  focus = false,
}: PropsWithChildren<{
  navigation: ReactNode;
  instruments?: ReactNode;
  focus?: boolean;
}>) {
  const [expanded, setExpanded] = useState(false);
  return (
    <div className={navigation ? 'AiOS__commandLayout' : undefined}>
      {!!navigation && <aside className="AiOS__commandNav">{navigation}</aside>}
      <div
        className={`AiOS__workspaceLayout${!instruments ? ' AiOS__workspaceLayout--plain' : focus ? ' AiOS__workspaceLayout--focus' : ''}`}
      >
        {!!instruments && (
          <div className="AiOS__instrumentToggle">
            <Button
              fluid
              color="transparent"
              aria-expanded={expanded}
              onClick={() => setExpanded(!expanded)}
            >
              {expanded ? 'Скрыть показания' : 'Текущие показания'}
            </Button>
          </div>
        )}
        <main className="AiOS__workArea">{children}</main>
        {!!instruments && (
          <aside
            className={`AiOS__sideRail${expanded ? ' AiOS__sideRail--expanded' : ''}`}
            aria-label="Доступная телеметрия"
          >
            <div className="AiOS__instrumentHeading">
              <span className="AiOS__statusDot" /> ТЕКУЩИЕ ПОКАЗАНИЯ{' '}
            </div>
            <div className="AiOS__railInstruments">{instruments}</div>
          </aside>
        )}
      </div>
    </div>
  );
}
