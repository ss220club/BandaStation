import type { ReactNode, Ref } from 'react';

type NeuralSignal = 'nominal' | 'busy' | 'degraded' | 'alert';

export function NetworkHeader({
  title,
  subtitle,
  signal = 'nominal',
  status,
  actions,
  headerRef,
}: {
  title: string;
  subtitle?: string;
  signal?: NeuralSignal;
  status?: string;
  actions?: ReactNode;
  headerRef?: Ref<HTMLDivElement>;
}) {
  return (
    <div
      className={`AiOS__commandDeck AiOS__commandDeck--${signal}`}
      ref={headerRef}
    >
      <div className="AiOS__commandIdentity">
        <h2 className="AiOS__commandName">{title}</h2>
        {subtitle && <div className="AiOS__commandLink">{subtitle}</div>}
      </div>
      {(status || actions) && (
        <div className="AiOS__commandActions">
          {status && <span className="AiOS__commandStatus">{status}</span>}
          {actions}
        </div>
      )}
    </div>
  );
}
